#pragma once

#include <QObject>
#include <QString>

#include <unordered_set>
#include <windows.h>

// Troca a borda fina que o DWM desenha em volta das janelas (Windows 11):
// "default" deixa como está, "none" remove, "#rrggbb" pinta.
// Aplica nas janelas abertas e em cada janela nova que aparece.
class WindowBorders : public QObject
{
    Q_OBJECT

public:
    explicit WindowBorders(QObject *parent);
    ~WindowBorders() override;

    void setMode(const QString &mode);
    void restore();

    // Usado pelo watchdog: se o shell caiu com bordas alteradas, devolve o
    // padrão em todas as janelas.
    static void restoreFromSettings();

private:
    static void CALLBACK onWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG idObject,
                                    LONG idChild, DWORD, DWORD);
    void apply(HWND hwnd);
    void applyAll();
    void unhook();

    static WindowBorders *s_self;
    HWINEVENTHOOK m_hook = nullptr;
    DWORD m_color;
    std::unordered_set<HWND> m_touched;
};
