import { NextResponse, type NextRequest } from 'next/server';
import { createAdminClient } from '@/lib/auth/admin';
import { compraDoEvento } from '@/lib/compra';
import { stripe } from '@/lib/stripe';

export const dynamic = 'force-dynamic';

// Webhook do Stripe: confere a assinatura e registra a compra paga. Erro no
// banco responde 500 para o Stripe tentar de novo; o registro é idempotente.
export async function POST(request: NextRequest) {
  const secret = process.env.STRIPE_WEBHOOK_SECRET;
  const assinatura = request.headers.get('stripe-signature');
  if (!secret || !assinatura) return new NextResponse('sem assinatura', { status: 400 });

  let evento;
  try {
    evento = stripe().webhooks.constructEvent(await request.text(), assinatura, secret);
  } catch {
    return new NextResponse('assinatura inválida', { status: 400 });
  }

  const compra = compraDoEvento(evento as Parameters<typeof compraDoEvento>[0]);
  if (!compra) return NextResponse.json({ ok: true });

  const { data, error } = await createAdminClient().rpc('registrar_compra', {
    p_session: compra.session, p_user: compra.user, p_valor: compra.valor, p_moeda: compra.moeda,
  });
  if (error) {
    console.error('stripe: registrar_compra', error);
    return new NextResponse('erro', { status: 500 });
  }
  return NextResponse.json({ ok: true, resultado: data });
}
