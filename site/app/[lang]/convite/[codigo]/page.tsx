import type { Metadata } from 'next';
import Link from 'next/link';
import { createClient, getUser } from '@/lib/auth/server';
import { isInviteCode } from '@/lib/auth/invite';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { RedeemButton } from '@/components/auth/RedeemButton';
import { localized, withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: {
    meta: 'Convite', invited: (u: string) => `@${u} te convidou`, title: 'Seu lugar no beta do Tamashi', lead: 'Com este convite você entra direto, sem esperar na fila.',
    or: 'ou receba um link no e-mail', send: 'Mandar link', unavailable: 'Convite indisponível', used: 'Esse convite já foi usado.', missing: 'Esse convite não existe.',
    still: 'Você ainda pode entrar na fila do beta.', join: 'Entrar na fila',
  },
  en: {
    meta: 'Invite', invited: (u: string) => `@${u} invited you`, title: 'Your spot in the Tamashi beta', lead: 'With this invite you get straight in, no waitlist.',
    or: 'or get a link by email', send: 'Send link', unavailable: 'Invite unavailable', used: 'That invite has already been used.', missing: 'That invite doesn\u2019t exist.',
    still: 'You can still join the beta waitlist.', join: 'Join the waitlist',
  },
});

export async function generateMetadata(): Promise<Metadata> {
  return { title: T[await getLang()].meta, robots: { index: false } };
}

type Info = { dono_username: string; dono_avatar: string | null; usado: boolean };

export default async function ConvitePage({ params }: { params: Promise<{ codigo: string }> }) {
  const { codigo } = await params;
  const lang = await getLang();
  const t = T[lang];
  let info: Info | null = null;
  if (isInviteCode(codigo)) {
    const supabase = await createClient();
    const { data } = await supabase.rpc('convite_info', { p_codigo: codigo });
    info = (data as Info[] | null)?.[0] ?? null;
  }
  const user = await getUser();
  const valido = info && !info.usado;

  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      {valido ? (
        <>
          <div className="flex items-center gap-3">
            {/* eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase) */}
            {info!.dono_avatar && <img src={info!.dono_avatar} alt="" referrerPolicy="no-referrer" className="size-12 rounded-full object-cover" />}
            <p className="text-muted">{t.invited(info!.dono_username)}</p>
          </div>
          <h1 className="mt-4 text-headline font-semibold tracking-tight">{t.title}</h1>
          <p className="mt-4 text-lead text-muted">{t.lead}</p>
          <div className="mt-block flex flex-col gap-6">
            {user ? <RedeemButton codigo={codigo} /> : (
              <>
                <AuthButtons convite={codigo} />
                <p className="text-small text-muted">{t.or}</p>
                <MagicLinkForm convite={codigo} label={t.send} />
              </>
            )}
          </div>
        </>
      ) : (
        <>
          <h1 className="text-headline font-semibold tracking-tight">{t.unavailable}</h1>
          <p className="mt-4 text-lead text-muted">
            {info?.usado ? t.used : t.missing} {t.still}
          </p>
          <Link href={withLang('/entrar', lang)} className="mt-8 inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">{t.join}</Link>
        </>
      )}
    </div>
  );
}
