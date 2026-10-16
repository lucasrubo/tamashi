# Painel admin (parte 3 de 4)

## Por quê

O dono do Tamashi acompanha o beta pelo Supabase, abrindo tabela por tabela. Ele quer um painel no site para, depois de um release ou numa manhã qualquer, ver de relance se o app está caindo, quantas pessoas estão chegando e usando, o que estão pedindo, e liberar gente no beta sem SQL.

Partes anteriores: contas no site (parte 1, `2026-10-16-contas-design.md`), com `profiles.role = 'admin'` e `public.is_admin()`. A parte 2 (feedback com autor) e a parte 4 (login no app) vêm depois.

## O que o dono pediu

- Dashboard de **crashes**.
- **Sínteses diárias, semanais, mensais e anuais** de quem se cadastrou e de quem está usando.
- **Gráficos de pizza** dos feedbacks enviados.
- **Lista de usuários**, com quantos dispositivos cada um tem, e **liberar acesso ao beta** por ali.
- **Camadas de segurança** para "não dar merda".
- Pode usar uma biblioteca de gráficos.

## Metas

1. Uma visão geral que responde em segundos: está caindo? está crescendo? tem feedback novo? quantos esperam na fila?
2. Séries no tempo de cadastros e uso, com granularidade dia, semana, mês e ano.
3. Crashes agrupados (o mesmo erro na mesma versão é um grupo), com detalhe da pilha e do log.
4. Pizzas de feedback por tipo e por status.
5. Lista de usuários com busca e filtro, e liberar no beta com confirmação e registro.

## Fora do escopo (agora)

- Verificação em duas etapas (o dono dispensou).
- Marcar crash como resolvido, moderar feedback (mudar status, publicar no mural) e editar usuário além de liberar: continuam pelo Supabase.
- Dispositivos por usuário de verdade: o app ainda não sabe de quem é cada dispositivo (parte 4). Até lá a coluna mostra "—" e o painel mostra o total de dispositivos.
- Vários admins, papéis e convites de admin.

## Anti-metas (seria um fracasso mesmo funcionando)

- Alguém que não é admin ver qualquer dado do painel, ou sequer saber que ele existe.
- Uma ação de admin sem rastro de quem fez e quando.
- O painel deixar o site público mais lento ou tornar páginas estáticas dinâmicas.
- Conteúdo de log ou crash executar algo na página.

## Segurança (decidido com o dono)

Camadas independentes; cada uma segura sozinha se outra falhar.

1. **Site:** `/admin` e tudo abaixo dele conferem no servidor, a cada página e a cada server action, que há sessão e que `is_admin()` é verdadeiro no banco. Se não for (inclusive deslogado), a resposta é **404** (`notFound()`), sem tela de "acesso negado" e sem redirecionar para o login.
2. **Banco:** todo dado do painel sai de funções `admin_*` (`security definer`, `search_path = ''`) que começam com `if not public.is_admin() then raise exception 'proibido' using errcode = '42501'; end if;`. Execução só para `authenticated`; revogada de `public` e `anon`. O painel não usa a chave secreta.
3. **Registro:** toda ação que muda algo grava em `public.admin_log (id, created_at, admin uuid, acao text, alvo uuid, detalhes jsonb)`. A tabela não é legível nem gravável direto por ninguém além das funções. O painel mostra as últimas ações.
4. **Sem vazamento:** páginas `/admin` dinâmicas com `Cache-Control: no-store`, `robots: { index: false }` e `/admin` no `disallow` do `robots.txt`. Pilha, log e mensagens são renderizados só como texto (nada de `dangerouslySetInnerHTML`).
5. **Confirmação:** liberar no beta pede um segundo clique ("Liberar" → "Confirmar"), como o desligar da ilha.

## Dados

### Histórico de uso (novo)

Hoje `devices.last_seen` guarda só o último sinal de vida (o app manda `device_seen` um minuto depois de abrir e depois periodicamente), então não existe histórico de "quem usou em tal dia".

- Nova tabela `public.device_days (device_id uuid, dia date, primary key (device_id, dia))`, sem acesso direto (RLS sem políticas).
- `public.device_seen` passa a também inserir `(p_id, dia de hoje em America/Sao_Paulo)` com `on conflict do nothing`. A assinatura não muda, então o app não precisa de atualização.
- **Ativo** num período = dispositivo com pelo menos um dia em `device_days` no período. Semana, mês e ano contam dispositivos distintos, não a soma dos dias.
- O histórico começa no dia em que esta migração entrar; antes disso a série de uso fica vazia, e o painel diz isso ("histórico de uso a partir de <data>").
- `limpar_diagnostico()` passa a apagar `device_days` com mais de 5 anos (1830 dias, num valor fácil de mudar), para a visão anual de 5 anos caber. A tabela é pequena: uma linha por dispositivo por dia de uso.
- Quem desligou o envio de relatórios no app (Config › Sistema) pode não mandar `device_seen`; o painel diz que os números de uso são "dispositivos que enviam diagnóstico".

### Cadastros

- Cadastro = linha em `public.profiles` (`created_at`), que só nasce com o e-mail confirmado.
- Lista de espera sem conta = linhas de `public.waitlist` com `user_id` nulo (contadas à parte na visão geral).

### Crashes

- `public.crashes` guarda 90 dias (limpeza diária). O painel mostra até 90 dias e diz isso.
- **Grupo** = mesma `location`, mesma `exception` e mesma `app_version`.

### Fuso

Todo agrupamento por dia, semana, mês e ano é em `America/Sao_Paulo`. Semana começa na segunda.

## Funções do banco (todas com a checagem de admin da seção Segurança)

| Função | Devolve |
|---|---|
| `admin_resumo()` | um registro: cadastros hoje/7d/30d/365d e total; ativos hoje/7d/30d; dispositivos total; crashes 24h/7d; feedback novos (status `novo`); fila (perfis em `fila` + e-mails sem conta); liberados; data de início do histórico de uso |
| `admin_serie(p_metrica text, p_grao text, p_de date, p_ate date)` | linhas `(periodo date, valor bigint)`; `p_metrica` em (`cadastros`, `ativos`, `crashes`), `p_grao` em (`dia`, `semana`, `mes`, `ano`); períodos sem dado vêm com 0; intervalo máximo de 5 anos |
| `admin_crash_grupos(p_dias int)` | `(location, exception, app_version, total, dispositivos, primeiro, ultimo)` ordenado por `ultimo` desc; `p_dias` entre 1 e 90 |
| `admin_crash_detalhe(p_location text, p_exception text, p_versao text, p_limite int)` | os crashes mais recentes do grupo (até 20): `created_at`, `os_version`, `exit_code`, `uptime_s`, `stack`, `log_tail` |
| `admin_feedback_resumo()` | `(dimensao, valor, total)` com `dimensao` em (`tipo`, `status`) |
| `admin_usuarios(p_busca text, p_filtro text, p_limite int, p_offset int)` | `(id, username, email, avatar_url, beta, liberado_em, convites, created_at, provedores text[], total bigint)`; busca por username ou e-mail (ilike, sem diferenciar maiúsculas); `p_filtro` em (`todos`, `fila`, `liberado`); limite até 100 |
| `admin_liberar(p_user uuid)` | `ok` ou `ja_liberado`; muda `beta` para `liberado` (o trigger existente dá os convites) e grava em `admin_log` (`acao = 'liberar'`) |
| `admin_log_recente(p_limite int)` | últimas ações: `created_at`, username do admin, `acao`, username do alvo |

O e-mail e os provedores saem de `auth.users` / `auth.identities` só dentro de `admin_usuarios`.

## Telas (site)

Rotas em `site/app/admin/`, dentro de um layout que faz a checagem da Segurança 1 e mostra uma navegação própria: **Visão geral · Crescimento · Crashes · Feedback · Usuários**. Funciona no celular (cards empilhados, tabelas com rolagem lateral).

- **Visão geral (`/admin`)**: cards com os números de `admin_resumo` (cadastros e ativos com variação, crashes 24h e 7d em destaque se houver, feedback novos, fila e liberados) e a lista das últimas ações do admin.
- **Crescimento (`/admin/crescimento`)**: seletor dia / semana / mês / ano e um gráfico de linhas ou barras com cadastros e ativos no mesmo eixo de tempo. Janela padrão: últimos 30 dias (dia), 12 semanas, 12 meses, 5 anos.
- **Crashes (`/admin/crashes`)**: gráfico de crashes por dia (90 dias) e a tabela de grupos; clicar num grupo abre o detalhe com as ocorrências recentes, pilha e final do log em bloco de código rolável.
- **Feedback (`/admin/feedback`)**: duas pizzas (por tipo: bug, ideia; por status: novo, lido, em andamento, resolvido, rejeitado) com legenda e números, e o total.
- **Usuários (`/admin/usuarios`)**: busca, filtro fila/liberado/todos, paginação de 50; cada linha com foto, username, e-mail, data de cadastro, provedores (ícones Google/Discord, e-mail), status no beta, convites e dispositivos ("—" até a parte 4); botão **Liberar** com segundo clique para confirmar. Depois de liberar, a linha atualiza e a ação aparece na visão geral.
- **Acesso a partir do site**: em `/conta`, quem é admin vê um link "Painel admin". Nada no menu público.

Gráficos: biblioteca escolhida pelo construtor (o dono liberou; Recharts é a sugestão), com as cores do tema do site e legível no escuro.

## Testes

- **Banco** (`supabase/tests/admin.sql`, rodado pelo dono no SQL Editor, em transação com rollback): um usuário comum recebe `42501` em toda função `admin_*`; o admin recebe dados coerentes com linhas de teste inseridas (cadastros por dia, `device_days`, crashes de um grupo, feedback por tipo e status); `admin_liberar` libera, dá os convites e grava `admin_log`; segundo `admin_liberar` devolve `ja_liberado`; `device_seen` grava um dia só uma vez.
- **Site**: testes unitários das funções puras (montar janela padrão por grão, formatar período, montar dados da pizza); verificação no navegador com a conta do dono (que é admin): cada tela carrega, liberar uma conta de teste funciona, e uma conta comum (ou deslogado) recebe 404 em `/admin`.
- Build continua com as páginas públicas estáticas.

## Calls do construtor (decisões minhas, não do dono)

- 404 também para deslogado, em vez de mandar para o login.
- Histórico de uso por dia em `device_days`, guardado 5 anos.
- Grupos de crash por local + exceção + versão; sem "resolvido".
- Paginação de 50 usuários; busca por username ou e-mail.
- Recharts como biblioteca de gráficos, se servir no React 19 / Next 16; senão outra equivalente.
- Link para o painel só em `/conta`, para admins.
