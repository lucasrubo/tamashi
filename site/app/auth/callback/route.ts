import { NextResponse, type NextRequest } from 'next/server';
import { cookies } from 'next/headers';
import { createClient } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { INVITE_COOKIE, isInviteCode } from '@/lib/auth/invite';

// Volta do Google/Discord e do link mágico: troca o código pela sessão,
// aplica o convite guardado e manda para a conta (ou para onde ia).
export async function GET(request: NextRequest) {
  const url = request.nextUrl;
  const to = (path: string) => NextResponse.redirect(new URL(path, url.origin));

  const erro = url.searchParams.get('error_code') ?? url.searchParams.get('error');
  const code = url.searchParams.get('code');
  if (erro || !code) return to(`/entrar?erro=${encodeURIComponent(erro ?? 'sem_codigo')}`);

  const supabase = await createClient();
  const { data, error } = await supabase.auth.exchangeCodeForSession(code);
  if (error || !data.user) return to(`/entrar?erro=${encodeURIComponent(error?.code ?? 'troca')}`);

  const jar = await cookies();
  const convite = jar.get(INVITE_COOKIE)?.value;
  let resgate = '';
  if (convite && isInviteCode(convite)) {
    const { data: r } = await supabase.rpc('resgatar_convite', { p_codigo: convite });
    resgate = typeof r === 'string' ? r : '';
    jar.delete(INVITE_COOKIE);
  }

  // Primeiro acesso: perfil criado agora há pouco.
  const novo = Date.now() - new Date(data.user.created_at).getTime() < 5 * 60 * 1000;
  const voltar = safeNext(url.searchParams.get('voltar'));
  const params = new URLSearchParams();
  if (novo) params.set('bemvindo', '1');
  if (resgate) params.set('convite', resgate);
  const destino = novo || resgate ? `/conta?${params}` : voltar;
  return to(destino);
}
