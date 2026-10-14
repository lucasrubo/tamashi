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
