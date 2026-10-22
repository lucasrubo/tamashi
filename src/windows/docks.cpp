#include "docks.h"
#include "appwindows.h"
#include "dockcore.h"
#include "config/config.h"

#include <QGuiApplication>
#include <QJSEngine>
#include <QJSValue>
#include <QQuickWindow>
#include <QRegion>
#include <QScreen>

#include <windows.h>

Docks *Docks::s_instance = nullptr;

namespace {

// Campos que o QML pode trocar com set().
const QStringList kSettable{"edge", "offset", "attach", "behavior", "style", "shape",
                            "iconSize", "group", "name", "screen", "pinned"};

QStringList idsOf(const QVariantList &list)
{
    QStringList ids;
    for (const QVariant &v : list)
        ids << v.toMap().value("id").toString();
    return ids;
}

// Objeto ou lista vindos do JavaScript chegam como QJSValue.
QVariant plain(const QVariant &v)
{
    if (v.metaType() == QMetaType::fromType<QJSValue>())
        return v.value<QJSValue>().toVariant(QJSValue::ConvertJSObjects);
    return v;
}

QString reserveKey(const QString &screen, const QString &edge)
{
    return screen + u'|' + edge;
}

// Tela do Qt que contém o ponto (px físicos). A geometria do Qt é lógica; o tamanho vai a físico.
QScreen *screenAtPhysical(const QPoint &p)
{
    for (QScreen *s : QGuiApplication::screens()) {
        const QRect g = s->geometry();
        const QSize phys(qRound(g.width() * s->devicePixelRatio()), qRound(g.height() * s->devicePixelRatio()));
        if (QRect(g.topLeft(), phys).contains(p))
            return s;
    }
    return nullptr;
}

void CALLBACK onWinEvent(HWINEVENTHOOK, DWORD, HWND hwnd, LONG idObject, LONG idChild, DWORD, DWORD)
{
    // Só eventos da janela em si, não de filhos, menus, cursor etc.
    if (!hwnd || idObject != OBJID_WINDOW || idChild != CHILDID_SELF)
        return;
    if (Docks *d = Docks::instance())
        d->scheduleMaximizedRefresh();
}

} // namespace

Docks::Docks(QObject *parent)
    : QObject(parent)
{
    s_instance = this;

    // Primeira execução da versão com docks: as fixadas do usuário viram a dock "main" (desligada).
    if (Config *cfg = Config::instance()) {
        const QVariantMap m = dockcore::migrate(cfg->userShell(), cfg->userShellExists());
        if (!m.isEmpty())
            cfg->setValue(QStringLiteral("shell"), QStringLiteral("docks"), m);
    }
    reload();
    if (Config *cfg = Config::instance())
        connect(cfg, &Config::changed, this, &Docks::reload);

    // Debounce: o Windows solta rajadas de eventos ao mover/abrir janelas.
    m_maxTimer.setSingleShot(true);
    m_maxTimer.setInterval(120);
    connect(&m_maxTimer, &QTimer::timeout, this, &Docks::refreshMaximized);
    refreshMaximized();
    installHooks();
}

Docks::~Docks()
{
    for (void *h : m_hooks)
        UnhookWinEvent(HWINEVENTHOOK(h));
    if (s_instance == this)
        s_instance = nullptr;
}

Docks *Docks::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QVariantMap Docks::docksMap() const
{
    return {{"enabled", m_enabled}, {"windowsDock", m_windowsDock}, {"list", m_list}};
}

void Docks::reload()
{
    const QVariantMap raw = Config::instance()->shell().value("docks").toMap();
    const QVariantList list = dockcore::normalize(raw);
    // normalize dá ids novos a ids vazios/repetidos; grava uma vez para os ids ficarem estáveis.
    // Se a gravação falhar (disco), o guarda evita recursão: segue com a lista normalizada em memória.
    if (!m_persisting && idsOf(raw.value("list").toList()) != idsOf(list)) {
        m_persisting = true;
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.list"), list);
        m_persisting = false;
        return; // o setValue já recarregou (e chamou este método de novo) com a lista estável
    }
    const bool enabled = raw.value("enabled", true).toBool();
    const QString windowsDock = dockcore::windowsDockId(raw, list);
    if (m_loaded && enabled == m_enabled && list == m_list && windowsDock == m_windowsDock)
        return;
    m_loaded = true;
    m_enabled = enabled;
    m_list = list;
    m_windowsDock = windowsDock;
    emit changed();
}

void Docks::writeList(const QVariantList &list)
{
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.list"), list);
}

QString Docks::add(const QVariantMap &init)
{
    QVariantMap dock = init;
    const QString id = dockcore::newId(idsOf(m_list));
    dock.insert("id", id);
    QVariantList list = m_list;
    list << dock;
    // normalize preenche o que faltou e troca o inválido pelo padrão
    writeList(dockcore::normalize({{"list", list}}));
    return id;
}

void Docks::remove(const QString &id)
{
    if (m_list.size() <= 1 || !idsOf(m_list).contains(id))
        return;
    QVariantList list;
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() != id)
            list << v;
    const bool wasWindows = id == m_windowsDock;
    const QString next = list.first().toMap().value("id").toString();
    writeList(list);
    if (wasWindows)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), next);
    emit removed(id);
}

void Docks::set(const QString &id, const QString &key, const QVariant &value)
{
    if (!kSettable.contains(key))
        return;
    QVariantList list = m_list;
    bool found = false;
    for (QVariant &v : list) {
        QVariantMap dock = v.toMap();
        if (dock.value("id").toString() != id)
            continue;
        dock.insert(key, plain(value));
        v = dock;
        found = true;
        break;
    }
    if (!found)
        return;
    const QVariantList normalized = dockcore::normalize({{"list", list}});
    if (normalized != m_list)
        writeList(normalized);
}

void Docks::setWindowsDock(const QString &id)
{
    if (idsOf(m_list).contains(id) && id != m_windowsDock)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), id);
}

void Docks::setEnabled(bool on)
{
    if (on != m_enabled)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.enabled"), on);
}

void Docks::placeWidget(const QString &panel, const QString &dockId, int index)
{
    QVariantMap shell = Config::instance()->shell();
    shell.insert("docks", docksMap());
    const QVariantMap r = dockcore::placeWidget(shell, panel, dockId, index);
    if (r.isEmpty())
        return;
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks"), r.value("docks"));
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("widgets.corners"), r.value("corners"));
}

QString Docks::widgetDock(const QString &panel) const
{
    for (const QVariant &v : m_list) {
        const QVariantMap dock = v.toMap();
        if (dock.value("widgets").toStringList().contains(panel))
            return dock.value("id").toString();
    }
    return {};
}

QVariantMap Docks::corners() const
{
    const QVariantMap c = Config::instance()->shell().value("widgets").toMap().value("corners").toMap();
    return dockcore::effectiveCorners(c, m_list, m_enabled);
}

void Docks::setReserve(const QString &screen, const QString &edge, qreal px)
{
    const int v = qMax(0, qRound(px));
    const QString key = reserveKey(screen, edge);
    if (m_reserves.value(key, 0) == v)
        return;
    if (v == 0)
        m_reserves.remove(key);
    else
        m_reserves.insert(key, v);
    emit reservesChanged();
}

int Docks::reserveFor(const QString &screen, const QString &edge) const
{
    return m_reserves.value(reserveKey(screen, edge), 0);
}

void Docks::scheduleMaximizedRefresh()
{
    // Sem reiniciar: numa rajada contínua o resultado sai a cada 120 ms em vez de nunca.
    if (!m_maxTimer.isActive())
        m_maxTimer.start();
}

void Docks::refreshMaximized()
{
    QStringList names;
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        if (!IsZoomed(hwnd) || IsIconic(hwnd) || !appwin::isAppWindow(hwnd))
            return TRUE;
        MONITORINFO mi{sizeof(mi)};
        if (!GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mi))
            return TRUE;
        const QPoint center((mi.rcMonitor.left + mi.rcMonitor.right) / 2, (mi.rcMonitor.top + mi.rcMonitor.bottom) / 2);
        if (QScreen *s = screenAtPhysical(center)) {
            auto *out = reinterpret_cast<QStringList *>(lp);
            if (!out->contains(s->name()))
                out->append(s->name());
        }
        return TRUE;
    }, reinterpret_cast<LPARAM>(&names));
    names.sort();
    if (names == m_maximized)
        return;
    m_maximized = names;
    emit maximizedChanged();
}

void Docks::installHooks()
{
    struct Range { DWORD lo, hi; };
    const Range ranges[] = {
        {EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND},
        {EVENT_SYSTEM_MINIMIZESTART, EVENT_SYSTEM_MINIMIZEEND},
        {EVENT_OBJECT_SHOW, EVENT_OBJECT_HIDE},
        {EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE},
        {EVENT_OBJECT_CLOAKED, EVENT_OBJECT_UNCLOAKED},
    };
    for (const Range &r : ranges) {
        if (HWINEVENTHOOK h = SetWinEventHook(r.lo, r.hi, nullptr, onWinEvent, 0, 0,
                                              WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS))
            m_hooks << h;
    }
}

namespace {

// API não documentada do user32 (a mesma que a barra do Windows usa para o acrílico).
struct AccentPolicy
{
    int state;
    int flags;
    DWORD gradient; // AABBGGRR
    int animation;
};
struct CompositionData
{
    int attribute; // WCA_ACCENT_POLICY = 19
    void *data;
    SIZE_T size;
};
using SetCompositionFn = BOOL(WINAPI *)(HWND, CompositionData *);

} // namespace

bool Docks::setGlass(QQuickWindow *window, bool on)
{
    if (!window)
        return false;
    static const auto fn = reinterpret_cast<SetCompositionFn>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "SetWindowCompositionAttribute")));
    if (!fn)
        return false;
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    // 4 = ACCENT_ENABLE_ACRYLICBLURBEHIND; 0 = desligado.
    AccentPolicy accent{on ? 4 : 0, 0, on ? DWORD(0x99202020) : 0, 0};
    CompositionData data{19, &accent, sizeof(accent)};
    const bool ok = fn(hwnd, &data) != FALSE;
    if (on && !ok) {
        AccentPolicy off{0, 0, 0, 0};
        CompositionData reset{19, &off, sizeof(off)};
        fn(hwnd, &reset);
    }
    return on && ok;
}

void Docks::setGlassRegion(QQuickWindow *window, const QRectF &rect, qreal radius, int corners)
{
    if (!window)
        return;
    const QRect r = rect.toAlignedRect();
    const int d = qMax(0, qMin(int(radius * 2), qMin(r.width(), r.height())));
    if (d <= 1) {
        window->setMask(QRegion(r));
        return;
    }
    const int k = d / 2;
    // Cruz do meio e, em cada canto, um quarto de elipse (redondo) ou o quadrado (reto).
    QRegion region = QRegion(r.adjusted(k, 0, -k, 0)) + QRegion(r.adjusted(0, k, 0, -k));
    const auto corner = [&](int bit, int x, int y) {
        region += (corners & bit) ? QRegion(x, y, d, d, QRegion::Ellipse)
                                  : QRegion(x + (x == r.left() ? 0 : k), y + (y == r.top() ? 0 : k), k, k);
    };
    corner(1, r.left(), r.top());
    corner(2, r.right() + 1 - d, r.top());
    corner(4, r.left(), r.bottom() + 1 - d);
    corner(8, r.right() + 1 - d, r.bottom() + 1 - d);
    window->setMask(region);
}
