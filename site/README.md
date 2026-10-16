# Site do Tamashi

Site comercial do Tamashi durante o beta fechado: landing com lista de espera, recursos, atalhos e o changelog das versões. Next.js (App Router), Tailwind v4 e motion. Não tem link de download.

## Comandos

```bash
npm install
npm run dev        # http://localhost:3000
npm test           # vitest
npm run typecheck
npm run lint
npm run build
```

## Variáveis de ambiente

Copie `.env.example` para `.env.local`. As duas só são lidas no servidor:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`
- `SUPABASE_SECRET_KEY` (só no servidor; usada para excluir conta)

Contas: veja `docs/contas-setup.md`.

Sem elas, a lista de espera responde com erro e `/versoes` mostra o aviso de falha.

## Vídeos

`media-src/record.ps1` grava um take. Depois, em duas etapas:

1. `npx tsx media-src/edit.ts [takes...]` gera WebM, MP4 e poster dos takes de `takes.json` em `public/media/` (sem argumentos, todos). O hero é um take dedicado, também em `takes.json`; `poster` é o segundo do corte usado como capa e `blur` pode ter `from`/`until`.
2. Opcional: `npx tsx media-src/montage.ts` monta um hero com trechos de vários takes (`media-src/montage.json`) e sobrescreve `public/media/hero.*`.

O hero toca sozinho em loop; os demais vídeos começam na capa com um botão de play.

 Marque o take como `ready` em `lib/media.ts` para trocar a animação recriada pelo vídeo.

## Deploy

Na Vercel, importe o repositório com **Root Directory = `site`** e configure as duas variáveis de ambiente.
