# Site comercial do Tamashi — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Site em Next.js (`site/`) que apresenta o Tamashi em beta fechado: landing, recursos, atalhos, changelog ao vivo do Supabase e lista de espera, com vídeos reais editados por `ffmpeg` e animações recriadas da ilha.

**Architecture:** App Router com Server Components. O Supabase é acessado só no servidor, por `fetch` direto no PostgREST, com a chave publicável. O changelog usa ISR de 10 min; a lista de espera usa uma Server Action. A lógica pura (validação de e-mail, mapeamento de releases, geração de filtro do `ffmpeg`) fica em `lib/` e `media-src/` com testes em Vitest. As animações são componentes `motion` que imitam a ilha a partir dos tokens do app.

**Tech Stack:** Next.js (App Router, versão do `create-next-app@latest`), React 19, TypeScript, Tailwind CSS v4, `motion`, Vitest, `tsx`, `ffmpeg` (gdigrab, zoompan, VP9/H.264).

**Spec:** `docs/superpowers/specs/2026-10-14-site-comercial-design.md`

**Desvios da spec, decididos aqui:**
1. Sem `@supabase/supabase-js`. Duas chamadas REST não justificam a dependência, e o `fetch` do Next integra direto com `revalidate`.
2. A edição de vídeo é `media-src/edit.ts` (rodado com `npx tsx`), não `edit.ps1`. Assim a geração do filtro de zoom é testável em Vitest. A gravação continua em `record.ps1`.

## Global Constraints

- Todo o site em **pt-BR**. Sem i18n.
- O código do site fica só em `site/`. A única mudança fora dela é `supabase/migrations/20261014020000_waitlist.sql`. Nada do build C++/Qt muda.
- Selo exato: **"Beta fechado · lançamento em breve"**, no header, no hero e no rodapé.
- **Sem download**: nenhum link para instalador. A coluna `url` de `releases` **nunca** é selecionada.
- O changelog usa `select=version,notes,published_at`, ordem `published_at.desc`, `revalidate = 600`.
- Notas vazias aparecem como **"Melhorias e correções"**.
- Duplicado na lista de espera responde **"Você já está na lista ✔"**.
- Cores: fundo `#0e0e12`; texto `#ececf1` e `#8e8e9c`; acentos vermelho `#f5837a`, azul `#76c9f9`, roxo `#a07df2`, verde `#88e7c0`, branco `#d6dae3`.
- **Tema padrão: branco** (`#d6dae3`): `DEFAULT_THEME`, `data-theme` inicial do `<html>` e `--accent` do `:root`.
- **A Tama-chan não aparece na ilha** (por padrão a dock não tem mais mascote). Ela só aparece na seção "Em breve" da landing: passo a passo guiado e chat com IA.
- Ilha: recolhida 200×34, expandida 760×420, raio 22.
- Variáveis de ambiente: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, só no servidor (sem `NEXT_PUBLIC_`).
- Vídeos: 30 fps, sem áudio, 1280–1600 px de largura, ~1,5 MB por take, WebM (VP9) + MP4 (H.264) + poster `.jpg`.
- `prefers-reduced-motion` desliga as animações em loop.
- Layout em 375 px sem rolagem horizontal.
- Commits sem linha `Co-Authored-By`. Mensagens em pt-BR no padrão do repo (`feat(site): ...`).

## Review Focus

1. **O Supabase fora do ar ou sem env no build.** `/versoes` e o rodapé da landing devem renderizar com uma mensagem amigável, e `next build` não pode falhar. Teste: Task 3, `fetchReleases` retorna `null` em erro de rede ou HTTP e quando as envs faltam.
2. **E-mail com espaços, maiúsculas ou formato inválido.** Deve ser normalizado (trim + minúsculas) antes de gravar, para que `Foo@X.com ` e `foo@x.com` contem como duplicado. Teste: Task 2, `normalizeEmail` e `joinWaitlist` com variações.
3. **Bot preenchendo o honeypot.** Deve receber "sucesso" sem nada gravado. Teste: Task 2, `joinWaitlist` não chama `insert` quando o honeypot vem preenchido.
4. **`notes` com várias linhas ou itens "- ".** Devem virar uma lista legível, não um parágrafo colado. Teste: Task 3, `splitNotes`.
5. **Vídeo ainda não gravado.** A página deve mostrar a animação recriada no lugar, e não um `<video>` quebrado. Teste: Task 4, `mediaFor` retorna `null` para take sem arquivo no manifesto.

---

### Task 1: Scaffold do `site/`, tokens, layout e selo de beta

**Files:**
- Create: `site/` (via `create-next-app`)
- Create: `site/app/globals.css` (sobrescrever), `site/app/layout.tsx` (sobrescrever)
- Create: `site/lib/tokens.ts`, `site/components/BetaBadge.tsx`, `site/components/SiteHeader.tsx`, `site/components/SiteFooter.tsx`, `site/components/ThemePicker.tsx`
- Create: `site/vitest.config.ts`, `site/lib/tokens.test.ts`
- Create: `site/.env.example`
- Copy: `assets/alma/*` → `site/public/alma/`, `assets/icon/tamashi-256.png` → `site/public/icon.png`

**Interfaces:**
- Produces: `THEMES: Record<ThemeName, string>`, `type ThemeName = 'vermelho'|'azul'|'roxo'|'verde'|'branco'`, `ISLAND`, `SPRING` (de `lib/tokens.ts`); `<BetaBadge />`; atributo `data-theme` no `<html>` que define `--accent`.

- [ ] **Step 1: Criar o app**

```bash
cd E:/Projetos26/tamashi
npx create-next-app@latest site --ts --tailwind --eslint --app --no-src-dir --import-alias "@/*" --use-npm --turbopack --yes
cd site
npm i motion
npm i -D vitest tsx
```

Se o `create-next-app` perguntar algo não coberto pelas flags, aceite o padrão. Confira que `site/app/` existe e que o Tailwind instalado é v4 (`"tailwindcss": "^4`).

- [ ] **Step 2: Vitest**

`site/vitest.config.ts`:
```ts
import { defineConfig } from 'vitest/config';
import path from 'node:path';

export default defineConfig({
  test: { include: ['**/*.test.ts'], exclude: ['node_modules', '.next'] },
  resolve: { alias: { '@': path.resolve(__dirname) } },
});
```

Em `site/package.json`, adicionar em `scripts`: `"test": "vitest run"` e `"typecheck": "tsc --noEmit"`.

- [ ] **Step 3: Teste dos tokens (falhando)**

`site/lib/tokens.test.ts`:
```ts
import { describe, it, expect } from 'vitest';
import { THEMES, ISLAND, DEFAULT_THEME } from './tokens';

describe('tokens', () => {
  it('espelha config/tokens.json do app', () => {
    expect(THEMES).toEqual({
      vermelho: '#f5837a', azul: '#76c9f9', roxo: '#a07df2', verde: '#88e7c0', branco: '#d6dae3',
    });
    expect(ISLAND).toEqual({ collapsed: { w: 200, h: 34 }, expanded: { w: 760, h: 420 }, radius: 22 });
    expect(DEFAULT_THEME).toBe('branco');
  });
});
```

Rodar `npm test`. Esperado: FAIL (módulo `./tokens` não existe).

- [ ] **Step 4: `lib/tokens.ts`**

```ts
// Espelho de config/tokens.json do app: o site tem que parecer a ilha de verdade.
export const THEMES = {
  vermelho: '#f5837a',
  azul: '#76c9f9',
  roxo: '#a07df2',
  verde: '#88e7c0',
  branco: '#d6dae3',
} as const;

export type ThemeName = keyof typeof THEMES;
export const DEFAULT_THEME: ThemeName = 'branco';

export const ISLAND = {
  collapsed: { w: 200, h: 34 },
  expanded: { w: 760, h: 420 },
  radius: 22,
} as const;

// SpringAnimation do Qt (spring 3.5, damping 0.3) traduzida a olho para o motion.
export const SPRING = { type: 'spring', stiffness: 260, damping: 24, mass: 1 } as const;
```

Rodar `npm test`. Esperado: PASS.

- [ ] **Step 5: `app/globals.css`** (substitui o gerado)

```css
@import "tailwindcss";

@theme {
  --color-bg: #0e0e12;
  --color-surface: #16161c;
  --color-line: #26262f;
  --color-fg: #ececf1;
  --color-muted: #8e8e9c;
  --color-accent: var(--accent);
  --radius-island: 22px;
  --font-sans: var(--font-geist-sans), system-ui, sans-serif;
}

:root { --accent: #d6dae3; color-scheme: dark; }
:root[data-theme="vermelho"] { --accent: #f5837a; }
:root[data-theme="azul"]     { --accent: #76c9f9; }
:root[data-theme="roxo"]     { --accent: #a07df2; }
:root[data-theme="verde"]    { --accent: #88e7c0; }
:root[data-theme="branco"]   { --accent: #d6dae3; }

html, body { background: var(--color-bg); color: var(--color-fg); }
body { overflow-x: hidden; }

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation-duration: 0.01ms !important; transition-duration: 0.01ms !important; }
}
```

- [ ] **Step 6: Componentes de chrome**

`site/components/BetaBadge.tsx`:
```tsx
export function BetaBadge({ className = '' }: { className?: string }) {
  return (
    <span className={`inline-flex items-center gap-2 rounded-full border border-accent/40 bg-accent/10 px-3 py-1 text-xs font-medium text-accent ${className}`}>
      <span className="size-1.5 animate-pulse rounded-full bg-accent" />
      Beta fechado · lançamento em breve
    </span>
  );
}
```

`site/components/ThemePicker.tsx`:
```tsx
'use client';
import { useEffect, useState } from 'react';
import { THEMES, DEFAULT_THEME, type ThemeName } from '@/lib/tokens';

const KEY = 'tamashi-theme';

export function ThemePicker() {
  const [theme, setTheme] = useState<ThemeName>(DEFAULT_THEME);

  useEffect(() => {
    try {
      const saved = localStorage.getItem(KEY) as ThemeName | null;
      if (saved && saved in THEMES) setTheme(saved);
    } catch {}
  }, []);

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    try { localStorage.setItem(KEY, theme); } catch {}
  }, [theme]);

  return (
    <div className="flex items-center gap-1.5" role="radiogroup" aria-label="Tema de cor">
      {(Object.keys(THEMES) as ThemeName[]).map((name) => (
        <button
          key={name}
          role="radio"
          aria-checked={theme === name}
          aria-label={name}
          onClick={() => setTheme(name)}
          className={`size-4 rounded-full transition-transform ${theme === name ? 'scale-125 ring-2 ring-fg/60' : 'opacity-70 hover:opacity-100'}`}
          style={{ background: THEMES[name] }}
        />
      ))}
    </div>
  );
}
```

`site/components/SiteHeader.tsx`:
```tsx
import Link from 'next/link';
import Image from 'next/image';
import { BetaBadge } from './BetaBadge';
import { ThemePicker } from './ThemePicker';

const NAV = [
  { href: '/recursos', label: 'Recursos' },
  { href: '/atalhos', label: 'Atalhos' },
  { href: '/versoes', label: 'Versões' },
];

export function SiteHeader() {
  return (
    <header className="sticky top-0 z-40 border-b border-line/60 bg-bg/80 backdrop-blur">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3">
        <Link href="/" className="flex items-center gap-2 font-semibold">
          <Image src="/icon.png" alt="" width={24} height={24} />
          Tamashi
        </Link>
        <BetaBadge className="hidden sm:inline-flex" />
        <nav className="ml-auto flex items-center gap-4 text-sm text-muted">
          {NAV.map((n) => (
            <Link key={n.href} href={n.href} className="hover:text-fg">{n.label}</Link>
          ))}
          <Link href="/#lista" className="rounded-full bg-accent px-3 py-1 font-medium text-bg">Entrar na lista</Link>
        </nav>
        <ThemePicker />
      </div>
    </header>
  );
}
```

`site/components/SiteFooter.tsx`:
```tsx
import { BetaBadge } from './BetaBadge';

export function SiteFooter() {
  return (
    <footer className="mt-24 border-t border-line/60">
      <div className="mx-auto flex max-w-6xl flex-col gap-3 px-4 py-8 text-sm text-muted sm:flex-row sm:items-center sm:justify-between">
        <p>Tamashi · uma nova casa para o seu Windows.</p>
        <BetaBadge />
      </div>
    </footer>
  );
}
```

- [ ] **Step 7: `app/layout.tsx`** (substitui o gerado; mantém a fonte Geist que o template importa)

```tsx
import type { Metadata } from 'next';
import { Geist } from 'next/font/google';
import { SiteHeader } from '@/components/SiteHeader';
import { SiteFooter } from '@/components/SiteFooter';
import './globals.css';

const geist = Geist({ variable: '--font-geist-sans', subsets: ['latin'] });

export const metadata: Metadata = {
  title: 'Tamashi · beta fechado',
  description: 'A barra do Windows vira uma ilha viva: apps, pesquisa, controles e mídia. Beta fechado, lançamento em breve.',
  icons: { icon: '/icon.png' },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="pt-BR" data-theme="branco">
      <body className={`${geist.variable} font-sans antialiased`}>
        <SiteHeader />
        <main>{children}</main>
        <SiteFooter />
      </body>
    </html>
  );
}
```

Substituir `site/app/page.tsx` por um stub temporário: `export default function Home() { return <div className="p-8">Tamashi</div>; }`.

- [ ] **Step 8: Assets e env**

```bash
cd E:/Projetos26/tamashi
mkdir -p site/public/alma && cp -r assets/alma/* site/public/alma/ && cp assets/icon/tamashi-256.png site/public/icon.png
```

`site/.env.example`:
```
SUPABASE_URL=https://jubhajgdwgkaogaoxoxf.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_kaGT6RoVKMQs5DCE5_Flgg_xhDaj_Lc
```

Copie para `site/.env.local`; os valores são os públicos de `src/supabase.h`. Confira que `.env*.local` está no `site/.gitignore` gerado.

- [ ] **Step 9: Verificar**

Rodar `npm test && npm run typecheck && npm run build` em `site/`. Esperado: tudo verde.
Rodar `npm run dev`, abrir `http://localhost:3000`, ver o header com o selo e trocar o tema (o botão "Entrar na lista" muda de cor).

- [ ] **Step 10: Commit**

```bash
git add site supabase && git commit -m "feat(site): scaffold Next com tokens do app e selo de beta"
```

---

### Task 2: Lista de espera (migration + Server Action + form)

**Files:**
- Create: `supabase/migrations/20261014020000_waitlist.sql`
- Create: `site/lib/supabase.ts`, `site/lib/waitlist.ts`, `site/lib/waitlist.test.ts`
- Create: `site/app/actions.ts`, `site/components/WaitlistForm.tsx`

**Interfaces:**
- Produces: `supabaseEnv(): {url, key} | null`; `normalizeEmail(raw: string): string | null`; `joinWaitlist(input: {email: string; honeypot: string}, insert: (email: string) => Promise<InsertResult>): Promise<WaitlistState>`; `type WaitlistState = {status: 'idle'|'ok'|'dup'|'invalid'|'error'; message: string}`; `submitWaitlist(prev: WaitlistState, form: FormData): Promise<WaitlistState>`; `<WaitlistForm />`.

- [ ] **Step 1: Migration**

`supabase/migrations/20261014020000_waitlist.sql`:
```sql
-- Lista de espera do site (beta fechado). O site só insere, com a chave
-- publicável; ler a lista exige a chave secreta (painel ou SQL).
create table public.waitlist (
  id bigint generated always as identity primary key,
  email text not null unique
    check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  source text not null default 'site',
  created_at timestamptz not null default now()
);

alter table public.waitlist enable row level security;

create policy "qualquer um entra na lista de espera"
  on public.waitlist for insert
  to anon
  with check (source = 'site');
```

- [ ] **Step 2: Testes (falhando)**

`site/lib/waitlist.test.ts`:
```ts
import { describe, it, expect, vi } from 'vitest';
import { normalizeEmail, joinWaitlist } from './waitlist';

describe('normalizeEmail', () => {
  it('apara e põe em minúsculas', () => {
    expect(normalizeEmail('  Foo@Example.COM ')).toBe('foo@example.com');
  });
  it.each(['', 'foo', 'foo@', '@x.com', 'a b@x.com', 'foo@x', `${'a'.repeat(250)}@x.com`])(
    'rejeita %j', (raw) => expect(normalizeEmail(raw)).toBeNull(),
  );
});

describe('joinWaitlist', () => {
  it('insere o e-mail normalizado', async () => {
    const insert = vi.fn().mockResolvedValue({ ok: true });
    const r = await joinWaitlist({ email: ' Foo@X.com', honeypot: '' }, insert);
    expect(insert).toHaveBeenCalledWith('foo@x.com');
    expect(r.status).toBe('ok');
  });
  it('honeypot preenchido finge sucesso sem gravar', async () => {
    const insert = vi.fn();
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: 'http://spam' }, insert);
    expect(insert).not.toHaveBeenCalled();
    expect(r.status).toBe('ok');
  });
  it('e-mail inválido não chama o banco', async () => {
    const insert = vi.fn();
    const r = await joinWaitlist({ email: 'nope', honeypot: '' }, insert);
    expect(insert).not.toHaveBeenCalled();
    expect(r.status).toBe('invalid');
  });
  it('duplicado responde que já está na lista', async () => {
    const insert = vi.fn().mockResolvedValue({ ok: false, duplicate: true });
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: '' }, insert);
    expect(r).toEqual({ status: 'dup', message: 'Você já está na lista ✔' });
  });
  it('outro erro vira mensagem genérica', async () => {
    const insert = vi.fn().mockRejectedValue(new Error('rede'));
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: '' }, insert);
    expect(r.status).toBe('error');
  });
});
```

Rodar `npm test`. Esperado: FAIL (módulo não existe).

- [ ] **Step 3: `lib/supabase.ts`**

```ts
// Acesso ao Supabase só no servidor, via PostgREST, com a chave publicável
// (a mesma embutida no app). Sem env → null, e quem chama degrada.
export function supabaseEnv(): { url: string; key: string } | null {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_PUBLISHABLE_KEY;
  return url && key ? { url, key } : null;
}

export function restHeaders(key: string): Record<string, string> {
  return { apikey: key, 'Content-Type': 'application/json' };
}
```

- [ ] **Step 4: `lib/waitlist.ts`**

```ts
export type WaitlistStatus = 'idle' | 'ok' | 'dup' | 'invalid' | 'error';
export type WaitlistState = { status: WaitlistStatus; message: string };
export type InsertResult = { ok: true } | { ok: false; duplicate: boolean };

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

export function normalizeEmail(raw: string): string | null {
  const email = raw.trim().toLowerCase();
  return email.length <= 254 && EMAIL.test(email) ? email : null;
}

export async function joinWaitlist(
  input: { email: string; honeypot: string },
  insert: (email: string) => Promise<InsertResult>,
): Promise<WaitlistState> {
  const ok: WaitlistState = { status: 'ok', message: 'Pronto! Te avisamos quando abrir uma vaga.' };
  if (input.honeypot) return ok; // bot: finge que deu certo
  const email = normalizeEmail(input.email);
  if (!email) return { status: 'invalid', message: 'Esse e-mail não parece válido.' };
  try {
    const r = await insert(email);
    if (r.ok) return ok;
    if (r.duplicate) return { status: 'dup', message: 'Você já está na lista ✔' };
  } catch (e) {
    console.error('waitlist insert', e);
  }
  return { status: 'error', message: 'Não deu para salvar agora. Tenta de novo em instantes?' };
}
```

Rodar `npm test`. Esperado: PASS.

- [ ] **Step 5: `app/actions.ts`**

```ts
'use server';
import { joinWaitlist, type InsertResult, type WaitlistState } from '@/lib/waitlist';
import { supabaseEnv, restHeaders } from '@/lib/supabase';

async function insertEmail(email: string): Promise<InsertResult> {
  const env = supabaseEnv();
  if (!env) throw new Error('SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY ausentes');
  const res = await fetch(`${env.url}/rest/v1/waitlist`, {
    method: 'POST',
    headers: { ...restHeaders(env.key), Prefer: 'return=minimal' },
    body: JSON.stringify({ email, source: 'site' }),
    cache: 'no-store',
  });
  if (res.ok) return { ok: true };
  const body = await res.json().catch(() => ({}));
  if (res.status === 409 || body?.code === '23505') return { ok: false, duplicate: true };
  throw new Error(`waitlist ${res.status}: ${JSON.stringify(body)}`);
}

export async function submitWaitlist(_prev: WaitlistState, form: FormData): Promise<WaitlistState> {
  return joinWaitlist(
    { email: String(form.get('email') ?? ''), honeypot: String(form.get('site') ?? '') },
    insertEmail,
  );
}
```

- [ ] **Step 6: `components/WaitlistForm.tsx`**

```tsx
'use client';
import { useActionState } from 'react';
import { submitWaitlist } from '@/app/actions';
import type { WaitlistState } from '@/lib/waitlist';

const initial: WaitlistState = { status: 'idle', message: '' };

export function WaitlistForm() {
  const [state, action, pending] = useActionState(submitWaitlist, initial);
  const done = state.status === 'ok' || state.status === 'dup';

  return (
    <form action={action} className="flex w-full max-w-md flex-col gap-2">
      <div className="flex gap-2 rounded-full border border-line bg-surface p-1.5 focus-within:border-accent/60">
        <input
          type="email" name="email" required placeholder="seu@email.com" autoComplete="email"
          disabled={done} aria-label="E-mail"
          className="min-w-0 flex-1 bg-transparent px-3 text-sm outline-none placeholder:text-muted"
        />
        {/* honeypot: invisível para gente, irresistível para bot */}
        <input type="text" name="site" tabIndex={-1} autoComplete="off" aria-hidden className="hidden" />
        <button
          type="submit" disabled={pending || done}
          className="rounded-full bg-accent px-4 py-2 text-sm font-medium text-bg disabled:opacity-60"
        >
          {pending ? 'Enviando…' : done ? 'Na lista' : 'Quero testar'}
        </button>
      </div>
      <p aria-live="polite" className={`min-h-5 px-3 text-sm ${state.status === 'invalid' || state.status === 'error' ? 'text-red-300' : 'text-muted'}`}>
        {state.message}
      </p>
    </form>
  );
}
```

- [ ] **Step 7: Aplicar a migration** (precisa de OK do usuário: escreve no projeto Supabase de produção)

Pedir confirmação no chat. Com o OK, usar a ferramenta `mcp__supabase__apply_migration` com name `waitlist` e o SQL do Step 1. Conferir com `mcp__supabase__list_tables` que `waitlist` existe com RLS ligada.

- [ ] **Step 8: Verificar**

Colocar `<WaitlistForm />` temporariamente no stub de `app/page.tsx`. Rodar `npm run dev` e, no navegador:
1. Enviar `teste+site1@tamashi.test` → "Pronto!".
2. Enviar `TESTE+site1@tamashi.test ` de novo → "Você já está na lista ✔".
3. Enviar `nope` → o navegador barra (`type=email`). Para testar o servidor, remova o `required` no DevTools e envie `a@b` → "Esse e-mail não parece válido.".

Depois, limpar com `mcp__supabase__execute_sql`: `delete from public.waitlist where email like 'teste+site%@tamashi.test';` (avisar o usuário antes).

Rodar `npm test && npm run typecheck`. Esperado: verde.

- [ ] **Step 9: Commit**

```bash
git add supabase/migrations/20261014020000_waitlist.sql site && git commit -m "feat(site): lista de espera do beta no Supabase"
```

---

### Task 3: Changelog (`/versoes`) lendo `releases`

**Files:**
- Create: `site/lib/releases.ts`, `site/lib/releases.test.ts`
- Create: `site/app/versoes/page.tsx`

**Interfaces:**
- Consumes: `supabaseEnv`, `restHeaders` (Task 2).
- Produces: `type Release = {version: string; notes: string[]; publishedAt: Date}`; `RELEASES_QUERY: string`; `splitNotes(notes: string): string[]`; `toRelease(row: {version: string; notes: string; published_at: string}): Release`; `fetchReleases(fetcher?: typeof fetch): Promise<Release[] | null>`; `formatDate(d: Date): string`.

- [ ] **Step 1: Testes (falhando)**

`site/lib/releases.test.ts`:
```ts
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { RELEASES_QUERY, splitNotes, toRelease, fetchReleases, formatDate } from './releases';

beforeEach(() => {
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

describe('RELEASES_QUERY', () => {
  it('nunca pede a url do instalador', () => {
    expect(RELEASES_QUERY).toBe('select=version,notes,published_at&order=published_at.desc');
    expect(RELEASES_QUERY).not.toMatch(/url|sha256|\*/);
  });
});

describe('splitNotes', () => {
  it('vazio vira o texto padrão', () => {
    expect(splitNotes('')).toEqual(['Melhorias e correções']);
    expect(splitNotes('   \n ')).toEqual(['Melhorias e correções']);
  });
  it('quebra por linha, tira marcadores e linhas vazias', () => {
    expect(splitNotes('- Pesquisa mais rápida\n\n* Ilha em todos os monitores\n• Tema branco')).toEqual([
      'Pesquisa mais rápida', 'Ilha em todos os monitores', 'Tema branco',
    ]);
  });
  it('quebra por "; " quando é uma linha só', () => {
    expect(splitNotes('Win+K abre a Pesquisa; moldura em todos os monitores')).toEqual([
      'Win+K abre a Pesquisa', 'moldura em todos os monitores',
    ]);
  });
});

describe('toRelease / formatDate', () => {
  it('converte a linha do banco', () => {
    const r = toRelease({ version: '0.1.9', notes: 'a', published_at: '2026-10-14T12:00:00Z' });
    expect(r.version).toBe('0.1.9');
    expect(r.notes).toEqual(['a']);
    expect(formatDate(r.publishedAt)).toBe('14 de out. de 2026');
  });
});

describe('fetchReleases', () => {
  it('monta a URL com a query e a chave', async () => {
    const fetcher = vi.fn().mockResolvedValue(new Response(JSON.stringify([
      { version: '0.1.9', notes: '', published_at: '2026-10-14T12:00:00Z' },
    ])));
    const r = await fetchReleases(fetcher);
    expect(fetcher.mock.calls[0][0]).toBe(`https://x.supabase.co/rest/v1/releases?${RELEASES_QUERY}`);
    expect(fetcher.mock.calls[0][1].headers.apikey).toBe('sb_publishable_x');
    expect(r?.[0].version).toBe('0.1.9');
  });
  it('erro HTTP → null', async () => {
    expect(await fetchReleases(vi.fn().mockResolvedValue(new Response('x', { status: 500 })))).toBeNull();
  });
  it('rede caída → null', async () => {
    expect(await fetchReleases(vi.fn().mockRejectedValue(new TypeError('fetch failed')))).toBeNull();
  });
  it('sem env → null sem chamar a rede', async () => {
    delete process.env.SUPABASE_URL;
    const fetcher = vi.fn();
    expect(await fetchReleases(fetcher)).toBeNull();
    expect(fetcher).not.toHaveBeenCalled();
  });
});
```

Rodar `npm test`. Esperado: FAIL.

- [ ] **Step 2: `lib/releases.ts`**

```ts
import { supabaseEnv, restHeaders } from './supabase';

export type Release = { version: string; notes: string[]; publishedAt: Date };
type Row = { version: string; notes: string; published_at: string };

// Só o que o site mostra: a url do instalador nunca sai do banco por aqui.
export const RELEASES_QUERY = 'select=version,notes,published_at&order=published_at.desc';

export function splitNotes(notes: string): string[] {
  const lines = notes.split(/\r?\n/).map((l) => l.replace(/^\s*[-*•]\s*/, '').trim()).filter(Boolean);
  const items = lines.length === 1 ? lines[0].split(/;\s+/).map((s) => s.trim()).filter(Boolean) : lines;
  return items.length ? items : ['Melhorias e correções'];
}

export function toRelease(row: Row): Release {
  return { version: row.version, notes: splitNotes(row.notes ?? ''), publishedAt: new Date(row.published_at) };
}

export function formatDate(d: Date): string {
  return new Intl.DateTimeFormat('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' }).format(d);
}

export async function fetchReleases(fetcher: typeof fetch = fetch): Promise<Release[] | null> {
  const env = supabaseEnv();
  if (!env) return null;
  try {
    const res = await fetcher(`${env.url}/rest/v1/releases?${RELEASES_QUERY}`, {
      headers: restHeaders(env.key),
      next: { revalidate: 600 },
    } as RequestInit);
    if (!res.ok) return null;
    return ((await res.json()) as Row[]).map(toRelease);
  } catch {
    return null;
  }
}
```

Rodar `npm test`. Esperado: PASS. Se o `formatDate` sair diferente de `14 de out. de 2026` por causa do ICU do Node, ajuste a expectativa do teste para a saída real do Node 22 (é formatação, não lógica).

- [ ] **Step 3: `app/versoes/page.tsx`**

```tsx
import type { Metadata } from 'next';
import { fetchReleases, formatDate } from '@/lib/releases';
import { BetaBadge } from '@/components/BetaBadge';

export const revalidate = 600;
export const metadata: Metadata = { title: 'Versões · Tamashi' };

export default async function VersoesPage() {
  const releases = await fetchReleases();

  return (
    <div className="mx-auto max-w-3xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Versões</h1>
      <p className="mt-2 text-muted">Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.</p>

      {releases === null ? (
        <p className="mt-12 rounded-2xl border border-line bg-surface p-6 text-muted">
          Não deu para carregar as versões agora. Volta daqui a pouco.
        </p>
      ) : (
        <ol className="mt-12 space-y-10 border-l border-line pl-6">
          {releases.map((r, i) => (
            <li key={r.version} className="relative">
              <span className={`absolute -left-[31px] top-1.5 size-3 rounded-full ${i === 0 ? 'bg-accent' : 'bg-line'}`} />
              <div className="flex items-baseline gap-3">
                <h2 className="text-xl font-semibold">v{r.version}</h2>
                <time className="text-sm text-muted" dateTime={r.publishedAt.toISOString()}>{formatDate(r.publishedAt)}</time>
                {i === 0 && <span className="rounded-full bg-accent/15 px-2 py-0.5 text-xs text-accent">mais recente</span>}
              </div>
              <ul className="mt-3 list-disc space-y-1 pl-5 text-fg/90">
                {r.notes.map((n) => <li key={n}>{n}</li>)}
              </ul>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
```

- [ ] **Step 4: Verificar**

```bash
npm run build
```
Esperado: `/versoes` aparece como ISR (revalidate 600) no resumo do build.

Com `npm run start` rodando, conferir que a URL do instalador não vaza:
```bash
curl -s http://localhost:3000/versoes | grep -c "storage/v1/object"
```
Esperado: `0`. Em seguida, `curl -s http://localhost:3000/versoes | grep -o "v0\.1\.[0-9]" | head`. Esperado: as versões publicadas.

Testar a degradação: com `SUPABASE_URL=https://invalido.example npm run dev`, `/versoes` mostra "Não deu para carregar…" sem erro 500.

- [ ] **Step 5: Commit**

```bash
git add site && git commit -m "feat(site): changelog ao vivo das releases do Supabase"
```

---

### Task 4: Mídia — manifesto, `<DemoVideo>` e animações recriadas da ilha

**Files:**
- Create: `site/lib/media.ts`, `site/lib/media.test.ts`
- Create: `site/components/DemoVideo.tsx`, `site/components/IslandDemo.tsx`, `site/components/Keycap.tsx`, `site/components/ShortcutDemo.tsx`

**Interfaces:**
- Consumes: `ISLAND`, `SPRING` (Task 1).
- Produces:
  - `type TakeId = 'hero'|'pesquisa'|'apps'|'jumplist'|'controles'|'midia'|'bandeja'|'config'|'wintab'|'alt'`
  - `MEDIA: Record<TakeId, {ready: boolean; alt: string}>`
  - `mediaFor(id: TakeId): {webm: string; mp4: string; poster: string; alt: string} | null`
  - `<DemoVideo take={TakeId} fallback={ReactNode} priority?: boolean />`
  - `type IslandScene = {expanded: boolean; tab?: string; content?: ReactNode}`
  - `<IslandDemo scene={IslandScene} />` e `<IslandLoop scenes={IslandScene[]} intervalMs?: number />`
  - `<Keycap pressed: boolean>{label}</Keycap>`
  - `<ShortcutDemo keys={string[]} result={IslandScene} />`

- [ ] **Step 1: Teste (falhando)**

`site/lib/media.test.ts`:
```ts
import { describe, it, expect } from 'vitest';
import { MEDIA, mediaFor, type TakeId } from './media';

describe('mediaFor', () => {
  it('take pronto → caminhos webm/mp4/poster', () => {
    (MEDIA as Record<TakeId, { ready: boolean; alt: string }>).hero.ready = true;
    expect(mediaFor('hero')).toEqual({
      webm: '/media/hero.webm', mp4: '/media/hero.mp4', poster: '/media/hero.jpg', alt: MEDIA.hero.alt,
    });
  });
  it('take ainda não gravado → null (página usa a animação)', () => {
    (MEDIA as Record<TakeId, { ready: boolean; alt: string }>).alt.ready = false;
    expect(mediaFor('alt')).toBeNull();
  });
  it('tem os 10 takes do roteiro', () => {
    expect(Object.keys(MEDIA)).toHaveLength(10);
  });
});
```

Rodar `npm test`. Esperado: FAIL.

- [ ] **Step 2: `lib/media.ts`**

```ts
// Manifesto dos takes gravados (site/media-src/takes.json gera os arquivos).
// ready=false → a página mostra a animação recriada no lugar do vídeo.
export const MEDIA = {
  hero:      { ready: false, alt: 'Mouse passa no topo da tela e a ilha do Tamashi se abre' },
  pesquisa:  { ready: false, alt: 'Tecla Windows, digitar "spotify" e abrir pela Pesquisa' },
  apps:      { ready: false, alt: 'Arrastando ícones para reordenar e fixar apps' },
  jumplist:  { ready: false, alt: 'Clique direito num app mostra arquivos recentes e tarefas' },
  controles: { ready: false, alt: 'Trocando a saída de som, Bluetooth e redes Wi-Fi' },
  midia:     { ready: false, alt: 'Cartão de mídia com a música tocando' },
  bandeja:   { ready: false, alt: 'Bandeja de ícones e troca de idioma do teclado' },
  config:    { ready: false, alt: 'Trocando o tema de cor e a transparência' },
  wintab:    { ready: false, alt: 'Win+Tab alterna entre janelas pela ilha' },
  alt:       { ready: false, alt: 'Segurar Alt faz a ilha sair da frente' },
};

export type TakeId = keyof typeof MEDIA;

export function mediaFor(id: TakeId) {
  const m = MEDIA[id];
  if (!m.ready) return null;
  return { webm: `/media/${id}.webm`, mp4: `/media/${id}.mp4`, poster: `/media/${id}.jpg`, alt: m.alt };
}
```

Rodar `npm test`. Esperado: PASS.

- [ ] **Step 3: `components/DemoVideo.tsx`**

```tsx
'use client';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { mediaFor, type TakeId } from '@/lib/media';

export function DemoVideo({ take, fallback, priority = false }: { take: TakeId; fallback: ReactNode; priority?: boolean }) {
  const media = mediaFor(take);
  const ref = useRef<HTMLVideoElement>(null);
  const [visible, setVisible] = useState(priority);

  useEffect(() => {
    if (priority || !ref.current) return;
    const io = new IntersectionObserver(([e]) => e.isIntersecting && setVisible(true), { rootMargin: '200px' });
    io.observe(ref.current);
    return () => io.disconnect();
  }, [priority]);

  if (!media) return <>{fallback}</>;

  return (
    <video
      ref={ref}
      className="aspect-video w-full rounded-[22px] border border-line object-cover shadow-2xl shadow-black/60"
      poster={media.poster}
      aria-label={media.alt}
      autoPlay={visible} muted loop playsInline
      preload={priority ? 'auto' : 'none'}
    >
      {visible && <source src={media.webm} type="video/webm" />}
      {visible && <source src={media.mp4} type="video/mp4" />}
    </video>
  );
}
```

- [ ] **Step 4: `components/IslandDemo.tsx`**

Imita a ilha: pílula 200×34 recolhida (só a hora) e painel expandido com abas. Sem mascote. A escala acompanha a largura do container: o painel expandido tem 760 px "lógicos" e encolhe no celular.

```tsx
'use client';
import { useEffect, useState, type ReactNode } from 'react';
import { motion, AnimatePresence, useReducedMotion } from 'motion/react';
import { ISLAND, SPRING } from '@/lib/tokens';

export type IslandScene = { expanded: boolean; tab?: string; content?: ReactNode };

const TABS = ['Apps', 'Pesquisa', 'Controles', 'Bandeja'];

export function IslandDemo({ scene }: { scene: IslandScene }) {
  const { collapsed, expanded, radius } = ISLAND;
  return (
    <div className="flex w-full justify-center">
      <motion.div
        layout
        transition={SPRING}
        className="relative overflow-hidden border border-white/5 bg-[#0e0e12] shadow-2xl shadow-black/70"
        style={{
          borderRadius: radius,
          width: scene.expanded ? `min(100%, ${expanded.w}px)` : collapsed.w,
          height: scene.expanded ? `min(55vw, ${expanded.h}px)` : collapsed.h,
        }}
      >
        <div className="flex h-[34px] items-center gap-2 px-3">
          <span className="text-xs text-muted">12:34</span>
          <AnimatePresence>
            {scene.expanded && (
              <motion.div
                initial={{ opacity: 0, y: -4 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }}
                transition={{ delay: 0.06, duration: 0.16 }}
                className="ml-4 flex gap-1"
              >
                {TABS.map((t) => (
                  <span key={t} className={`rounded-full px-2.5 py-0.5 text-[11px] ${t === scene.tab ? 'bg-accent text-bg' : 'text-muted'}`}>{t}</span>
                ))}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
        <AnimatePresence mode="wait">
          {scene.expanded && (
            <motion.div
              key={scene.tab}
              initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}
              transition={{ delay: 0.1, duration: 0.16 }}
              className="h-[calc(100%-34px)] p-4"
            >
              {scene.content ?? <PlaceholderGrid />}
            </motion.div>
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
}

function PlaceholderGrid() {
  return (
    <div className="grid h-full grid-cols-6 gap-3 sm:grid-cols-8">
      {Array.from({ length: 16 }, (_, i) => (
        <div key={i} className="aspect-square rounded-xl bg-white/[0.04]" style={{ opacity: 1 - i * 0.04 }} />
      ))}
    </div>
  );
}

export function IslandLoop({ scenes, intervalMs = 2200 }: { scenes: IslandScene[]; intervalMs?: number }) {
  const reduced = useReducedMotion();
  const [i, setI] = useState(0);
  useEffect(() => {
    if (reduced) return;
    const t = setInterval(() => setI((n) => (n + 1) % scenes.length), intervalMs);
    return () => clearInterval(t);
  }, [reduced, scenes.length, intervalMs]);
  return <IslandDemo scene={reduced ? scenes.find((s) => s.expanded) ?? scenes[0] : scenes[i]} />;
}
```

A ilha **não** mostra a Tama-chan: por padrão a dock não tem mais a mascote.

- [ ] **Step 5: `components/Keycap.tsx` e `components/ShortcutDemo.tsx`**

```tsx
// Keycap.tsx
export function Keycap({ children, pressed }: { children: React.ReactNode; pressed: boolean }) {
  return (
    <kbd
      className={`inline-flex min-w-9 items-center justify-center rounded-lg border px-2.5 py-1.5 font-sans text-sm transition-all duration-150 ${
        pressed ? 'translate-y-0.5 border-accent bg-accent/20 text-accent shadow-none' : 'border-line bg-surface text-fg shadow-[0_3px_0_0_#26262f]'
      }`}
    >
      {children}
    </kbd>
  );
}
```

```tsx
// ShortcutDemo.tsx
'use client';
import { useEffect, useState } from 'react';
import { useReducedMotion } from 'motion/react';
import { Keycap } from './Keycap';
import { IslandDemo, type IslandScene } from './IslandDemo';

// Ciclo: repouso → teclas apertadas → ilha reage → solta → volta.
export function ShortcutDemo({ keys, result }: { keys: string[]; result: IslandScene }) {
  const reduced = useReducedMotion();
  const [phase, setPhase] = useState<0 | 1 | 2>(reduced ? 2 : 0);

  useEffect(() => {
    if (reduced) return;
    const steps = [900, 500, 2200];
    const t = setTimeout(() => setPhase((p) => ((p + 1) % 3) as 0 | 1 | 2), steps[phase]);
    return () => clearTimeout(t);
  }, [phase, reduced]);

  return (
    <div className="flex flex-col items-center gap-5 rounded-[22px] border border-line bg-surface/50 p-5">
      <div className="flex min-h-[200px] w-full items-start justify-center">
        <IslandDemo scene={phase === 2 ? result : { expanded: false }} />
      </div>
      <div className="flex items-center gap-1.5">
        {keys.map((k, i) => (
          <span key={k} className="flex items-center gap-1.5">
            {i > 0 && <span className="text-muted">+</span>}
            <Keycap pressed={phase === 1}>{k}</Keycap>
          </span>
        ))}
      </div>
    </div>
  );
}
```

- [ ] **Step 6: Verificar**

Colocar no stub de `app/page.tsx`:
```tsx
<IslandLoop scenes={[{ expanded: false }, { expanded: true, tab: 'Apps' }, { expanded: true, tab: 'Pesquisa' }]} />
<ShortcutDemo keys={['Win']} result={{ expanded: true, tab: 'Apps' }} />
<DemoVideo take="hero" fallback={<p>fallback ok</p>} />
```
No navegador, confira que a ilha abre e fecha com mola, que as abas trocam, que a tecla "afunda" e que "fallback ok" aparece. Em 375 px (DevTools), nada passa da largura. Com "Emulate prefers-reduced-motion: reduce", a ilha fica parada e expandida.

Rodar `npm test && npm run typecheck`. Esperado: verde.

- [ ] **Step 7: Commit**

```bash
git add site && git commit -m "feat(site): animações recriadas da ilha e player dos takes"
```

---

### Task 5: Landing (`/`)

**Files:**
- Modify: `site/app/page.tsx` (substitui o stub)
- Create: `site/components/FeatureCard.tsx`

**Interfaces:**
- Consumes: `BetaBadge`, `WaitlistForm`, `DemoVideo`, `IslandLoop`, `IslandDemo`, `fetchReleases`, `formatDate`.
- Produces: âncora `#lista` (usada pelo header).

- [ ] **Step 1: `components/FeatureCard.tsx`**

```tsx
import Link from 'next/link';
import type { ReactNode } from 'react';

export function FeatureCard({ title, text, href, media }: { title: string; text: string; href: string; media: ReactNode }) {
  return (
    <Link href={href} className="group flex flex-col gap-4 rounded-[22px] border border-line bg-surface/40 p-4 transition-colors hover:border-accent/40">
      <div className="overflow-hidden rounded-2xl">{media}</div>
      <div className="px-1">
        <h3 className="font-semibold group-hover:text-accent">{title}</h3>
        <p className="mt-1 text-sm text-muted">{text}</p>
      </div>
    </Link>
  );
}
```

- [ ] **Step 2: `app/page.tsx`**

```tsx
import Link from 'next/link';
import { BetaBadge } from '@/components/BetaBadge';
import { WaitlistForm } from '@/components/WaitlistForm';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandLoop, IslandDemo } from '@/components/IslandDemo';
import { FeatureCard } from '@/components/FeatureCard';
import { fetchReleases, formatDate } from '@/lib/releases';

export const revalidate = 600;

const HERO_SCENES = [
  { expanded: false },
  { expanded: true, tab: 'Apps' },
  { expanded: true, tab: 'Pesquisa' },
  { expanded: true, tab: 'Controles' },
];

const FEATURES = [
  { take: 'pesquisa', tab: 'Pesquisa', title: 'Aperte Win e digite', text: 'A ilha abre direto na Pesquisa: apps, arquivos e Configurações do Windows.', href: '/recursos#pesquisa' },
  { take: 'apps', tab: 'Apps', title: 'Seus apps, do seu jeito', text: 'Fixe, arraste para reordenar e veja as janelas abertas. Clique direito traz a Jump List.', href: '/recursos#apps' },
  { take: 'controles', tab: 'Controles', title: 'Controles na mão', text: 'Saída de som, Bluetooth e Wi-Fi sem abrir as Configurações.', href: '/recursos#controles' },
  { take: 'config', tab: 'Apps', title: 'Do seu jeito', text: 'Cinco temas de cor, transparência ajustável e abrir só com clique.', href: '/recursos#config' },
] as const;

export default async function Home() {
  const latest = (await fetchReleases())?.[0];

  return (
    <>
      <section className="mx-auto flex max-w-6xl flex-col items-center px-4 pt-20 text-center">
        <BetaBadge />
        <h1 className="mt-6 max-w-3xl text-5xl font-semibold tracking-tight sm:text-6xl">
          A barra do Windows virou uma <span className="text-accent">ilha viva</span>.
        </h1>
        <p className="mt-5 max-w-xl text-lg text-muted">
          Tamashi troca a barra de tarefas por uma ilha que abre quando você precisa: apps, pesquisa, controles e mídia, tudo com animação de verdade.
        </p>
        <div id="lista" className="mt-8 flex w-full justify-center scroll-mt-24">
          <WaitlistForm />
        </div>
        <div className="mt-12 w-full">
          <DemoVideo take="hero" priority fallback={<div className="py-10"><IslandLoop scenes={HERO_SCENES} /></div>} />
        </div>
      </section>

      <section className="mx-auto mt-28 max-w-6xl px-4">
        <h2 className="text-3xl font-semibold tracking-tight">Tudo a um gesto de distância</h2>
        <div className="mt-8 grid gap-5 sm:grid-cols-2">
          {FEATURES.map((f) => (
            <FeatureCard
              key={f.title} title={f.title} text={f.text} href={f.href}
              media={<DemoVideo take={f.take} fallback={<div className="flex aspect-video items-center bg-bg p-4"><IslandDemo scene={{ expanded: true, tab: f.tab }} /></div>} />}
            />
          ))}
        </div>
        <p className="mt-6 text-center">
          <Link href="/recursos" className="text-accent hover:underline">Ver todos os recursos →</Link>
        </p>
      </section>

      <section id="em-breve" className="mx-auto mt-28 max-w-6xl scroll-mt-24 px-4">
        <div className="flex flex-col items-center gap-8 rounded-[22px] border border-line bg-surface/40 p-8 md:flex-row">
          <img src="/alma/branco/MASCOTE.png" alt="Tama-chan" className="size-28 shrink-0 object-contain" />
          <div>
            <span className="text-xs font-medium uppercase tracking-wider text-accent">Em breve</span>
            <h2 className="mt-2 text-2xl font-semibold">A Tama-chan vai te guiar</h2>
            <p className="mt-2 text-muted">
              A alma do Tamashi ganha um papel novo: um passo a passo guiado para você conhecer cada canto da ilha, e um chat com IA para tirar dúvidas e fazer as coisas por você.
            </p>
          </div>
        </div>
      </section>

      <section className="mx-auto mt-28 flex max-w-3xl flex-col items-center px-4 text-center">
        <h2 className="text-3xl font-semibold tracking-tight">Quer testar antes de todo mundo?</h2>
        <p className="mt-3 text-muted">O beta é fechado e as vagas abrem aos poucos. Deixe seu e-mail e a gente te chama.</p>
        <div className="mt-6 flex w-full justify-center"><WaitlistForm /></div>
        {latest && (
          <p className="mt-6 text-sm text-muted">
            Última versão: <Link href="/versoes" className="text-fg hover:text-accent">v{latest.version}</Link> · {formatDate(latest.publishedAt)}
          </p>
        )}
      </section>
    </>
  );
}
```

Antes de escrever, rode `ls site/public/alma/branco` e troque `MASCOTE.png` por uma imagem da Tama-chan que exista lá (estática, de corpo inteiro ou rosto). Ela aparece **só** nesta seção "Em breve"; em nenhum outro lugar do site.

- [ ] **Step 3: Verificar**

Rodar `npm run typecheck && npm run build`. Esperado: verde.
No navegador (1440 px e 375 px): a seção "Em breve" mostra a Tama-chan com o passo a passo e o chat de IA; o hero tem o selo, o form, e a ilha animada no lugar do vídeo; os 4 cards mostram a ilha na aba certa; "Entrar na lista" no header rola até o form; a última versão aparece no rodapé da landing.

- [ ] **Step 4: Commit**

```bash
git add site && git commit -m "feat(site): landing com hero, recursos e lista de espera"
```

---

### Task 6: Recursos (`/recursos`)

**Files:**
- Create: `site/content/recursos.ts`, `site/app/recursos/page.tsx`

**Interfaces:**
- Consumes: `DemoVideo`, `IslandDemo`, `TakeId`.
- Produces: âncoras `#ilha #apps #pesquisa #controles #midia #bandeja #energia #calendario #config #moldura #tela-cheia #atualizacao #feedback`.

- [ ] **Step 1: Conferir cada afirmação no código**

Antes de escrever o texto, confirmar no fonte e ajustar a lista do Step 2 se algo divergir:
- `qml/Island.qml` (abas, Calendário no relógio, Energia/Config/Controles nos cantos, idioma do teclado);
- `qml/ConfigTab.qml` (opções: temas, transparência de 2 em 2%, abrir só com clique, reiniciar, feedback);
- `src/shell.cpp` (Win, Win+K, Win+Tab, `Ctrl+Alt+Space`, pânico = fecha o Tamashi);
- `src/taskbar.cpp` (esconde a barra), `src/borders.cpp` (moldura), `src/updater.cpp`, `src/feedback.cpp`.

Use `git log --oneline` como índice do que já existe.

- [ ] **Step 2: `content/recursos.ts`**

```ts
import type { TakeId } from '@/lib/media';

export type Recurso = { id: string; title: string; text: string; bullets: string[]; take?: TakeId; tab?: string };

export const RECURSOS: Recurso[] = [
  { id: 'ilha', title: 'A ilha', take: 'hero', tab: 'Apps',
    text: 'No lugar da barra de tarefas, uma ilha discreta no topo da tela. Passe o mouse ou aperte Win e ela se abre com uma animação de mola.',
    bullets: ['Recolhida mostra só a hora', 'A largura acompanha o conteúdo', 'Fecha sozinha quando o mouse sai', 'Opção de abrir só com clique'] },
  { id: 'apps', title: 'Apps', take: 'apps', tab: 'Apps',
    text: 'Seus apps fixados e as janelas abertas, como na barra do Windows, só que mais bonito.',
    bullets: ['Fixe e desafixe apps', 'Arraste para reordenar fixados e janelas abertas, vendo ao vivo para onde o ícone vai', 'Animação ao abrir, fechar e reordenar', 'Clique direito: Jump List com recentes e tarefas'] },
  { id: 'pesquisa', title: 'Pesquisa', take: 'pesquisa', tab: 'Pesquisa',
    text: 'Aperte Win e comece a digitar: a ilha vai direto para a Pesquisa.',
    bullets: ['Apps, arquivos e páginas de Configurações do Windows', 'Usa o índice do Windows Search, rápido e sem travar', 'Digitar com a ilha aberta pelo mouse também vai para a Pesquisa', 'Win+K abre direto na Pesquisa'] },
  { id: 'controles', title: 'Controles', take: 'controles', tab: 'Controles',
    text: 'O que você abriria nas configurações rápidas, dentro da ilha.',
    bullets: ['Trocar a saída de som', 'Conectar dispositivos Bluetooth', 'Ver e escolher redes Wi-Fi'] },
  { id: 'midia', title: 'Mídia', take: 'midia', tab: 'Apps',
    text: 'Um cartão com o que está tocando, com capa e controles de reproduzir, pausar e pular.',
    bullets: ['Funciona com qualquer player que fale com o Windows (Spotify, navegador…)'] },
  { id: 'bandeja', title: 'Bandeja e teclado', take: 'bandeja', tab: 'Bandeja',
    text: 'Os ícones da bandeja do Windows, empilhados na ilha, e o idioma do teclado ao lado.',
    bullets: ['Clique, clique direito e duplo clique nos ícones', 'Atalhos para a central de notificações e configurações rápidas', 'Clique no idioma para trocar o layout do teclado'] },
  { id: 'energia', title: 'Energia', tab: 'Apps',
    text: 'Desligar, reiniciar, suspender e bloquear num canto da ilha.', bullets: [] },
  { id: 'calendario', title: 'Calendário', tab: 'Apps',
    text: 'Clique na hora para abrir o calendário.', bullets: [] },
  { id: 'config', title: 'Config', take: 'config', tab: 'Apps',
    text: 'Tudo ajustável sem editar arquivo.',
    bullets: ['Tema de cor: branco (padrão), vermelho, azul, roxo ou verde', 'Transparência da ilha e da moldura, de 2 em 2%', 'Abrir só com clique', 'Iniciar com o Windows', 'Reiniciar o Tamashi', 'Ver a versão e procurar atualização'] },
  { id: 'moldura', title: 'Moldura e vários monitores',
    text: 'Uma moldura fina e arredondada contorna a tela, e a ilha aparece em todos os monitores.', bullets: [] },
  { id: 'tela-cheia', title: 'Tela cheia',
    text: 'Jogo ou vídeo em tela cheia esconde a moldura e a ilha e suspende os atalhos. Janela maximizada não conta como tela cheia.', bullets: [] },
  { id: 'atualizacao', title: 'Atualização automática',
    text: 'O Tamashi procura versões novas sozinho e avisa na ilha. Um clique e pronto.', bullets: [] },
  { id: 'feedback', title: 'Feedback',
    text: 'Achou um bug ou teve uma ideia? Mande pela Config e acompanhe o status: novo, lido, em andamento, resolvido ou rejeitado.', bullets: [] },
];
```

Toda afirmação que o Step 1 não confirmar sai da lista. Inventar recurso é o pior erro desta página.

- [ ] **Step 3: `app/recursos/page.tsx`**

```tsx
import type { Metadata } from 'next';
import { RECURSOS } from '@/content/recursos';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandDemo } from '@/components/IslandDemo';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Recursos · Tamashi' };

export default function RecursosPage() {
  return (
    <div className="mx-auto max-w-6xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Recursos</h1>
      <p className="mt-2 max-w-2xl text-muted">Tudo o que o Tamashi faz hoje. Ele está em beta: a lista cresce a cada versão.</p>

      <nav className="mt-8 flex flex-wrap gap-2 text-sm">
        {RECURSOS.map((r) => (
          <a key={r.id} href={`#${r.id}`} className="rounded-full border border-line px-3 py-1 text-muted hover:border-accent/50 hover:text-fg">{r.title}</a>
        ))}
      </nav>

      <div className="mt-16 space-y-24">
        {RECURSOS.map((r, i) => (
          <section key={r.id} id={r.id} className="grid scroll-mt-24 items-center gap-8 md:grid-cols-2">
            <div className={i % 2 ? 'md:order-2' : ''}>
              <h2 className="text-2xl font-semibold">{r.title}</h2>
              <p className="mt-3 text-muted">{r.text}</p>
              {r.bullets.length > 0 && (
                <ul className="mt-4 space-y-1.5 text-sm">
                  {r.bullets.map((b) => <li key={b} className="flex gap-2"><span className="text-accent">•</span>{b}</li>)}
                </ul>
              )}
            </div>
            {(r.take || r.tab) && (
              <div>
                {r.take
                  ? <DemoVideo take={r.take} fallback={<IslandDemo scene={{ expanded: true, tab: r.tab }} />} />
                  : <IslandDemo scene={{ expanded: true, tab: r.tab }} />}
              </div>
            )}
          </section>
        ))}
      </div>
    </div>
  );
}
```

- [ ] **Step 4: Verificar e commitar**

Rodar `npm run typecheck && npm run build`. No navegador, todas as âncoras do nav rolam até a seção certa, e em 375 px as seções empilham sem rolagem horizontal.

```bash
git add site && git commit -m "feat(site): página de recursos"
```

---

### Task 7: Atalhos (`/atalhos`)

**Files:**
- Create: `site/content/atalhos.ts`, `site/app/atalhos/page.tsx`

**Interfaces:**
- Consumes: `ShortcutDemo`, `Keycap`, `IslandScene`.

- [ ] **Step 1: `content/atalhos.ts`**

Conferido em `src/shell.cpp` e `config/shell.json`.

```ts
import type { IslandScene } from '@/components/IslandDemo';

export type Atalho = { keys: string[]; title: string; text: string; result: IslandScene };

export const ATALHOS: Atalho[] = [
  { keys: ['Win'], title: 'Abrir a ilha', text: 'A tecla Windows sozinha abre o Tamashi no lugar do menu Iniciar. Combinações como Win+E e Win+Shift+S continuam do Windows.', result: { expanded: true, tab: 'Apps' } },
  { keys: ['Win', 'digitar'], title: 'Pesquisar', text: 'Aperte Win e já comece a digitar: a ilha vai direto para a Pesquisa.', result: { expanded: true, tab: 'Pesquisa' } },
  { keys: ['Win', 'K'], title: 'Pesquisa direto', text: 'Abre a ilha na Pesquisa. Apertar de novo fecha.', result: { expanded: true, tab: 'Pesquisa' } },
  { keys: ['Win', 'Tab'], title: 'Trocar de janela', text: 'Alterna entre as janelas abertas pela ilha. As setas navegam.', result: { expanded: true, tab: 'Apps' } },
  { keys: ['Ctrl', 'Alt', 'Space'], title: 'Mostrar ou esconder', text: 'Abre ou fecha a ilha de qualquer lugar (fora de apps em tela cheia).', result: { expanded: true, tab: 'Apps' } },
  { keys: ['Alt'], title: 'Sair da frente', text: 'Segurando Alt, a ilha se afasta para você clicar no que está embaixo dela.', result: { expanded: false } },
  { keys: ['Ctrl', 'Alt', 'Shift', 'T'], title: 'Pânico', text: 'Fecha o Tamashi na hora e devolve a barra do Windows. Para quando algo der errado.', result: { expanded: false } },
];

export const GESTOS = [
  { title: 'Clique direito num app', text: 'Abre a Jump List: arquivos recentes e tarefas do app.' },
  { title: 'Arrastar um ícone', text: 'Reordena apps fixados e janelas abertas.' },
  { title: 'Clicar na hora', text: 'Abre o Calendário.' },
  { title: 'Digitar com a ilha aberta', text: 'Mesmo aberta pelo mouse, digitar leva para a Pesquisa.' },
];
```

- [ ] **Step 2: `app/atalhos/page.tsx`**

```tsx
import type { Metadata } from 'next';
import { ATALHOS, GESTOS } from '@/content/atalhos';
import { ShortcutDemo } from '@/components/ShortcutDemo';
import { Keycap } from '@/components/Keycap';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Atalhos · Tamashi' };

export default function AtalhosPage() {
  return (
    <div className="mx-auto max-w-6xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Atalhos</h1>
      <p className="mt-2 max-w-2xl text-muted">O Tamashi foi feito para o teclado. Estes são os atalhos que já funcionam no beta.</p>

      <div className="mt-12 overflow-x-auto rounded-[22px] border border-line">
        <table className="w-full text-left text-sm">
          <tbody>
            {ATALHOS.map((a) => (
              <tr key={a.title} className="border-b border-line last:border-0">
                <td className="whitespace-nowrap p-4">
                  <span className="flex gap-1">{a.keys.map((k) => <Keycap key={k} pressed={false}>{k}</Keycap>)}</span>
                </td>
                <td className="p-4 font-medium">{a.title}</td>
                <td className="p-4 text-muted">{a.text}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="mt-20 grid gap-6 md:grid-cols-2">
        {ATALHOS.map((a) => (
          <div key={a.title}>
            <ShortcutDemo keys={a.keys} result={a.result} />
            <h2 className="mt-3 font-semibold">{a.title}</h2>
            <p className="text-sm text-muted">{a.text}</p>
          </div>
        ))}
      </div>

      <h2 className="mt-20 text-2xl font-semibold">Gestos com o mouse</h2>
      <ul className="mt-6 grid gap-4 sm:grid-cols-2">
        {GESTOS.map((g) => (
          <li key={g.title} className="rounded-2xl border border-line bg-surface/40 p-4">
            <p className="font-medium">{g.title}</p>
            <p className="text-sm text-muted">{g.text}</p>
          </li>
        ))}
      </ul>
    </div>
  );
}
```

- [ ] **Step 3: Verificar e commitar**

Rodar `npm run typecheck && npm run build`. No navegador: as demos ciclam (teclas afundam → ilha reage); a tabela rola na horizontal dentro do próprio container em 375 px, sem rolar a página.

```bash
git add site && git commit -m "feat(site): tutorial de atalhos com demos animadas"
```

---

### Task 8: Pipeline de mídia (gravar + editar com zoom)

**Files:**
- Create: `site/media-src/record.ps1`, `site/media-src/zoom.ts`, `site/media-src/zoom.test.ts`, `site/media-src/edit.ts`, `site/media-src/takes.json`
- Modify: `site/.gitignore` (adicionar `media-src/raw/`)

**Interfaces:**
- Produces: `type Take = {id: TakeId; trim: [number, number]; zoom?: {to: number; cx: number; cy: number; from: number; until: number}; blur?: {x: number; y: number; w: number; h: number}[]}`; `buildFilter(take: Take, src: {w: number; h: number}, outW: number): string`; `ffmpegArgs(take: Take, src: {w: number; h: number}, input: string, outBase: string): string[][]`.

- [ ] **Step 1: Instalar o ffmpeg** (o ffmpeg não está no PATH; pedir OK ao usuário antes)

```powershell
winget install --id Gyan.FFmpeg -e --accept-source-agreements
```
Abra um shell novo e confira com `ffmpeg -version`.

- [ ] **Step 2: Testes do filtro (falhando)**

`site/media-src/zoom.test.ts`:
```ts
import { describe, it, expect } from 'vitest';
import { buildFilter, ffmpegArgs, type Take } from './zoom';

const src = { w: 2560, h: 1440 };

describe('buildFilter', () => {
  it('sem zoom: só escala para a largura de saída a 30 fps', () => {
    expect(buildFilter({ id: 'alt', trim: [0, 4] }, src, 1600)).toBe('fps=30,scale=1600:-2:flags=lanczos');
  });

  it('zoom: zoompan com easing entre from e until, no tamanho de saída', () => {
    const t: Take = { id: 'hero', trim: [1, 7], zoom: { to: 2.5, cx: 0.5, cy: 0.04, from: 1, until: 2.5 } };
    const f = buildFilter(t, src, 1600);
    expect(f).toMatch(/^fps=30,scale=5120:-2,zoompan=/);
    expect(f).toContain("s=1600x900");
    expect(f).toContain('d=1');
    // smoothstep de 30 a 75 quadros (1 s e 2,5 s a 30 fps)
    expect(f).toContain('clip((on-30)/45,0,1)');
  });

  it('blur vem antes do zoom, nas coordenadas da fonte', () => {
    const t: Take = { id: 'controles', trim: [0, 7], blur: [{ x: 100, y: 200, w: 300, h: 40 }] };
    const f = buildFilter(t, src, 1600);
    expect(f.indexOf('boxblur')).toBeLessThan(f.indexOf('scale=1600'));
    expect(f).toContain('crop=300:40:100:200');
    expect(f).toContain('overlay=100:200');
  });
});

describe('ffmpegArgs', () => {
  it('gera webm, mp4 e poster, sem áudio', () => {
    const [webm, mp4, poster] = ffmpegArgs({ id: 'alt', trim: [0.5, 4.5] }, src, 'raw/alt.mkv', 'public/media/alt');
    expect(webm).toEqual(expect.arrayContaining(['-ss', '0.5', '-t', '4', '-an', '-c:v', 'libvpx-vp9', 'public/media/alt.webm']));
    expect(mp4).toEqual(expect.arrayContaining(['-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', 'public/media/alt.mp4']));
    expect(poster).toEqual(expect.arrayContaining(['-frames:v', '1', 'public/media/alt.jpg']));
  });
});
```

Rodar `npm test`. Esperado: FAIL.

- [ ] **Step 3: `media-src/zoom.ts`**

```ts
import type { TakeId } from '../lib/media';

export type Zoom = { to: number; cx: number; cy: number; from: number; until: number };
export type Blur = { x: number; y: number; w: number; h: number };
export type Take = { id: TakeId; trim: [number, number]; zoom?: Zoom; blur?: Blur[] };

const FPS = 30;

function blurChain(blur: Blur[] = []): string {
  // Cada região: copia, borra e cola de volta por cima.
  return blur
    // Rótulos únicos por região: o ffmpeg recusa rótulo repetido no mesmo grafo.
    .map((b, i) => `split[a${i}][b${i}];[b${i}]crop=${b.w}:${b.h}:${b.x}:${b.y},boxblur=20:2[bl${i}];[a${i}][bl${i}]overlay=${b.x}:${b.y}`)
    .join(',');
}

export function buildFilter(take: Take, src: { w: number; h: number }, outW: number): string {
  const outH = Math.round((outW * src.h) / src.w / 2) * 2;
  const parts: string[] = [];
  const blur = blurChain(take.blur);
  if (blur) parts.push(blur);
  parts.push(`fps=${FPS}`);

  if (!take.zoom) {
    parts.push(`scale=${outW}:-2:flags=lanczos`);
    return parts.join(',');
  }

  const z = take.zoom;
  const f0 = Math.round(z.from * FPS);
  const len = Math.round((z.until - z.from) * FPS);
  // t: progresso 0→1 com smoothstep, em quadros de saída (on).
  const p = `clip((on-${f0})/${len},0,1)`;
  const e = `(${p}*${p}*(3-2*${p}))`;
  const zoom = `1+(${z.to}-1)*${e}`;
  // Centro viaja do meio da tela até (cx, cy) junto com o zoom.
  const cx = `(0.5+(${z.cx}-0.5)*${e})`;
  const cy = `(0.5+(${z.cy}-0.5)*${e})`;
  // Escala 2x antes do zoompan: sem isso o zoom treme (arredondamento em pixels inteiros).
  parts.push(`scale=${src.w * 2}:-2`);
  parts.push(
    `zoompan=z='${zoom}':x='max(0,min(iw-iw/zoom,${cx}*iw-iw/zoom/2))':y='max(0,min(ih-ih/zoom,${cy}*ih-ih/zoom/2))':d=1:s=${outW}x${outH}:fps=${FPS}`,
  );
  return parts.join(',');
}

export function ffmpegArgs(take: Take, src: { w: number; h: number }, input: string, outBase: string): string[][] {
  const [start, end] = take.trim;
  const common = ['-y', '-ss', String(start), '-t', String(+(end - start).toFixed(3)), '-i', input, '-an'];
  const vf = ['-vf', buildFilter(take, src, 1600)];
  return [
    [...common, ...vf, '-c:v', 'libvpx-vp9', '-b:v', '0', '-crf', '38', '-row-mt', '1', '-deadline', 'good', `${outBase}.webm`],
    [...common, ...vf, '-c:v', 'libx264', '-crf', '26', '-preset', 'slow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', `${outBase}.mp4`],
    ['-y', '-i', `${outBase}.mp4`, '-vf', 'select=eq(n\\,45)', '-frames:v', '1', '-q:v', '3', `${outBase}.jpg`],
  ];
}
```

Rodar `npm test`. Esperado: PASS. Se o teste do `scale=5120` falhar porque a ordem `fps`/`scale` mudou, a ordem do código é a referência: corrija o teste, não o código.

- [ ] **Step 4: `media-src/edit.ts`**

```ts
// Uso (em site/): npx tsx media-src/edit.ts [takeId...]
import { spawnSync } from 'node:child_process';
import { readFileSync, existsSync, statSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { ffmpegArgs, type Take } from './zoom';

const root = path.resolve(__dirname, '..');
const takes: Take[] = JSON.parse(readFileSync(path.join(__dirname, 'takes.json'), 'utf8'));
const only = process.argv.slice(2);
mkdirSync(path.join(root, 'public/media'), { recursive: true });

function probe(file: string) {
  const r = spawnSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', file], { encoding: 'utf8' });
  const [w, h] = r.stdout.trim().split(',').map(Number);
  return { w, h };
}

for (const take of takes.filter((t) => !only.length || only.includes(t.id))) {
  const input = path.join(__dirname, 'raw', `${take.id}.mkv`);
  if (!existsSync(input)) { console.warn(`pulando ${take.id}: sem ${input}`); continue; }
  const outBase = path.join(root, 'public/media', take.id);
  for (const args of ffmpegArgs(take, probe(input), input, outBase)) {
    const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', ...args], { stdio: 'inherit' });
    if (r.status !== 0) throw new Error(`ffmpeg falhou em ${take.id}`);
  }
  const mb = (ext: string) => (statSync(`${outBase}.${ext}`).size / 1048576).toFixed(2);
  console.log(`${take.id}: webm ${mb('webm')} MB · mp4 ${mb('mp4')} MB`);
}
```

- [ ] **Step 5: `media-src/takes.json`** (valores iniciais; serão ajustados depois de ver cada gravação)

```json
[
  { "id": "hero",      "trim": [0.5, 6.5], "zoom": { "to": 2.2, "cx": 0.5, "cy": 0.12, "from": 1.0, "until": 2.4 } },
  { "id": "pesquisa",  "trim": [0.5, 6.5], "zoom": { "to": 2.0, "cx": 0.5, "cy": 0.18, "from": 0.3, "until": 1.3 } },
  { "id": "apps",      "trim": [0.5, 6.5], "zoom": { "to": 2.0, "cx": 0.5, "cy": 0.18, "from": 0.3, "until": 1.3 } },
  { "id": "jumplist",  "trim": [0.5, 4.5], "zoom": { "to": 2.2, "cx": 0.5, "cy": 0.2,  "from": 0.2, "until": 1.0 } },
  { "id": "controles", "trim": [0.5, 7.5], "zoom": { "to": 2.0, "cx": 0.5, "cy": 0.2,  "from": 0.3, "until": 1.3 }, "blur": [] },
  { "id": "midia",     "trim": [0.5, 5.5], "zoom": { "to": 2.4, "cx": 0.5, "cy": 0.15, "from": 0.3, "until": 1.3 } },
  { "id": "bandeja",   "trim": [0.5, 4.5], "zoom": { "to": 2.4, "cx": 0.6, "cy": 0.1,  "from": 0.2, "until": 1.0 } },
  { "id": "config",    "trim": [0.5, 7.5], "zoom": { "to": 2.0, "cx": 0.5, "cy": 0.2,  "from": 0.3, "until": 1.3 } },
  { "id": "wintab",    "trim": [0.5, 5.5], "zoom": { "to": 2.0, "cx": 0.5, "cy": 0.18, "from": 0.3, "until": 1.3 } },
  { "id": "alt",       "trim": [0.5, 4.5] }
]
```

- [ ] **Step 6: `media-src/record.ps1`**

```powershell
# Grava um take do monitor principal, sem perda, para site/media-src/raw/<Take>.mkv.
# Uso: powershell -File site\media-src\record.ps1 -Take hero -Seconds 8
param(
    [Parameter(Mandatory)][string]$Take,
    [int]$Seconds = 8
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$raw = Join-Path $PSScriptRoot "raw"
New-Item -ItemType Directory -Force $raw | Out-Null
$out = Join-Path $raw "$Take.mkv"

foreach ($n in 3, 2, 1) { Write-Host "$n..."; Start-Sleep 1 }
Write-Host "GRAVANDO $Take ($Seconds s)"
ffmpeg -hide_banner -loglevel error -y -f gdigrab -framerate 60 -draw_mouse 1 `
    -offset_x $b.X -offset_y $b.Y -video_size "$($b.Width)x$($b.Height)" -i desktop `
    -t $Seconds -c:v libx264rgb -crf 0 -preset ultrafast $out
Write-Host "ok: $out"
```

Adicionar `media-src/raw/` ao `site/.gitignore`.

- [ ] **Step 7: Teste de fumaça do pipeline**

```powershell
powershell -File site\media-src\record.ps1 -Take alt -Seconds 3
```
Em `site/`, rodar `npx tsx media-src/edit.ts alt`. Esperado: `alt: webm x MB · mp4 y MB`, com os arquivos em `public/media/`. Abrir o `alt.mp4` e confirmar a imagem nítida e a duração certa. Depois apagar os arquivos de teste (`public/media/alt.*` e `raw/alt.mkv`).

Repetir com `hero` (3 s, takes.json com `trim: [0, 3]` temporário) para ver o zoom suave, sem tremer. Se tremer, aumentar o fator 2 de `scale` para 3 e rodar os testes de novo.

- [ ] **Step 8: Commit**

```bash
git add site && git commit -m "feat(site): scripts de gravação e edição com zoom dos takes"
```

---

### Task 9: Sessão de gravação com o usuário (manual, interativa)

**Files:**
- Modify: `site/media-src/takes.json` (ajuste de `trim`, `zoom`, `blur`)
- Modify: `site/lib/media.ts` (`ready: true` nos takes prontos)
- Create: `site/public/media/*.webm|mp4|jpg`

- [ ] **Step 1: Preparar com o usuário**

Combinar no chat:
- Ativar o "Não incomodar".
- Fechar abas e janelas pessoais e escolher um papel de parede bonito.
- Tamashi no tema branco (padrão), sem a Tama-chan na ilha.
- Para o take de mídia, deixar uma música tocando.

Perguntar se nomes de redes e dispositivos devem receber blur.

- [ ] **Step 2: Para cada take do roteiro (spec, "Roteiro inicial")**

1. Anunciar no chat: o que fazer, em que ordem, quantos segundos.
2. Rodar `record.ps1 -Take <id> -Seconds <duração + 2>` em background e avisar "3, 2, 1".
3. Extrair um quadro do meio (`ffmpeg -ss 3 -i raw/<id>.mkv -frames:v 1 scratch.png`) e olhar.
4. Combinar com o usuário: refazer ou seguir.

- [ ] **Step 3: Ajustar e editar**

Para cada take aprovado:
- Achar `cx`/`cy` da ilha no quadro, em fração da tela.
- Ajustar `trim` e `zoom` em `takes.json` e, se combinado, `blur` (coordenadas em pixels da fonte).
- Rodar `npx tsx media-src/edit.ts <id>`.
- Conferir o peso: até ~1,5 MB. Se passar, subir o `crf` (VP9 até 42, x264 até 30) só desse take.

- [ ] **Step 4: Ligar no site**

Marcar `ready: true` em `lib/media.ts` para os takes gerados. Rodar `npm test`. O teste de `mediaFor` muda `ready` em memória, então ele segue passando.

- [ ] **Step 5: Verificar e commitar**

No navegador:
- O hero carrega o vídeo logo.
- Os cards e os recursos só baixam vídeo ao rolar (aba Network).
- Os loops são suaves.
- Os posters aparecem antes do play.

```bash
git add site && git commit -m "feat(site): gravações reais do Tamashi nos takes"
```

---

### Task 10: Verificação final e deploy

- [ ] **Step 1: Checks automáticos**

Em `site/`, rodar `npm test && npm run typecheck && npm run lint && npm run build`. Esperado: tudo verde.

- [ ] **Step 2: Checklist no navegador** (`npm run start`)

- [ ] As 4 páginas abrem sem erro no console.
- [ ] O selo "Beta fechado · lançamento em breve" aparece no header (≥ sm), no hero e no rodapé.
- [ ] Nenhum link para instalador: `curl -s localhost:3000/ localhost:3000/versoes | grep -c "storage/v1/object"` → `0`.
- [ ] Lista de espera: novo → ok; repetido com maiúsculas → "Você já está na lista ✔". Apagar os e-mails de teste depois.
- [ ] Em 375 px, sem rolagem horizontal em nenhuma página: `document.documentElement.scrollWidth <= innerWidth`.
- [ ] Com `prefers-reduced-motion`, as animações ficam paradas.
- [ ] Trocar o tema muda o acento e o tema persiste ao recarregar.

- [ ] **Step 3: Passar o deploy ao usuário**

Instruir:
1. Na Vercel, New Project → importar o repo.
2. Root Directory = `site`.
3. Env vars `SUPABASE_URL` e `SUPABASE_PUBLISHABLE_KEY` com os valores de `site/.env.example`.
4. Deploy.

Depois do deploy, conferir `/versoes` na URL de produção.

- [ ] **Step 4: Commit final** (se o checklist pediu ajustes)

```bash
git add site && git commit -m "fix(site): ajustes da verificação final"
```
