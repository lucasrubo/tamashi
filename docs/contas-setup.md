# Contas no site: configuração

Passo a passo manual para o login do Tamashi funcionar. Projeto Supabase: `jubhajgdwgkaogaoxoxf`.

## 1. URLs do site (Supabase)

Authentication › URL Configuration:

- **Site URL:** o domínio de produção.
- **Redirect URLs:** liste todas as origens em uso, porque o login precisa voltar para a mesma origem em que começou. Use padrões com `/**`: o site sempre acrescenta uma query ao callback (`?voltar=...&convite=...`), e uma URL exata não casaria:
  - `https://<domínio>/**`
  - `http://localhost:3000/**`
  - `http://localhost:3460/**`
  - Previews da Vercel, se usar: `https://*-<slug-do-time>.vercel.app/**`. O slug é o do seu time (ou conta pessoal) na Vercel, o mesmo que aparece no fim das URLs de preview (`tamashi-git-branch-<slug>.vercel.app`).

O perfil e o lugar na fila só são criados quando a pessoa clica no link do e-mail (ou entra por Google/Discord). Pedir o link para um e-mail não ocupa nada.

Antes de abrir ao público, ative o CAPTCHA (Cloudflare Turnstile) em Authentication › Attack Protection, para que ninguém dispare cadastros e links mágicos em massa. O formulário do site vai precisar mandar o token do CAPTCHA quando isso for ligado.

## 2. Google

1. Google Cloud › APIs e serviços › Credenciais › Criar credenciais › ID do cliente OAuth, tipo **Aplicativo da Web**.
2. Origem JavaScript autorizada: o domínio do site.
3. URI de redirecionamento autorizado: `https://jubhajgdwgkaogaoxoxf.supabase.co/auth/v1/callback`.
4. Cole o ID e o segredo em Supabase › Authentication › Providers › Google e ative.

## 3. Discord

1. Discord Developer Portal › New Application › OAuth2.
2. Em Redirects, adicione `https://jubhajgdwgkaogaoxoxf.supabase.co/auth/v1/callback`.
3. Cole o Client ID e o Client Secret em Supabase › Authentication › Providers › Discord e ative.

## 4. Modelos de e-mail

Os modelos prontos, com a cara do site (fundo escuro, a Tama-chan e o botão claro), estão em `supabase/templates/`. Em Authentication › Email Templates, abra cada um, cole o arquivo inteiro no corpo (aba Source) e use o assunto indicado:

| Modelo no Supabase | Arquivo | Assunto |
|---|---|---|
| **Magic Link** | `supabase/templates/magic-link.html` | `Seu link para entrar no Tamashi` |
| **Confirm signup** | `supabase/templates/confirm-signup.html` | `Confirme seu cadastro no Tamashi` |

O link aponta para o callback do site com o hash do token (`{{ .RedirectTo }}&token_hash={{ .TokenHash }}&type=email`, ou `type=signup` no cadastro). Assim ele funciona mesmo quando aberto em outro navegador ou aparelho. É `&` (e não `?`) porque `RedirectTo` já traz `?voltar=...`.

A imagem da Tama vem de `{{ .SiteURL }}/icon.png`, então o `Site URL` do passo 1 precisa ser o domínio de produção.

## 5. SMTP próprio

O SMTP padrão do Supabase envia poucos e-mails por hora. Antes de abrir para o público, configure um SMTP próprio (ex.: Resend) em Authentication › SMTP Settings.

## 6. Vercel

Adicione a variável de ambiente `SUPABASE_SECRET_KEY` (só no servidor; usada para excluir conta).

## 7. Primeiro admin

Depois do primeiro login, no SQL Editor:

```sql
update public.profiles set role = 'admin' where username = '<seu username>';
```

## 8. Liberar alguém no beta

Pelo painel admin: em `/admin/usuarios`, filtre por **Na fila** e clique em **Liberar** (o botão pede um segundo clique para confirmar). A pessoa liberada ganha 3 convites e a liberação fica registrada em "Últimas ações".

Sem o painel, ainda dá para liberar por SQL (esse caminho não grava o registro):

```sql
update public.profiles set beta = 'liberado' where username = '<username>';
```

## 9. Rodar os testes SQL

No SQL Editor do Supabase, rode os quatro arquivos de `supabase/tests/` (`contas_perfis.sql`, `contas_convites.sql`, `contas_avatars.sql`, `admin.sql`). Cada um termina com `<nome> ok`. Eles escrevem em `auth.users` dentro de uma transação que é desfeita no final, então não deixam dados.

## 10. Painel admin

Só quem tem `role = 'admin'` (passo 7) vê o painel; para qualquer outro, logado ou não, `/admin` responde 404. O link **Painel admin** aparece no topo de `/conta` para o admin.

- **Visão geral** (`/admin`): números do dia, 7 e 30 dias; gráficos de cadastros e ativos (30 dias), crashes por dia (90 dias) e pizzas de feedback; últimas ações dos admins.
- **Crescimento**: cadastros e ativos por dia, semana, mês ou ano.
- **Crashes**: crashes por dia e agrupados por local, exceção e versão; cada grupo abre as últimas 20 ocorrências com a pilha e o final do log.
- **Feedback**: pizzas por tipo (bug, ideia) e por status.
- **Usuários**: busca por username ou e-mail, filtro da fila e o botão de liberar.

O que saber ao ler os números:

- **Ativos** conta só dispositivos que enviam diagnóstico (o `device_seen` do app), um por dia. O histórico de uso começa no dia em que a migração do painel foi aplicada; antes disso os gráficos mostram zero.
- **Crashes** ficam guardados 90 dias; depois somem do painel.
- Todos os dias e semanas são no fuso de São Paulo, com a semana começando na segunda.
- Todo dado vem de funções `admin_*` no banco, que recusam quem não é admin; o site nunca usa a chave secreta para isso.

Para conferir o banco, rode `supabase/tests/admin.sql` no SQL Editor (passo 9); ele termina com `admin ok`.
