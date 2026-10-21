# Site em pt-BR e inglês — design

Item #6 do backlog. O site (`site/`, Next.js 16 App Router) é todo em pt-BR. Queremos uma
versão em inglês para quem chega de fora do Brasil, sem mexer no que já existe para o
público brasileiro: as URLs de hoje continuam valendo e continuam em pt-BR.

## Decisões do usuário

- **Rotas:** pt-BR fica sem prefixo (`/recursos`); inglês sob `/en` (`/en/recursos`).
- **Detecção:** na primeira visita a uma URL sem prefixo, quem tem o navegador em inglês
  vai para a versão `/en` equivalente. Um cookie lembra a escolha.
- **Caminhos:** os mesmos nos dois idiomas (`/en/recursos`, `/en/atalhos`, `/en/versoes`...).
- **Escopo:** páginas públicas (início, recursos, atalhos, versões, feedback, privacidade) e o
  fluxo de conta (entrar, conta, convite, conectar app). **Admin fica só em pt-BR.**
- **Conteúdo do banco fica em pt-BR:** notas de versão, legendas de mídia e posts do mural
  aparecem como foram escritos. Só a interface em volta é traduzida.

## Objetivos

- As duas versões completas e navegáveis; trocar de idioma pelo seletor no topo leva para a
  mesma página no outro idioma.
- SEO certo: `<html lang>`, `hreflang` (pt-BR, en, x-default → pt-BR), canonical por idioma,
  sitemap com as duas versões, `og:locale` certo, JSON-LD com `inLanguage` certo.
- Login, callback do OAuth/magic link, convite e conectar app funcionam a partir de qualquer
  idioma e devolvem a pessoa para o idioma em que ela estava.

## Não-objetivos

- Traduzir admin, conteúdo do banco ou e-mails do Supabase (template de magic link).
- Biblioteca de i18n (next-intl etc.): dois idiomas cabem em dicionários TypeScript.
- Mais idiomas agora, embora nada deva impedir um terceiro depois.

## Anti-objetivos

- Quebrar qualquer URL pt-BR atual, inclusive links do app (`/app/conectar`, `/baixar`,
  `/convite/<codigo>`) e o callback `/auth/callback` registrado no Supabase.
- Redirecionar quem escolheu um idioma: o cookie sempre ganha da detecção, e URLs com `/en`
  nunca são redirecionadas.
- Robôs de busca sendo jogados para `/en`: sem `Accept-Language` não há redirecionamento.
- Texto em inglês "máquina": a tradução deve soar natural, no mesmo tom leve do pt-BR.

## Como funciona

### Rotas

- Páginas localizadas passam para `app/[lang]/...`, com `lang` ∈ `pt | en` e
  `generateStaticParams` para os dois. O root layout passa a ser `app/[lang]/layout.tsx`
  (`<html lang="pt-BR">` ou `"en"`), lendo o idioma por `next/root-params` (ver
  `node_modules/next/dist/docs/01-app/02-guides/internationalization.md`).
- O `proxy.ts` reescreve internamente pedidos sem prefixo para `/pt/...` (a URL do navegador
  não muda). Pedido externo direto a `/pt/...` é redirecionado (308) para a URL sem prefixo,
  para não haver conteúdo duplicado.
- Fora de `[lang]`, sem prefixo e sem reescrita: `admin/` (ganha root layout próprio, em
  pt-BR), `auth/callback`, `api/`, `baixar`, `llms.txt`, `sitemap`, `robots`, `manifest`.
- A lógica de sessão/proteção atual do proxy continua igual; `needsLogin` passa a ignorar o
  prefixo `/en`, e o redirecionamento para login vai para `/entrar` ou `/en/entrar` conforme
  o idioma do caminho.

### Detecção e cookie

- Cookie `lang` (`pt` | `en`, 1 ano, `SameSite=Lax`).
- Em pedido de página sem prefixo e **sem** cookie: se o idioma preferido do
  `Accept-Language` não for português, redireciona (307) para `/en` + caminho e grava
  `lang=en`. Português ou cabeçalho ausente: fica em pt-BR, sem gravar nada.
- Com cookie `lang=en` e URL sem prefixo: redireciona para `/en`. Com `lang=pt`: nada.
- O seletor grava o cookie com a escolha e navega para a página equivalente.

### Textos

- Dicionários em TypeScript: `site/i18n/pt.ts` (fonte) e `site/i18n/en.ts` tipado com o
  formato do pt, então chave faltando quebra o `typecheck`.
- `site/content/{recursos,faq,atalhos}.ts` passam a ter as duas versões (por idioma), com os
  mesmos `id`s para âncoras (`/en/recursos#pesquisa` funciona).
- `lib/site.ts`: `SITE_TAGLINE`, `SITE_DESCRIPTION`, `PAGES` (títulos/descrições) e
  `pageMeta` por idioma; `pageMeta` gera `alternates.languages` e `og:locale` (`pt_BR`/`en_US`).
- Mensagens de `lib/auth/messages.ts`, de erro de server actions e formatação de datas
  (`formatDate` em `lib/releases.ts`, contagens como "3 mudanças") por idioma.
- Componentes client recebem os textos por props ou por um provider leve com o dicionário do
  idioma atual — escolha do builder.
- Links internos passam por um helper (`href('/recursos', lang)` → `/en/recursos`).

### Auth

- O `voltar` já carrega o caminho completo (`/en/conta`), então o callback devolve para o
  idioma certo. O destino padrão do callback e das server actions (hoje `/conta`, `/entrar`,
  `/`) vira o do idioma: pelo prefixo do `voltar` quando houver, senão pelo cookie `lang`.
- URLs registradas no Supabase não mudam (`/auth/callback` fica sem prefixo).

### SEO e afins

- Sitemap: uma entrada por página por idioma, com `alternates.languages`.
- `llms.txt` continua em pt-BR e ganha uma seção curta apontando as páginas em inglês. A
  frase "O app e o site são em português do Brasil" é atualizada (o site passa a ter inglês).
- JSON-LD da home por idioma.

### Seletor de idioma

- No `SiteHeader`, discreto, perto do botão de conta: "PT / EN" (ou ícone de globo); no menu
  do celular também. Visual a cargo do builder, seguindo o estilo da ilha.

## Restrições

- Next.js 16 tem APIs diferentes do que se costuma lembrar: ler o guia em
  `node_modules/next/dist/docs/` antes de codar (ver `site/AGENTS.md`).
- A sessão "site-novo" está refazendo a home (`app/page.tsx`) em paralelo; esta mudança move
  o arquivo para `app/[lang]/page.tsx`. Mantenha a home com a menor alteração estrutural
  possível (só trocar strings por chaves) para o merge ser trocar texto, e deixe uma nota
  na pasta compartilhada das sessões explicando como localizar a home nova.
- Commits sem Co-Authored-By.

## Fica a cargo do builder

- Organização exata dos dicionários e do helper de link; provider vs props nos componentes client.
- O texto em inglês (traduzido por quem implementa, tom natural).
- Página 404 por idioma, se for simples.
- Testes: pelo menos o roteamento/detecção do proxy (função pura), `needsLogin` com `/en`,
  helper de link, e que `en` tem todas as chaves do `pt` (pelo tipo já basta).

## Pronto quando

Os dois idiomas funcionam em todas as páginas do escopo, o seletor troca de idioma mantendo a
página, login funciona a partir de `/en`, `npm run build`, `typecheck` e `npm test` passam,
conferido no navegador, commitado na branch `claude/site-i18n-171596`.
