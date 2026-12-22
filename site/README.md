# Site do Tamashi

Site do Tamashi: landing com o download, recursos, atalhos, changelog das versões e doação. Next.js (App Router), Tailwind v4 e motion.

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

Copie `.env.example` para `.env.local`. As duas só são lidas no servidor e são opcionais:

- `STRIPE_SECRET_KEY`: sem ela, só o botão de doar não funciona.
- `GITHUB_TOKEN`: sem ele, a API do GitHub aceita 60 consultas por hora por IP.

## Versões

`/versoes` e a home leem os GitHub Releases do repositório. As versões até a 0.7.8, de antes do código aberto, ficam em `content/versoes-antigas.json`.

## Doação

`/apoiar` explica e `/doar` abre o Stripe Checkout com valor livre (US$ 1 a US$ 1.000, sugerido US$ 5), sem conta. O preço é um Price com `custom_unit_amount` achado pelo `lookup_key` `tamashi_doacao` e criado na primeira vez, em teste e em produção. Não há webhook nem banco: as doações ficam só no painel do Stripe.

Cartão de teste: `4242 4242 4242 4242`.

## Vídeos

`media-src/record.ps1` grava um take. Depois, em duas etapas:

1. `npx tsx media-src/edit.ts [takes...]` gera WebM, MP4 e poster dos takes de `takes.json` em `public/media/` (sem argumentos, todos). O hero é um take dedicado, também em `takes.json`; `poster` é o segundo do corte usado como capa e `blur` pode ter `from`/`until`.
2. Opcional: `npx tsx media-src/montage.ts` monta um hero com trechos de vários takes (`media-src/montage.json`) e sobrescreve `public/media/hero.*`.

O hero toca sozinho em loop; os demais vídeos começam na capa com um botão de play.

 Marque o take como `ready` em `lib/media.ts` para trocar a animação recriada pelo vídeo.

## Deploy

Na Vercel, importe o repositório com **Root Directory = `site`** e configure as variáveis de ambiente.
