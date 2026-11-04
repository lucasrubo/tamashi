import type { Lang } from './i18n';

// Licença vitalícia: um pagamento só, em dólar, para todo mundo.
export const PRECO = { valor: 599, moeda: 'usd' } as const;

export function precoTexto(lang: Lang): string {
  return new Intl.NumberFormat(lang === 'en' ? 'en-US' : 'pt-BR', { style: 'currency', currency: 'USD' })
    .format(PRECO.valor / 100)
    .replace(/\s/g, ' ');
}

export type Compra = { session: string; user: string; valor: number; moeda: string };

// O pedaço do evento do Stripe que interessa; tipado à parte para testar sem o SDK.
type Evento = {
  type: string;
  data: { object: { id?: string; payment_status?: string; client_reference_id?: string | null; amount_total?: number | null; currency?: string | null } };
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Só o checkout pago vira compra. Boleto e afins chegam depois, em async_payment_succeeded.
export function compraDoEvento(e: Evento): Compra | null {
  if (e.type !== 'checkout.session.completed' && e.type !== 'checkout.session.async_payment_succeeded') return null;
  const s = e.data.object;
  if (s.payment_status !== 'paid' || !s.id || !s.client_reference_id || !UUID.test(s.client_reference_id)) return null;
  return { session: s.id, user: s.client_reference_id, valor: s.amount_total ?? 0, moeda: s.currency ?? PRECO.moeda };
}
