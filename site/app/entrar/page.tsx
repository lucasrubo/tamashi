import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { getUser } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { isInviteCode } from '@/lib/auth/invite';
import { loginErrorMessage } from '@/lib/auth/messages';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { Soul } from '@/components/Soul';

export const metadata: Metadata = { title: 'Entrar', robots: { index: false } };

export default async function EntrarPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const sp = await searchParams;
  const seguro = safeNext(sp.voltar);
  // Voltar para /entrar logado viraria um redirect para si mesmo.
  const voltar = seguro.startsWith('/entrar') ? '/conta' : seguro;
  if (await getUser()) redirect(voltar);
  const convite = sp.convite && isInviteCode(sp.convite) ? sp.convite : undefined;
  const erro = loginErrorMessage(sp.erro);

  return (
    <div className="mx-auto flex max-w-md flex-col items-center px-4 pt-block text-center sm:px-6">
      <Soul budget="lite" cycle={['calm', 'happy']} interactive label="A Tama-chan te dando boas-vindas" className="h-44 w-22 md:h-56 md:w-28" />
      <h1 className="mt-6 text-heading font-semibold tracking-tight md:text-headline">Entre no Tamashi</h1>
      <p className="mt-3 text-muted">
        {convite ? 'Você foi convidado: entre e já fica liberado no beta.' : 'Crie sua conta ou entre com ela. Quem cria a conta já entra na fila do beta.'}
      </p>
      {erro && <p role="alert" className="mt-6 w-full rounded-tile border border-danger/40 px-4 py-3 text-small text-danger">{erro}</p>}

      <div className="mt-8 w-full rounded-island border border-line bg-surface/60 p-5 text-left sm:p-6">
        <AuthButtons convite={convite} voltar={voltar} stacked />
        <div className="my-5 flex items-center gap-3 text-caption text-muted">
          <span className="h-px flex-1 bg-line" />
          ou receba um link no e-mail
          <span className="h-px flex-1 bg-line" />
        </div>
        <MagicLinkForm convite={convite} voltar={voltar} label="Mandar link" />
      </div>
      <p className="mt-4 text-caption text-muted">Sem senha: entre pelo Google, pelo Discord ou pelo link no e-mail.</p>
    </div>
  );
}
