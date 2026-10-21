#include "contextusage.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>

#include <algorithm>

namespace claude {

qint64 contextWindow(const QString &model)
{
    return model.contains(QStringLiteral("[1m]")) || model.contains(QStringLiteral("-1m")) ? 1000000 : 200000;
}

ContextUsage readContextUsage(const QString &transcriptPath, qint64 tailBytes)
{
    ContextUsage out;
    QFile f(transcriptPath);
    if (!f.open(QIODevice::ReadOnly))
        return out;

    // só o fim: o transcript cresce sem limite
    const qint64 start = std::max<qint64>(0, f.size() - tailBytes);
    if (!f.seek(start))
        return out;
    QByteArray data = f.readAll();
    if (start > 0) { // a 1ª linha pode ter sido cortada
        const qint64 nl = data.indexOf('\n');
        if (nl < 0)
            return out;
        data = data.mid(nl + 1);
    }

    // de trás pra frente: a última resposta do assistente vence
    const QList<QByteArray> lines = data.split('\n');
    for (auto it = lines.crbegin(); it != lines.crend(); ++it) {
        if (!it->contains("\"assistant\""))
            continue;
        const QJsonDocument doc = QJsonDocument::fromJson(*it);
        if (!doc.isObject() || doc.object().value("type").toString() != "assistant")
            continue;
        const QJsonObject msg = doc.object().value("message").toObject();
        const QJsonObject usage = msg.value("usage").toObject();
        if (usage.isEmpty())
            continue;

        out.used = usage.value("input_tokens").toInteger()
                 + usage.value("cache_read_input_tokens").toInteger()
                 + usage.value("cache_creation_input_tokens").toInteger();
        out.model = msg.value("model").toString();
        out.window = contextWindow(out.model);
        // O id do modelo nem sempre diz que é a janela de 1M (o Desktop manda
        // só "claude-opus-5-5"): passou de 200k, é a de 1M.
        if (out.used > out.window)
            out.window = 1000000;
        return out;
    }
    return out;
}

}
