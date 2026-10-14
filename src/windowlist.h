#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include "jumplist.h"

#include <windows.h>

// Janelas abertas que apareceriam no Alt+Tab, na ordem em que surgiram
// (como uma barra de tarefas). Atualiza por eventos do Windows.
class WindowList : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Windows)
    QML_SINGLETON
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role { HwndRole = Qt::UserRole + 1, TitleRole, AppRole, IconRole, ActiveRole, MinimizedRole };

    explicit WindowList(QObject *parent = nullptr);
    ~WindowList() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return int(m_items.size()); }

    // Clique: traz para frente; se já está em foco, minimiza.
    Q_INVOKABLE void activate(quintptr hwnd);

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

signals:
    void countChanged();

private:
    struct Entry {
        HWND hwnd = nullptr;
        QString title;
        QString app;
        bool active = false;
        bool minimized = false;
    };

    static void CALLBACK onWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG idObject,
                                    LONG idChild, DWORD, DWORD);
    void refresh();
    QList<Entry> enumerate();
    QString appNameFor(HWND hwnd);

    static WindowList *s_self;
    QList<Entry> m_items;
    QHash<HWND, QString> m_appNames;
    QList<HWINEVENTHOOK> m_hooks;
    QList<jumplist::Item> m_jump;
    QTimer m_debounce;
};
