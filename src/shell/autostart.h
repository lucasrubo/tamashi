#pragma once

// Iniciar com o Windows por uma tarefa agendada de logon do próprio usuário
// (não precisa de administrador). Ao contrário da chave Run, a tarefa não
// espera o atraso que o Windows aplica aos apps de inicialização, então a
// barra de tarefas some antes de dar tempo de piscar.
//
// A mesma tarefa serve ao modo administrador (Config > Sistema): com
// privilégio máximo ela sobe o Tamashi elevado sem perguntar nada (criar ou
// mudar a tarefa assim é que pede administrador, uma vez). Sem início com o
// Windows, ela fica sem gatilho e só serve para isso.
namespace autostart {

struct Task {
    bool exists = false;
    bool logon = false; // sobe no login
    bool admin = false; // sobe elevado
    bool sameExe = false; // abre este mesmo exe (não o de outra instalação)
};

Task query();
bool isEnabled();
// Liga ou desliga o login mantendo o nível que a tarefa já tem.
bool setEnabled(bool on);
// Cria (ou troca) a tarefa; admin = true só funciona num processo elevado.
bool write(bool logon, bool admin);
bool remove();
// Roda a tarefa agora (o Tamashi sobe no nível dela).
bool run();

} // namespace autostart
