// Núcleo puro das docks (só QtCore): normalização da config, colocação de widgets,
// migração e a regra de "dono" das janelas. Testado em tests/docks/docks_test.cpp.
#pragma once

#include <QList>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace dockcore {

// Preenche padrões, troca valores inválidos pelo padrão, dá id novo a ids vazios/repetidos e
// tira widgets não aceitos ou repetidos (a primeira dock vence). Lista vazia vira [main].
// `locked` (posição travada) cai em false e `apps` (mostra os apps) em true.
QVariantList normalize(const QVariantMap &docks);

// `windowsDock` se existir na lista; senão o id da primeira dock.
QString windowsDockId(const QVariantMap &docks, const QVariantList &normalized);

// "d" + 6 caracteres [a-z0-9] que não estão em `taken`.
QString newId(const QStringList &taken);

// Põe o painel na dock (index fora de 0..n = no fim) e tira dos outros lugares. Devolve
// { "docks": mapa docks novo, "corners": widgets.corners novo }; mapa vazio = recusado
// (claude, painel desconhecido ou dock inexistente). dockId "" tira das docks.
QVariantMap placeWidget(const QVariantMap &shell, const QString &panel, const QString &dockId, int index);

// `corners` sem os painéis que moram em docks (só com `enabled`).
QVariantMap effectiveCorners(const QVariantMap &corners, const QVariantList &normalized, bool enabled);

// Mapa `docks` a gravar na primeira execução da versão com docks, ou vazio se não há o que gravar.
QVariantMap migrate(const QVariantMap &userShell, bool userFileExists);

// Anotação de "abri pela dock D": a próxima janela nova do app é de D. `app` é a chave de
// appKeyOf e `exe` a de exeKeyOf (pode faltar): o AUMID da janela nova às vezes ainda não
// existe (ou já existe) quando ela é vista, então casa por qualquer uma das duas.
struct Launch {
    QString dock;
    QString app;
    qint64 at = 0;
    QString exe;
};
struct NewWindow {
    QString app;
    quint32 pid = 0;
    QString exeName;
    QString exeKey; // exeKeyOf do exe da janela (pode faltar)
};
// Janela em foco: dona (dock ou ""), app e processo.
struct Foreground {
    QString owner;
    QString app;
    quint32 pid = 0;
};

// Dono da janela nova: regra 1 (anotação de lançamento, consumida), regra 2 (mesmo app e processo
// da janela em foco que tem dono), senão "". Descarta anotações vencidas.
QString decideOwner(QList<Launch> &pending, const NewWindow &w, const Foreground &fg, qint64 now);

// Depois de reiniciar: a única dock lançadora (com apps) que tem o app fixado, senão "".
QString ownerAfterRestart(const QString &app, const QVariantList &normalized, const QString &windowsDock);

// A janela de dono `owner` aparece na visão `dock`? "" = visão global (todas); dock das janelas =
// sem dono ou dono que não é dock lançadora existente (dock só de widgets conta como sem dono);
// dock lançadora = só as dela.
bool showsIn(const QString &dock, const QString &owner, const QVariantList &normalized, const QString &windowsDock);

// Área que uma dock colada pede para reservar numa borda de uma tela (px lógicos).
struct Reserve {
    QString screen;
    QString edge;
    int px = 0;
};
// Maior reserva entre as docks naquela tela e borda (duas docks na mesma borda não somam:
// ficam lado a lado na mesma faixa); 0 se nenhuma.
int maxReserve(const QList<Reserve> &reserves, const QString &screen, const QString &edge);

// Trecho do corpo de uma dock ao longo da borda, em px lógicos da tela (a janela dela informa):
// start..end a partir do começo da borda (esquerda/cima), length = comprimento da borda.
struct Span {
    QString dock;
    QString screen;
    QString edge;
    double start = 0;
    double end = 0;
    double length = 0;
};

// Painel que a dock aceita (os de kWidgets; nunca claude, apps, config).
bool dockWidget(const QString &panel);

// Lugares da borda (widgets.corners) daquela tela cobertos por uma dock, na ordem
// top-left, top, top-right, left, right, bottom-left, bottom, bottom-right. Cada lugar
// ocupa um trecho da borda: os cantos, os primeiros/últimos 200 px (e pertencem às duas
// bordas que tocam); os do meio, o centro ± 140 px.
QStringList blockedSpots(const QList<Span> &spans, const QString &screen);

// A dock que cobre o lugar naquela tela (a que cobre mais dele; empate, a primeira), ou "".
QString dockAtSpot(const QList<Span> &spans, const QString &spot, const QString &screen);

// O que decide em que tela um painel da borda está (como o IslandWindow.screenOf).
struct SpotContext {
    bool extend = false;          // screens.widgets == "extend"
    bool islandPrimaryOnly = false; // screens.island == "primary"
    QString primary;              // nome da tela principal
    QStringList screens;          // telas que existem
    QVariantMap panelScreens;     // widgets.screens
    QString islandPosition;       // island.position
    QStringList off;              // widgets.off
};
struct Move {
    QString panel;
    QString dock;
};
// Painéis da borda num lugar coberto por uma dock: vão para dentro dela. Fora do Estender,
// os lugares valem em toda tela e a referência é a principal. No lugar da própria ilha o
// painel está na ilha (não conta); desligados também não, nem ids que a borda não mostra
// (abas como apps e search, bolhas). `stuck` recebe os que não podem entrar numa dock (claude).
QList<Move> spotConflicts(const QVariantMap &corners, const QList<Span> &spans, const SpotContext &ctx,
                          QStringList *stuck = nullptr);

// "a:" + aumid minúsculo, ou "e:" + caminho normalizado do exe.
QString appKeyOf(const QString &aumid, const QString &exe);

// "e:" + caminho normalizado do exe; "" sem exe ou com exe hospedeiro (explorer.exe,
// applicationframehost.exe), que é o mesmo para apps diferentes.
QString exeKeyOf(const QString &exe);

} // namespace dockcore
