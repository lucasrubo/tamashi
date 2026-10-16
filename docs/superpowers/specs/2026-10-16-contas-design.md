# Contas no site (parte 1 de 4)

## Contexto

Hoje o site só tem uma lista de espera de e-mails (`waitlist`), um mural de feedback com votos por cookie anônimo e as tabelas de diagnóstico que o app envia (`devices`, `crashes`, `device_logs`). Não existe conta de usuário nem admin; o "painel" é o próprio Supabase.

O objetivo é ter contas de usuário no site que mais tarde também valham no app desktop. O trabalho foi dividido em quatro partes, cada uma com spec, plano e implementação próprios:

1. **Contas** (este documento): cadastro e login, perfil, lista de espera com status e convites.
2. **Feedback com conta**: mandar e votar logado, autor (foto e username) no mural.
3. **Painel admin**: dashboard de dispositivos, versões, crashes, logs, moderação de feedback, lista de espera e liberação no beta.
4. **Login no app**: o app desktop entra com a mesma conta e liga o dispositivo ao usuário; só quem está liberado usa o beta.

## Decisões

| Tema | Decisão |
|------|---------|
| Como entrar | Google, Discord e link mágico por e-mail. Sem senha. O mesmo fluxo cria a conta ou entra. |
| Infra de login | Supabase Auth com `@supabase/ssr`: sessão em cookie, lida no servidor do Next. Permissões por RLS no banco. |
| Lista de espera | Criar a conta já coloca a pessoa na fila. Cada conta tem status `fila` ou `liberado`. |
| Convites | Ao ser liberada, a pessoa ganha 3 convites. Quem entra por convite já nasce `liberado`. |
| Perfil | Foto e username. Visíveis para outras pessoas só como autor no mural (parte 2). Sem página pública de perfil. E-mail nunca aparece. |
| Admin | Só o dono, marcado no banco (`role = 'admin'`). |

## Dados (Supabase)

### `profiles`

Uma linha por conta, criada por trigger em `auth.users` no primeiro login.

| Coluna | Tipo | Regra |
|--------|------|-------|
| `id` | uuid, PK, FK `auth.users(id)` on delete cascade | |
| `username` | text, único (sem diferenciar maiúsculas) | 3 a 20 caracteres, `^[a-z0-9_.]+$`, não começa nem termina com `.` |
| `avatar_url` | text | URL da foto do provedor ou do Storage `avatars` |
| `role` | text | `user` (padrão) ou `admin` |
| `beta` | text | `fila` (padrão) ou `liberado` |
| `liberado_em` | timestamptz, nulo | preenchido ao liberar |
| `convites` | int ≥ 0 | saldo de convites que ainda pode criar; padrão 0 |
| `convidado_por` | uuid, nulo, FK `profiles(id)` on delete set null | |
| `created_at` | timestamptz | |

- **Trigger de criação:** sugere o `username` a partir do nome do provedor (`raw_user_meta_data.full_name`, `name` ou `user_name`) ou da parte local do e-mail, normalizado para a regra acima. Se já existir, acrescenta um sufixo numérico. `avatar_url` vem de `raw_user_meta_data.avatar_url` ou `picture`, se houver.
- **Liberar:** um trigger em `profiles`, quando `beta` passa de `fila` para `liberado`, preenche `liberado_em` e soma `CONVITES_AO_LIBERAR` (3) a `convites`. O valor fica numa função SQL (`convites_ao_liberar()`) para mudar sem mexer em código.
- **RLS:** a pessoa lê só a própria linha. `update` só de `username` e `avatar_url`, por privilégio de coluna (`grant update (username, avatar_url)`) mais política `id = auth.uid()`. `role`, `beta`, `liberado_em`, `convites` e `convidado_por` não são graváveis pelo usuário. O admin lê e altera tudo via função `is_admin()` (`security definer`).
- **Leitura pública mínima:** uma view `public_profiles (id, username, avatar_url)` para a parte 2 mostrar autor no mural. A tabela não fica pública.

### `convites`

| Coluna | Tipo | Regra |
|--------|------|-------|
| `codigo` | text, PK | 10 caracteres aleatórios sem ambíguos (sem 0/O, 1/l/I) |
| `dono` | uuid, FK `profiles(id)` on delete cascade | |
| `usado_por` | uuid, nulo, único, FK `profiles(id)` on delete set null | |
| `usado_em` | timestamptz, nulo | |
| `created_at` | timestamptz | |

- **Criar convite:** função `criar_convite()` (`security definer`): exige `beta = 'liberado'` e `convites > 0`, decrementa o saldo e devolve o código, numa transação.
- **Resgatar:** função `resgatar_convite(codigo)` (`security definer`): numa transação, com `for update` na linha do convite, valida que existe, não foi usado e não é do próprio usuário; marca `usado_por`/`usado_em`, põe o usuário como `liberado` e grava `convidado_por`. Devolve `ok`, `invalido`, `usado`, `proprio` ou `ja_liberado` (quem já está liberado não gasta convite).
- **RLS:** o dono lê os próprios convites (inclusive quem usou, via `public_profiles`). Ninguém insere ou altera direto; só pelas funções.

### `waitlist` (já existe)

- Nova coluna `user_id uuid null unique references profiles(id) on delete set null`.
- O trigger de criação de conta faz `insert ... on conflict (email) do update set user_id = excluded.user_id` com `source = 'conta'`: quem já estava na lista mantém o `created_at` e, portanto, o lugar na fila.
- Ao excluir a conta, a linha da `waitlist` é apagada (a pessoa sai da lista).
- **Posição na fila:** função `posicao_na_fila()` (`security definer`) que devolve `(posicao, total)` contando as linhas da `waitlist` cujo dono ainda está em `fila` ou que não têm conta, por `created_at`. O usuário não lê a tabela inteira.
- A política de insert anônimo (`source = 'site'`) continua, mas o site deixa de usá-la (o formulário passa a criar conta).

### Storage `avatars`

- Bucket público para leitura, limite de 2 MB, tipos `image/png`, `image/jpeg`, `image/webp`.
- Escrita (insert, update, delete) só em `avatars/<auth.uid()>/...`.
- O arquivo é `avatars/<uid>/<timestamp>.<ext>`; ao trocar, o anterior é apagado. O nome com timestamp evita cache da foto velha.

## Telas e fluxos (site)

### `/entrar`

- Botões "Continuar com Google" e "Continuar com Discord".
- Campo de e-mail com "Mandar link". Ao enviar, a página mostra "Confira seu e-mail" com o endereço.
- Aceita `?convite=CÓDIGO` e `?voltar=/caminho` (só caminhos internos).
- Logado, redireciona para `/conta`.

### Home

- O formulário "Quero testar" (hero e fim da página) passa a mandar o link mágico para o e-mail digitado, com os botões de Google e Discord abaixo. O honeypot continua.
- Mensagens: "Confira seu e-mail para entrar", e-mail inválido e erro de envio, nos moldes do formulário atual.

### `/convite/[codigo]`

- Página pública: "@fulano te convidou para o beta do Tamashi", com foto do dono (via `public_profiles`) e os botões de entrar. O código segue para o login.
- Código inexistente ou usado: avisa e oferece entrar normalmente na fila.
- Logado e ainda na `fila`: botão "Usar convite", que resgata na hora.

### `/auth/callback`

- Rota que troca o código do provedor ou do link mágico pela sessão (`exchangeCodeForSession`).
- Se o login trouxe um convite (cookie `tamashi_convite`, curto, httpOnly, gravado antes de sair para o provedor), chama `resgatar_convite` e apaga o cookie.
- Redireciona para `voltar` ou, no primeiro acesso, para `/conta?bemvindo=1`.
- Erro ou cancelamento: `/entrar?erro=<motivo>`, com mensagem amigável.

### `/conta` (exige login)

- **Bem-vindo** (`?bemvindo=1`): faixa pedindo para confirmar o username sugerido e a foto.
- **Perfil:** foto com "Trocar foto" (upload pelo servidor, com a sessão da pessoa), username editável com validação ao salvar, e-mail só leitura.
- **Beta:** "Na fila: posição N de M" ou "Liberado em <data>".
- **Convites** (só liberado): lista com link, estado (disponível, ou usado por @fulano em <data>) e botão copiar; "Criar convite" enquanto houver saldo, mostrando o saldo.
- **Sair** e **Excluir conta**. Excluir pede confirmação digitando o username e apaga, pelo servidor com a chave secreta: usuário do Auth (o resto cai em cascata), fotos no Storage, linha da `waitlist`.

### Menu

- Desktop: deslogado, "Entrar na lista" leva para `/entrar`; logado, vira a foto do usuário, que leva para `/conta`.
- Celular: a Tama no centro da dock leva para `/entrar` ou `/conta`.

### Sessão

- `@supabase/ssr` com cliente de servidor (cookies do Next). Todo o login começa no servidor (server actions), então não é preciso expor variáveis `NEXT_PUBLIC_`.
- `proxy.ts` (o middleware do Next 16) renova a sessão em cada requisição e protege `/conta` (sem sessão → `/entrar?voltar=/conta`).
- Páginas públicas continuam estáticas/ISR. O menu descobre o usuário no cliente, por `GET /api/eu` (devolve `{ username, avatar_url }` ou 204 sem sessão, `Cache-Control: no-store`), para não tornar o site todo dinâmico. `/conta`, `/entrar` e `/convite/[codigo]` são renderizadas sob demanda.
- Excluir conta usa `SUPABASE_SECRET_KEY` (só no servidor, variável nova na Vercel).

## Segurança

- RLS em todas as tabelas novas; nenhuma leitura ampla para `anon` ou `authenticated` além de `public_profiles`.
- Funções `security definer` com `search_path` fixo, validando `auth.uid()`.
- `voltar` só aceita caminhos que começam com `/` e não com `//`.
- Upload: tipo e tamanho checados no servidor antes de enviar, e de novo pelas regras do bucket.
- Rodar `get_advisors` (security) após as migrações e corrigir o que aparecer.

## Erros

| Situação | Comportamento |
|----------|---------------|
| Link mágico expirado ou já usado | `/entrar` com "O link expirou. Peça outro." |
| Login cancelado no Google/Discord | `/entrar` sem mensagem de erro |
| Username repetido ou fora da regra | erro no campo, resto do formulário mantido |
| Foto grande demais ou de outro tipo | erro no campo, foto atual mantida |
| Convite inválido/usado no login | entra na fila e `/conta` mostra o aviso do motivo |
| Supabase indisponível | páginas públicas seguem; `/entrar` e `/conta` mostram aviso de tentar depois |
| Limite de e-mails do Supabase | "Muitos pedidos agora. Tenta de novo em alguns minutos." |

## Testes

- **Unitários (vitest):** validação e sugestão de username, montagem do link de convite, sanitização de `voltar`, mapeamento de erros do Auth para mensagens.
- **Banco:** script SQL de verificação rodado contra o projeto após as migrações, simulando dois usuários (`set local role authenticated` + `request.jwt.claims`): um não lê o perfil do outro; não consegue mudar o próprio `beta`, `role` ou `convites`; não cria convite sem saldo; não resgata convite usado nem o próprio; resgate libera e grava `convidado_por`.
- **Navegador:** fluxo completo com link mágico numa conta de teste (cadastro, fila, troca de username e foto, liberar pelo SQL, criar convite, resgatar com outra conta, excluir), no celular e no desktop.

## Configuração manual (dono do projeto)

- **Google:** criar credencial OAuth no Google Cloud (tipo aplicativo web) com a URL de retorno do Supabase (`https://<projeto>.supabase.co/auth/v1/callback`) e colar ID e segredo em Supabase › Authentication › Providers › Google.
- **Discord:** criar aplicativo no Discord Developer Portal com a mesma URL de retorno e colar ID e segredo no provedor Discord do Supabase.
- **URLs do site:** em Authentication › URL Configuration, `Site URL` com o domínio de produção e `Redirect URLs` com `https://<domínio>/auth/callback` e `http://localhost:3000/auth/callback`.
- **E-mail:** o SMTP padrão do Supabase envia poucos e-mails por hora; para produção, configurar um SMTP próprio (ex.: Resend). O modelo do e-mail do link mágico é traduzido para português.
- **Vercel:** nova variável `SUPABASE_SECRET_KEY`.
- **Admin:** `update profiles set role = 'admin' where id = '<seu uid>'` depois do primeiro login.

## Fora do escopo

- Autor no mural e feedback/votos ligados à conta (parte 2).
- Painel admin e liberação pelo site (parte 3); até lá, liberar é um `update` no Supabase.
- Login no app desktop (parte 4).
- Senha, 2FA, troca de e-mail, página pública de perfil.
