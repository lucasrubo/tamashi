import 'server-only';
import Stripe from 'stripe';
import { createAdminClient } from '@/lib/auth/admin';
import { DOACAO, compraDaSessao, doacaoDaSessao, tipoDaSessao, type Tipo } from '@/lib/compra';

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

export type Conclusao = 'ok' | 'repetida' | 'sem_conta' | 'nao_paga';

// Conclui uma sessão do Checkout: a compra da licença ou uma doação. Chamada pelo
// webhook e pela volta do Checkout (o que chegar primeiro); pode rodar várias vezes,
// até ao mesmo tempo: o registro só grava uma vez por sessão. A sessão vem da API,
// não do corpo do evento, para valer o estado atual do pagamento.
export async function concluirSessao(sessionId: string): Promise<{ tipo: Tipo; resultado: Conclusao }> {
  const sessao = await stripe().checkout.sessions.retrieve(sessionId);
  const tipo = tipoDaSessao(sessao);
  const pago = tipo === 'doacao' ? doacaoDaSessao(sessao) : compraDaSessao(sessao);
  if (!pago) return { tipo, resultado: 'nao_paga' };
  const { data, error } = await createAdminClient().rpc(tipo === 'doacao' ? 'registrar_doacao' : 'registrar_compra', {
    p_session: pago.session, p_user: pago.user, p_valor: pago.valor, p_moeda: pago.moeda,
  });
  if (error) throw error;
  return { tipo, resultado: data as Conclusao };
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
