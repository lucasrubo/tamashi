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

// Depois de reiniciar: a única dock lançadora que tem o app fixado, senão "".
QString ownerAfterRestart(const QString &app, const QVariantList &normalized, const QString &windowsDock);

// A janela de dono `owner` aparece na visão `dock`? "" = visão global (todas); dock das janelas =
// sem dono ou dono que não é dock lançadora existente; dock lançadora = só as dela.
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

// "a:" + aumid minúsculo, ou "e:" + caminho normalizado do exe.
QString appKeyOf(const QString &aumid, const QString &exe);

// "e:" + caminho normalizado do exe; "" sem exe ou com exe hospedeiro (explorer.exe,
// applicationframehost.exe), que é o mesmo para apps diferentes.
QString exeKeyOf(const QString &exe);

} // namespace dockcore
