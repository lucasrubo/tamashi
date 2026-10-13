#pragma once

// Modo "tamashi.exe --watchdog <pid> <autohide> <hwnd...>": espera o shell
// terminar (normalmente, por crash ou kill) e devolve a barra de tarefas.
int runWatchdog(int argc, char *argv[]);
