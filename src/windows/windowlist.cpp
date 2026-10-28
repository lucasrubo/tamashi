#include "windowlist.h"
#include "appwindows.h"
#include "docks.h"
#include "shell/launch.h"
#include "config/config.h"

#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>
#include <QVersionNumber>
#include <QTimer>

#include <algorithm>

#include <dwmapi.h>
#include <shellapi.h>
#include <shlobj.h>

WindowList *WindowList::s_self = nullptr;
QList<WindowList *> WindowList::s_instances;
QList<HWINEVENTHOOK> WindowList::s_hooks;
QHash<HWND, QString> WindowList::s_owner;
QHash<HWND, QString> WindowList::s_appKey;
QList<dockcore::Launch> WindowList::s_pending;
bool WindowList::s_restartDone = false;
HWND WindowList::s_lastForeground = nullptr;
QList<HWND> WindowList::s_recent;
QHash<HWND, HMONITOR> WindowList::s_monitor;

namespace {

QString titleOf(HWND hwnd)
{
    wchar_t buf[512];
    const int n = GetWindowTextW(hwnd, buf, 512);
    return QString::fromWCharArray(buf, n);
}

} // namespace

WindowList::WindowList(QObject *parent)
    : WindowList(parent, true)
{
}

WindowList::WindowList(QObject *parent, bool global)
    : QAbstractListModel(parent)
{
    // Só o singleton Windows vira instance() (Pesquisa, sessões do Claude).
    if (global)
        s_self = this;
    s_instances.append(this);

    // Títulos de navegador mudam em rajadas; junta tudo num refresh só.
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(60);
    connect(&m_debounce, &QTimer::timeout, this, &WindowList::refresh);

    const std::pair<DWORD, DWORD> ranges[] = {
        {EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND},
        {EVENT_SYSTEM_MINIMIZESTART, EVENT_SYSTEM_MINIMIZEEND},
        {EVENT_OBJECT_CREATE, EVENT_OBJECT_HIDE},
        {EVENT_OBJECT_NAMECHANGE, EVENT_OBJECT_NAMECHANGE},
        {EVENT_OBJECT_CLOAKED, EVENT_OBJECT_UNCLOAKED},
        {EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE},
    };
    // Um jogo de ganchos para todas as listas: o evento agenda o refresh de cada uma.
    if (s_hooks.isEmpty()) {
        // Ordem de uso de partida: a de empilhamento, que já vem da mais
        // recente para a mais antiga.
        EnumWindows([](HWND hwnd, LPARAM) -> BOOL {
            if (appwin::isAppWindow(hwnd))
                s_recent.append(hwnd);
            return TRUE;
        }, 0);
        for (const auto &[from, to] : ranges)
            s_hooks << SetWinEventHook(from, to, nullptr, onWinEvent, 0, 0,
                                       WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);
    }

    loadPins();
    connect(Config::instance(), &Config::changed, this, [this] {
        loadPins();
        rebuildRows();
    });
    if (Docks *docks = Docks::instance()) {
        connect(docks, &Docks::changed, this, [this] {
            // A dock que virou a dock das janelas solta as janelas dela.
            const QString windowsDock = Docks::instance()->windowsDock();
            for (auto it = s_owner.begin(); it != s_owner.end(); ++it) {
                if (!windowsDock.isEmpty() && it.value() == windowsDock)
                    it.value().clear();
            }
            loadPins();
            rebuildRows();
        });
        // Dock apagada: as janelas dela ficam sem dono.
        connect(docks, &Docks::removed, this, [this](const QString &id) {
            for (auto it = s_owner.begin(); it != s_owner.end(); ++it) {
                if (it.value() == id)
                    it.value().clear();
            }
            rebuildRows();
        });
    }
    refresh();
}

namespace {
QString normalizedPath(const QString &path)
{
    QString out = QDir::cleanPath(QDir::fromNativeSeparators(path)).toLower();
    // App MSIX: a pasta do pacote leva a versão (windowsapps/dia_1.3.1.2_x64__pub/),
    // que muda a cada atualização. Sem ela, o fixado continua casando com o app.
    static const QRegularExpression package(QStringLiteral("/windowsapps/([^/_]+)_[^/]*__([^/]+)/"));
    out.replace(package, QStringLiteral("/windowsapps/\\1__\\2/"));
    // App do Squirrel (Discord, Slack...): app-1.0.9265/ vira app-1.0.9266/ ao atualizar.
    static const QRegularExpression squirrel(QStringLiteral("/app-[0-9][0-9.]*/"));
    out.replace(squirrel, QStringLiteral("/app-*/"));
    return out;
}

// Exe de um fixado que sumiu porque o app atualizou para outra pasta de versão
// (Squirrel: ...\Discord\app-1.0.9265\Discord.exe): o mesmo exe na pasta app-* mais nova.
QString currentExe(const QString &exe)
{
    if (exe.isEmpty() || QFileInfo::exists(exe))
        return exe;
    static const QRegularExpression squirrel(QStringLiteral("^(.*)/app-[0-9][0-9.]*/(.*)$"));
    const QRegularExpressionMatch m = squirrel.match(QDir::fromNativeSeparators(exe));
    if (!m.hasMatch())
        return exe;
    const QDir root(m.captured(1));
    QStringList versions = root.entryList({QStringLiteral("app-*")}, QDir::Dirs | QDir::NoDotAndDotDot);
    std::sort(versions.begin(), versions.end(), [](const QString &a, const QString &b) {
        return QVersionNumber::fromString(a.mid(4)) > QVersionNumber::fromString(b.mid(4));
    });
    for (const QString &v : std::as_const(versions)) {
        const QString candidate = root.filePath(v + u'/' + m.captured(2));
        if (QFileInfo::exists(candidate))
            return QDir::toNativeSeparators(candidate);
    }
    return exe;
}
} // namespace

void WindowList::setDock(const QString &dock)
{
    if (dock == m_dock)
        return;
    m_dock = dock;
    loadPins();
    rebuildRows();
    emit dockChanged();
}

void WindowList::setScreen(const QString &screen)
{
    if (screen == m_screen)
        return;
    m_screen = screen;
    rebuildRows();
    emit screenChanged();
}

void WindowList::loadPins()
{
    m_pins.clear();
    QVariantList list;
    if (m_dock.isEmpty()) {
        const QVariantMap apps = Config::instance()->shell().value(QStringLiteral("apps")).toMap();
        m_group = apps.value(QStringLiteral("group"), false).toBool();
        list = apps.value(QStringLiteral("pinned")).toList();
    } else {
        // Numa dock: os fixados e o agrupar dela.
        m_group = false;
        if (Docks *docks = Docks::instance()) {
            for (const QVariant &v : docks->list()) {
                const QVariantMap d = v.toMap();
                if (d.value(QStringLiteral("id")).toString() != m_dock)
                    continue;
                m_group = d.value(QStringLiteral("group"), false).toBool();
                list = d.value(QStringLiteral("pinned")).toList();
                break;
            }
        }
    }
    for (const QVariant &v : list) {
        const QVariantMap m = v.toMap();
        Pin p{m.value(QStringLiteral("aumid")).toString(), m.value(QStringLiteral("exe")).toString(),
              m.value(QStringLiteral("name")).toString()};
        if (!p.aumid.isEmpty() || !p.exe.isEmpty())
            m_pins.append(p);
    }
}

void WindowList::savePins()
{
    QVariantList list;
    for (const Pin &p : std::as_const(m_pins))
        list.append(QVariantMap{{QStringLiteral("aumid"), p.aumid}, {QStringLiteral("exe"), p.exe},
                                {QStringLiteral("name"), p.name}});
    // O Config avisa a mudança e a lista se refaz (loadPins + rebuildRows).
    if (!m_dock.isEmpty()) {
        if (Docks *docks = Docks::instance())
            docks->set(m_dock, QStringLiteral("pinned"), list);
        return;
    }
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("apps.pinned"), list);
}

bool WindowList::matches(const Pin &pin, HWND hwnd)
{
    if (!pin.aumid.isEmpty())
        return m_aumids.value(hwnd).compare(pin.aumid, Qt::CaseInsensitive) == 0;
    return !pin.exe.isEmpty() && normalizedPath(m_exes.value(hwnd)) == normalizedPath(pin.exe);
}

void WindowList::rebuildRows()
{
    QList<Row> rows;
    // Janela de fora da dock conta como já usada: não casa com fixado nem
    // entra no fim.
    QList<bool> used(m_items.size(), false);
    for (int i = 0; i < m_items.size(); ++i)
        used[i] = !shown(m_items[i].hwnd);
    // Fixado só pelo exe (versões antigas, ou app MSIX antes do AUMID do pacote):
    // a janela aberta dá o AUMID, que abre o app pelo pacote e sobrevive às
    // atualizações (o exe do MSIX muda de pasta a cada versão).
    bool upgraded = false;
    for (Pin &pin : m_pins) {
        if (!pin.aumid.isEmpty())
            continue;
        for (const Entry &e : std::as_const(m_items)) {
            const QString aumid = m_aumids.value(e.hwnd);
            if (!aumid.isEmpty() && matches(pin, e.hwnd)) {
                pin.aumid = aumid;
                upgraded = true;
                break;
            }
        }
    }
    if (upgraded)
        savePins();
    for (int p = 0; p < m_pins.size(); ++p) {
        bool any = false;
        for (int i = 0; i < m_items.size(); ++i) {
            if (!used[i] && matches(m_pins[p], m_items[i].hwnd)) {
                rows.append({i, p});
                used[i] = true;
                any = true;
            }
        }
        if (!any)
            rows.append({-1, p});
    }
    for (int i = 0; i < m_items.size(); ++i) {
        if (!used[i])
            rows.append({i, -1});
    }

    // Agrupado: as janelas do mesmo app (o mesmo fixado, ou o mesmo
    // AUMID/executável) viram uma linha só, no lugar da primeira.
    if (m_group) {
        QList<Row> grouped;
        QHash<QString, int> at;
        for (const Row &r : std::as_const(rows)) {
            if (r.entry < 0) {
                grouped.append(r);
                continue;
            }
            const QString k = r.pin >= 0 ? QStringLiteral("p%1").arg(r.pin) : groupKey(m_items[r.entry].hwnd);
            const auto it = at.constFind(k);
            if (it == at.cend()) {
                at.insert(k, int(grouped.size()));
                grouped.append({r.entry, r.pin, {r.entry}});
                continue;
            }
            Row &g = grouped[*it];
            g.group.append(r.entry);
            if (m_items[r.entry].active)
                g.entry = r.entry;
        }
        rows = grouped;
    }

    // Identidade de cada linha: a janela, ou o fixado (pelo app, não pela
    // posição, para reordenar fixados virar movimento e não troca).
    auto key = [this](const Row &r) {
        if (r.group.size() > 1)
            return QStringLiteral("g:") + (r.pin >= 0 ? QStringLiteral("p%1").arg(r.pin) : groupKey(m_items[r.entry].hwnd));
        if (r.entry >= 0)
            return QStringLiteral("w:%1").arg(reinterpret_cast<quintptr>(m_items[r.entry].hwnd));
        const Pin &p = m_pins[r.pin];
        return QStringLiteral("p:") + (p.aumid.isEmpty() ? p.exe.toLower() : p.aumid.toLower());
    };
    QStringList target;
    for (const Row &r : std::as_const(rows))
        target.append(key(r));

    // Passo a passo (sai, move, entra) em vez de refazer tudo: a grade anima
    // cada bloco indo para o lugar novo.
    const int before = int(m_rows.size());
    for (int i = int(m_rowKeys.size()) - 1; i >= 0; --i) {
        if (!target.contains(m_rowKeys[i])) {
            beginRemoveRows({}, i, i);
            m_rows.removeAt(i);
            m_rowKeys.removeAt(i);
            endRemoveRows();
        }
    }
    for (int i = 0; i < target.size(); ++i) {
        if (i < m_rowKeys.size() && m_rowKeys[i] == target[i]) {
            m_rows[i] = rows[i];
            continue;
        }
        const int j = m_rowKeys.indexOf(target[i], i + 1);
        if (j > i) {
            beginMoveRows({}, j, j, {}, i);
            m_rows.move(j, i);
            m_rowKeys.move(j, i);
            m_rows[i] = rows[i];
            endMoveRows();
        } else {
            beginInsertRows({}, i, i);
            m_rows.insert(i, rows[i]);
            m_rowKeys.insert(i, target[i]);
            endInsertRows();
        }
    }
    m_rows = rows;
    m_rowKeys = target;
    // Título, foco, minimizada: tudo pode ter mudado nas que ficaram.
    if (!m_rows.isEmpty())
        emit dataChanged(index(0), index(int(m_rows.size()) - 1));
    if (int(m_rows.size()) != before)
        emit countChanged();
}

void WindowList::pin(quintptr id)
{
    const HWND hwnd = reinterpret_cast<HWND>(id);
    if (!m_exes.contains(hwnd))
        return;
    Pin p{m_aumids.value(hwnd), m_exes.value(hwnd), appNameFor(hwnd)};
    for (const Pin &q : std::as_const(m_pins)) {
        if (matches(q, hwnd))
            return;
    }
    m_pins.append(p);
    savePins();
}

void WindowList::unpin(int pinIndex)
{
    if (pinIndex < 0 || pinIndex >= m_pins.size())
        return;
    m_pins.removeAt(pinIndex);
    savePins();
}

void WindowList::movePin(int from, int to)
{
    if (from < 0 || to < 0 || from >= m_pins.size() || to >= m_pins.size() || from == to)
        return;
    m_pins.move(from, to);
    savePins();
}

void WindowList::moveRow(int from, int to)
{
    if (from < 0 || to < 0 || from >= m_rows.size() || to >= m_rows.size() || from == to)
        return;
    const Row a = m_rows[from], b = m_rows[to];
    if (a.pin >= 0 && b.pin >= 0) {
        // Ao vivo, sem gravar a cada passo: commitOrder grava ao soltar.
        m_pins.move(a.pin, b.pin);
        rebuildRows();
    } else if (a.pin < 0 && b.pin < 0 && a.entry >= 0 && b.entry >= 0) {
        if (!m_group) {
            m_items.move(a.entry, b.entry);
        } else {
            // O bloco inteiro vai para antes (ou depois) do outro bloco.
            const QList<int> mine = membersOf(from), theirs = membersOf(to);
            const HWND anchor = m_items[from < to ? theirs.last() : theirs.first()].hwnd;
            QList<Entry> moved;
            for (int i = int(mine.size()) - 1; i >= 0; --i)
                moved.prepend(m_items.takeAt(mine[i]));
            int pos = 0;
            while (pos < m_items.size() && m_items[pos].hwnd != anchor)
                ++pos;
            if (from < to)
                ++pos;
            for (int i = 0; i < moved.size(); ++i)
                m_items.insert(pos + i, moved[i]);
        }
        rebuildRows();
    }
}

QList<int> WindowList::membersOf(int row) const
{
    if (row < 0 || row >= m_rows.size())
        return {};
    const Row &r = m_rows[row];
    QList<int> out = r.group.isEmpty() && r.entry >= 0 ? QList<int>{r.entry} : r.group;
    out.removeIf([this](int i) { return i < 0 || i >= m_items.size(); });
    std::sort(out.begin(), out.end());
    return out;
}

QString WindowList::groupKey(HWND hwnd) const
{
    const QString aumid = m_aumids.value(hwnd);
    if (!aumid.isEmpty())
        return QStringLiteral("a:") + aumid.toLower();
    const QString exe = m_exes.value(hwnd);
    if (!exe.isEmpty())
        return QStringLiteral("e:") + normalizedPath(exe);
    return QStringLiteral("h:%1").arg(reinterpret_cast<quintptr>(hwnd));
}

void WindowList::activateRow(int row)
{
    if (!isRunning(row))
        return;
    const QList<int> members = membersOf(row);
    if (members.size() <= 1) {
        activate(reinterpret_cast<quintptr>(m_items[m_rows[row].entry].hwnd));
        return;
    }
    // Já numa janela do app: a seguinte dele. Senão, a que representa o
    // bloco (a que esteve em foco por último).
    const HWND fg = appForeground();
    int next = m_rows[row].entry;
    for (int i = 0; i < members.size(); ++i) {
        if (m_items[members[i]].hwnd == fg) {
            next = members[(i + 1) % members.size()];
            break;
        }
    }
    activate(reinterpret_cast<quintptr>(m_items[next].hwnd));
}

QVariantList WindowList::groupWindows(int row) const
{
    QVariantList out;
    for (int i : membersOf(row)) {
        const Entry &e = m_items[i];
        out.append(QVariantMap{{QStringLiteral("hwnd"), QVariant::fromValue(reinterpret_cast<quintptr>(e.hwnd))},
                               {QStringLiteral("title"), e.title},
                               {QStringLiteral("active"), e.active},
                               {QStringLiteral("minimized"), e.minimized}});
    }
    return out;
}

void WindowList::closeGroup(int row)
{
    QList<HWND> handles;
    for (int i : membersOf(row))
        handles.append(m_items[i].hwnd);
    for (HWND h : std::as_const(handles))
        close(reinterpret_cast<quintptr>(h));
}

void WindowList::moveToDock(int row, const QString &dockId)
{
    const QList<int> members = membersOf(row);
    if (members.isEmpty())
        return;
    const Docks *docks = Docks::instance();
    const QString owner = docks && dockId == docks->windowsDock() ? QString() : dockId;
    for (int i : members)
        s_owner.insert(m_items[i].hwnd, owner);
    for (WindowList *w : std::as_const(s_instances))
        w->rebuildRows();
}

bool WindowList::shown(HWND hwnd) const
{
    // Minimizada: o monitor de onde ela estava antes de minimizar.
    if (!m_screen.isEmpty() && appwin::screenName(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST)) != m_screen)
        return false;
    if (m_dock.isEmpty())
        return true;
    const Docks *docks = Docks::instance();
    if (!docks)
        return true;
    return dockcore::showsIn(m_dock, s_owner.value(hwnd), docks->list(), docks->windowsDock());
}

void WindowList::noteLaunch(const QString &aumid, const QString &exe)
{
    // A visão global não anota; app sem chave não casa com nada.
    const QString appKey = dockcore::appKeyOf(aumid, exe);
    const QString exeKey = dockcore::exeKeyOf(exe);
    if (m_dock.isEmpty() || ((appKey.isEmpty() || appKey == u"e:") && exeKey.isEmpty()))
        return;
    const Docks *docks = Docks::instance();
    // Aberto pela dock das janelas = sem dono (e não herda pela regra 2).
    const QString dock = docks && m_dock == docks->windowsDock() ? QString() : m_dock;
    s_pending.append({dock, appKey, QDateTime::currentMSecsSinceEpoch(), exeKey});
}

void WindowList::decideOwners(const QList<HWND> &handles)
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const Docks *docks = Docks::instance();
    // A janela em foco no fim do refresh anterior: a nova muitas vezes já
    // chega em foco, então a de agora seria ela mesma.
    dockcore::Foreground fg;
    if (s_lastForeground && s_owner.contains(s_lastForeground))
        fg = {s_owner.value(s_lastForeground), s_appKey.value(s_lastForeground),
              appwin::processId(s_lastForeground)};
    for (HWND hwnd : handles) {
        if (s_owner.contains(hwnd))
            continue;
        const QString exe = m_exes.value(hwnd);
        const QString key = dockcore::appKeyOf(m_aumids.value(hwnd), exe);
        QString owner;
        if (key != u"e:") {
            if (!s_restartDone) {
                // Primeira enumeração: a memória se perdeu (Tamashi reiniciou).
                if (docks)
                    owner = dockcore::ownerAfterRestart(key, docks->list(), docks->windowsDock());
            } else {
                owner = dockcore::decideOwner(s_pending, {key, appwin::processId(hwnd), QFileInfo(exe).fileName(),
                                                          dockcore::exeKeyOf(exe)},
                                              fg, now);
            }
        }
        s_owner.insert(hwnd, owner);
        s_appKey.insert(hwnd, key);
    }
    s_restartDone = true;
}

void WindowList::commitOrder()
{
    savePins();
}

void WindowList::launchPin(int pinIndex)
{
    if (pinIndex < 0 || pinIndex >= m_pins.size())
        return;
    const Pin &p = m_pins[pinIndex];
    // Aberto em outra tela ou em outra dock: vai para a janela, como a barra do
    // Windows, em vez de abrir outra cópia.
    if (focusApp(p.aumid, p.exe))
        return;
    noteLaunch(p.aumid, p.exe);
    launch::openLater(p.aumid.isEmpty() ? QDir::toNativeSeparators(currentExe(p.exe))
                                        : QStringLiteral("shell:AppsFolder\\") + p.aumid);
}

namespace {
QVariantMap bubbleTargetFor(const QString &aumid, const QString &exe, const QString &name)
{
    const QString target = aumid.isEmpty() ? QDir::toNativeSeparators(exe) : QStringLiteral("shell:AppsFolder\\") + aumid;
    return {{QStringLiteral("target"), target}, {QStringLiteral("name"), name}};
}
} // namespace

QVariantMap WindowList::bubbleTarget(quintptr id)
{
    const HWND hwnd = reinterpret_cast<HWND>(id);
    QString exe = m_exes.value(hwnd);
    if (exe.isEmpty())
        exe = appwin::exePath(hwnd);
    if (exe.isEmpty())
        return {};
    return bubbleTargetFor(m_aumids.value(hwnd), exe, appNameFor(hwnd));
}

QVariantMap WindowList::pinBubbleTarget(int pinIndex) const
{
    if (pinIndex < 0 || pinIndex >= m_pins.size())
        return {};
    const Pin &p = m_pins[pinIndex];
    return bubbleTargetFor(p.aumid, p.exe, p.name);
}

QVariantList WindowList::pinJumpList(int pinIndex)
{
    m_jump.clear();
    m_jumpAumid.clear();
    m_jumpExe.clear();
    if (pinIndex >= 0 && pinIndex < m_pins.size()) {
        m_jump = jumplist::forExe(m_pins[pinIndex].exe);
        m_jumpAumid = m_pins[pinIndex].aumid;
        m_jumpExe = m_pins[pinIndex].exe;
    }
    QVariantList out;
    for (const jumplist::Item &item : std::as_const(m_jump))
        out.append(QVariantMap{{QStringLiteral("category"), item.category},
                               {QStringLiteral("title"), item.title}});
    return out;
}

WindowList::~WindowList()
{
    s_instances.removeOne(this);
    if (s_instances.isEmpty()) {
        for (HWINEVENTHOOK h : std::as_const(s_hooks))
            UnhookWinEvent(h);
        s_hooks.clear();
    }
    if (s_self == this)
        s_self = nullptr;
}

void CALLBACK WindowList::onWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG idObject,
                                     LONG idChild, DWORD, DWORD)
{
    // Ganhou o foco: vai para a frente da ordem de uso (um diálogo conta
    // pela janela dona dele).
    if (event == EVENT_SYSTEM_FOREGROUND && hwnd) {
        const HWND root = GetAncestor(hwnd, GA_ROOTOWNER);
        const HWND h = root ? root : hwnd;
        s_recent.removeOne(h);
        s_recent.prepend(h);
        if (s_recent.size() > 512)
            s_recent.resize(512);
    }
    if (event == EVENT_OBJECT_LOCATIONCHANGE) {
        // Só interessa trocar de monitor, e só com alguma lista por tela.
        if (!hwnd || idObject != OBJID_WINDOW || idChild != CHILDID_SELF
            || std::none_of(s_instances.cbegin(), s_instances.cend(), [](WindowList *w) { return !w->m_screen.isEmpty(); }))
            return;
        const auto it = s_monitor.find(hwnd);
        if (it == s_monitor.end())
            return;
        const HMONITOR now = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
        if (*it == now)
            return;
        *it = now;
    }
    if (hwnd && idObject == OBJID_WINDOW && idChild == CHILDID_SELF) {
        for (WindowList *w : std::as_const(s_instances))
            w->m_debounce.start();
    }
}

QList<WindowList::Entry> WindowList::enumerate()
{
    QList<HWND> handles;
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        if (appwin::isAppWindow(hwnd))
            reinterpret_cast<QList<HWND> *>(lp)->append(hwnd);
        return TRUE;
    }, reinterpret_cast<LPARAM>(&handles));

    const HWND fg = GetForegroundWindow();
    QList<Entry> out;
    for (HWND hwnd : std::as_const(handles)) {
        // Executável e AUMID uma vez por janela: casam a janela com os fixados.
        if (!m_exes.contains(hwnd)) {
            m_exes.insert(hwnd, appwin::exePath(hwnd));
            m_aumids.insert(hwnd, appwin::appUserModelId(hwnd));
        }
        out.append({hwnd, titleOf(hwnd), appNameFor(hwnd), hwnd == fg, IsIconic(hwnd) != FALSE});
    }
    decideOwners(handles);
    return out;
}

QString WindowList::appNameFor(HWND hwnd)
{
    auto it = m_appNames.constFind(hwnd);
    if (it != m_appNames.cend())
        return *it;
    const QString name = appwin::friendlyName(appwin::exePath(hwnd));
    m_appNames.insert(hwnd, name);
    return name;
}

void WindowList::refresh()
{
    const QList<Entry> fresh = enumerate();
    // Monitor de cada janela da lista: o gancho de posição só olha estas.
    QHash<HWND, HMONITOR> monitors;
    for (const Entry &f : fresh)
        monitors.insert(f.hwnd, MonitorFromWindow(f.hwnd, MONITOR_DEFAULTTONEAREST));
    s_monitor = monitors;
    // Dono de janela que fechou de vez (e não só sumiu da lista por um tempo).
    for (auto it = s_owner.begin(); it != s_owner.end();) {
        if (IsWindow(it.key())) {
            ++it;
        } else {
            s_appKey.remove(it.key());
            it = s_owner.erase(it);
        }
    }
    auto findIn = [](const QList<Entry> &list, HWND h) {
        return std::find_if(list.cbegin(), list.cend(), [h](const Entry &e) { return e.hwnd == h; });
    };

    // Ordem estável: quem já estava fica no lugar, quem chegou vai para o fim.
    for (int i = int(m_items.size()) - 1; i >= 0; --i) {
        if (findIn(fresh, m_items[i].hwnd) == fresh.cend()) {
            m_appNames.remove(m_items[i].hwnd);
            m_exes.remove(m_items[i].hwnd);
            m_aumids.remove(m_items[i].hwnd);
            m_items.removeAt(i);
        }
    }
    for (Entry &e : m_items)
        e = *findIn(fresh, e.hwnd);
    for (const Entry &f : fresh) {
        if (findIn(m_items, f.hwnd) == m_items.cend())
            m_items.append(f);
    }
    // Piscando até ganhar o foco (ou fechar).
    const qsizetype flashing = m_flashing.size();
    m_flashing.removeIf([&](HWND h) {
        const auto it = findIn(m_items, h);
        return it == m_items.cend() || it->active || !shown(h);
    });
    rebuildRows();
    // A em foco agora, se for uma janela da lista: a regra 2 do próximo refresh.
    const HWND fg = GetForegroundWindow();
    s_lastForeground = s_owner.contains(fg) ? fg : nullptr;
    if (m_flashing.size() != flashing)
        emit flashingChanged();
}

void WindowList::setFlashing(HWND hwnd)
{
    // Pisca quem tem botão na barra. Janela de fora da lista (popup, janela
    // de ferramenta, a dona escondida) saía no próximo refresh e voltava na
    // piscada seguinte: a bolha de alerta aparecia e sumia sem parar. Uma
    // janela dona de outra pisca pela dona, se ela estiver na lista.
    // O gancho do shell avisa só o Windows global; ele repassa às docks.
    if (this == s_self) {
        for (WindowList *w : std::as_const(s_instances)) {
            if (w != this)
                w->setFlashing(hwnd);
        }
    }
    auto listed = [this](HWND h) {
        return shown(h)
            && std::any_of(m_items.cbegin(), m_items.cend(), [h](const Entry &e) { return e.hwnd == h; });
    };
    if (hwnd && !listed(hwnd))
        hwnd = GetAncestor(hwnd, GA_ROOTOWNER);
    if (!hwnd || !listed(hwnd) || hwnd == GetForegroundWindow() || m_flashing.contains(hwnd))
        return;
    m_flashing.insert(hwnd);
    for (int i = 0; i < m_rows.size(); ++i) {
        const QList<int> members = membersOf(i);
        if (std::any_of(members.cbegin(), members.cend(), [&](int e) { return m_items[e].hwnd == hwnd; }))
            emit dataChanged(index(i), index(i), {FlashingRole});
    }
    emit flashingChanged();
}

int WindowList::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_rows.size());
}

bool WindowList::isRunning(int row) const
{
    return row >= 0 && row < m_rows.size() && m_rows[row].entry >= 0 && m_rows[row].entry < m_items.size();
}

bool WindowList::isActiveRow(int row) const
{
    return isRunning(row) && data(index(row), ActiveRole).toBool();
}

int WindowList::recentRank(int row) const
{
    if (!isRunning(row))
        return INT_MAX;
    int best = INT_MAX;
    for (int i : membersOf(row)) {
        const qsizetype at = s_recent.indexOf(m_items[i].hwnd);
        // Nunca vista em foco: depois das que já foram, na ordem da lista.
        best = qMin(best, at >= 0 ? int(at) : 100000 + i);
    }
    return best;
}

quintptr WindowList::hwndAt(int row) const
{
    return isRunning(row) ? reinterpret_cast<quintptr>(m_items[m_rows[row].entry].hwnd) : 0;
}

int WindowList::rowOfWindow(quintptr hwnd) const
{
    if (!hwnd)
        return -1;
    for (int r = 0; r < m_rows.size(); ++r)
        for (int i : membersOf(r))
            if (reinterpret_cast<quintptr>(m_items[i].hwnd) == hwnd)
                return r;
    return -1;
}

QVariant WindowList::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size())
        return {};
    const Row &r = m_rows[index.row()];
    // No meio de uma atualização passo a passo, uma linha ainda não
    // atualizada pode apontar para um índice velho: nunca ler fora.
    if (r.entry >= m_items.size() || r.pin >= m_pins.size() || (r.entry < 0 && r.pin < 0))
        return {};
    const QList<int> members = membersOf(index.row());
    switch (role) {
    case PinnedRole: return r.pin >= 0;
    case LauncherRole: return r.entry < 0;
    case PinIndexRole: return r.pin;
    case WindowsRole: return int(members.size());
    case FlashingRole:
        return std::any_of(members.cbegin(), members.cend(),
                           [this](int i) { return m_flashing.contains(m_items[i].hwnd); });
    }
    if (r.entry < 0) {
        // Atalho de um fixado fechado.
        const Pin &p = m_pins[r.pin];
        switch (role) {
        case HwndRole: return QVariant::fromValue(quintptr(0));
        case TitleRole:
        case AppRole: return p.name;
        case IconRole: {
            const bool aumid = !p.aumid.isEmpty();
            return QStringLiteral("image://appicon/%1/%2").arg(aumid ? QStringLiteral("app") : QStringLiteral("file"),
                QString::fromLatin1((aumid ? p.aumid : currentExe(p.exe)).toUtf8()
                    .toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals)));
        }
        case ActiveRole:
        case MinimizedRole: return false;
        }
        return {};
    }
    const Entry &e = m_items[r.entry];
    switch (role) {
    case HwndRole: return QVariant::fromValue(reinterpret_cast<quintptr>(e.hwnd));
    // Bloco com várias janelas: o nome do app (o título é de uma só).
    case TitleRole: return members.size() > 1 && !e.app.isEmpty() ? e.app : e.title;
    case AppRole: return e.app;
    case IconRole: return QStringLiteral("image://appicon/%1").arg(reinterpret_cast<quintptr>(e.hwnd));
    case ActiveRole:
        return std::any_of(members.cbegin(), members.cend(), [this](int i) { return m_items[i].active; });
    case MinimizedRole: return e.minimized;
    }
    return {};
}

QHash<int, QByteArray> WindowList::roleNames() const
{
    return {{HwndRole, "hwnd"}, {TitleRole, "title"}, {AppRole, "app"},
            {IconRole, "icon"}, {ActiveRole, "active"}, {MinimizedRole, "minimized"},
            {PinnedRole, "pinned"}, {LauncherRole, "launcher"}, {PinIndexRole, "pinIndex"},
            {FlashingRole, "flashing"}, {WindowsRole, "windows"}};
}

void WindowList::activate(quintptr id)
{
    const HWND hwnd = reinterpret_cast<HWND>(id);
    if (!IsWindow(hwnd))
        return;
    if (hwnd == appForeground() && !IsIconic(hwnd)) {
        ShowWindow(hwnd, SW_MINIMIZE);
        return;
    }
    bringToFront(hwnd);
}

HWND WindowList::appForeground()
{
    // O clique na dock tira o foco do app: no meio do clique não há janela em foco
    // (GetForegroundWindow devolve 0) ou o foco está no Tamashi. Vale então o último
    // app que teve o foco (o gancho não vê o próprio processo), como a barra do
    // Windows faz para saber se o clique minimiza.
    const HWND fg = GetForegroundWindow();
    DWORD pid = 0;
    if (fg)
        GetWindowThreadProcessId(fg, &pid);
    if (fg && pid != GetCurrentProcessId())
        return fg;
    return s_recent.isEmpty() ? nullptr : s_recent.first();
}

bool WindowList::focusApp(const QString &aumid, const QString &exe)
{
    if (aumid.isEmpty() && exe.isEmpty())
        return false;
    // Da frente para trás (a ordem do EnumWindows).
    struct Find { QList<HWND> handles; } f;
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        if (appwin::isAppWindow(hwnd))
            reinterpret_cast<Find *>(lp)->handles.append(hwnd);
        return TRUE;
    }, reinterpret_cast<LPARAM>(&f));
    const QString wantExe = normalizedPath(exe);
    QList<HWND> mine;
    for (HWND hwnd : std::as_const(f.handles)) {
        const QString id = appwin::appUserModelId(hwnd);
        if (!aumid.isEmpty() && id.compare(aumid, Qt::CaseInsensitive) == 0)
            mine.append(hwnd);
        else if (!wantExe.isEmpty() && normalizedPath(appwin::exePath(hwnd)) == wantExe)
            mine.append(hwnd);
    }
    if (mine.isEmpty())
        return false;
    const HWND fg = appForeground();
    const qsizetype at = mine.indexOf(fg);
    if (at < 0) {
        bringToFront(mine.first());
    } else if (mine.size() == 1) {
        if (!IsIconic(fg))
            ShowWindow(fg, SW_MINIMIZE);
    } else {
        // A da frente é a primeira: a seguinte é a de trás dela.
        bringToFront(mine[(at + 1) % mine.size()]);
    }
    return true;
}

void WindowList::bringToFront(HWND hwnd)
{
    if (!IsWindow(hwnd))
        return;
    if (IsIconic(hwnd))
        ShowWindow(hwnd, SW_RESTORE);
    if (SetForegroundWindow(hwnd))
        return;

    // O Windows só deixa trocar o foco quem recebeu a última entrada; anexar
    // à thread da janela em foco empresta essa permissão.
    const DWORD me = GetCurrentThreadId();
    const DWORD fg = GetWindowThreadProcessId(GetForegroundWindow(), nullptr);
    AttachThreadInput(me, fg, TRUE);
    SetForegroundWindow(hwnd);
    BringWindowToTop(hwnd);
    AttachThreadInput(me, fg, FALSE);
}

QList<WindowList::Open> WindowList::openWindows()
{
    QList<Open> out;
    if (s_self)
        for (const Entry &e : std::as_const(s_self->m_items))
            out.append({reinterpret_cast<quintptr>(e.hwnd), e.title, e.app});
    return out;
}

void WindowList::action(quintptr id, const QString &what)
{
    const HWND hwnd = reinterpret_cast<HWND>(id);
    if (!IsWindow(hwnd))
        return;
    if (what == u"minimize") {
        ShowWindow(hwnd, SW_MINIMIZE);
        return;
    }
    if (what == u"restore") {
        activate(id);
        return;
    }
    const QString exe = appwin::exePath(hwnd);
    if (exe.isEmpty())
        return;
    const std::wstring path = QDir::toNativeSeparators(exe).toStdWString();
    // As chamadas do shell bombeiam mensagens (COM): fora do clique do QML,
    // senão o laço aninhado pode apagar o delegate no meio do handler.
    if (what == u"location") {
        // Abre a pasta com o executável já selecionado.
        QTimer::singleShot(0, this, [path] {
            if (PIDLIST_ABSOLUTE pidl = ILCreateFromPathW(path.c_str())) {
                SHOpenFolderAndSelectItems(pidl, 0, nullptr, 0);
                ILFree(pidl);
            }
        });
    } else if (what == u"properties") {
        QTimer::singleShot(0, this, [path] { SHObjectProperties(nullptr, SHOP_FILEPATH, path.c_str(), nullptr); });
    } else if (what == u"new") {
        // App da Store abre pelo AUMID; os outros, pelo executável.
        const QString aumid = appwin::appUserModelId(hwnd);
        noteLaunch(aumid, exe);
        launch::openLater(aumid.isEmpty() ? QString::fromStdWString(path) : QStringLiteral("shell:AppsFolder\\") + aumid);
    }
}

QVariantList WindowList::jumpList(quintptr id)
{
    const HWND hwnd = reinterpret_cast<HWND>(id);
    const QString exe = appwin::exePath(hwnd);
    m_jump = jumplist::forExe(exe);
    m_jumpAumid = appwin::appUserModelId(hwnd);
    m_jumpExe = exe;
    QVariantList out;
    for (const jumplist::Item &item : std::as_const(m_jump))
        out.append(QVariantMap{{QStringLiteral("category"), item.category},
                               {QStringLiteral("title"), item.title}});
    return out;
}

void WindowList::openJump(int index)
{
    if (index >= 0 && index < m_jump.size()) {
        noteLaunch(m_jumpAumid, m_jumpExe);
        jumplist::open(m_jump[index]);
    }
}

void WindowList::close(quintptr id)
{
    PostMessageW(reinterpret_cast<HWND>(id), WM_CLOSE, 0, 0);
}
