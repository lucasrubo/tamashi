#pragma once

#include <QList>
#include <QString>

namespace filesearch {

struct Hit {
    QString name;
    QString path;
};

// Consulta o índice do Windows Search (SystemIndex) pelo nome do arquivo.
// Bloqueia: chame fora da thread da interface, com COM inicializado.
QList<Hit> query(const QString &text, int max);

} // namespace filesearch
