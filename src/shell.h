#pragma once

#include "borders.h"
#include "taskbar.h"

#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QRectF>
#include <QtQml/qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

// Ponte entre o QML e o Windows: posiciona a janela do shell, recorta a
// área que recebe clique, registra atalhos globais e assume a barra.
class Shell : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Shell(QObject *parent);
    ~Shell() override;

    static Shell *create(QQmlEngine *, QJSEngine *);

    // Cobre o monitor principal, mostra a janela e assume a barra de tarefas.
    Q_INVOKABLE void attach(QQuickWindow *window);

    // Só a moldura e a ilha recebem clique; o resto passa para os apps.
    Q_INVOKABLE void setInputRegion(qreal thickness, qreal radius, const QRectF &island);

    // Devolve a barra e as bordas das janelas ao estado original.
    Q_INVOKABLE void restoreSystem();

    // Pesquisa precisa de teclado: a janela passa a aceitar foco e o pega.
    // Ao desligar, devolve o foco para a janela que estava ativa antes.
    Q_INVOKABLE void setInteractive(bool on);
    Q_INVOKABLE void quit();

    void handleHotkey(int id);

signals:
    void toggleIslandRequested();
    void searchRequested();
    void taskViewRequested();

private:
    void applyConfig();
    void applyBorders();
    void applyTaskbar();
    void fitToScreen();
    void registerHotkeys();
    int thicknessPx() const;

    static Shell *s_instance;
    QPointer<QQuickWindow> m_window;
    TaskbarController m_taskbar;
    WindowBorders m_borders{nullptr};
    HWND m_hotkeyWindow = nullptr;
    HWND m_previousForeground = nullptr;
    QMetaObject::Connection m_screenConn;
};
