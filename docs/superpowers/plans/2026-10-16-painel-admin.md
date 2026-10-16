# Painel admin (parte 3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Painel `/admin` no site, só para o admin: visão geral, crescimento (cadastros e uso por dia/semana/mês/ano), crashes agrupados, pizzas de feedback e lista de usuários com liberar no beta.

**Architecture:** Todo dado sai de funções `admin_*` no Postgres (`security definer`) que recusam quem não é admin com `42501`; o site chama por `rpc` com a sessão do usuário (nunca a chave secreta). Um layout de servidor em `site/app/admin/` confere `is_admin()` e devolve 404 para qualquer outro. Uso diário passa a ser registrado em `device_days` pelo `device_seen` que o app já chama.

**Tech Stack:** Next.js 16.4 (App Router), React 19.3, Tailwind v4, `@supabase/ssr`, Supabase Postgres, Recharts (nova dependência), vitest 5.

**Spec:** `docs/superpowers/specs/2026-10-16-painel-admin-design.md`

## Global Constraints

- Site em `site/`; `npm test`, `npm run typecheck`, `npm run lint`, `npm run build` rodados de `site/`. Ler o guia em `site/node_modules/next/dist/docs/` antes de usar uma API do Next; `params`/`searchParams` são `Promise`.
- Toda função `admin_*`: `security definer`, `set search_path = ''`, primeira instrução `perform public.admin_exigir();` (que levanta `raise exception 'proibido' using errcode = '42501'` se `not public.is_admin()`), `revoke execute ... from public, anon`, `grant execute ... to authenticated`.
- Fuso de todo agrupamento: `America/Sao_Paulo`; semana começa na segunda (`date_trunc('week', ...)`).
- Ativo num período = dispositivo distinto com linha em `device_days` no período.
- Crashes: no máximo 90 dias; grupo = mesma `location`, `exception` e `app_version`.
- `device_days` guardado 1830 dias (constante numa função `public.dias_historico_uso()`).
- Páginas `/admin`: dinâmicas, `robots: { index: false }`, sem cache; `/admin` no `disallow` do `robots.txt`. Não admin (ou deslogado) recebe `notFound()`.
- Pilha, log e textos vindos do banco só como texto; nunca `dangerouslySetInnerHTML`.
- Liberar: segundo clique para confirmar; cada liberação grava em `public.admin_log`.
- Textos da interface em português do Brasil, no tom do site.
- Migrações: arquivo em `supabase/migrations/` e `apply_migration` pelo MCP do Supabase. SQL que escreve em `auth.users` é recusado automaticamente para agentes: os testes `supabase/tests/*.sql` são rodados pelo dono no SQL Editor; agentes verificam por SQL só de leitura.
- Commits em português, sem linha de co-autor. Branch `feat/contas`.

## Review Focus

- Período sem nenhum dado (dia sem cadastro, semana sem uso) tem que aparecer como 0, não sumir do gráfico: teste em `admin.sql` da Task 2 (`admin_serie` devolve linhas contínuas com zeros).
- Busca de usuário com `%`, `_` ou aspas não pode virar curinga nem quebrar: teste em `admin.sql` da Task 3 (`admin_usuarios('a%b', ...)` não casa `axb`).
- `p_dias`, `p_limite` e janelas fora da faixa (0, negativo, 10 anos) têm que ser limitados, não aceitos nem erro 500: testes nas Tasks 2 e 3.
- Liberar uma conta já liberada não pode dar convites de novo nem duplicar registro: teste `ja_liberado` na Task 3.
- Admin sem nenhum dado ainda (banco novo) tem que ver telas com zeros e mensagens de vazio, não erro: verificação no navegador nas Tasks 6 a 9.

---

### Task 1: Histórico de uso e registro de ações

**Files:**
- Create: `supabase/migrations/20261016040000_admin_base.sql`
- Create: `supabase/tests/admin.sql` (primeira parte; as Tasks 2 e 3 acrescentam blocos)

**Interfaces:**
- Consumes: `public.is_admin()`, `public.device_seen(uuid, text, text)`, `public.limpar_diagnostico()` (migrações existentes).
- Produces:
  - tabela `public.device_days (device_id uuid, dia date, primary key (device_id, dia))`, RLS ligado, sem políticas, `revoke all` de anon/authenticated
  - `public.device_seen` reescrita com a mesma assinatura: além do upsert em `devices`, `insert into public.device_days values (p_id, (now() at time zone 'America/Sao_Paulo')::date) on conflict do nothing`
  - `public.dias_historico_uso() returns int` (1830, `immutable`)
  - `public.limpar_diagnostico()` reescrita: mantém os três deletes e apaga `device_days` com `dia < current_date - public.dias_historico_uso()`
  - tabela `public.admin_log (id bigint identity pk, created_at timestamptz default now(), admin uuid references profiles on delete set null, acao text not null, alvo uuid references profiles on delete set null, detalhes jsonb not null default '{}')`, RLS sem políticas, `revoke all` de anon/authenticated
  - `public.admin_exigir() returns void` (`security definer`, `search_path = ''`): levanta `42501 'proibido'` se não for admin; `revoke` de public/anon, `grant` a authenticated

- [ ] **Step 1: Teste**

`supabase/tests/admin.sql`, dentro de `begin; ... rollback;`, terminando em `select 'admin ok' as resultado;`. Primeiro bloco:
- `device_seen('00000000-0000-0000-0000-00000000f001', '0.1.16', 'Windows 11')` duas vezes → `count(*)` em `device_days` para esse id = 1 e `dia` = data de hoje em São Paulo.
- como `authenticated` com `request.jwt.claims` de um usuário comum (inserido em `auth.users` com `email_confirmed_at = now()`): `perform public.admin_exigir()` levanta `42501` (pegar com `exception when insufficient_privilege`); `select` direto em `device_days` e `admin_log` dá `insufficient_privilege`.
- mesmo usuário com `role = 'admin'` (update feito como postgres antes do `set local role`): `admin_exigir()` passa.
- Usar `is distinct from` nas comparações.

- [ ] **Step 2: RED só leitura**

Run: MCP `execute_sql` com `select to_regclass('public.device_days'), to_regprocedure('public.admin_exigir()')`.
Expected: dois `null`.

- [ ] **Step 3: Migração**

Escrever a migração com os itens de Produces (comentários em português no estilo das migrações existentes) e aplicar com MCP `apply_migration` (`name: "admin_base"`).

- [ ] **Step 4: Verificar só leitura**

Run: MCP `execute_sql`: `to_regclass` das duas tabelas, `to_regprocedure` das funções, `has_function_privilege('anon','public.admin_exigir()','execute')` = false, `has_function_privilege('anon','public.device_seen(uuid,text,text)','execute')` = true. MCP `get_advisors` (security): nada novo além de `rls_enabled_no_policy` em `device_days`/`admin_log` (intencional; dizer no comentário da migração).

- [ ] **Step 5: Commit**

```bash
git add supabase/migrations/20261016040000_admin_base.sql supabase/tests/admin.sql
git commit -m "feat(admin): histórico de uso por dia, registro de ações e checagem de admin"
```

---

### Task 2: Funções de métricas

**Files:**
- Create: `supabase/migrations/20261016041000_admin_metricas.sql`
- Modify: `supabase/tests/admin.sql` (novo bloco antes do `select 'admin ok'`)

**Interfaces:**
- Consumes: `admin_exigir()`, `device_days` (Task 1); `profiles`, `waitlist`, `devices`, `crashes`, `feedback`.
- Produces (todas seguindo a regra das funções `admin_*` dos Global Constraints):
  - `admin_resumo() returns table (cadastros_hoje bigint, cadastros_7d bigint, cadastros_30d bigint, cadastros_365d bigint, cadastros_total bigint, ativos_hoje bigint, ativos_7d bigint, ativos_30d bigint, dispositivos_total bigint, crashes_24h bigint, crashes_7d bigint, feedback_novos bigint, fila bigint, liberados bigint, uso_desde date)` — uma linha; `fila` = perfis em `fila` + linhas de `waitlist` com `user_id` nulo; `uso_desde` = `min(dia)` de `device_days` (nulo se vazio)
  - `admin_serie(p_metrica text, p_grao text, p_de date, p_ate date) returns table (periodo date, valor bigint)` — `p_metrica` em `cadastros|ativos|crashes`, `p_grao` em `dia|semana|mes|ano` (outro valor → `raise exception` com errcode `22023`); `p_de` limitado a `p_ate - 5 anos`; uma linha por período de `generate_series` do início truncado de `p_de` até `p_ate`, com 0 onde não há dado; `ativos` conta `device_id` distintos por período
  - `admin_crash_grupos(p_dias int) returns table (location text, exception text, app_version text, total bigint, dispositivos bigint, primeiro timestamptz, ultimo timestamptz)` — `p_dias` limitado a 1..90; ordenado por `ultimo desc`
  - `admin_crash_detalhe(p_location text, p_exception text, p_versao text, p_limite int) returns table (created_at timestamptz, os_version text, exit_code text, uptime_s int, stack text, log_tail text)` — `p_limite` limitado a 1..20; mais recentes primeiro
  - `admin_feedback_resumo() returns table (dimensao text, valor text, total bigint)` — `dimensao` em `tipo` (`kind`) e `status`

- [ ] **Step 1: Teste**

Acrescentar a `admin.sql`, como admin (mesmo usuário da Task 1): inserir 2 perfis de teste com `created_at` em dias diferentes, `device_days` em 3 dias, 3 crashes do mesmo grupo e 1 de outro, 2 feedbacks `bug`/`novo` e 1 `ideia`/`resolvido`. Afirmar:
- `admin_serie('cadastros','dia', current_date - 6, current_date)` tem exatamente 7 linhas, soma igual ao número de perfis criados no período, e linhas de dias vazios com `valor = 0`
- `admin_serie('ativos','semana', ...)` conta um dispositivo uma vez mesmo com 3 dias na mesma semana
- `admin_serie('x','dia', ...)` levanta `22023`; `admin_serie('cadastros','dia', current_date - 3650, current_date)` não devolve mais de 5×366+1 linhas
- `admin_crash_grupos(9999)` funciona como 90; o grupo de 3 tem `total = 3`
- `admin_crash_detalhe(..., 999)` devolve no máximo 20
- `admin_feedback_resumo()` tem `('tipo','bug',2)` e `('status','resolvido',1)`
- como usuário comum: cada uma das cinco funções levanta `42501`

- [ ] **Step 2: RED só leitura**

Run: `select to_regprocedure('public.admin_resumo()')`. Expected: `null`.

- [ ] **Step 3: Migração** com as cinco funções; aplicar (`name: "admin_metricas"`).

- [ ] **Step 4: Verificar só leitura** — `to_regprocedure` de cada uma; `has_function_privilege('anon', ..., 'execute')` = false para todas; como postgres (sem sessão) `select * from admin_resumo()` levanta `42501` (porque `auth.uid()` é nulo); advisors sem novidade além de "security definer executável por authenticated" (intencional).

- [ ] **Step 5: Commit**

```bash
git add supabase/migrations/20261016041000_admin_metricas.sql supabase/tests/admin.sql
git commit -m "feat(admin): resumo, séries, crashes agrupados e resumo de feedback"
```

---

### Task 3: Usuários, liberar e últimas ações

**Files:**
- Create: `supabase/migrations/20261016042000_admin_usuarios.sql`
- Modify: `supabase/tests/admin.sql`

**Interfaces:**
- Consumes: `admin_exigir()`, `admin_log` (Task 1); `profiles` com trigger `profiles_liberar` (dá os convites); `auth.users`, `auth.identities`.
- Produces:
  - `admin_usuarios(p_busca text, p_filtro text, p_limite int, p_offset int) returns table (id uuid, username text, email text, avatar_url text, beta text, liberado_em timestamptz, convites int, created_at timestamptz, provedores text[], total bigint)` — busca `ilike` em username ou e-mail com `%`, `_` e `\` escapados no termo; `p_filtro` em `todos|fila|liberado` (outro → `22023`); `p_limite` 1..100; `p_offset` ≥ 0; `total` = total filtrado (window `count(*) over ()`); ordenado por `created_at desc`
  - `admin_liberar(p_user uuid) returns text` — `ok` ou `ja_liberado` (ou `inexistente`); no `ok`, `update profiles set beta = 'liberado'` e `insert into admin_log (admin, acao, alvo) values (auth.uid(), 'liberar', p_user)`
  - `admin_log_recente(p_limite int) returns table (created_at timestamptz, admin_username text, acao text, alvo_username text)` — `p_limite` 1..50

- [ ] **Step 1: Teste** — acrescentar a `admin.sql`, como admin:
  - `admin_liberar(<perfil em fila>)` = `ok`, perfil fica `liberado` com `convites = convites_ao_liberar()`, `admin_log` ganha uma linha `liberar`
  - segunda chamada = `ja_liberado`, convites e `admin_log` não mudam
  - `admin_liberar(gen_random_uuid())` = `inexistente`
  - com um perfil `axb` e outro `a%b`: `admin_usuarios('a%b','todos',50,0)` devolve só `a%b`
  - `admin_usuarios(null,'fila',999,-5)` funciona (limite 100, offset 0); filtro `'x'` levanta `22023`
  - `admin_log_recente(10)` traz o username do admin e do alvo
  - como usuário comum: as três levantam `42501`

- [ ] **Step 2: RED só leitura** — `to_regprocedure('public.admin_liberar(uuid)')` = `null`.
- [ ] **Step 3: Migração** e aplicar (`name: "admin_usuarios"`). Se `apply_migration` for recusado por ler `auth.*`, parar e reportar `NEEDS_CONTEXT` com o caminho do arquivo (o dono aplica no SQL Editor).
- [ ] **Step 4: Verificar só leitura** — como na Task 2.
- [ ] **Step 5: Commit**

```bash
git add supabase/migrations/20261016042000_admin_usuarios.sql supabase/tests/admin.sql
git commit -m "feat(admin): lista de usuários, liberar no beta com registro e últimas ações"
```

---

### Task 4: Regras puras do painel

**Files:**
- Create: `site/lib/admin/periodos.ts`, `site/lib/admin/periodos.test.ts`

**Interfaces:**
- Produces:
  - `type Grao = 'dia' | 'semana' | 'mes' | 'ano'`
  - `GRAOS: readonly Grao[]`
  - `isGrao(s: string | undefined): s is Grao`
  - `janelaPadrao(grao: Grao, hoje: Date): { de: string; ate: string }` (datas `YYYY-MM-DD`)
  - `rotuloPeriodo(periodo: string, grao: Grao): string`
  - `type Ponto = { periodo: string; cadastros: number; ativos: number }`
  - `juntarSeries(cadastros: { periodo: string; valor: number }[], ativos: { periodo: string; valor: number }[]): Ponto[]`
  - `fatiasPizza(linhas: { dimensao: string; valor: string; total: number }[], dimensao: 'tipo' | 'status'): { nome: string; valor: number }[]` (rótulos em português: bug → Bug, ideia → Ideia, novo → Novo, lido → Lido, em andamento → Em andamento, resolvido → Resolvido, rejeitado → Rejeitado; ordem fixa nessa sequência; fatias com 0 ficam de fora)

- [ ] **Step 1: Testes** (`periodos.test.ts`), com `hoje = new Date('2026-10-16T12:00:00-03:00')`:
  - `janelaPadrao('dia', hoje)` = `{ de: '2026-09-17', ate: '2026-10-16' }` (30 dias contando hoje)
  - `janelaPadrao('semana', hoje).de` = segunda-feira 11 semanas antes da semana atual (`'2026-07-27'`); `'mes'` → `'2025-11-01'`; `'ano'` → `'2022-01-01'`; `ate` sempre `'2026-10-16'`
  - `rotuloPeriodo('2026-10-16','dia')` = `'16 out'`; `('2026-10-12','semana')` = `'sem. 12 out'`; `('2026-10-01','mes')` = `'out 2026'`; `('2026-01-01','ano')` = `'2026'`
  - `juntarSeries` alinha por `periodo` e põe 0 onde uma série não tem o período
  - `fatiasPizza` traduz, ordena e tira zeros
  - `isGrao('mes')` true, `isGrao('hora')` false, `isGrao(undefined)` false
- [ ] **Step 2: RED** — `npx vitest run lib/admin` falha (módulo inexistente).
- [ ] **Step 3: Implementar** em `site/lib/admin/periodos.ts` (datas em São Paulo: formatar com `Intl.DateTimeFormat('pt-BR', { timeZone: 'America/Sao_Paulo' })`; meses abreviados sem ponto).
- [ ] **Step 4: GREEN** — `npx vitest run lib/admin` e `npm test && npm run typecheck && npm run lint`.
- [ ] **Step 5: Commit** — `feat(admin): períodos, rótulos e dados de gráfico do painel`

---

### Task 5: Base do painel e visão geral

**Files:**
- Create: `site/lib/admin/guard.ts`
- Create: `site/app/admin/layout.tsx`, `site/app/admin/page.tsx`
- Create: `site/components/admin/AdminNav.tsx`, `site/components/admin/StatCard.tsx`
- Modify: `site/app/robots.ts` (acrescentar `'/admin'` ao `disallow`)
- Modify: `site/app/conta/page.tsx` (link "Painel admin" para admins)
- Modify: `site/proxy.ts` só se for preciso para `/admin` não ficar em cache (preferir `export const dynamic = 'force-dynamic'` no layout)

**Interfaces:**
- Consumes: `createClient()` (`@/lib/auth/server`); RPCs `is_admin`, `admin_resumo`, `admin_log_recente` (Tasks 1–3).
- Produces:
  - `requireAdmin(): Promise<SupabaseClient>` em `site/lib/admin/guard.ts` (`server-only`): sem usuário ou `rpc('is_admin')` diferente de `true` → `notFound()`
  - `adminRpc<T>(supabase, fn: string, args?: Record<string, unknown>): Promise<T>`: chama `rpc`, lança erro em falha (as páginas mostram um aviso de "não deu para carregar")
  - `<StatCard titulo: string valor: number | string detalhe?: string destaque?: boolean />`
  - `<AdminNav />` (client, marca a aba atual): Visão geral `/admin`, Crescimento `/admin/crescimento`, Crashes `/admin/crashes`, Feedback `/admin/feedback`, Usuários `/admin/usuarios`

- [ ] **Step 1: Layout** — `site/app/admin/layout.tsx` chama `requireAdmin()` antes de renderizar, exporta `metadata = { title: 'Admin', robots: { index: false, follow: false } }` e `dynamic = 'force-dynamic'`; renderiza título "Painel" + `AdminNav` + `children`, largura `max-w-page`.
- [ ] **Step 2: Visão geral** — `site/app/admin/page.tsx`: chama `requireAdmin()` de novo (a página não confia só no layout), lê `admin_resumo` e `admin_log_recente(10)`; grade de `StatCard`: Cadastros (hoje, 7d, 30d, total), Ativos (hoje, 7d, 30d; detalhe "dispositivos que enviam diagnóstico" e "desde <uso_desde>" ou "histórico começa hoje"), Crashes 24h e 7d (`destaque` se > 0), Feedback novos, Na fila, Liberados, Dispositivos; lista "Últimas ações" ("@admin liberou @alvo", data) ou "Nenhuma ação ainda."
- [ ] **Step 3: Conta e robots** — em `/conta`, se `rpc('is_admin')` for `true`, um link "Painel admin" no topo; `robots.ts` com `/admin` no `disallow`.
- [ ] **Step 4: Verificar** — `npm test && npm run typecheck && npm run lint && npm run build` (o build lista `/admin` como `ƒ` e mantém `/`, `/recursos`, `/atalhos` como `○`). No navegador (`preview_start` `site-dev`): deslogado, `/admin` dá 404. Logado como admin a visão geral fica para o dono confirmar (dizer no relatório).
- [ ] **Step 5: Commit** — `feat(admin): base do painel com checagem de admin e visão geral`

---

### Task 6: Crescimento

**Files:**
- Modify: `site/package.json` (Recharts)
- Create: `site/app/admin/crescimento/page.tsx`, `site/components/admin/GraficoCrescimento.tsx`, `site/components/admin/SeletorGrao.tsx`

**Interfaces:**
- Consumes: `requireAdmin`, `adminRpc` (Task 5); `isGrao`, `janelaPadrao`, `juntarSeries`, `rotuloPeriodo`, `GRAOS`, `Ponto` (Task 4); RPC `admin_serie`.
- Produces: `<GraficoCrescimento pontos: Ponto[] grao: Grao />` (client, Recharts)

- [ ] **Step 1:** `npm install recharts` em `site/`; confirmar que instala sem erro de peer com React 19 (se der, escolher a versão mais nova que aceite React 19 e anotar no relatório).
- [ ] **Step 2:** página lê `searchParams.grao` (padrão `dia` se `!isGrao`), calcula `janelaPadrao(grao, new Date())`, chama `admin_serie` para `cadastros` e `ativos`, junta com `juntarSeries`. `SeletorGrao` = quatro links (`?grao=dia` etc.) com o atual marcado. Gráfico de barras para cadastros e linha para ativos, eixo X com `rotuloPeriodo`, cores do tema (`var(--color-accent)` e `var(--color-muted)`), tooltip escuro, `ResponsiveContainer` de 320 px de altura. Abaixo, aviso "Uso contado desde <uso_desde>" vindo de `admin_resumo` quando o histórico é mais curto que a janela.
- [ ] **Step 3: Verificar** — `npm test && npm run typecheck && npm run lint && npm run build`; no navegador deslogado `/admin/crescimento` dá 404.
- [ ] **Step 4: Commit** — `feat(admin): crescimento de cadastros e uso por dia, semana, mês e ano`

---

### Task 7: Crashes

**Files:**
- Create: `site/app/admin/crashes/page.tsx`, `site/app/admin/crashes/grupo/page.tsx`, `site/components/admin/GraficoCrashes.tsx`

**Interfaces:**
- Consumes: `requireAdmin`, `adminRpc`, `rotuloPeriodo`; RPCs `admin_serie('crashes','dia', hoje-89, hoje)`, `admin_crash_grupos(90)`, `admin_crash_detalhe`.
- Produces: rota de detalhe `/admin/crashes/grupo?location=&exception=&versao=` (valores na query, codificados)

- [ ] **Step 1:** `/admin/crashes`: gráfico de barras de crashes por dia (90 dias; "Crashes ficam guardados 90 dias."), tabela de grupos (local, exceção, versão, total, dispositivos, primeiro, último) com cada linha levando ao detalhe; vazio → "Nenhum crash nos últimos 90 dias."
- [ ] **Step 2:** `/admin/crashes/grupo`: cabeçalho com o grupo; para cada ocorrência (até 20): data, Windows, código de saída, tempo ligado (em minutos/horas), e dois blocos `<pre>` roláveis (`max-h-80 overflow-auto`, `whitespace-pre`) com a pilha e o final do log, como texto. Grupo sem ocorrências → "Esse grupo não tem mais crashes guardados."
- [ ] **Step 3: Verificar** — suíte + build; deslogado → 404 nas duas rotas.
- [ ] **Step 4: Commit** — `feat(admin): crashes agrupados com pilha e log`

---

### Task 8: Feedback

**Files:**
- Create: `site/app/admin/feedback/page.tsx`, `site/components/admin/Pizza.tsx`

**Interfaces:**
- Consumes: `requireAdmin`, `adminRpc`, `fatiasPizza`; RPC `admin_feedback_resumo`.
- Produces: `<Pizza titulo: string fatias: { nome: string; valor: number }[] />` (client, Recharts `PieChart`, legenda com número e porcentagem)

- [ ] **Step 1:** página com total de feedbacks e duas pizzas lado a lado (empilhadas no celular): "Por tipo" e "Por status"; paleta de 7 tons derivada do tema (sem cores aleatórias), a mesma cor sempre para o mesmo status. Sem feedback → "Nenhum feedback ainda."
- [ ] **Step 2: Verificar** — suíte + build; deslogado → 404.
- [ ] **Step 3: Commit** — `feat(admin): pizzas de feedback por tipo e status`

---

### Task 9: Usuários e liberar

**Files:**
- Create: `site/app/admin/usuarios/page.tsx`, `site/app/admin/actions.ts`, `site/components/admin/LiberarButton.tsx`

**Interfaces:**
- Consumes: `requireAdmin`, `adminRpc`; `ProviderIcon` (`@/components/auth/ProviderIcon`), `isProvider`; RPCs `admin_usuarios`, `admin_liberar`.
- Produces:
  - `liberarUsuario(userId: string): Promise<{ ok: boolean; message: string }>` em `site/app/admin/actions.ts` (`'use server'`): chama `requireAdmin()` primeiro; valida que `userId` é um UUID; `admin_liberar`; `revalidatePath('/admin/usuarios')` e `revalidatePath('/admin')`; mensagens: `ok` → "Liberado.", `ja_liberado` → "Já estava liberado.", `inexistente` → "Usuário não encontrado.", erro → "Não deu para liberar agora."
  - `<LiberarButton userId: string />` (client): primeiro clique vira "Confirmar" por 4 s; segundo clique chama `liberarUsuario`; mostra a mensagem

- [ ] **Step 1:** página com formulário GET (`busca`, `filtro` = todos/fila/liberado, `pagina`), 50 por página, contagem "N usuários"; tabela (rolagem lateral no celular) com foto (`<img>` com `referrerPolicy="no-referrer"` e o comentário de eslint usado no site), username, e-mail, cadastro, provedores (ícones `ProviderIcon` para google/discord, "e-mail" para email), beta (`Na fila` / `Liberado em <data>`), convites, dispositivos `—` com `title="Disponível quando o app tiver login (parte 4)"`, e `LiberarButton` só para quem está na fila. Paginação anterior/próxima preservando busca e filtro.
- [ ] **Step 2: Verificar** — suíte + build; deslogado → 404; a server action chamada sem ser admin (testar chamando `liberarUsuario` num teste unitário com `requireAdmin` mockado para lançar) não chama `admin_liberar`.
- [ ] **Step 3: Commit** — `feat(admin): lista de usuários e liberar no beta`

---

### Task 10: Documentação e verificação final

**Files:**
- Modify: `docs/contas-setup.md` (seção "Painel admin")

- [ ] **Step 1:** seção curta: como virar admin (o `update` que já existe), onde fica o painel (`/admin`, link em `/conta`), o que cada aba mostra, que uso conta só dispositivos que enviam diagnóstico e começa no dia da migração, que crashes ficam 90 dias, e que o dono roda `supabase/tests/admin.sql` no SQL Editor (termina em `admin ok`).
- [ ] **Step 2:** `npm test && npm run typecheck && npm run lint && npm run build`; MCP `get_advisors` (security) sem itens novos além dos intencionais; listar no relatório o que o dono precisa verificar logado.
- [ ] **Step 3: Commit** — `docs(admin): como usar o painel`
