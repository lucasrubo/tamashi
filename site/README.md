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

Copie `.env.example` para `.env.local`. Todas só são lidas no servidor:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`
- `SUPABASE_SECRET_KEY` (usada para excluir conta e registrar compras)
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`

Contas: veja `docs/contas-setup.md`.

Sem elas, a lista de espera responde com erro e `/versoes` mostra o aviso de falha.

## Pagamento

A licença vitalícia custa US$ 5,99 (`lib/compra.ts`). `/comprar` exige login, abre o Stripe Checkout e volta para `/conta?compra=ok`. O webhook `/api/stripe` recebe `checkout.session.completed` e `checkout.session.async_payment_succeeded` e chama `registrar_compra` (migração `20261104000000_compras.sql`), que marca `profiles.comprado_em` e libera o beta.

Criar conta é grátis; o download (`/baixar`) exige licença: paga (`comprado_em`) ou de brinde (`brinde_em`, migração `20261104010000_licencas.sql`, que deu o brinde a todas as contas que existiam). No admin, Usuários mostra quem pagou, quem tem brinde e quem não tem licença, e dá ou revoga o brinde.

Doação: `/doar` (exige login) abre o Checkout com valor livre (US$ 1 a US$ 1.000, sugerido US$ 5). O preço é um Price com `custom_unit_amount` achado pelo `lookup_key` `tamashi_doacao` e criado na primeira vez, em teste e em produção. A sessão leva `metadata.tipo = doacao`; o webhook a registra em `doacoes` (migração `20261104020000_doacoes.sql`) e ela nunca vira licença.

No Stripe, crie o endpoint `https://<domínio>/api/stripe` com esses dois eventos. Para testar local:

```bash
stripe listen --forward-to localhost:3000/api/stripe   # imprime o whsec_ para STRIPE_WEBHOOK_SECRET
```

Cartão de teste: `4242 4242 4242 4242`. Confira o banco com `supabase/tests/compras.sql`.

## Vídeos

`media-src/record.ps1` grava um take. Depois, em duas etapas:

1. `npx tsx media-src/edit.ts [takes...]` gera WebM, MP4 e poster dos takes de `takes.json` em `public/media/` (sem argumentos, todos). O hero é um take dedicado, também em `takes.json`; `poster` é o segundo do corte usado como capa e `blur` pode ter `from`/`until`.
2. Opcional: `npx tsx media-src/montage.ts` monta um hero com trechos de vários takes (`media-src/montage.json`) e sobrescreve `public/media/hero.*`.

O hero toca sozinho em loop; os demais vídeos começam na capa com um botão de play.

 Marque o take como `ready` em `lib/media.ts` para trocar a animação recriada pelo vídeo.

## Deploy

Na Vercel, importe o repositório com **Root Directory = `site`** e configure as três variáveis de ambiente.
