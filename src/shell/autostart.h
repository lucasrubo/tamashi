#pragma once

// Iniciar com o Windows por uma tarefa agendada de logon do próprio usuário
// (não precisa de administrador). Ao contrário da chave Run, a tarefa não
// espera o atraso que o Windows aplica aos apps de inicialização, então a
// barra de tarefas some antes de dar tempo de piscar.
namespace autostart {

bool isEnabled();
bool setEnabled(bool on);

} // namespace autostart
