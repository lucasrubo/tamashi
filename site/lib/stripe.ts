import 'server-only';
import Stripe from 'stripe';
import { DOACAO } from '@/lib/doacao';

// Criado na primeira chamada: no build a chave pode não existir.
let client: Stripe | null = null;

export function stripe(): Stripe {
  const key = process.env.STRIPE_SECRET_KEY;
  if (!key) throw new Error('STRIPE_SECRET_KEY ausente');
  client ??= new Stripe(key);
  return client;
}

// A página do Stripe no visual do site: fundo escuro, botão na cor de destaque padrão, pílulas.
// O ícone só vai de um domínio público: o Stripe não alcança o localhost.
export function brandingCheckout(origin: string): Stripe.Checkout.SessionCreateParams.BrandingSettings {
  return {
    display_name: 'Tamashi',
    background_color: '#0e0e12',
    button_color: '#d6dae3',
    border_style: 'pill',
    font_family: 'inter',
    ...(origin.startsWith('https://') ? { icon: { type: 'url' as const, url: `${origin}/icon.png` } } : {}),
  };
}

// O preço "pague quanto quiser" da doação. O Checkout só aceita valor livre num Price
// de verdade (não em price_data): cria na primeira vez e acha pelo lookup_key depois,
// separado em teste e em produção porque cada modo tem os seus objetos.
let precoDoacaoId: string | null = null;
export async function precoDoacao(): Promise<string> {
  if (precoDoacaoId) return precoDoacaoId;
  const s = stripe();
  const achado = await s.prices.list({ lookup_keys: [DOACAO.lookupKey], active: true, limit: 1 });
  const preco = achado.data[0] ?? await s.prices.create({
    currency: DOACAO.moeda,
    lookup_key: DOACAO.lookupKey,
    custom_unit_amount: { enabled: true, minimum: DOACAO.minimo, preset: DOACAO.sugerido, maximum: DOACAO.maximo },
    product_data: { name: 'Apoie o Tamashi' },
  });
  precoDoacaoId = preco.id;
  return preco.id;
}
