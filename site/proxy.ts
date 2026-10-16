import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient } from '@supabase/ssr';
import { needsLogin } from '@/lib/auth/paths';

// Renova a sessão do Supabase a cada requisição e protege as rotas de conta.
export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) return response;

  const supabase = createServerClient(url, key, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (list) => {
        for (const { name, value } of list) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of list) response.cookies.set(name, value, options);
      },
    },
  });
  const { data } = await supabase.auth.getUser();

  if (!data.user && needsLogin(request.nextUrl.pathname)) {
    const to = request.nextUrl.clone();
    to.pathname = '/entrar';
    to.search = `?voltar=${encodeURIComponent(request.nextUrl.pathname + request.nextUrl.search)}`;
    return NextResponse.redirect(to);
  }
  return response;
}

export const config = {
  // Só páginas e rotas: fora estáticos, imagens, mídia e arquivos de metadados.
  matcher: ['/((?!_next/static|_next/image|media/|favicon|icon\\.png|soul\\.png|robots\\.txt|sitemap\\.xml|llms\\.txt|manifest\\.webmanifest).*)'],
};
