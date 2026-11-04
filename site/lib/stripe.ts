import 'server-only';
import Stripe from 'stripe';
import { createAdminClient } from '@/lib/auth/admin';
import { compraDaSessao } from '@/lib/compra';

// Criado na primeira chamada: no build a chave pode não existir.
let client: Stripe | null = null;

export function stripe(): Stripe {
  const key = process.env.STRIPE_SECRET_KEY;
  if (!key) throw new Error('STRIPE_SECRET_KEY ausente');
  client ??= new Stripe(key);
  return client;
}

export type Conclusao = 'ok' | 'repetida' | 'sem_conta' | 'nao_paga';

// Conclui a compra de uma sessão do Checkout. Chamada pelo webhook e pela volta
// do Checkout (o que chegar primeiro); pode rodar várias vezes, até ao mesmo
// tempo: registrar_compra só grava uma vez por sessão. A sessão vem da API,
// não do corpo do evento, para valer o estado atual do pagamento.
export async function concluirCompra(sessionId: string): Promise<{ resultado: Conclusao; user: string | null }> {
  const sessao = await stripe().checkout.sessions.retrieve(sessionId);
  const compra = compraDaSessao(sessao);
  if (!compra) return { resultado: 'nao_paga', user: sessao.client_reference_id };
  const { data, error } = await createAdminClient().rpc('registrar_compra', {
    p_session: compra.session, p_user: compra.user, p_valor: compra.valor, p_moeda: compra.moeda,
  });
  if (error) throw error;
  return { resultado: data as Conclusao, user: compra.user };
}
