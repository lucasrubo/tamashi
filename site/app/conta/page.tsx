import type { Metadata } from 'next';
import Link from 'next/link';
import { headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { createClient } from '@/lib/auth/server';
import { resgateMessage, type Resgate } from '@/lib/auth/messages';
import { signOut } from '@/app/auth/actions';
import { SITE_URL } from '@/lib/site';
import { ProfileForm } from '@/components/conta/ProfileForm';
import { ConnectedAccounts } from '@/components/conta/ConnectedAccounts';
import { vinculoMessage } from '@/lib/auth/identities';
import { AvatarForm } from '@/components/conta/AvatarForm';
import { Invites, type Convite } from '@/components/conta/Invites';
import { DeleteAccount } from '@/components/conta/DeleteAccount';
import { fetchReleases } from '@/lib/releases';

export const metadata: Metadata = { title: 'Minha conta', robots: { index: false } };

const RESGATES: Resgate[] = ['ok', 'invalido', 'usado', 'proprio', 'ja_liberado'];
const data = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'long', year: 'numeric' });

export default async function ContaPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const sp = await searchParams;
  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect('/entrar?voltar=/conta');

  const { data: perfil } = await supabase.from('profiles')
    .select('username, avatar_url, beta, liberado_em, convites').eq('id', auth.user.id).single();
  if (!perfil) return <p className="mx-auto max-w-text px-4 pt-block text-danger">Não deu para carregar sua conta agora. Tenta de novo em instantes.</p>;

  const liberado = perfil.beta === 'liberado';
  const { data: fila } = liberado ? { data: null } : await supabase.rpc('posicao_na_fila');
  const posicao = (fila as { posicao: number; total: number }[] | null)?.[0];
  const { data: convites } = liberado ? await supabase.rpc('meus_convites') : { data: [] };
  const origin = (await headers()).get('origin') ?? SITE_URL;
  const resgate = RESGATES.find((r) => r === sp.convite);
  const { data: ids } = await supabase.auth.getUserIdentities();
  const identities = ids?.identities ?? [];
  const vinculo = vinculoMessage(sp.vinculo);
  const { data: ehAdmin } = await supabase.rpc('is_admin');
  const ultima = liberado ? (await fetchReleases())?.[0] : undefined;

  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <h1 className="text-headline font-semibold tracking-tight">Minha conta</h1>
        {ehAdmin === true && (
          <Link href="/admin" className="shrink-0 whitespace-nowrap rounded-full border border-line px-4 py-2 text-small font-medium transition-colors hover:border-accent hover:text-accent">
            Painel admin →
          </Link>
        )}
      </div>
      {sp.bemvindo && <p className="mt-6 rounded-tile border border-accent/40 px-4 py-3 text-small">Bem-vindo! Confira seu username e sua foto; dá para trocar quando quiser.</p>}
      {sp.download === 'fila' && <p className="mt-4 rounded-tile border border-line px-4 py-3 text-small">O download abre quando sua conta for liberada no beta.</p>}
      {resgate && <p className="mt-4 rounded-tile border border-line px-4 py-3 text-small">{resgateMessage(resgate)}</p>}

      <section className="mt-block flex flex-col gap-6 border-t border-line pt-8">
        <h2 className="text-title font-semibold">Perfil</h2>
        <AvatarForm url={perfil.avatar_url} username={perfil.username} />
        <ProfileForm username={perfil.username} email={auth.user.email ?? ''} />
      </section>

      <section className="mt-block border-t border-line pt-8">
        <h2 className="text-title font-semibold">Contas conectadas</h2>
        <p className="mt-2 mb-4 text-small text-muted">Entre com qualquer uma delas. O link no e-mail também continua valendo.</p>
        {vinculo && (
          <p role="status" className={`mb-4 rounded-tile border px-4 py-3 text-small ${vinculo.ok ? 'border-line' : 'border-danger/40 text-danger'}`}>{vinculo.message}</p>
        )}
        <ConnectedAccounts conectados={identities.map((i) => i.provider)} total={identities.length} />
      </section>

      <section className="mt-block border-t border-line pt-8">
        <h2 className="text-title font-semibold">Beta</h2>
        <p className="mt-2 text-muted">
          {liberado
            ? `Liberado${perfil.liberado_em ? ` em ${data(perfil.liberado_em)}` : ''}.`
            : posicao ? `Na fila: posição ${posicao.posicao} de ${posicao.total}.` : 'Na fila.'}
        </p>
        {liberado && (
          <>
            <div className="mt-6 flex flex-wrap items-center gap-x-4 gap-y-2">
              <a href="/baixar" className="rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">
                Baixar o Tamashi{ultima ? ` v${ultima.version}` : ''}
              </a>
              <Link href="/versoes" className="text-small text-muted hover:text-accent">Outras versões</Link>
            </div>
            <div className="mt-6">
              <h3 className="mb-3 font-medium">Convites</h3>
              <Invites convites={(convites as Convite[] | null) ?? []} saldo={perfil.convites} origin={origin} />
            </div>
          </>
        )}
      </section>

      <section className="mt-block flex flex-col items-start gap-4 border-t border-line pt-8">
        <form action={signOut}><button type="submit" className="text-small font-medium hover:text-accent">Sair</button></form>
        <DeleteAccount username={perfil.username} />
      </section>
    </div>
  );
}
