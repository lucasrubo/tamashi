#pragma once

// Modo "tamashi.exe --watchdog <pid>": espera o shell terminar (normalmente,
// por crash ou kill) e desfaz o que ele deixou marcado no QSettings: barra
// de tarefas escondida, AppBars e bordas de janela alteradas.
int runWatchdog(int argc, char *argv[]);

// Inicia o watchdog vigiando o processo atual. restore=false: só o relatório
// de crash, sem devolver barra e bordas (teste de crash).
void spawnWatchdog(bool restore = true);
