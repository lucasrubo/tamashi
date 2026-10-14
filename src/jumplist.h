#pragma once

#include <QList>
#include <QString>

// Jump List de um app (o menu do clique direito na barra do Windows): as
// listas que o próprio app publica, como "Recentes" do VS Code ou "Tarefas"
// do Spotify. O Windows guarda em
// %APPDATA%\Microsoft\Windows\Recent\CustomDestinations, um arquivo por app,
// sem API para ler; o arquivo é reconhecido pelo executável dos atalhos.
namespace jumplist {

struct Item {
    QString category; // nome da lista ("Recentes", "Tarefas"...)
    QString title;
    QString target;   // executável ou item a abrir
    QString args;
    QString workingDir;
};

// Precisa de COM inicializado na thread que chama.
QList<Item> forExe(const QString &exePath);

// Abre um item da lista como o Windows faria.
bool open(const Item &item);

} // namespace jumplist
