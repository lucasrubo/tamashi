#pragma once

#include "borders.h"
#include "taskbar.h"

#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QRectF>
#include <QHash>
#include <QSet>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <thread>

class QQmlEngine;
class QJSEngine;

// Ponte entre o QML e o Windows: posiciona a janela do shell, recorta a
// área que recebe clique, registra atalhos globais e assume a barra.
class Shell : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Iniciar com o Windows (tarefa de logon). Consultado só quando lido.
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)
    // Rodando como administrador agora.
    Q_PROPERTY(bool elevated READ elevated CONSTANT)
    // Config > Sistema: subir como administrador (tarefa elevada), para os
    // atalhos funcionarem também sobre apps de administrador e jogos.
    Q_PROPERTY(bool adminMode READ adminMode WRITE setAdminMode NOTIFY adminModeChanged)
    // Um app em tela cheia (jogo, acesso remoto, vídeo) no monitor da ilha:
    // a moldura e a ilha saem de cena e os atalhos da ilha ficam suspensos.
    Q_PROPERTY(bool fullscreenApp READ fullscreenApp NOTIFY fullscreenAppChanged)
    // Tela (QScreen::name) do app em tela cheia; "" se nenhum.
    Q_PROPERTY(QString fullscreenScreen READ fullscreenScreen NOTIFY fullscreenAppChanged)
    // Ilha aberta por cima do app em tela cheia (atalho, Win, Alt+Tab): as
    // docks daquela tela voltam à cena junto até ela recolher.
    Q_PROPERTY(bool overGame READ overGame NOTIFY overGameChanged)
    // Nome (QScreen::name) do monitor principal do Windows.
    Q_PROPERTY(QString primaryScreen READ primaryScreen NOTIFY primaryScreenChanged)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Shell(QObject *parent);
    ~Shell() override;

    static Shell *create(QQmlEngine *, QJSEngine *);
    static Shell *instance() { return s_instance; }

    // Cobre o monitor principal, mostra a janela e assume a barra de tarefas.
    Q_INVOKABLE void attach(QQuickWindow *window);

    // Só a moldura, a ilha e as bolhas ao lado dela (caixas em volta dos
    // discos, em `bubbles`) recebem clique; o resto passa para os apps.
    // insets: espessura da moldura em cada lado (x = esquerda, y = cima,
    // width = direita, height = baixo; 0 = sem moldura daquele lado).
    Q_INVOKABLE void setInputRegion(QQuickWindow *window, const QRectF &insets, qreal radius, const QRectF &island,
                                    const QVariantList &bubbles = {});

    // Devolve a barra e as bordas das janelas ao estado original.
    Q_INVOKABLE void restoreSystem();

    // Pesquisa precisa de teclado: a janela passa a aceitar foco e o pega.
    // Ao desligar, devolve o foco para a janela que estava ativa antes.
    Q_INVOKABLE void setInteractive(QQuickWindow *window, bool on);
    // Abriu um app pela ilha: ao fechar, o foco fica para ele, sem voltar
    // para a janela de antes (que jogaria o app recém-aberto para trás).
    Q_INVOKABLE void handOffForeground();
    Q_INVOKABLE void quit();
    // Atalho da ilha (toque no Win ou tecla configurada), inclusive com um
    // app em tela cheia: aí a ilha aparece por cima até recolher.
    void requestToggleIsland();
    // App em tela cheia: traz a ilha daquele monitor de volta até recolher.
    void showOverGame();
    Q_INVOKABLE void islandCollapsed();
    // Fecha e abre de novo (Config > Sistema): a nova cópia espera esta sair.
    Q_INVOKABLE void restart();
    // Posição do cursor na tela (pixels físicos), mesmo fora da janela.
    Q_INVOKABLE QPoint cursorPos() const;
    // Ilha aberta pelo teclado e ainda sem foco: a primeira letra digitada
    // vai para a Pesquisa (typedToSearch), como no menu Iniciar.
    Q_INVOKABLE void setTypeToSearch(QQuickWindow *window, bool on);
    // Cursor em coordenadas da janela (px lógicos), mesmo fora dela.
    Q_INVOKABLE QPointF cursorIn(QQuickWindow *window) const;
    // A tecla Win e os atalhos abrem a ilha do monitor onde está o mouse.
    Q_INVOKABLE bool isTargetWindow(QQuickWindow *window) const;
    // Abre a Pesquisa da ilha do monitor do mouse (o botão da dock), como o
    // atalho: o sinal sai depois do clique, fora do handler.
    Q_INVOKABLE void requestSearch();
    // Alt dado como segurado, mas solto no teclado (o soltar se perdeu):
    // zera e emite altHeldChanged(false). Devolve se soltou.
    Q_INVOKABLE bool releaseStuckAlt();
    // Enquanto on, um clique de qualquer botão fora de window (outro app, a
    // área de trabalho, o resto da ilha) emite pressedOutside.
    Q_INVOKABLE void watchPressOutside(QWindow *window, bool on);
    // Área útil da tela de window (sem a barra de tarefas), em px lógicos.
    Q_INVOKABLE QRect availableGeometry(QWindow *window) const;
    // A barra do Windows escondida ainda reserva a faixa dela (sem o
    // "ocultar automaticamente" ligado): janelas maximizadas param antes da
    // moldura. Neste Windows só o próprio Configurações liga o autohide.
    Q_INVOKABLE bool taskbarReservesSpace() const;
    Q_INVOKABLE void openTaskbarSettings();
    // Para onde as janelas daquele monitor encolhem ao minimizar (e de onde
    // voltam): a ilha, em px lógicos da janela.
    Q_INVOKABLE void setMinimizeTarget(QQuickWindow *window, const QRectF &rect);

    void handleHotkey(int id);
    // HSHELL_GETMINRECT: o retângulo da ilha no monitor de `target`, em px
    // físicos da tela; false se não há ilha naquele monitor.
    bool minimizeRect(HWND target, RECT *rc) const;
    // Explorer (re)subiu: ele volta a ser o Taskman; a ilha retoma.
    void onTaskbarCreated();

    bool autostart();
    void setAutostart(bool on);
    bool elevated() const;
    bool adminMode();
    void setAdminMode(bool on);

    bool fullscreenApp() const { return m_fullscreenApp; }
    bool overGame() const { return m_overGame; }
    QString fullscreenScreen() const { return m_fullscreenScreen; }
    QString primaryScreen() const;

signals:
    void fullscreenAppChanged();
    void overGameChanged();
    void primaryScreenChanged();
    void toggleIslandRequested();
    void searchRequested();
    // Outro tamashi.exe --open-config ["Grupo · Item"]: abre a Config.
    void configRequested(const QString &section);
    // Win+Tab: o primeiro passo abre a ilha nos Apps; os seguintes movem a
    // seleção (+1 Tab, -1 Shift+Tab). Soltar o Win confirma.
    void taskViewStep(int delta);
    // Setas com o Win segurado durante o Win+Tab: dx -1/+1, dy -1/+1 (fileira).
    void taskViewArrow(int dx, int dy);
    void taskViewCommit();
    // Esc no meio do Win+Tab/Alt+Tab: cancela (soltar a tecla depois não abre nada).
    void taskViewCancel();
    // Alt apertado/solto (para a ilha sair da frente com o Alt segurado).
    void altHeldChanged(bool held);
    void typedToSearch(const QString &text);
    void pressedOutside();
    void autostartChanged();
    void adminModeChanged();

private:
    void applyConfig();
    void applyBorders();
    void applyTaskbar();
    void fitToScreen(QQuickWindow *window);
    void recoverWindows();
    void registerHotkeys();
    void startKeyboardHook();
    int thicknessPx(QQuickWindow *window) const;

    static Shell *s_instance;
    // Uma janela (moldura + ilha) por monitor.
    QList<QPointer<QQuickWindow>> m_windows;
    // Recolheu: depois de um tempo parada, solta caches de desenho e roda o
    // coletor do QML (a memória não fica no pico de quando estava aberta).
    QTimer m_trim;
    void trimMemory();
    QSet<QQuickWindow *> m_typeToSearch;
    TaskbarController m_taskbar;
    WindowBorders m_borders{nullptr};
    HWND m_hotkeyWindow = nullptr;
    // Atalho registrado por id: mudar outra config não solta o atalho (no
    // vão entre soltar e pegar de novo, outro app ficava com ele).
    QHash<int, QString> m_hotkeys;
    // Atalho tomado por outro app: tenta de novo de tempos em tempos e ao
    // desbloquear a tela; o aviso no log sai uma vez por atalho.
    QHash<int, QString> m_hotkeyFailed;
    QTimer m_hotkeyRetry;
    // Ouve o gancho do shell (RegisterShellHookWindow): o Windows pergunta
    // a ele para onde a janela encolhe ao minimizar.
    HWND m_shellHookWindow = nullptr;
    // Taskman de antes (a barra do Explorer), para devolver.
    HWND m_prevTaskman = nullptr;
    void setTaskman(bool claim);
    QHash<QQuickWindow *, QRectF> m_minimizeTargets;
    HWND m_previousForeground = nullptr;
    int m_autostart = -1; // -1 = ainda não consultado
    int m_adminMode = -1;
    std::thread m_hookThread;
    DWORD m_hookThreadId = 0;
    // Vigia do "sempre no topo": a cada troca de foco confere a ilha.
    void *m_topmostHook = nullptr;
    // Tela cheia: confere a cada troca de foco e, por garantia, a cada meio
    // segundo (app que entra em tela cheia sem trocar o foco, como o F11).
    QTimer m_fullscreenPoll;
    bool m_fullscreenApp = false;
    QString m_fullscreenScreen;
    // Ilha aberta pelo atalho por cima do app em tela cheia.
    bool m_overGame = false;

    // Volta do standby / monitor religado: recompõe as janelas da ilha.
    QTimer m_recoverTimer;
    void *m_displayNotify = nullptr;
    // Tela bloqueada ou monitor desligado: nada de reencaixar janelas nem
    // refazer a reserva (o Windows mexe nos monitores sozinho e virava um
    // laço com as janelas dançando). Ao voltar, recompõe uma vez.
    bool m_locked = false;
    bool m_displayOff = false;
    bool idle() const { return m_locked || m_displayOff; }
    // Reencaixes seguidos sem a janela ficar no lugar: depois de uns
    // poucos, desiste até o próximo aviso de monitor.
    int m_fitAttempts = 0;
    // Última config de tomar a barra (-1 = ainda não aplicada).
    int m_tookOver = -1;
    // Reservas das docks coladas: ligado na primeira janela (as Docks nascem depois do Shell);
    // várias mudanças seguidas viram uma só reaplicação.
    bool m_docksHooked = false;
    bool m_reservePending = false;

    // Papel de parede, tema ou cor de destaque trocados: o Explorer refaz a
    // área de trabalho e a ilha podia ficar atrás das janelas sem trocar o
    // foco. Põe de volta no topo algumas vezes, até ele sossegar.
    QTimer m_raiseTimer;
    int m_raiseRetries = 0;
    void raiseIslands();
    // Depois de subir as ilhas: as docks por cima delas (Docks::raiseWindows).
    void raiseDocks();

public:
    void setLocked(bool locked);
    void setDisplayOff(bool off);
    void scheduleRecover();
    void scheduleRaise();
    void ensureTopmost();
    void ensureFitted();
    void checkFullscreen();
};
