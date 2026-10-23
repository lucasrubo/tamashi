#pragma once

#include <QImage>
#include <QString>
#include <QtGlobal>

#include <windows.h>

// Utilidades de janela compartilhadas pela lista de apps e pelo provedor de ícones.
namespace appwin {

// Janela "de app": visível, sem ser ferramenta/dona/oculta pelo DWM, com título, de outro processo
// e que não é a área de trabalho.
bool isAppWindow(HWND hwnd);

// Id do processo dono da janela.
quint32 processId(HWND hwnd);

// Executável dono da janela. Para apps da Store (ApplicationFrameHost),
// devolve o do processo real dentro do quadro.
QString exePath(HWND hwnd);

// Nome amigável do executável (FileDescription), ou o nome do arquivo.
QString friendlyName(const QString &exe);

// AppUserModelID da janela, quando o app define um.
QString appUserModelId(HWND hwnd);

// Ícone em alta resolução; tenta AUMID, depois o exe, depois WM_GETICON.
// Precisa de COM inicializado na thread que chama.
QImage icon(HWND hwnd, int size);

// Ícone de um item de shell:AppsFolder (AUMID ou caminho do atalho).
QImage appsFolderIcon(const QString &parsingName, int size);

// Ícone do tipo de um arquivo (o mesmo do Explorer).
QImage fileIcon(const QString &path, int size);

// Nome da tela do Qt (QScreen::name) que mostra o monitor, ou "" se nenhuma.
QString screenName(HMONITOR monitor);

} // namespace appwin
