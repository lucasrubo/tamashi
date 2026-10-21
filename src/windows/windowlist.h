#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QSet>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include "jumplist.h"

#include <windows.h>

// A aba Apps, como a barra do Windows: primeiro os apps fixados, na ordem
// escolhida (aberto = as janelas dele; fechado = um atalho que abre), depois
// as outras janelas que apareceriam no Alt+Tab, na ordem em que surgiram.
// Os fixados ficam em shell.json (apps.pinned). Atualiza por eventos.
class WindowList : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Windows)
    QML_SINGLETON
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    // Janelas pedindo atenção (piscando na barra, FlashWindowEx).
    Q_PROPERTY(int flashingCount READ flashingCount NOTIFY flashingChanged)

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
    // Janela começou a piscar (HSHELL_FLASH do gancho do shell); para
    // quando ganha o foco ou fecha.
    void setFlashing(HWND hwnd);

    // Clique: traz para frente; se já está em foco, minimiza.
    Q_INVOKABLE void activate(quintptr hwnd);
    // Restaura e traz para frente (sem o minimizar de activate).
    static void bringToFront(HWND hwnd);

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

signals:
    void countChanged();
    void flashingChanged();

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
    QList<Entry> m_items;
    QHash<HWND, QString> m_appNames;
    QHash<HWND, QString> m_exes;
    QHash<HWND, QString> m_aumids;
    QList<Pin> m_pins;
    bool m_group = false;
    QList<Row> m_rows;
    QStringList m_rowKeys;
    QList<HWINEVENTHOOK> m_hooks;
    QSet<HWND> m_flashing;
    QList<jumplist::Item> m_jump;
    QTimer m_debounce;
};
