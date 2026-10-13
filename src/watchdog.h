#pragma once

// Modo "tamashi.exe --watchdog <pid>": espera o shell terminar (normalmente,
// por crash ou kill) e desfaz o que ele deixou marcado no QSettings: barra
// de tarefas escondida, AppBars e bordas de janela alteradas.
int runWatchdog(int argc, char *argv[]);

// Inicia o watchdog vigiando o processo atual.
void spawnWatchdog();
