# Login no app (parte 4 de 4)

## Decisões

| Tema | Decisão |
|------|---------|
| Conta | Obrigatória. Sem entrar, a ilha aberta mostra só o painel de entrar. |
| Fila do beta | Logado e na `fila`: a ilha mostra a posição e trava; só `liberado` usa o Tamashi. |
| Como entrar | Igual ao Claude: o app abre o site, a pessoa entra lá e o navegador devolve com `tamashi://entrar?codigo=...`. |
| Segurança | PKCE: o app manda só o hash (desafio) de um segredo; o código do site vale 5 min, uma vez, e só troca com o segredo. O app recebe um token próprio (32 bytes), guardado com DPAPI; o banco tem só o hash. |
| Perfil | `app_eu(token)` ao abrir o Tamashi (e ao entrar). A foto é baixada só quando a URL muda, guardada redonda em `%APPDATA%/Tamashi/avatar.png`. Offline, vale o perfil guardado. |
| Onde aparece | Aba Energia: foto, @username, e-mail, "Minha conta" e "Sair da conta". |
| Dispositivo | `devices.user_id` liga o dispositivo à conta na troca do código. |
| Feedback | Logado, vai por `app_feedback(token, ...)` com `user_id`. |

## Fluxo

1. Entrar (ilha): o app gera o segredo, guarda (vale 15 min, sobrevive a fechar o app) e abre `https://tamashi.rubo.tec.br/app/conectar?desafio=<base64url(sha256(segredo))>`.
2. `/app/conectar` exige login (proxy → `/entrar?voltar=...`; o callback volta para lá mesmo no primeiro acesso). Logado, chama `app_login_criar(desafio)` e abre `tamashi://entrar?codigo=...` sozinho, com botão para abrir de novo.
3. `tamashi://` está registrado em HKCU (instalador e o próprio app a cada subida). Com o Tamashi aberto, a cópia nova entrega a URL por `WM_COPYDATA` (`kLoginMessage`) e sai; fechado, ele sobe e entra.
4. O app chama `app_login_trocar(codigo, segredo, dispositivo)` e recebe o token; depois `app_eu`.
5. Token revogado ou conta excluída: `app_eu` não devolve linha e o app volta para "Entrar". Sair da conta chama `app_sair`.

## Banco

- `app_login_codigos (codigo_hash, user_id, desafio, created_at, usado_em)` e `app_sessoes (token_hash, user_id, device_id, created_at, last_seen, revogada_em)`, com RLS e sem acesso direto.
- Funções `security definer`: `app_login_criar` (authenticated), `app_login_trocar`, `app_eu`, `app_sair`, `app_feedback` (anon).
- Testes em `supabase/tests/app_login.sql`.

## Fora do escopo

- Lista de dispositivos da conta no site (e sair de um dispositivo pelo site).
- Coluna "Dispositivos" do admin contando `devices.user_id`.
