// Estado puro das sessões do Claude Code: sessões, tarefas em background e a fila de
// avisos que esperam resposta (só QtCore, relógio injetado). Testes: tests/claude/claude_test.cpp.
#pragma once

#include "hookevent.h"

#include <QList>
#include <QString>

#include <functional>

namespace claude {

enum class Status { Working, Waiting, Done, Idle };

struct BgTask {
    QString id, label;
    qint64 startedAt = 0;
};

struct Session {
    QString id, agent = QStringLiteral("claude"), project, cwd, transcriptPath, activity, lastPrompt;
    Status status = Status::Working;
    qint64 turnStartedAt = 0, lastEventAt = 0, doneAt = 0;
    QList<qint64> ancestors;
    QList<BgTask> background;
};

struct Pending {
    quint64 id = 0;
    QString sessionId;
    Kind kind = Kind::Unknown;
    HookEvent event;
    qint64 shownAt = 0; // 0 = ainda na fila
    int holdSec = 0;
};

class SessionTracker {
public:
    explicit SessionTracker(std::function<qint64()> now);

    void apply(const HookEvent &e);                   // atualiza sessões/background
    quint64 enqueue(const HookEvent &e, int holdSec); // aviso que espera; devolve id
    const Pending *current() const;                   // o que está na ilha agora (prioridade)
    void markShown(quint64 id);                       // começa o timer deste
    QList<quint64> expired() const;                   // shownAt + holdSec*1000 <= now
    void resolve(quint64 id);                         // respondido, expirou ou cliente caiu
    void dropSession(const QString &sessionId);       // SessionEnd / processo morto
    QList<Session> sessions() const;                  // mais recente primeiro
    void prune(qint64 idleMs = 10 * 60 * 1000, qint64 goneMs = 60 * 60 * 1000);

private:
    Session &touch(const HookEvent &e);
    bool hasPending(const QString &sessionId) const;
    bool hasBlocking(const QString &sessionId) const;

    std::function<qint64()> m_now;
    QList<Session> m_sessions;
    QList<Pending> m_pending;
    quint64 m_nextId = 1;
};

}
