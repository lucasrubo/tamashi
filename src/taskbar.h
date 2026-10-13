#pragma once

#include <QObject>
#include <QTimer>

#include <vector>
#include <windows.h>

// Funções soltas, usadas também pelo watchdog (que roda sem QGuiApplication).
namespace taskbar {
bool isAutoHide();
void setAutoHide(bool on);
void setVisible(bool visible);
void removeAppBars(const std::vector<HWND> &bars);

// Estado original salvo em QSettings enquanto o shell está ativo. Se o
// processo morrer sem restaurar (logoff, kill), a próxima execução ou o
// watchdog ainda sabem qual era o original.
void rememberOriginalAutoHide(bool on);
bool savedOriginalAutoHide(bool *found);
void forgetOriginalAutoHide();

// Usado pelo watchdog: desfaz o que um shell que caiu deixou salvo.
void restoreFromSettings();
}

// Esconde a barra do Windows e reserva a espessura da moldura nas quatro
// bordas com AppBars invisíveis, para janelas maximizadas pararem na moldura.
class TaskbarController : public QObject
{
    Q_OBJECT

public:
    explicit TaskbarController(QObject *parent = nullptr);
    ~TaskbarController() override;

    // monitorOf: qualquer janela no monitor alvo. thickness em px físicos.
    void takeOver(HWND monitorOf, int thickness);
    void setThickness(int thickness);
    void restore();
    bool isActive() const { return m_active; }

    UINT taskbarCreatedMessage() const { return m_taskbarCreatedMsg; }

public slots:
    void positionAppBars();
    void reregister();

private:
    void createAppBars();
    void destroyAppBars();

    bool m_active = false;
    bool m_origAutoHide = false;
    int m_thickness = 0;
    HWND m_monitorSource = nullptr;
    UINT m_taskbarCreatedMsg = 0;
    std::vector<HWND> m_bars;
    QTimer m_reapply;
};
