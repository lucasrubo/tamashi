// Núcleo puro dos presets (só QtCore): o recorte da config que um preset guarda e como ele
// volta para a config do usuário sem levar o que é pessoal. Testado em tests/presets.
#pragma once

#include <QByteArray>
#include <QString>
#include <QVariantMap>

namespace presetcore {

// O "jeito de usar" de um shell.json do usuário: abas, widgets, docks, ilha, aparência...
// sem o que é da pessoa ou da máquina (fixados, telas, atalhos, bolhas que não são widget).
// Também serve para limpar um preset importado.
QVariantMap capture(const QVariantMap &userShell);

// shell.json do usuário com o preset aplicado: as chaves do recorte saem, as do preset entram
// e o pessoal do usuário (fixados, tela e atalhos de cada dock, bolhas, widgets.screens) fica.
QVariantMap apply(const QVariantMap &userShell, const QVariantMap &presetShell);

// JSON compacto e com as chaves em ordem: igual quando o conteúdo é igual.
QByteArray canonical(const QVariantMap &shell, const QVariantMap &tokens);

// Nome de arquivo seguro a partir do nome do preset.
QString fileName(const QString &name);

} // namespace presetcore
