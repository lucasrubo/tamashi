import type { Metadata } from 'next';
import Link from 'next/link';
import { redirect } from 'next/navigation';
import { createClient } from '@/lib/auth/server';
import { conectarPath, isDesafio } from '@/lib/appLogin';
import { AbrirApp } from '@/components/app/AbrirApp';
import { Soul } from '@/components/Soul';
import { localized, withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: {
    meta: 'Entrar no app', as: (u: string) => `Entrar como @${u}`, title: 'Entrar no Tamashi',
    released: 'Seu navegador vai pedir para abrir o Tamashi.', queued: 'Você ainda está na fila do beta: o Tamashi entra na sua conta e libera assim que chegar a sua vez.',
    fromApp: 'Abra este link pelo Tamashi (botão Entrar na ilha).', notYou: 'Não é você?', switch: 'Trocar de conta',
  },
  en: {
    meta: 'Sign in to the app', as: (u: string) => `Sign in as @${u}`, title: 'Sign in to Tamashi',
    released: 'Your browser will ask to open Tamashi.', queued: 'You\u2019re still on the beta waitlist: Tamashi signs in to your account and unlocks as soon as it\u2019s your turn.',
    fromApp: 'Open this link from Tamashi (the Sign in button on the island).', notYou: 'Not you?', switch: 'Switch account',
  },
});

export async function generateMetadata(): Promise<Metadata> {
  return { title: T[await getLang()].meta, robots: { index: false } };
}

// O Tamashi abre esta página para entrar com a conta do site. Sem login, vai
// para /entrar e volta; logado, devolve a pessoa para o app.
export default async function ConectarPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const lang = await getLang();
  const t = T[lang];
  const sp = await searchParams;
  const desafio = isDesafio(sp.desafio) ? sp.desafio : null;
  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect(withLang(`/entrar?voltar=${encodeURIComponent(withLang(desafio ? conectarPath(desafio) : '/app/conectar', lang))}`, lang));

  const { data: perfil } = await supabase.from('profiles').select('username, avatar_url, beta').eq('id', auth.user.id).single();

  return (
    <div className="mx-auto flex max-w-md flex-col items-center px-4 pt-block text-center sm:px-6">
      {perfil?.avatar_url ? (
        // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
        <img src={perfil.avatar_url} alt="" referrerPolicy="no-referrer" className="size-20 rounded-full object-cover" />
      ) : (
        <Soul budget="lite" cycle={['calm', 'happy']} label="Tama" className="h-32 w-16" />
      )}
      <h1 className="mt-6 text-heading font-semibold tracking-tight">
        {perfil?.username ? t.as(perfil.username) : t.title}
      </h1>
      {desafio ? (
        <>
          <p className="mt-3 text-muted">
            {perfil?.beta === 'liberado'
              ? t.released
              : t.queued}
          </p>
          <div className="mt-8"><AbrirApp desafio={desafio} /></div>
        </>
      ) : (
        <p role="alert" className="mt-3 text-danger">{t.fromApp}</p>
      )}
      <p className="mt-8 text-caption text-muted">
        {t.notYou} <Link href={withLang('/conta', lang)} className="text-accent underline">{t.switch}</Link>
      </p>
    </div>
  );
}
