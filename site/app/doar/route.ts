import { NextResponse, type NextRequest } from 'next/server';
import { createClient } from '@/lib/auth/server';
import { withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';
import { brandingCheckout, precoDoacao, stripe } from '@/lib/stripe';

export const dynamic = 'force-dynamic';

// Doação além da licença: entra antes (a doação fica na conta, para agradecer) e
// abre o Checkout com o valor livre. Quem registra é o webhook, como na compra.
export async function GET(request: NextRequest) {
  const lang = await requestLang();
  const para = (path: string) => NextResponse.redirect(new URL(withLang(path, lang), request.url));

  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return para(`/entrar?voltar=${encodeURIComponent(request.nextUrl.pathname)}`);

  const origin = request.nextUrl.origin;
  try {
    const session = await stripe().checkout.sessions.create({
      mode: 'payment',
      submit_type: 'donate',
      client_reference_id: auth.user.id,
      metadata: { tipo: 'doacao' },
      customer_email: auth.user.email,
      locale: lang === 'en' ? 'en' : 'pt-BR',
      line_items: [{ quantity: 1, price: await precoDoacao() }],
      branding_settings: brandingCheckout(origin),
      success_url: `${origin}${withLang('/conta?doacao=ok', lang)}&session_id={CHECKOUT_SESSION_ID}`,
      cancel_url: `${origin}${withLang('/conta#apoiar', lang)}`,
    });
    if (!session.url) return para('/conta?doacao=erro#apoiar');
    return NextResponse.redirect(session.url, { status: 303, headers: { 'Cache-Control': 'no-store' } });
  } catch (err) {
    console.error('doar: checkout', err);
    return para('/conta?doacao=erro#apoiar');
  }
}
