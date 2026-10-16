#pragma once

#include <QByteArray>
#include <QList>
#include <QObject>
#include <QPair>
#include <QString>
#include <QTimer>

#include <functional>

class QNetworkAccessManager;

// Diagnóstico: id do dispositivo, log em arquivo e crashes. Tudo vai antes
// para disco (%LOCALAPPDATA%\Tamashi), para funcionar offline; o Uploader
// sobe o que estiver pendente quando der.
namespace diag {

// %LOCALAPPDATA%\Tamashi, com logs\ e crash\ dentro.
QString dataDir();
// UUID deste Tamashi instalado, criado na primeira vez (registro do Windows).
QString deviceId();

// Mensagens do Qt (qWarning, erros do QML) também vão para logs\tamashi.log.
void installLog();
// Exceção não tratada, abort e parâmetro inválido: anota onde caiu e a pilha
// em crash\pending.txt, para o vigia montar o relatório.
void installCrashHandler();

// Vigia: o shell saiu com exitCode. Se foi crash, monta o relatório (com o
// final do log) na pasta de saída e devolve true.
bool collectCrash(unsigned long exitCode, qint64 startedMs, qint64 endedMs);

// Sobe o que está pendente: avisa que o dispositivo está vivo, manda os
// crashes da pasta de saída e o trecho novo do log. Sem internet, fica para
// a próxima. No app roda logo depois de subir e a cada 30 min; no vigia, uma
// vez depois do crash.
class Uploader : public QObject
{
    Q_OBJECT
public:
    explicit Uploader(QObject *parent = nullptr);
    void start();
    // Uma rodada; done é chamado ao terminar (com ou sem rede).
    void runOnce(bool withLog, std::function<void()> done = {});

private:
    void post(const QString &path, const QByteArray &body, std::function<void(bool)> then);
    void sendCrashes(QStringList files, std::function<void()> next);
    void sendLog(std::function<void()> next);
    // Pedaços do log (texto, posição no arquivo depois dele), um por vez.
    void sendLogChunks(QList<QPair<QByteArray, qint64>> chunks, QByteArray first, std::function<void()> next);

    QNetworkAccessManager *m_net;
    QTimer m_timer;
    bool m_running = false;
};

} // namespace diag
