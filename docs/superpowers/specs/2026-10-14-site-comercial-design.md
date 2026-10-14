# Site comercial do Tamashi — design

Data: 2026-10-14 · Status: aprovado em conversa, aguardando revisão da spec

## Objetivo

Página comercial do Tamashi, publicada na Vercel, que apresenta o app enquanto ele
está em **beta fechado**. Ela:

- mostra o produto em ação, com gravações reais do desktop e animações no estilo da ilha;
- documenta tudo o que o Tamashi faz hoje (recursos + tutorial de atalhos);
- lista as versões com changelog, sempre atualizado;
- coleta e-mails de quem quer entrar no beta/lançamento.

Fora de escopo: download público, contas de usuário, i18n (o site é só em pt-BR),
e fechar o acesso ao instalador no Supabase (veja "Riscos").

## Decisões tomadas

| Tema | Decisão |
|---|---|
| Onde | Pasta `site/` neste repo. Na Vercel, Root Directory = `site`. |
| Changelog | Ao vivo da tabela `releases` do Supabase (ISR de 10 min). |
| Distribuição | Beta fechado: **sem download**, só lista de espera por e-mail. |
| Mídia | Gravação real do desktop (hero/seções) + animações recriadas da ilha (detalhes/atalhos). |

## Stack

- Next.js (App Router) + TypeScript + Tailwind CSS.
- `motion` (Framer Motion) para as animações recriadas.
- `@supabase/supabase-js` só no servidor (Server Components / Server Actions).
- Nenhuma biblioteca de componentes de UI.

## Identidade visual

Vem de `config/tokens.json`, para o site parecer o app:

- fundo `#0e0e12`, texto `#ececf1` / `#8e8e9c`;
- raios de 22–25 px, a ilha recolhida com proporção 200×34 e a expandida com 760×420;
- acento nas cores dos temas da Tama-chan (vermelho `#f5837a`, azul `#76c9f9`, roxo
  `#a07df2`, verde `#88e7c0`, branco `#d6dae3`), com troca de tema na página; **tema padrão: branco**;
- molas das animações equivalentes ao `anim.spring` do app (spring 3.5, damping 0.3, mass 1);
- ícone de `assets/icon/*` e imagens da Tama-chan de `assets/alma/*`, copiados para `site/public/`.
- **A Tama-chan não aparece na ilha**: por padrão a dock não tem mais mascote. Ela aparece só numa seção "Em breve" da landing, que anuncia o passo a passo guiado e o chat com IA (os dois chegam depois).

Selo **"Beta fechado · lançamento em breve"** no hero da landing e no rodapé (decisão do usuário: não repetir no menu nem no topo das páginas).

## Páginas

### `/`: landing
1. Hero: título, subtítulo, selo de beta, vídeo do take 1 em loop e CTA da lista de espera.
2. Faixa de recursos: 4–6 cartões, cada um com vídeo curto ou animação e link para `/recursos`.
3. Bloco "como é usar": animação recriada da ilha abrindo, recolhendo e trocando de aba.
4. "Em breve": a Tama-chan como guia do passo a passo e do chat com IA.
5. CTA final da lista de espera, com a última versão e a data (vindas de `releases`) e link para `/versoes`.

### `/recursos`: documentação
Uma seção por recurso, com âncora, título, texto curto e mídia:
ilha (hover, recolher, posição), Apps (fixar, reordenar, janelas abertas, Jump List),
Pesquisa (apps, arquivos, Configurações; digitar abre a Pesquisa), Controles (saída de
som, Bluetooth, redes), Mídia, Bandeja + idioma do teclado, Energia, Calendário,
Config (temas, transparência, abrir só com clique, reiniciar), moldura de tela e
multi-monitor, comportamento em tela cheia, temas de cor, atualização
automática, envio de feedback.

O texto é escrito a partir do código (`qml/*.qml`, `src/*`, `config/shell.json`),
para não documentar o que não existe.

### `/atalhos`: tutorial
Tabela + demonstração animada (tecla pressionada → ilha reagindo) para cada atalho.
Lista inicial, a confirmar no código durante a implementação:

- `Win`: abre a ilha (`hotkeys.winKey = island`)
- `Win` + digitar: vai direto para a Pesquisa
- `Win+Tab`: troca de janelas pela ilha (setas navegam)
- `Ctrl+Alt+Space`: mostra ou esconde a ilha
- `Ctrl+Alt+Shift+T`: pânico (devolve a barra do Windows)
- `Alt`: a ilha sai da frente
- Digitar com a ilha aberta pelo mouse: vai para a Pesquisa
- Clique direito num app: Jump List
- Arrastar ícones: reordenar fixados e janelas
- `Win+K`, `Win+Tab` etc. com um painel aberto: fecham o painel

### `/versoes`: changelog
- Server Component com `select('version, notes, published_at')` e ordem `published_at desc`.
- `export const revalidate = 600`.
- A coluna `url` **nunca** é selecionada.
- Notas vazias aparecem como "Melhorias e correções".
- Se o Supabase falhar, mostra uma mensagem amigável sem quebrar o build (o build não depende da rede).

## Lista de espera

Migration nova `supabase/migrations/20261014020000_waitlist.sql`:

```sql
create table public.waitlist (
  id bigint generated always as identity primary key,
  email text not null unique check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  source text not null default 'site',
  created_at timestamptz not null default now()
);
alter table public.waitlist enable row level security;
create policy "qualquer um entra na lista de espera"
  on public.waitlist for insert to anon with check (true);
-- sem policy de select: ninguém lê a lista pela chave publicável
```

Form (Client Component) → Server Action:
- normaliza (trim, minúsculas) e valida o e-mail;
- honeypot: um campo oculto preenchido descarta o envio em silêncio;
- insere com a chave publicável;
- erro `23505` (duplicado) responde "Você já está na lista ✔";
- outros erros respondem uma mensagem genérica, com log no servidor.

Ninguém recebe e-mail de confirmação no beta.

## Mídia

### Gravação, com o usuário
- `site/media-src/record.ps1 -Take <nome> -Seconds <n>`: `ffmpeg -f gdigrab -framerate 60`
  do monitor principal, com contagem de 3 s e saída sem perda em `site/media-src/raw/` (no `.gitignore`).
- Cada take é anunciado no chat → gravado → conferido → refeito se precisar.
- Antes da sessão: fechar notificações e abas, esconder o que for pessoal.
  Nomes de redes e dispositivos recebem blur na edição, se o usuário preferir.

Roteiro inicial:

| # | Take | Duração |
|---|---|---|
| 1 | Desktop em repouso → hover → ilha abre (hero) | 6 s |
| 2 | Win → digita "spotify" → Pesquisa → abre | 6 s |
| 3 | Apps: arrastar para reordenar e fixar | 6 s |
| 4 | Clique direito → Jump List | 4 s |
| 5 | Controles: saída de som, Bluetooth, redes | 7 s |
| 6 | Cartão de mídia tocando | 5 s |
| 7 | Bandeja e idioma do teclado | 4 s |
| 8 | Config: temas de cor e transparência | 7 s |
| 9 | Win+Tab pela ilha | 5 s |
| 10 | Alt → a ilha sai da frente | 4 s |

### Edição, reproduzível
`site/media-src/edit.ps1` lê `site/media-src/takes.json`, com o corte, a região de zoom
e o blur de cada take, e gera:
- zoom animado (crop/scale com easing), do desktop inteiro até a região da ilha;
- `site/public/media/<take>.webm` (VP9) + `.mp4` (H.264) + `.jpg` (poster);
- 1280–1600 px, 30 fps, sem áudio, até ~1,5 MB por take.

Os cantos arredondados e a sombra ficam no CSS (`<video autoplay muted loop playsinline>`),
com `preload="none"` e IntersectionObserver fora do hero.

### Animações recriadas
Componentes React que imitam a ilha (recolhida ↔ expandida, troca de abas, tecla
pressionada), usados na landing e em `/atalhos`. Respeitam `prefers-reduced-motion`.

## Estrutura de arquivos

```
site/
  app/            layout.tsx, page.tsx, recursos/, atalhos/, versoes/, actions.ts
  components/     Island*, Keycap, Video, WaitlistForm, BetaBadge, ThemePicker
  lib/            supabase.ts (cliente servidor), tokens.ts
  public/         media/, alma/, icon
  media-src/      record.ps1, edit.ps1, takes.json, raw/ (ignorado)
supabase/migrations/20261014020000_waitlist.sql
```

## Configuração e deploy

- `site/.env.local` (fora do git) e variáveis na Vercel: `SUPABASE_URL`,
  `SUPABASE_PUBLISHABLE_KEY` (as mesmas públicas que o app usa).
- O usuário conecta o repo na Vercel com Root Directory = `site`.
- A migration da `waitlist` é aplicada no projeto Supabase existente.

## Verificação

- `npm run build` e `tsc --noEmit` limpos.
- No navegador: as 4 páginas renderizam; o form insere de fato; o duplicado mostra
  a mensagem certa; o honeypot descarta.
- O HTML de `/versoes` não contém `storage/v1/object` (a `url` não vaza).
- Layout em 375 px sem rolagem horizontal; `prefers-reduced-motion` respeitado.
- Peso dos vídeos dentro da meta.

## Ordem de execução

1. Scaffold do `site/`, tokens e layout com o selo de beta.
2. Páginas com texto real e animações recriadas; placeholders de vídeo.
3. `/versoes` lendo `releases`.
4. Migration da `waitlist` + form.
5. Scripts de gravação e edição; sessão de gravação com o usuário.
6. Edição dos takes e troca dos placeholders.
7. Verificação final; o usuário faz o deploy na Vercel.

## Riscos

- **Beta fechado não é fechado de verdade:** `releases` é legível com a chave
  publicável (embutida no app) e o bucket `updates` é público. O site não expõe a
  URL, mas quem tiver a chave chega no instalador. Isso é aceito para o beta;
  fechar exigiria URLs assinadas (outro trabalho).
- **Spam na lista de espera:** mitigado com honeypot, validação e `unique`. Se
  virar problema, entra rate limit ou Turnstile depois.
- **Gravações dependem de sessão ao vivo** com o usuário; até lá o site funciona
  com as animações recriadas e posters.
