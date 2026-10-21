#include "windowlist.h"
#include "appwindows.h"
#include "shell/launch.h"
#include "config/config.h"

#include <QDir>

#include <algorithm>

#include <dwmapi.h>
#include <shellapi.h>
#include <shlobj.h>

WindowList *WindowList::s_self = nullptr;

namespace {

bool isAppWindow(HWND hwnd)
{
    if (!IsWindowVisible(hwnd))
        return false;
    const LONG ex = GetWindowLongW(hwnd, GWL_EXSTYLE);
    const bool forced = ex & WS_EX_APPWINDOW;
    if (!forced && (ex & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE)))
        return false;
    if (!forced && GetWindow(hwnd, GW_OWNER))
        return false;
    // Ocultas pelo DWM: outras áreas de trabalho virtuais, apps da Store suspensos.
    BOOL cloaked = FALSE;
    DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
    if (cloaked)
        return false;
    if (GetWindowTextLengthW(hwnd) == 0)
        return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    if (pid == GetCurrentProcessId())
        return false;
    wchar_t cls[64];
    GetClassNameW(hwnd, cls, 64);
    return wcscmp(cls, L"Progman") != 0 && wcscmp(cls, L"WorkerW") != 0;
}

QString titleOf(HWND hwnd)
{
    wchar_t buf[512];
    const int n = GetWindowTextW(hwnd, buf, 512);
    return QString::fromWCharArray(buf, n);
}

} // namespace

WindowList::WindowList(QObject *parent)
    : QAbstractListModel(parent)
{
    s_self = this;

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
    };
    for (const auto &[from, to] : ranges)
        m_hooks << SetWinEventHook(from, to, nullptr, onWinEvent, 0, 0,
                                   WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);

    loadPins();
    connect(Config::instance(), &Config::changed, this, [this] {
        loadPins();
        rebuildRows();
    });
    refresh();
}

namespace {
QString normalizedPath(const QString &path)
{
    return QDir::cleanPath(QDir::fromNativeSeparators(path)).toLower();
}
} // namespace

void WindowList::loadPins()
{
    m_pins.clear();
    const QVariantMap apps = Config::instance()->shell().value(QStringLiteral("apps")).toMap();
    m_group = apps.value(QStringLiteral("group"), false).toBool();
    const QVariantList list = apps.value(QStringLiteral("pinned")).toList();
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
    QList<bool> used(m_items.size(), false);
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
    const HWND fg = GetForegroundWindow();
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

void WindowList::commitOrder()
{
    savePins();
}

void WindowList::launchPin(int pinIndex)
{
    if (pinIndex < 0 || pinIndex >= m_pins.size())
        return;
    const Pin &p = m_pins[pinIndex];
    launch::openLater(p.aumid.isEmpty() ? QDir::toNativeSeparators(p.exe)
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
    if (pinIndex >= 0 && pinIndex < m_pins.size())
        m_jump = jumplist::forExe(m_pins[pinIndex].exe);
    QVariantList out;
    for (const jumplist::Item &item : std::as_const(m_jump))
        out.append(QVariantMap{{QStringLiteral("category"), item.category},
                               {QStringLiteral("title"), item.title}});
    return out;
}

WindowList::~WindowList()
{
    for (HWINEVENTHOOK h : std::as_const(m_hooks))
        UnhookWinEvent(h);
    if (s_self == this)
        s_self = nullptr;
}

void CALLBACK WindowList::onWinEvent(HWINEVENTHOOK, DWORD, HWND hwnd, LONG idObject,
                                     LONG idChild, DWORD, DWORD)
{
    if (s_self && hwnd && idObject == OBJID_WINDOW && idChild == CHILDID_SELF)
        s_self->m_debounce.start();
}

QList<WindowList::Entry> WindowList::enumerate()
{
    QList<HWND> handles;
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        if (isAppWindow(hwnd))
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
        return it == m_items.cend() || it->active;
    });
    rebuildRows();
    if (m_flashing.size() != flashing)
        emit flashingChanged();
}

void WindowList::setFlashing(HWND hwnd)
{
    // Pisca quem tem botão na barra. Janela de fora da lista (popup, janela
    // de ferramenta, a dona escondida) saía no próximo refresh e voltava na
    // piscada seguinte: a bolha de alerta aparecia e sumia sem parar. Uma
    // janela dona de outra pisca pela dona, se ela estiver na lista.
    auto listed = [this](HWND h) {
        return std::any_of(m_items.cbegin(), m_items.cend(), [h](const Entry &e) { return e.hwnd == h; });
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
                QString::fromLatin1((aumid ? p.aumid : p.exe).toUtf8()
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
    if (hwnd == GetForegroundWindow() && !IsIconic(hwnd)) {
        ShowWindow(hwnd, SW_MINIMIZE);
        return;
    }
    bringToFront(hwnd);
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
    if (what == u"location") {
        // Abre a pasta com o executável já selecionado.
        if (PIDLIST_ABSOLUTE pidl = ILCreateFromPathW(path.c_str())) {
            SHOpenFolderAndSelectItems(pidl, 0, nullptr, 0);
            ILFree(pidl);
        }
    } else if (what == u"properties") {
        SHObjectProperties(nullptr, SHOP_FILEPATH, path.c_str(), nullptr);
    } else if (what == u"new") {
        // App da Store abre pelo AUMID; os outros, pelo executável.
        const QString aumid = appwin::appUserModelId(hwnd);
        launch::openLater(aumid.isEmpty() ? QString::fromStdWString(path) : QStringLiteral("shell:AppsFolder\\") + aumid);
    }
}

QVariantList WindowList::jumpList(quintptr id)
{
    m_jump = jumplist::forExe(appwin::exePath(reinterpret_cast<HWND>(id)));
    QVariantList out;
    for (const jumplist::Item &item : std::as_const(m_jump))
        out.append(QVariantMap{{QStringLiteral("category"), item.category},
                               {QStringLiteral("title"), item.title}});
    return out;
}

void WindowList::openJump(int index)
{
    if (index >= 0 && index < m_jump.size())
        jumplist::open(m_jump[index]);
}

void WindowList::close(quintptr id)
{
    PostMessageW(reinterpret_cast<HWND>(id), WM_CLOSE, 0, 0);
}
