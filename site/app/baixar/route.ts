import { NextResponse, type NextRequest } from 'next/server';
import { createClient } from '@/lib/auth/server';
import { withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';

export const dynamic = 'force-dynamic';

// Download do instalador mais recente: só quem está liberado no beta. A url
// sai do banco aqui e vira um redirect; as páginas nunca a mostram.
export async function GET(request: NextRequest) {
  // /baixar não tem idioma na URL: as páginas de volta seguem a escolha da pessoa.
  const lang = await requestLang();
  const para = (path: string) => NextResponse.redirect(new URL(withLang(path, lang), request.url));

  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return para(`/entrar?voltar=${encodeURIComponent(request.nextUrl.pathname)}`);

  const { data: perfil } = await supabase.from('profiles').select('beta').eq('id', auth.user.id).single();
  if (perfil?.beta !== 'liberado') return para('/conta?download=fila');

  const { data: release } = await supabase.from('releases').select('url')
    .order('published_at', { ascending: false }).limit(1).maybeSingle();
  if (!release) return para('/versoes');

  return NextResponse.redirect(release.url, { headers: { 'Cache-Control': 'no-store' } });
}
