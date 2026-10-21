// Instala/remove os hooks do Tamashi no ~/.claude/settings.json sem tocar nos de terceiros, só QtCore.
// Testes: tests/claude/claude_test.cpp.
#pragma once

#include <QJsonObject>
#include <QString>

namespace claude {

// hookExe = caminho absoluto do tamashi-hook.exe. Cada entrada do Tamashi é reconhecida
// pelo comando contendo "tamashi-hook"; instalar de novo troca as entradas, não duplica.
QJsonObject installHooks(QJsonObject settings, const QString &hookExe);
QJsonObject removeHooks(QJsonObject settings);

enum class InstallState { Missing, Installed, Outdated }; // Outdated = caminho do exe ou eventos diferentes
InstallState installState(const QJsonObject &settings, const QString &hookExe);

// Grava <path>.tamashi-bak com o conteúdo anterior (se havia), cria a pasta, UTF-8 sem BOM.
bool writeSettings(const QString &path, const QJsonObject &settings);
// Ausente/vazio/BOM → {}. *ok = false só se o arquivo não vazio não for um objeto JSON válido
// (quem chama não deve sobrescrever nesse caso).
QJsonObject readSettings(const QString &path, bool *ok = nullptr);

}
