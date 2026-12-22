import { NextResponse, type NextRequest } from 'next/server';
import { withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';
import { brandingCheckout, precoDoacao, stripe } from '@/lib/stripe';

export const dynamic = 'force-dynamic';

// Doação: abre o Checkout do Stripe com o valor livre, sem conta nem cadastro.
// Nada é guardado aqui; quem doou e quanto fica só no painel do Stripe.
export async function GET(request: NextRequest) {
  const lang = await requestLang();
  const origin = request.nextUrl.origin;
  const erro = () => NextResponse.redirect(new URL(withLang('/apoiar?doacao=erro', lang), request.url));

  try {
    const session = await stripe().checkout.sessions.create({
      mode: 'payment',
      submit_type: 'donate',
      metadata: { tipo: 'doacao' },
      locale: lang === 'en' ? 'en' : 'pt-BR',
      line_items: [{ quantity: 1, price: await precoDoacao() }],
      branding_settings: brandingCheckout(origin),
      success_url: `${origin}${withLang('/apoiar?doacao=ok', lang)}`,
      cancel_url: `${origin}${withLang('/apoiar', lang)}`,
    });
    if (!session.url) return erro();
    return NextResponse.redirect(session.url, { status: 303, headers: { 'Cache-Control': 'no-store' } });
  } catch (err) {
    console.error('doar: checkout', err);
    return erro();
  }
}
