import type { Metadata } from 'next';
import Link from 'next/link';
import { createClient, getUser } from '@/lib/auth/server';
import { isInviteCode } from '@/lib/auth/invite';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { RedeemButton } from '@/components/auth/RedeemButton';

export const metadata: Metadata = { title: 'Convite', robots: { index: false } };

type Info = { dono_username: string; dono_avatar: string | null; usado: boolean };

export default async function ConvitePage({ params }: { params: Promise<{ codigo: string }> }) {
  const { codigo } = await params;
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
            <p className="text-muted">@{info!.dono_username} te convidou</p>
          </div>
          <h1 className="mt-4 text-headline font-semibold tracking-tight">Seu lugar no beta do Tamashi</h1>
          <p className="mt-4 text-lead text-muted">Com este convite você entra direto, sem esperar na fila.</p>
          <div className="mt-block flex flex-col gap-6">
            {user ? <RedeemButton codigo={codigo} /> : (
              <>
                <AuthButtons convite={codigo} />
                <p className="text-small text-muted">ou receba um link no e-mail</p>
                <MagicLinkForm convite={codigo} label="Mandar link" />
              </>
            )}
          </div>
        </>
      ) : (
        <>
          <h1 className="text-headline font-semibold tracking-tight">Convite indisponível</h1>
          <p className="mt-4 text-lead text-muted">
            {info?.usado ? 'Esse convite já foi usado.' : 'Esse convite não existe.'} Você ainda pode entrar na fila do beta.
          </p>
          <Link href="/entrar" className="mt-8 inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">Entrar na fila</Link>
        </>
      )}
    </div>
  );
}
