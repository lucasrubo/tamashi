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

## 4. Modelo do e-mail do link mágico

O link precisa apontar para o callback do site com o hash do token. Assim ele funciona mesmo quando aberto em outro navegador ou aparelho.

Em Authentication › Email Templates › **Magic Link**:

- **Assunto:** `Seu link para entrar no Tamashi`
- **Corpo:**

```html
<h2>Entrar no Tamashi</h2>
<p>Clique no link abaixo para entrar. Ele vale por pouco tempo e só pode ser usado uma vez.</p>
<p><a href="{{ .RedirectTo }}&token_hash={{ .TokenHash }}&type=email">Entrar no Tamashi</a></p>
<p>Se você não pediu este e-mail, pode ignorá-lo.</p>
```

Use `&` (e não `?`) antes de `token_hash`, porque `RedirectTo` já traz `?voltar=...`.

Faça o mesmo em **Confirm signup**, com `type=signup` no lugar de `type=email`:

```html
<a href="{{ .RedirectTo }}&token_hash={{ .TokenHash }}&type=signup">Confirmar e entrar</a>
```

(Assunto sugerido: `Confirme seu cadastro no Tamashi`.)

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

Até existir o painel admin (parte 3), liberar é um `update`. A pessoa liberada ganha 3 convites:

```sql
update public.profiles set beta = 'liberado' where username = '<username>';
```

## 9. Rodar os testes SQL

No SQL Editor do Supabase, rode os três arquivos de `supabase/tests/` (`contas_perfis.sql`, `contas_convites.sql`, `contas_avatars.sql`). Cada um termina com `<nome> ok`. Eles escrevem em `auth.users` dentro de uma transação que é desfeita no final, então não deixam dados.
