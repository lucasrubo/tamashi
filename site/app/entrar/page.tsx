import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { getUser } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { isInviteCode } from '@/lib/auth/invite';
import { loginErrorMessage } from '@/lib/auth/messages';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';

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
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Entrar</h1>
      <p className="mt-4 text-lead text-muted">
        Crie sua conta ou entre com ela. Quem cria a conta já entra na fila do beta.
      </p>
      {erro && <p role="alert" className="mt-6 rounded-tile border border-danger/40 px-4 py-3 text-small text-danger">{erro}</p>}
      <div className="mt-block flex flex-col gap-6">
        <AuthButtons convite={convite} voltar={voltar} />
        <p className="text-small text-muted">ou receba um link no e-mail</p>
        <MagicLinkForm convite={convite} voltar={voltar} label="Mandar link" />
      </div>
    </div>
  );
}
