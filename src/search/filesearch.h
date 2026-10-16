#pragma once

#include <QList>
#include <QString>

#include <functional>

namespace filesearch {

struct Hit {
    QString name;
    QString path;
};

// Consulta o índice do Windows Search (SystemIndex) pelo nome do arquivo,
// numa thread própria com a conexão aberta e reaproveitada. done roda nessa
// thread; só o pedido mais novo é atendido (os do meio são descartados).
void queryAsync(const QString &text, int max, std::function<void(QList<Hit>)> done);
// Abre a conexão já (na subida), para a primeira Pesquisa não esperar.
void warmUp();

} // namespace filesearch
