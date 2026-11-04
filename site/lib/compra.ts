import type { Lang } from './i18n';

// Licença vitalícia: um pagamento só, em dólar, para todo mundo.
export const PRECO = { valor: 599, moeda: 'usd' } as const;

// Doação: a pessoa escolhe o valor no Checkout, a partir de US$ 1, começando em US$ 5.
export const DOACAO = { minimo: 100, sugerido: 500, maximo: 100000, moeda: 'usd', lookupKey: 'tamashi_doacao' } as const;

export function dolares(centavos: number, lang: Lang): string {
  return new Intl.NumberFormat(lang === 'en' ? 'en-US' : 'pt-BR', { style: 'currency', currency: 'USD' })
    .format(centavos / 100)
    .replace(/\s/g, ' ');
}

export function precoTexto(lang: Lang): string {
  return dolares(PRECO.valor, lang);
}

export type Compra = { session: string; user: string; valor: number; moeda: string };

// O pedaço da sessão do Checkout que interessa; tipado à parte para testar sem o SDK.
export type Sessao = {
  id?: string; payment_status?: string; client_reference_id?: string | null; amount_total?: number | null; currency?: string | null;
  metadata?: Record<string, string> | null;
};

// O que a sessão vende: a licença ou uma doação (metadata.tipo, posto em /comprar e /doar).
export type Tipo = 'licenca' | 'doacao';
export const tipoDaSessao = (s: Sessao): Tipo => (s.metadata?.tipo === 'doacao' ? 'doacao' : 'licenca');

// Eventos que podem concluir uma compra. Boleto e afins chegam depois, em async_payment_succeeded.
export const EVENTOS_COMPRA = ['checkout.session.completed', 'checkout.session.async_payment_succeeded'];

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Só sessão paga (ou sem pagamento devido, como cupom de 100%) vira compra ou doação.
function paga(s: Sessao): Compra | null {
  if (!s.payment_status || s.payment_status === 'unpaid' || !s.id || !s.client_reference_id || !UUID.test(s.client_reference_id)) return null;
  return { session: s.id, user: s.client_reference_id, valor: s.amount_total ?? 0, moeda: s.currency ?? PRECO.moeda };
}

// Doação nunca vira licença.
export function compraDaSessao(s: Sessao): Compra | null {
  return tipoDaSessao(s) === 'licenca' ? paga(s) : null;
}

export function doacaoDaSessao(s: Sessao): Compra | null {
  const d = tipoDaSessao(s) === 'doacao' ? paga(s) : null;
  return d && d.valor > 0 ? d : null;
}

// O id que o Stripe põe no success_url ({CHECKOUT_SESSION_ID}).
export function isSessionId(s: string | undefined): s is string {
  return !!s && /^cs_(test|live)_[A-Za-z0-9]{10,200}$/.test(s);
}

// Quem pode baixar: pagou (vale para sempre) ou ganhou o brinde (o admin revoga).
export type Licenca = 'paga' | 'brinde' | null;
export function temLicenca(p: { comprado_em?: string | null; brinde_em?: string | null }): Licenca {
  if (p.comprado_em) return 'paga';
  if (p.brinde_em) return 'brinde';
  return null;
}
