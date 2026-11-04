import { NextResponse, type NextRequest } from 'next/server';
import { EVENTOS_COMPRA } from '@/lib/compra';
import { concluirSessao, stripe } from '@/lib/stripe';

export const dynamic = 'force-dynamic';

// Webhook do Stripe: confere a assinatura e conclui a compra ou a doação. Erro
// responde 500 para o Stripe tentar de novo; concluirSessao é idempotente.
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
  if (!EVENTOS_COMPRA.includes(evento.type)) return NextResponse.json({ ok: true });

  const sessao = evento.data.object as { id: string };
  try {
    const { tipo, resultado } = await concluirSessao(sessao.id);
    return NextResponse.json({ ok: true, tipo, resultado });
  } catch (err) {
    console.error('stripe: concluirSessao', err);
    return new NextResponse('erro', { status: 500 });
  }
}
