import { NextResponse, type NextRequest } from 'next/server';
import { createClient } from '@/lib/auth/server';
import { withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';
import { PRECO } from '@/lib/compra';
import { stripe } from '@/lib/stripe';

export const dynamic = 'force-dynamic';

const PRODUTO = { pt: 'Tamashi · licença vitalícia', en: 'Tamashi · lifetime license' };

// Compra da licença: entra antes (a compra fica na conta), cria o Checkout do
// Stripe e redireciona. Quem confirma o pagamento é o webhook (/api/stripe).
export async function GET(request: NextRequest) {
  const lang = await requestLang();
  const para = (path: string) => NextResponse.redirect(new URL(withLang(path, lang), request.url));

  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return para(`/entrar?voltar=${encodeURIComponent(request.nextUrl.pathname)}`);

  const { data: perfil } = await supabase.from('profiles').select('comprado_em').eq('id', auth.user.id).single();
  if (perfil?.comprado_em) return para('/conta?compra=ja');

  const origin = request.nextUrl.origin;
  try {
    const session = await stripe().checkout.sessions.create({
      mode: 'payment',
      client_reference_id: auth.user.id,
      customer_email: auth.user.email,
      locale: lang === 'en' ? 'en' : 'pt-BR',
      line_items: [{
        quantity: 1,
        price_data: { currency: PRECO.moeda, unit_amount: PRECO.valor, product_data: { name: PRODUTO[lang] } },
      }],
      // A página do Stripe no visual do site: fundo escuro, botão na cor de destaque padrão, pílulas.
      // O ícone só vai de um domínio público: o Stripe não alcança o localhost.
      branding_settings: {
        display_name: 'Tamashi',
        background_color: '#0e0e12',
        button_color: '#d6dae3',
        border_style: 'pill',
        font_family: 'inter',
        ...(origin.startsWith('https://') ? { icon: { type: 'url' as const, url: `${origin}/icon.png` } } : {}),
      },
      // O id da sessão volta na URL: a conta conclui a compra na hora, sem esperar o webhook.
      success_url: `${origin}${withLang('/conta?compra=ok', lang)}&session_id={CHECKOUT_SESSION_ID}`,
      cancel_url: `${origin}${withLang('/#preco', lang)}`,
    });
    if (!session.url) return para('/conta?compra=erro');
    return NextResponse.redirect(session.url, { status: 303, headers: { 'Cache-Control': 'no-store' } });
  } catch (err) {
    console.error('comprar: checkout', err);
    return para('/conta?compra=erro');
  }
}
