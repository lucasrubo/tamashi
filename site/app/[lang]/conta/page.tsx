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
import { DOACAO, dolares, isSessionId, precoTexto, temLicenca } from '@/lib/compra';
import { concluirSessao } from '@/lib/stripe';
import { HTML_LANG, localized, withLang, type Lang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: {
    meta: 'Minha conta', loadError: 'Não deu para carregar sua conta agora. Tenta de novo em instantes.', admin: 'Painel admin →',
    welcome: 'Bem-vindo! Confira seu username e sua foto; dá para trocar quando quiser.', queued: 'O download é para quem tem a licença do Tamashi.',
    profile: 'Perfil', connected: 'Contas conectadas', connectedLead: 'Entre com qualquer uma delas. O link no e-mail também continua valendo.',
    released: (quando: string) => `Liberado${quando ? ` em ${quando}` : ''}.`, position: (p: number, t: number) => `Na fila: posição ${p} de ${t}.`, inQueue: 'Na fila.',
    download: 'Baixar o Tamashi', changes: 'O que mudou', invites: 'Convites', signOut: 'Sair',
    license: 'Licença', owned: (quando: string) => `Vitalícia, comprada em ${quando}. Todas as versões futuras inclusas.`,
    notOwned: 'Pague uma vez e o Tamashi é seu: todas as versões futuras, sem assinatura.',
    gift: 'De brinde: você chegou antes do lançamento. Obrigado por testar!', buy: (p: string) => `Comprar por ${p}`,
    bought: 'Pagamento recebido, obrigado! A licença aparece aqui assim que o Stripe confirmar (leva alguns segundos).',
    support: 'Apoiar o Tamashi', supportText: (min: string) => `Gostou? Uma doação, além da licença, ajuda a manter o Tamashi crescendo. Você escolhe o valor, a partir de ${min}.`,
    donate: 'Fazer uma doação', donated: (total: string) => `Você já doou ${total}. Muito obrigado!`,
    thanks: 'Doação recebida. Muito obrigado por apoiar o Tamashi!', donateError: 'Não deu para abrir a doação agora. Tenta de novo em instantes.',
    already: 'Você já tem a licença.', buyError: 'Não deu para abrir o pagamento agora. Tenta de novo em instantes.',
  },
  en: {
    meta: 'My account', loadError: 'Couldn\u2019t load your account right now. Try again in a moment.', admin: 'Admin panel →',
    welcome: 'Welcome! Check your username and photo; you can change them anytime.', queued: 'The download is for Tamashi license holders.',
    profile: 'Profile', connected: 'Connected accounts', connectedLead: 'Sign in with any of them. The email link keeps working too.',
    released: (quando: string) => `In the beta${quando ? ` since ${quando}` : ''}.`, position: (p: number, t: number) => `On the waitlist: number ${p} of ${t}.`, inQueue: 'On the waitlist.',
    download: 'Download Tamashi', changes: 'What changed', invites: 'Invites', signOut: 'Sign out',
    license: 'License', owned: (quando: string) => `Lifetime, bought on ${quando}. Every future version included.`,
    notOwned: 'Pay once and Tamashi is yours: every future version, no subscription.',
    gift: 'On the house: you got here before launch. Thanks for testing!', buy: (p: string) => `Buy for ${p}`,
    bought: 'Payment received, thank you! Your license shows up here as soon as Stripe confirms it (a few seconds).',
    support: 'Support Tamashi', supportText: (min: string) => `Enjoying it? A donation, on top of the license, helps keep Tamashi growing. You pick the amount, from ${min}.`,
    donate: 'Make a donation', donated: (total: string) => `You’ve donated ${total} so far. Thank you so much!`,
    thanks: 'Donation received. Thank you so much for supporting Tamashi!', donateError: 'Couldn’t open the donation right now. Try again in a moment.',
    already: 'You already own the license.', buyError: 'Couldn’t open checkout right now. Try again in a moment.',
  },
});

export async function generateMetadata(): Promise<Metadata> {
  return { title: T[await getLang()].meta, robots: { index: false } };
}

const RESGATES: Resgate[] = ['ok', 'invalido', 'usado', 'proprio', 'ja_liberado'];
const data = (s: string, lang: Lang) => new Date(s).toLocaleDateString(HTML_LANG[lang], { day: 'numeric', month: 'long', year: 'numeric' });

export default async function ContaPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const lang = await getLang();
  const t = T[lang];
  const sp = await searchParams;
  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect(withLang(`/entrar?voltar=${encodeURIComponent(withLang('/conta', lang))}`, lang));

  // Volta do Checkout: conclui a compra ou a doação já, sem esperar o webhook (que também
  // conclui; o registro só grava uma vez). Falhou aqui, o webhook resolve depois.
  if ((sp.compra === 'ok' || sp.doacao === 'ok') && isSessionId(sp.session_id)) {
    await concluirSessao(sp.session_id).catch((err) => console.error('conta: concluirSessao', err));
  }

  const { data: perfil } = await supabase.from('profiles')
    .select('username, avatar_url, beta, liberado_em, convites, comprado_em, brinde_em').eq('id', auth.user.id).single();
  if (!perfil) return <p className="mx-auto max-w-text px-4 pt-block text-danger">{t.loadError}</p>;

  const liberado = perfil.beta === 'liberado';
  const { data: fila } = liberado ? { data: null } : await supabase.rpc('posicao_na_fila');
  const posicao = (fila as { posicao: number; total: number }[] | null)?.[0];
  const { data: convites } = liberado ? await supabase.rpc('meus_convites') : { data: [] };
  const origin = (await headers()).get('origin') ?? SITE_URL;
  const resgate = RESGATES.find((r) => r === sp.convite);
  const { data: ids } = await supabase.auth.getUserIdentities();
  const identities = ids?.identities ?? [];
  const vinculo = vinculoMessage(sp.vinculo, lang);
  const { data: ehAdmin } = await supabase.rpc('is_admin');
  const licenca = temLicenca(perfil);
  const { data: doou } = await supabase.rpc('minhas_doacoes');
  const doado = Number((doou as { total: number | string }[] | null)?.[0]?.total ?? 0);
  const ultima = licenca ? (await fetchReleases())?.[0] : undefined;

  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <h1 className="text-headline font-semibold tracking-tight">{t.meta}</h1>
        {ehAdmin === true && (
          <Link href="/admin" className="shrink-0 whitespace-nowrap rounded-full border border-line px-4 py-2 text-small font-medium transition-colors hover:border-accent hover:text-accent">
            {t.admin}
          </Link>
        )}
      </div>
      {sp.bemvindo && <p className="mt-6 rounded-tile border border-accent/40 px-4 py-3 text-small">{t.welcome}</p>}
      {(sp.download === 'licenca' || sp.download === 'fila') && <p className="mt-4 rounded-tile border border-line px-4 py-3 text-small">{t.queued}</p>}
      {sp.compra === 'ok' && !perfil.comprado_em && <p role="status" className="mt-4 rounded-tile border border-accent/40 px-4 py-3 text-small">{t.bought}</p>}
      {sp.doacao === 'ok' && <p role="status" className="mt-4 rounded-tile border border-accent/40 px-4 py-3 text-small">{t.thanks}</p>}
      {sp.doacao === 'erro' && <p role="status" className="mt-4 rounded-tile border border-danger/40 px-4 py-3 text-small text-danger">{t.donateError}</p>}
      {sp.compra === 'ja' && <p role="status" className="mt-4 rounded-tile border border-line px-4 py-3 text-small">{t.already}</p>}
      {sp.compra === 'erro' && <p role="status" className="mt-4 rounded-tile border border-danger/40 px-4 py-3 text-small text-danger">{t.buyError}</p>}
      {resgate && <p className="mt-4 rounded-tile border border-line px-4 py-3 text-small">{resgateMessage(resgate, lang)}</p>}

      <section className="mt-block flex flex-col gap-6 border-t border-line pt-8">
        <h2 className="text-title font-semibold">{t.profile}</h2>
        <AvatarForm url={perfil.avatar_url} username={perfil.username} />
        <ProfileForm username={perfil.username} email={auth.user.email ?? ''} />
      </section>

      <section className="mt-block border-t border-line pt-8">
        <h2 className="text-title font-semibold">{t.connected}</h2>
        <p className="mt-2 mb-4 text-small text-muted">{t.connectedLead}</p>
        {vinculo && (
          <p role="status" className={`mb-4 rounded-tile border px-4 py-3 text-small ${vinculo.ok ? 'border-line' : 'border-danger/40 text-danger'}`}>{vinculo.message}</p>
        )}
        <ConnectedAccounts conectados={identities.map((i) => i.provider)} total={identities.length} />
      </section>

      <section id="licenca" className="mt-block scroll-mt-24 border-t border-line pt-8">
        <h2 className="text-title font-semibold">{t.license}</h2>
        <p className="mt-2 text-muted">
          {licenca === 'paga' ? t.owned(data(perfil.comprado_em!, lang)) : licenca === 'brinde' ? t.gift : t.notOwned}
        </p>
        {licenca ? (
          <div className="mt-6 flex flex-wrap items-center gap-x-4 gap-y-2">
            {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- /baixar é route handler (redirect para o instalador), não página; o catch-all [...resto] confunde a regra */}
            <a href="/baixar" className="rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">
              {t.download}{ultima ? ` v${ultima.version}` : ''}
            </a>
            <Link href={withLang('/versoes', lang)} className="text-small text-muted hover:text-accent">{t.changes}</Link>
          </div>
        ) : (
          // eslint-disable-next-line @next/next/no-html-link-for-pages -- /comprar é route handler (redirect para o Stripe), não página
          <a href="/comprar" className="mt-6 inline-flex rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">{t.buy(precoTexto(lang))}</a>
        )}
      </section>

      <section id="apoiar" className="mt-block scroll-mt-24 border-t border-line pt-8">
        <h2 className="text-title font-semibold">{t.support}</h2>
        <p className="mt-2 text-muted">{t.supportText(dolares(DOACAO.minimo, lang))}</p>
        {doado > 0 && <p className="mt-2 text-small">{t.donated(dolares(doado, lang))}</p>}
        {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- /doar é route handler (redirect para o Stripe), não página */}
        <a href="/doar" className="mt-6 inline-flex rounded-full border border-line px-5 py-2.5 text-small font-medium transition-colors hover:border-accent hover:text-accent">{t.donate}</a>
      </section>

      <section className="mt-block border-t border-line pt-8">
        <h2 className="text-title font-semibold">Beta</h2>
        <p className="mt-2 text-muted">
          {liberado
            ? t.released(perfil.liberado_em ? data(perfil.liberado_em, lang) : '')
            : posicao ? t.position(posicao.posicao, posicao.total) : t.inQueue}
        </p>
        {liberado && (
          <div className="mt-6">
            <h3 className="mb-3 font-medium">{t.invites}</h3>
            <Invites convites={(convites as Convite[] | null) ?? []} saldo={perfil.convites} origin={origin} />
          </div>
        )}
      </section>

      <section className="mt-block flex flex-col items-start gap-4 border-t border-line pt-8">
        <form action={signOut}><button type="submit" className="text-small font-medium hover:text-accent">{t.signOut}</button></form>
        <DeleteAccount username={perfil.username} />
      </section>
    </div>
  );
}
