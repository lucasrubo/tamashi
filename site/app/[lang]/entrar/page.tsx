import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { getUser } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { isInviteCode } from '@/lib/auth/invite';
import { loginErrorMessage } from '@/lib/auth/messages';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { Soul } from '@/components/Soul';
import { localized, splitLang, withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: {
    meta: 'Entrar', soul: 'A Tama te dando boas-vindas', title: 'Entre no Tamashi',
    invited: 'Você foi convidado: crie sua conta e ela fica ligada a quem te chamou.', lead: 'Crie sua conta ou entre com ela. Criar conta é grátis; o download vem com a licença.',
    or: 'ou receba um link no e-mail', send: 'Mandar link', foot: 'Sem senha: entre pelo Google, pelo Discord ou pelo link no e-mail.',
  },
  en: {
    meta: 'Sign in', soul: 'Tama welcoming you', title: 'Sign in to Tamashi',
    invited: 'You were invited: create your account and it gets linked to whoever brought you.', lead: 'Create your account or sign in. An account is free; the download comes with the license.',
    or: 'or get a link by email', send: 'Send link', foot: 'No password: sign in with Google, Discord or the email link.',
  },
});

export async function generateMetadata(): Promise<Metadata> {
  return { title: T[await getLang()].meta, robots: { index: false } };
}

export default async function EntrarPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const lang = await getLang();
  const t = T[lang];
  const sp = await searchParams;
  const seguro = safeNext(sp.voltar, withLang('/conta', lang));
  // Voltar para /entrar logado viraria um redirect para si mesmo.
  const voltar = splitLang(seguro).path.startsWith('/entrar') ? withLang('/conta', lang) : seguro;
  if (await getUser()) redirect(voltar);
  const convite = sp.convite && isInviteCode(sp.convite) ? sp.convite : undefined;
  const erro = loginErrorMessage(sp.erro, lang);

  return (
    <div className="mx-auto flex max-w-md flex-col items-center px-4 pt-block text-center sm:px-6">
      <Soul budget="lite" cycle={['calm', 'happy']} interactive label={t.soul} className="h-44 w-22 md:h-56 md:w-28" />
      <h1 className="mt-6 text-heading font-semibold tracking-tight md:text-headline">{t.title}</h1>
      <p className="mt-3 text-muted">
        {convite ? t.invited : t.lead}
      </p>
      {erro && <p role="alert" className="mt-6 w-full rounded-tile border border-danger/40 px-4 py-3 text-small text-danger">{erro}</p>}

      <div className="mt-8 w-full rounded-island border border-line bg-surface/60 p-5 text-left sm:p-6">
        <AuthButtons convite={convite} voltar={voltar} stacked />
        <div className="my-5 flex items-center gap-3 text-caption text-muted">
          <span className="h-px flex-1 bg-line" />
          {t.or}
          <span className="h-px flex-1 bg-line" />
        </div>
        <MagicLinkForm convite={convite} voltar={voltar} label={t.send} />
      </div>
      <p className="mt-4 text-caption text-muted">{t.foot}</p>
    </div>
  );
}
