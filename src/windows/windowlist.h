#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QSet>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include "dockcore.h"
#include "jumplist.h"

#include <windows.h>

// A aba Apps, como a barra do Windows: primeiro os apps fixados, na ordem
// escolhida (aberto = as janelas dele; fechado = um atalho que abre), depois
// as outras janelas que apareceriam no Alt+Tab, na ordem em que surgiram.
// Os fixados ficam em shell.json (apps.pinned). Atualiza por eventos.
// Com `dock` (as DockApps), só as janelas daquela dock e os fixados dela; o
// dono de cada janela é guardado aqui, compartilhado por todas as listas.
class WindowList : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Windows)
    QML_SINGLETON
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    // Janelas pedindo atenção (piscando na barra, FlashWindowEx).
    Q_PROPERTY(int flashingCount READ flashingCount NOTIFY flashingChanged)
    // Id da dock mostrada; "" = visão global (a aba Apps, com apps.pinned).
    Q_PROPERTY(QString dock READ dock WRITE setDock NOTIFY dockChanged)
    // Nome da tela (QScreen::name): só as janelas que estão nela (a cópia de uma
    // dock "em todas as telas"); "" = de todas. Os fixados aparecem em todas.
    Q_PROPERTY(QString screen READ screen WRITE setScreen NOTIFY screenChanged)

public:
    enum Role { HwndRole = Qt::UserRole + 1, TitleRole, AppRole, IconRole, ActiveRole, MinimizedRole,
                PinnedRole, LauncherRole, PinIndexRole, FlashingRole, WindowsRole };

    explicit WindowList(QObject *parent = nullptr);
    ~WindowList() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return int(m_rows.size()); }
    int flashingCount() const { return int(m_flashing.size()); }
    QString dock() const { return m_dock; }
    void setDock(const QString &dock);
    QString screen() const { return m_screen; }
    void setScreen(const QString &screen);
    // Janela começou a piscar (HSHELL_FLASH do gancho do shell); para
    // quando ganha o foco ou fecha.
    void setFlashing(HWND hwnd);

    // Clique: traz para frente; se já está em foco, minimiza.
    Q_INVOKABLE void activate(quintptr hwnd);
    // Restaura e traz para frente (sem o minimizar de activate).
    static void bringToFront(HWND hwnd);
    // Atalho fixado (widget da dock, bolha da ilha), como na barra do Windows: se o
    // app (pelo AUMID, senão pelo exe) tem janela aberta, vai para ela (já em foco:
    // a seguinte do app; a única: minimiza) e devolve true. false = abrir o app.
    static bool focusApp(const QString &aumid, const QString &exe);
    // Janela em foco para o clique da dock: sem janela em foco (no meio do clique) ou
    // com o foco no Tamashi, o último app que teve o foco.
    static HWND appForeground();

    // Janelas abertas agora, para a Pesquisa (vazio se a lista ainda não
    // foi criada).
    struct Open { quintptr hwnd; QString title; QString app; };
    static QList<Open> openWindows();
    static WindowList *instance() { return s_self; }
    Q_INVOKABLE void close(quintptr hwnd);
    // Menu do clique direito: "location" (abrir local do arquivo),
    // "properties", "new" (nova janela do app), "minimize", "restore".
    Q_INVOKABLE void action(quintptr hwnd, const QString &what);
    // Jump List do app da janela (recentes do VS Code, tarefas...):
    // [{ category, title }]. openJump abre o item pelo índice dessa lista.
    Q_INVOKABLE QVariantList jumpList(quintptr hwnd);
    Q_INVOKABLE void openJump(int index);

    // Fixar: o app da janela vai para o fim dos fixados.
    Q_INVOKABLE void pin(quintptr hwnd);
    Q_INVOKABLE void unpin(int pinIndex);
    // Arrastar um fixado para o lugar de outro.
    Q_INVOKABLE void movePin(int from, int to);
    // Arrastar um bloco da aba para o lugar de outro (índices de linha):
    // fixado com fixado reordena os fixados; janela com janela reordena as
    // janelas abertas (vale enquanto estiverem abertas). Chamado ao vivo
    // durante o arraste; commitOrder grava a ordem dos fixados ao soltar.
    Q_INVOKABLE void moveRow(int from, int to);
    Q_INVOKABLE void commitOrder();
    // Atalho de um fixado fechado: abre o app. E a Jump List dele.
    Q_INVOKABLE void launchPin(int pinIndex);
    // Linha com janela aberta (não um fixado parado): o Win+Tab só passa nelas.
    Q_INVOKABLE bool isRunning(int row) const;
    // Linha em foco (alguma janela dela é a da frente): o seletor da dock começa na seguinte.
    Q_INVOKABLE bool isActiveRow(int row) const;
    // Posição da linha na ordem de uso (0 = a janela que teve o foco por
    // último; a melhor das janelas do bloco): o Alt+Tab "mais recentes
    // primeiro" (hotkeys.switchOrder = "recent") anda nessa ordem.
    Q_INVOKABLE int recentRank(int row) const;
    // Janela que representa a linha (0 sem janela aberta) e a linha que tem aquela janela
    // (-1 se fechou): o seletor da dock guarda a janela, não o índice, que muda quando
    // janelas abrem ou fecham no meio.
    Q_INVOKABLE quintptr hwndAt(int row) const;
    Q_INVOKABLE int rowOfWindow(quintptr hwnd) const;
    // O que fixar numa bolha da ilha para abrir este app: {target, name}.
    // App da Store pelo AUMID (shell:AppsFolder\...), os outros pelo exe.
    Q_INVOKABLE QVariantMap bubbleTarget(quintptr hwnd);
    Q_INVOKABLE QVariantMap pinBubbleTarget(int pinIndex) const;
    Q_INVOKABLE QVariantList pinJumpList(int pinIndex);
    // Agrupar por programa (Config > Ilha, apps.group): as janelas do mesmo
    // app viram um bloco só. activateRow: vai para a janela do bloco e, se
    // já está numa, passa para a seguinte. groupWindows: as janelas do
    // bloco, [{ hwnd, title, active, minimized }]; closeGroup fecha todas.
    Q_INVOKABLE void activateRow(int row);
    Q_INVOKABLE QVariantList groupWindows(int row) const;
    Q_INVOKABLE void closeGroup(int row);
    // "Mover para ▸ dock": as janelas da linha passam a ser da dock (a dock
    // das janelas = sem dono) e todas as listas se refazem.
    Q_INVOKABLE void moveToDock(int row, const QString &dockId);

signals:
    void countChanged();
    void flashingChanged();
    void dockChanged();
    void screenChanged();

protected:
    // global = o singleton Windows (o único que vira instance()).
    WindowList(QObject *parent, bool global);

private:
    struct Entry {
        HWND hwnd = nullptr;
        QString title;
        QString app;
        bool active = false;
        bool minimized = false;
    };
    // Fixado: AUMID (apps da Store e os que definem um) ou o executável.
    struct Pin {
        QString aumid;
        QString exe;
        QString name;
    };
    // Linha da aba: uma janela (entry >= 0) ou o atalho de um fixado fechado.
    // Agrupado: entry é a janela que representa o bloco (a em foco, senão
    // a primeira) e group tem todas as do app, na ordem da lista.
    struct Row {
        int entry = -1;
        int pin = -1;
        QList<int> group;
    };

    static void CALLBACK onWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG idObject,
                                    LONG idChild, DWORD, DWORD);
    void refresh();
    // Anota "abri pela dock" (só numa DockApps): a próxima janela do app é dela.
    // Leva as duas chaves (AUMID e exe): casa pela que a janela tiver.
    void noteLaunch(const QString &aumid, const QString &exe);
    // Dono das janelas que ainda não têm um decidido (uma vez por HWND).
    void decideOwners(const QList<HWND> &handles);
    // A janela passa no filtro da dock desta lista.
    bool shown(HWND hwnd) const;
    void loadPins();
    void savePins();
    void rebuildRows();
    bool matches(const Pin &pin, HWND hwnd);
    QList<Entry> enumerate();
    QString appNameFor(HWND hwnd);
    // O mesmo app para o agrupamento: AUMID, senão o executável.
    QString groupKey(HWND hwnd) const;
    // As janelas (índices em m_items) de uma linha, em ordem.
    QList<int> membersOf(int row) const;

    static WindowList *s_self;
    // Estado compartilhado: as listas vivas (os eventos agendam o refresh de
    // todas), os ganchos, o dono e o app de cada janela, as anotações de
    // lançamento e a janela em foco no fim do último refresh (regra 2).
    static QList<WindowList *> s_instances;
    static QList<HWINEVENTHOOK> s_hooks;
    static QHash<HWND, QString> s_owner;
    static QHash<HWND, QString> s_appKey;
    static QList<dockcore::Launch> s_pending;
    static bool s_restartDone;
    static HWND s_lastForeground;
    // Janelas da que teve o foco por último para a mais antiga.
    static QList<HWND> s_recent;
    QString m_dock;
    QString m_screen;
    // Monitor de cada janela, para refazer as listas por tela quando uma
    // janela muda de monitor (e só então: mover solta dezenas de eventos).
    static QHash<HWND, HMONITOR> s_monitor;
    QString m_jumpAumid;
    QString m_jumpExe;
    QList<Entry> m_items;
    QHash<HWND, QString> m_appNames;
    QHash<HWND, QString> m_exes;
    QHash<HWND, QString> m_aumids;
    QList<Pin> m_pins;
    bool m_group = false;
    QList<Row> m_rows;
    QStringList m_rowKeys;
    QSet<HWND> m_flashing;
    QList<jumplist::Item> m_jump;
    QTimer m_debounce;
};

// Janelas de uma dock (Task 4: DockWindow.qml). Instanciável no QML:
// DockApps { dock: "<id>" }. Abrir pelos fixados/Jump List/"Nova janela"
// anota o lançamento, e a janela nova passa a ser da dock.
class DockApps : public WindowList
{
    Q_OBJECT
    QML_NAMED_ELEMENT(DockApps)

public:
    explicit DockApps(QObject *parent = nullptr) : WindowList(parent, false) {}
};
