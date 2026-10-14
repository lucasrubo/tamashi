#include "windowlist.h"
#include "appwindows.h"

#include <QDir>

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

    refresh();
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
    for (HWND hwnd : std::as_const(handles))
        out.append({hwnd, titleOf(hwnd), appNameFor(hwnd), hwnd == fg, IsIconic(hwnd) != FALSE});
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
    const int before = count();

    // Ordem estável: quem já estava fica no lugar, quem chegou vai para o fim.
    for (int i = int(m_items.size()) - 1; i >= 0; --i) {
        if (findIn(fresh, m_items[i].hwnd) == fresh.cend()) {
            beginRemoveRows({}, i, i);
            m_appNames.remove(m_items[i].hwnd);
            m_items.removeAt(i);
            endRemoveRows();
        }
    }
    for (int i = 0; i < m_items.size(); ++i) {
        const Entry &f = *findIn(fresh, m_items[i].hwnd);
        Entry &e = m_items[i];
        if (e.title != f.title || e.active != f.active || e.minimized != f.minimized) {
            e = f;
            emit dataChanged(index(i), index(i));
        }
    }
    for (const Entry &f : fresh) {
        if (findIn(m_items, f.hwnd) == m_items.cend()) {
            beginInsertRows({}, int(m_items.size()), int(m_items.size()));
            m_items.append(f);
            endInsertRows();
        }
    }

    if (count() != before)
        emit countChanged();
}

int WindowList::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_items.size());
}

QVariant WindowList::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_items.size())
        return {};
    const Entry &e = m_items[index.row()];
    switch (role) {
    case HwndRole: return QVariant::fromValue(reinterpret_cast<quintptr>(e.hwnd));
    case TitleRole: return e.title;
    case AppRole: return e.app;
    case IconRole: return QStringLiteral("image://appicon/%1").arg(reinterpret_cast<quintptr>(e.hwnd));
    case ActiveRole: return e.active;
    case MinimizedRole: return e.minimized;
    }
    return {};
}

QHash<int, QByteArray> WindowList::roleNames() const
{
    return {{HwndRole, "hwnd"}, {TitleRole, "title"}, {AppRole, "app"},
            {IconRole, "icon"}, {ActiveRole, "active"}, {MinimizedRole, "minimized"}};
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
        const std::wstring target = aumid.isEmpty() ? path
            : (QStringLiteral("shell:AppsFolder\\") + aumid).toStdWString();
        ShellExecuteW(nullptr, L"open", target.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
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
