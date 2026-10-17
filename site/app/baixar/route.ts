import { NextResponse, type NextRequest } from 'next/server';
import { createClient } from '@/lib/auth/server';

export const dynamic = 'force-dynamic';

// Download do instalador: só quem está liberado no beta. Sem ?v, a versão mais
// recente. A url sai do banco aqui e vira um redirect; as páginas nunca a mostram.
export async function GET(request: NextRequest) {
  const para = (path: string) => NextResponse.redirect(new URL(path, request.url));
  const versao = request.nextUrl.searchParams.get('v');

  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return para(`/entrar?voltar=${encodeURIComponent(request.nextUrl.pathname + request.nextUrl.search)}`);

  const { data: perfil } = await supabase.from('profiles').select('beta').eq('id', auth.user.id).single();
  if (perfil?.beta !== 'liberado') return para('/conta?download=fila');

  let query = supabase.from('releases').select('url').order('published_at', { ascending: false }).limit(1);
  if (versao) query = query.eq('version', versao);
  const { data: release } = await query.maybeSingle();
  if (!release) return para('/versoes');

  return NextResponse.redirect(release.url, { headers: { 'Cache-Control': 'no-store' } });
}
