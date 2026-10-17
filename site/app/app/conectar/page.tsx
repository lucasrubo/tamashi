import type { Metadata } from 'next';
import Link from 'next/link';
import { redirect } from 'next/navigation';
import { createClient } from '@/lib/auth/server';
import { conectarPath, isDesafio } from '@/lib/appLogin';
import { AbrirApp } from '@/components/app/AbrirApp';
import { Soul } from '@/components/Soul';

export const metadata: Metadata = { title: 'Entrar no app', robots: { index: false } };

// O Tamashi abre esta página para entrar com a conta do site. Sem login, vai
// para /entrar e volta; logado, devolve a pessoa para o app.
export default async function ConectarPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const sp = await searchParams;
  const desafio = isDesafio(sp.desafio) ? sp.desafio : null;
  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect(`/entrar?voltar=${encodeURIComponent(desafio ? conectarPath(desafio) : '/app/conectar')}`);

  const { data: perfil } = await supabase.from('profiles').select('username, avatar_url, beta').eq('id', auth.user.id).single();

  return (
    <div className="mx-auto flex max-w-md flex-col items-center px-4 pt-block text-center sm:px-6">
      {perfil?.avatar_url ? (
        // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
        <img src={perfil.avatar_url} alt="" referrerPolicy="no-referrer" className="size-20 rounded-full object-cover" />
      ) : (
        <Soul budget="lite" cycle={['calm', 'happy']} label="A Tama" className="h-32 w-16" />
      )}
      <h1 className="mt-6 text-heading font-semibold tracking-tight">
        {perfil?.username ? `Entrar como @${perfil.username}` : 'Entrar no Tamashi'}
      </h1>
      {desafio ? (
        <>
          <p className="mt-3 text-muted">
            {perfil?.beta === 'liberado'
              ? 'Seu navegador vai pedir para abrir o Tamashi.'
              : 'Você ainda está na fila do beta: o Tamashi entra na sua conta e libera assim que chegar a sua vez.'}
          </p>
          <div className="mt-8"><AbrirApp desafio={desafio} /></div>
        </>
      ) : (
        <p role="alert" className="mt-3 text-danger">Abra este link pelo Tamashi (botão Entrar na ilha).</p>
      )}
      <p className="mt-8 text-caption text-muted">
        Não é você? <Link href="/conta" className="text-accent underline">Trocar de conta</Link>
      </p>
    </div>
  );
}
