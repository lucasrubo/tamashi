#pragma once

#include <QString>

// Diagnóstico: log em arquivo e relatórios de crash. Fica tudo no PC
// (%LOCALAPPDATA%\Tamashi); nada é enviado. Para reportar um bug, a pessoa
// anexa o arquivo numa issue, se quiser.
namespace diag {

// %LOCALAPPDATA%\Tamashi, com logs\ e crash\ dentro.
QString dataDir();

// Mensagens do Qt (qWarning, erros do QML) também vão para logs\tamashi.log.
void installLog();
// Exceção não tratada, abort e parâmetro inválido: anota onde caiu e a pilha
// em crash\pending.txt, para o vigia montar o relatório.
void installCrashHandler();

// Vigia: o shell saiu com exitCode. Se foi crash, monta o relatório (com o
// final do log) em crash\reports e devolve true.
bool collectCrash(unsigned long exitCode, qint64 startedMs, qint64 endedMs);

} // namespace diag
