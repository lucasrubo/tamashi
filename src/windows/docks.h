#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QRectF>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include "dockcore.h"

class QQmlEngine;
class QJSEngine;
class QQuickWindow;

// Docks: faixas de ícones de janelas e widgets. Lê `docks` da config (já normalizada pelo
// dockcore), é o único lugar que escreve nela, detecta telas com janela maximizada e guarda
// as áreas reservadas pelas docks coladas (usadas pelas AppBars).
class Docks : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool enabled READ enabled NOTIFY changed)
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    Q_PROPERTY(QString windowsDock READ windowsDock NOTIFY changed)
    // Nomes das telas que têm uma janela de app maximizada.
    Q_PROPERTY(QStringList maximizedScreens READ maximizedScreens NOTIFY maximizedChanged)
    // Tela -> lugares da borda cobertos por uma dock (os mesmos de blockedSpots); muda com os
    // trechos das docks. Bindings do QML leem isto para refazer com spansChanged.
    Q_PROPERTY(QVariantMap blocked READ blocked NOTIFY spansChanged)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Docks(QObject *parent);
    ~Docks() override;

    static Docks *instance() { return s_instance; }
    static Docks *create(QQmlEngine *, QJSEngine *);

    bool enabled() const { return m_enabled; }
    QVariantList list() const { return m_list; }
    QString windowsDock() const { return m_windowsDock; }
    QStringList maximizedScreens() const { return m_maximized; }

    // Cria uma dock (campos que faltam ficam no padrão) e devolve o id.
    Q_INVOKABLE QString add(const QVariantMap &init);
    // Recusa a última dock; widgets dela voltam para a ilha. Apagando a dock das janelas, a
    // primeira que sobra vira a das janelas e volta a mostrar os apps.
    Q_INVOKABLE void remove(const QString &id);
    // Troca um campo (edge, offset, attach, behavior, style, shape, iconSize, group, name, screen,
    // pinned, locked, apps); valor inválido cai no padrão. A dock das janelas sempre mostra os
    // apps: apps=false nela é recusado.
    Q_INVOKABLE void set(const QString &id, const QString &key, const QVariant &value);
    // A nova dock das janelas volta a mostrar os apps (apps=true).
    Q_INVOKABLE void setWindowsDock(const QString &id);
    Q_INVOKABLE void setEnabled(bool on);
    // Põe o painel na dock (dockId vazio = tira das docks); index fora da faixa = no fim.
    // false = recusado (painel que dock não aceita, dock inexistente).
    Q_INVOKABLE bool placeWidget(const QString &panel, const QString &dockId, int index);
    // Id da dock que tem o painel, ou "".
    Q_INVOKABLE QString widgetDock(const QString &panel) const;
    // widgets.corners sem os painéis que moram em docks.
    Q_INVOKABLE QVariantMap corners() const;

    // Área reservada (px lógicos) pela dock `dock`, colada naquela borda daquela tela; uma
    // reserva por dock (a nova substitui a anterior, então trocar borda/tela já zera a velha);
    // px 0 = não reserva. Cada cópia de uma dock "em todas as telas" (allScreens) reserva e
    // marca o trecho como "<id>@<tela>".
    Q_INVOKABLE void setReserve(const QString &dock, const QString &screen, const QString &edge, qreal px);
    // A maior reserva entre as docks daquela borda daquela tela.
    Q_INVOKABLE int reserveFor(const QString &screen, const QString &edge) const;

    // Trecho do corpo da dock ao longo da borda (px lógicos da tela, do começo da borda), e o
    // comprimento da borda. screen vazio ou length 0 = a dock saiu. Os painéis da borda que
    // ficam num lugar coberto entram na dock (debounce de 300 ms).
    Q_INVOKABLE void setSpan(const QString &dock, const QString &screen, const QString &edge,
                             qreal start, qreal end, qreal length);
    // Lugares da borda (widgets.corners) daquela tela cobertos por uma dock.
    Q_INVOKABLE QStringList blockedSpots(const QString &screen) const;
    // A dock que cobre aquele lugar daquela tela, ou "".
    Q_INVOKABLE QString dockAtSpot(const QString &spot, const QString &screen) const;
    QVariantMap blocked() const;

    // A janela de uma dock entra (on) ou sai da lista que raiseWindows sobe.
    Q_INVOKABLE void registerWindow(QQuickWindow *window, bool on);
    // Sobe as janelas das docks por cima das ilhas (o Shell chama depois de subir as ilhas; o
    // seletor de janelas da dock também, ao começar).
    Q_INVOKABLE void raiseWindows();

    // Chamado pelos hooks de janela: agenda a releitura das maximizadas (debounce).
    void scheduleMaximizedRefresh();

signals:
    void changed();
    void maximizedChanged();
    void reservesChanged();
    // Algum trecho de dock mudou (blocked, blockedSpots, dockAtSpot).
    void spansChanged();
    // A dock saiu: o WindowList solta as janelas dela.
    void removed(QString id);
    // raiseWindows subiu as docks: menus e popovers abertos delas sobem de novo.
    void windowsRaised();

private:
    void reload();
    QVariantMap docksMap() const;
    void writeList(const QVariantList &list);
    void refreshMaximized();
    void updateHooks();
    void installHooks();
    void uninstallHooks();
    QList<dockcore::Span> spans() const;
    void resolveSpotConflicts();
    static Docks *s_instance;
    bool m_enabled = true;
    QVariantList m_list;
    QString m_windowsDock;
    bool m_loaded = false;
    bool m_persisting = false;
    QStringList m_maximized;
    QHash<QString, dockcore::Reserve> m_reserves; // por id de dock
    QTimer m_maxTimer;
    QHash<QString, dockcore::Span> m_spans; // por id de dock
    QTimer m_conflictTimer;
    QStringList m_stuck; // painéis num lugar coberto que não entram em dock (já avisados)
    QList<void *> m_hooks;
    QList<QPointer<QQuickWindow>> m_windows;
};
