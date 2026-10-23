import { NextResponse, type NextRequest } from 'next/server';
import { cookies } from 'next/headers';
import type { EmailOtpType } from '@supabase/supabase-js';
import { createClient } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { INVITE_COOKIE, isInviteCode } from '@/lib/auth/invite';
import { vinculoPath } from '@/lib/auth/identities';
import { splitLang, withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';

const EMAIL_OTP_TYPES = ['email', 'magiclink', 'signup'];

// Volta do Google/Discord e do link mágico: troca o código pela sessão,
// aplica o convite guardado e manda para a conta (ou para onde ia).
export async function GET(request: NextRequest) {
  const url = request.nextUrl;
  // O idioma vem do caminho de volta (/en/...); sem ele, da escolha da pessoa.
  const voltarBruto = url.searchParams.get('voltar');
  const lang = voltarBruto && safeNext(voltarBruto, '') ? splitLang(safeNext(voltarBruto)).lang : await requestLang();
  const conta = withLang('/conta', lang);
  const to = (path: string) => {
    const target = new URL(path, url.origin);
    return NextResponse.redirect(target.origin === url.origin ? target : new URL(conta, url.origin));
  };

  // Conectando Google/Discord a uma conta já logada: erro volta para /conta, não para /entrar.
  const vinculando = splitLang(safeNext(voltarBruto, conta)).path.startsWith('/conta?vinculo=');
  const falha = (codigo: string) => to(vinculando ? vinculoPath(codigo, lang) : withLang(`/entrar?erro=${encodeURIComponent(codigo)}`, lang));

  const erro = url.searchParams.get('error_code') ?? url.searchParams.get('error');
  const code = url.searchParams.get('code');
  const tokenHash = url.searchParams.get('token_hash');
  const type = url.searchParams.get('type');
  if (erro || (!code && !tokenHash)) return falha(erro ?? 'sem_codigo');

  const supabase = await createClient();
  let user;
  if (tokenHash && type && EMAIL_OTP_TYPES.includes(type)) {
    // Link mágico: não depende do verificador PKCE, abre em outro navegador/aparelho.
    const { data, error } = await supabase.auth.verifyOtp({ token_hash: tokenHash, type: type as EmailOtpType });
    if (error || !data.user) return falha(error?.code ?? 'troca');
    user = data.user;
  } else if (code) {
    const { data, error } = await supabase.auth.exchangeCodeForSession(code);
    if (error || !data.user) return falha(error?.code ?? 'troca');
    user = data.user;
  } else {
    return falha('sem_codigo');
  }

  const jar = await cookies();
  const doParam = url.searchParams.get('convite') ?? '';
  const convite = isInviteCode(doParam) ? doParam : jar.get(INVITE_COOKIE)?.value;
  let resgate = '';
  if (convite && isInviteCode(convite)) {
    const { data: r, error: rpcError } = await supabase.rpc('resgatar_convite', { p_codigo: convite });
    if (rpcError) {
      // Mantém o cookie: um próximo login tenta de novo.
      console.error('resgatar_convite', rpcError);
    } else {
      resgate = typeof r === 'string' ? r : '';
      jar.delete(INVITE_COOKIE);
    }
  }

  // Primeiro acesso: perfil criado agora há pouco.
  const novo = Date.now() - new Date(user.created_at).getTime() < 5 * 60 * 1000;
  const voltar = safeNext(voltarBruto, conta);
  const params = new URLSearchParams();
  if (novo) params.set('bemvindo', '1');
  if (resgate) params.set('convite', resgate);
  // Entrando pelo app: volta direto para devolver o login a ele.
  const doApp = splitLang(voltar).path.startsWith('/app/conectar');
  const destino = (novo || resgate) && !doApp ? withLang(`/conta?${params}`, lang) : voltar;
  return to(destino);
}
