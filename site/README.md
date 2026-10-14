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

Sem elas, a lista de espera responde com erro e `/versoes` mostra o aviso de falha.

## Vídeos

`media-src/record.ps1` grava um take e `npx tsx media-src/edit.ts` gera WebM, MP4 e poster em `public/media/`. Marque o take como `ready` em `lib/media.ts` para trocar a animação recriada pelo vídeo.

## Deploy

Na Vercel, importe o repositório com **Root Directory = `site`** e configure as duas variáveis de ambiente.
