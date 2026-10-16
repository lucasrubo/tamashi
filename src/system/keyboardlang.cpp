#include "keyboardlang.h"

#include <QVector>

#include <windows.h>

namespace {

// O layout de quem está na frente (o teclado é por thread no Windows).
HKL foregroundLayout()
{
    const HWND fg = GetForegroundWindow();
    return GetKeyboardLayout(fg ? GetWindowThreadProcessId(fg, nullptr) : 0);
}

QString localeInfo(LANGID lang, LCTYPE type)
{
    wchar_t name[LOCALE_NAME_MAX_LENGTH] = {};
    if (!LCIDToLocaleName(MAKELCID(lang, SORT_DEFAULT), name, LOCALE_NAME_MAX_LENGTH, 0))
        return {};
    wchar_t buf[128] = {};
    if (!GetLocaleInfoEx(name, type, buf, 128))
        return {};
    return QString::fromWCharArray(buf);
}

const wchar_t kLayouts[] = L"SYSTEM\\CurrentControlSet\\Control\\Keyboard Layouts";

QString regString(HKEY key, const wchar_t *name)
{
    wchar_t buf[512] = {};
    DWORD size = sizeof(buf);
    if (RegGetValueW(key, nullptr, name, RRF_RT_REG_SZ, nullptr, buf, &size) != ERROR_SUCCESS)
        return {};
    return QString::fromWCharArray(buf);
}

// KLID do layout ("00000416", "00020409"...): a palavra alta do HKL é o
// próprio id, ou (0xF...) um "Layout Id" que se acha no registro.
QString layoutKlid(WORD device)
{
    if ((device & 0xF000) != 0xF000)
        return QStringLiteral("%1").arg(device, 8, 16, QLatin1Char('0')).toUpper();
    const QString wanted = QStringLiteral("%1").arg(device & 0x0FFF, 4, 16, QLatin1Char('0')).toUpper();
    HKEY root = nullptr;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, kLayouts, 0, KEY_READ, &root) != ERROR_SUCCESS)
        return {};
    QString found;
    wchar_t name[16];
    for (DWORD i = 0; found.isEmpty(); ++i) {
        DWORD len = 16;
        if (RegEnumKeyExW(root, i, name, &len, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS)
            break;
        HKEY sub = nullptr;
        if (RegOpenKeyExW(root, name, 0, KEY_READ, &sub) == ERROR_SUCCESS) {
            if (regString(sub, L"Layout Id").toUpper() == wanted)
                found = QString::fromWCharArray(name);
            RegCloseKey(sub);
        }
    }
    RegCloseKey(root);
    return found;
}

// Nome do layout no idioma do Windows (Layout Display Name, texto do
// sistema); sem ele, o Layout Text em inglês.
QString layoutDisplayName(const QString &klid)
{
    if (klid.isEmpty())
        return {};
    const std::wstring path = std::wstring(kLayouts) + L"\\" + klid.toStdWString();
    HKEY key = nullptr;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, path.c_str(), 0, KEY_READ, &key) != ERROR_SUCCESS)
        return {};
    wchar_t buf[512] = {};
    QString name;
    if (RegLoadMUIStringW(key, L"Layout Display Name", buf, sizeof(buf), nullptr, 0, nullptr) == ERROR_SUCCESS)
        name = QString::fromWCharArray(buf);
    if (name.isEmpty())
        name = regString(key, L"Layout Text");
    RegCloseKey(key);
    return name;
}

// O que diferencia o layout, curto, para o bloco dos Controles.
QString layoutShortName(const QString &name, const QString &region)
{
    static const char *known[] = {"ABNT2", "ABNT", "Dvorak", "Colemak", "Workman"};
    for (const char *k : known)
        if (name.contains(QLatin1StringView(k), Qt::CaseInsensitive))
            return QString::fromLatin1(k);
    if (name.contains(QLatin1StringView("Internacional"), Qt::CaseInsensitive)
        || name.contains(QLatin1StringView("International"), Qt::CaseInsensitive))
        return QStringLiteral("Internacional");
    return region;
}

} // namespace

KeyboardLang::KeyboardLang(QObject *parent)
    : QObject(parent)
{
    // Trocar de layout não avisa ninguém fora do app: confere de leve.
    m_poll.setInterval(700);
    connect(&m_poll, &QTimer::timeout, this, &KeyboardLang::refresh);
    m_poll.start();
    refresh();
}

void KeyboardLang::refresh()
{
    const HKL hkl = foregroundLayout();
    const int count = GetKeyboardLayoutList(0, nullptr);
    const bool canSwitch = count > 1;
    if (reinterpret_cast<quintptr>(hkl) == m_hkl && canSwitch == m_canSwitch)
        return;
    m_hkl = reinterpret_cast<quintptr>(hkl);
    m_canSwitch = canSwitch;

    // HKL: palavra baixa = idioma; alta = layout (0xF... = layout especial,
    // aí o país vem do próprio idioma).
    const auto raw = reinterpret_cast<quintptr>(hkl);
    const LANGID lang = LOWORD(raw);
    const WORD device = HIWORD(raw);
    const LANGID layoutLang = (device & 0xF000) == 0xF000 ? lang : device;
    m_language = localeInfo(lang, LOCALE_SISO639LANGNAME2).toUpper();
    m_region = localeInfo(layoutLang, LOCALE_SISO3166CTRYNAME).toUpper();
    m_displayName = localeInfo(lang, LOCALE_SLOCALIZEDDISPLAYNAME);
    m_layoutName = layoutDisplayName(layoutKlid(device));
    m_layoutShort = layoutShortName(m_layoutName, m_region);
    emit changed();
}

void KeyboardLang::next()
{
    const int count = GetKeyboardLayoutList(0, nullptr);
    if (count < 2)
        return;
    QVector<HKL> list(count);
    GetKeyboardLayoutList(count, list.data());
    const HKL current = foregroundLayout();
    int i = list.indexOf(current);
    const HKL target = list[(i + 1) % count];
    // Pede a troca ao app em primeiro plano (a ilha não tira o foco dele).
    if (const HWND fg = GetForegroundWindow())
        PostMessageW(fg, WM_INPUTLANGCHANGEREQUEST, 0, reinterpret_cast<LPARAM>(target));
    QTimer::singleShot(150, this, &KeyboardLang::refresh);
}
