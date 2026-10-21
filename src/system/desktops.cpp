#include "desktops.h"

#include <QHash>
#include <QJSEngine>
#include <QStringList>
#include <QUuid>
#include <QVariantMap>

#include <windows.h>
#include <dwmapi.h>
#include <shobjidl.h>

#include <vector>

Desktops *Desktops::s_instance = nullptr;

namespace {

const wchar_t kKey[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\VirtualDesktops";

// Valor binário inteiro (vazio se não existe).
QByteArray regBinary(HKEY root, const wchar_t *path, const wchar_t *name)
{
    DWORD size = 0;
    if (RegGetValueW(root, path, name, RRF_RT_REG_BINARY, nullptr, nullptr, &size) != ERROR_SUCCESS || size == 0)
        return {};
    QByteArray out(int(size), Qt::Uninitialized);
    if (RegGetValueW(root, path, name, RRF_RT_REG_BINARY, nullptr, out.data(), &size) != ERROR_SUCCESS)
        return {};
    out.resize(int(size));
    return out;
}

QString regString(HKEY root, const std::wstring &path, const wchar_t *name)
{
    wchar_t buf[256] = {};
    DWORD size = sizeof(buf);
    if (RegGetValueW(root, path.c_str(), name, RRF_RT_REG_SZ, nullptr, buf, &size) != ERROR_SUCCESS)
        return {};
    return QString::fromWCharArray(buf);
}

// 16 bytes do registro = um GUID (os três primeiros campos em little-endian).
QString guidAt(const QByteArray &bytes, int offset)
{
    GUID g{};
    memcpy(&g, bytes.constData() + offset, sizeof(GUID));
    return QUuid(g).toString(QUuid::WithBraces).toUpper();
}

// Tecla (virtual) apertada ou solta, para o SendInput.
INPUT key(WORD vk, bool up)
{
    INPUT in{};
    in.type = INPUT_KEYBOARD;
    in.ki.wVk = vk;
    in.ki.dwFlags = (up ? KEYEVENTF_KEYUP : 0)
        | (vk == VK_LEFT || vk == VK_RIGHT || vk == VK_LWIN ? KEYEVENTF_EXTENDEDKEY : 0);
    return in;
}

// Ctrl+Win com `vk` apertada `times` vezes.
void sendCtrlWin(WORD vk, int times)
{
    std::vector<INPUT> in;
    in.push_back(key(VK_LCONTROL, false));
    in.push_back(key(VK_LWIN, false));
    for (int i = 0; i < times; ++i) {
        in.push_back(key(vk, false));
        in.push_back(key(vk, true));
    }
    in.push_back(key(VK_LWIN, true));
    in.push_back(key(VK_LCONTROL, true));
    SendInput(UINT(in.size()), in.data(), sizeof(INPUT));
}

// Janela com botão na barra (a mesma regra da lista de apps), mesmo
// escondida por estar em outra área de trabalho.
bool isAppWindow(HWND hwnd)
{
    if (!IsWindowVisible(hwnd) || GetWindowTextLengthW(hwnd) == 0)
        return false;
    const LONG ex = GetWindowLongW(hwnd, GWL_EXSTYLE);
    const bool forced = ex & WS_EX_APPWINDOW;
    if (!forced && ((ex & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE)) || GetWindow(hwnd, GW_OWNER)))
        return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    if (pid == GetCurrentProcessId())
        return false;
    // Oculta pelo DWM por outro motivo que não a área (app da Store
    // suspenso): fora. DWM_CLOAKED_SHELL é o da área de trabalho.
    DWORD cloaked = 0;
    DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
    if (cloaked && cloaked != DWM_CLOAKED_SHELL)
        return false;
    wchar_t cls[64];
    GetClassNameW(hwnd, cls, 64);
    return wcscmp(cls, L"Progman") != 0 && wcscmp(cls, L"WorkerW") != 0;
}

// Ícones dos apps de cada área (image://appicon/<hwnd>), pela API pública
// do Windows que diz em que área cada janela está. No máximo kMaxIcons por
// área; "count" diz quantas janelas há ao todo.
constexpr int kMaxIcons = 6;
QHash<QString, QStringList> appsByDesktop(IVirtualDesktopManager *manager)
{
    QHash<QString, QStringList> out;
    if (!manager)
        return out;
    std::vector<HWND> windows;
    EnumWindows([](HWND h, LPARAM l) -> BOOL {
        reinterpret_cast<std::vector<HWND> *>(l)->push_back(h);
        return TRUE;
    }, reinterpret_cast<LPARAM>(&windows));
    for (HWND h : windows) {
        if (!isAppWindow(h))
            continue;
        GUID g{};
        if (FAILED(manager->GetWindowDesktopId(h, &g)) || g == GUID{})
            continue;
        out[QUuid(g).toString(QUuid::WithBraces).toUpper()]
            << QStringLiteral("image://appicon/") + QString::number(reinterpret_cast<quintptr>(h));
    }
    return out;
}

} // namespace

Desktops::Desktops(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    CoCreateInstance(CLSID_VirtualDesktopManager, nullptr, CLSCTX_ALL, __uuidof(IVirtualDesktopManager), &m_manager);
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(60);
    connect(&m_debounce, &QTimer::timeout, this, &Desktops::refresh);
    m_poll.setInterval(1500);
    connect(&m_poll, &QTimer::timeout, this, &Desktops::refresh);
    m_poll.start();
    refresh();
    m_stop = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    m_thread = std::thread([this] { watch(); });
}

Desktops::~Desktops()
{
    SetEvent(m_stop);
    if (m_thread.joinable())
        m_thread.join();
    CloseHandle(m_stop);
    if (m_manager)
        static_cast<IVirtualDesktopManager *>(m_manager)->Release();
    if (s_instance == this)
        s_instance = nullptr;
}

Desktops *Desktops::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new Desktops(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

void Desktops::refresh()
{
    const QByteArray ids = regBinary(HKEY_CURRENT_USER, kKey, L"VirtualDesktopIDs");
    const QByteArray cur = regBinary(HKEY_CURRENT_USER, kKey, L"CurrentVirtualDesktop");
    const QString current = cur.size() >= 16 ? guidAt(cur, 0) : QString();

    const QHash<QString, QStringList> apps = appsByDesktop(static_cast<IVirtualDesktopManager *>(m_manager));
    // Ícones de uma área: os primeiros kMaxIcons e quantos são ao todo.
    auto iconsOf = [&apps](const QString &id, QVariantMap &item) {
        QStringList icons;
        if (id.isEmpty()) {
            for (const QStringList &l : apps)
                icons << l;
        } else {
            icons = apps.value(id);
        }
        item[QStringLiteral("apps")] = int(icons.size());
        item[QStringLiteral("icons")] = QStringList(icons.mid(0, kMaxIcons));
    };

    QVariantList list;
    int index = -1;
    for (int off = 0; off + 16 <= ids.size(); off += 16) {
        const QString id = guidAt(ids, off);
        const int n = list.size() + 1;
        QString name = regString(HKEY_CURRENT_USER, std::wstring(kKey) + L"\\Desktops\\" + id.toStdWString(), L"Name").trimmed();
        if (name.isEmpty())
            name = tr("Área %1").arg(n);
        if (id == current)
            index = list.size();
        QVariantMap item{{QStringLiteral("id"), id}, {QStringLiteral("name"), name}, {QStringLiteral("number"), n}};
        iconsOf(id, item);
        list.append(item);
    }
    // Nunca usou áreas: o Windows ainda não gravou a lista, só há uma.
    if (list.isEmpty()) {
        QVariantMap item{{QStringLiteral("id"), QString()}, {QStringLiteral("name"), tr("Área 1")}, {QStringLiteral("number"), 1}};
        iconsOf(QString(), item);
        list.append(item);
    }
    if (index < 0 && list.size() == 1)
        index = 0;

    if (list == m_list && index == m_current)
        return;
    m_list = list;
    m_current = index;
    emit changed();
}

// Thread: espera o registro do Explorer mudar e pede uma leitura.
void Desktops::watch()
{
    while (true) {
        HKEY k = nullptr;
        if (RegOpenKeyExW(HKEY_CURRENT_USER, kKey, 0, KEY_NOTIFY, &k) != ERROR_SUCCESS) {
            // Sem a chave ainda (nunca usou áreas): tenta de novo depois.
            if (WaitForSingleObject(m_stop, 5000) == WAIT_OBJECT_0)
                return;
            continue;
        }
        HANDLE ev = CreateEventW(nullptr, FALSE, FALSE, nullptr);
        bool stop = false;
        while (!stop) {
            if (RegNotifyChangeKeyValue(k, TRUE, REG_NOTIFY_CHANGE_LAST_SET | REG_NOTIFY_CHANGE_NAME, ev, TRUE) != ERROR_SUCCESS)
                break;
            HANDLE waits[2] = {m_stop, ev};
            const DWORD r = WaitForMultipleObjects(2, waits, FALSE, INFINITE);
            if (r == WAIT_OBJECT_0)
                stop = true;
            else
                QMetaObject::invokeMethod(this, [this] { m_debounce.start(); }, Qt::QueuedConnection);
        }
        CloseHandle(ev);
        RegCloseKey(k);
        if (stop)
            return;
        if (WaitForSingleObject(m_stop, 1000) == WAIT_OBJECT_0)
            return;
    }
}

void Desktops::switchTo(int index)
{
    if (index < 0 || index >= m_list.size() || m_current < 0 || index == m_current)
        return;
    const int delta = index - m_current;
    sendCtrlWin(delta > 0 ? VK_RIGHT : VK_LEFT, qAbs(delta));
    QTimer::singleShot(400, this, &Desktops::refresh);
}

void Desktops::add()
{
    sendCtrlWin('D', 1);
    QTimer::singleShot(400, this, &Desktops::refresh);
}

void Desktops::remove(int index)
{
    if (index < 0 || index >= m_list.size() || m_list.size() < 2 || m_current < 0)
        return;
    if (index == m_current) {
        sendCtrlWin(VK_F4, 1);
        QTimer::singleShot(400, this, &Desktops::refresh);
        return;
    }
    // Vai até ela, fecha e volta: a atual perde uma posição se estava depois.
    // O Windows cai na vizinha da esquerda (ou na da direita, que vira a
    // primeira, se era a primeira).
    const int back = m_current > index ? m_current - 1 : m_current;
    const int landed = index > 0 ? index - 1 : 0;
    sendCtrlWin(index > m_current ? VK_RIGHT : VK_LEFT, qAbs(index - m_current));
    QTimer::singleShot(400, this, [this, back, landed] {
        sendCtrlWin(VK_F4, 1);
        QTimer::singleShot(400, this, [this, back, landed] {
            refresh();
            if (back != landed)
                sendCtrlWin(back > landed ? VK_RIGHT : VK_LEFT, qAbs(back - landed));
            QTimer::singleShot(400, this, &Desktops::refresh);
        });
    });
}
