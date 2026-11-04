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
import { ContaNav } from '@/components/conta/ContaNav';
import { CardLuz, PixelRastro } from '@/components/home/Pixels';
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
    nav: { licenca: 'Licença', apoiar: 'Apoiar', perfil: 'Perfil', contas: 'Contas conectadas', beta: 'Beta e convites', sessao: 'Sessão' },
    badge: { paga: 'Licença vitalícia', brinde: 'Brinde', nenhuma: 'Sem licença' }, member: (d: string) => `Conta desde ${d}`,
    profileLead: 'Como você aparece no mural de feedback e no app.', betaLead: 'Sua vez no beta e os convites para chamar amigos.',
    sessionLead: 'Sair deste navegador ou apagar a conta de vez.', supportBadge: 'Opcional',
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
    nav: { licenca: 'License', apoiar: 'Support', perfil: 'Profile', contas: 'Connected accounts', beta: 'Beta & invites', sessao: 'Session' },
    badge: { paga: 'Lifetime license', brinde: 'On the house', nenhuma: 'No license' }, member: (d: string) => `Member since ${d}`,
    profileLead: 'How you show up on the feedback board and in the app.', betaLead: 'Your spot in the beta and invites to bring friends.',
    sessionLead: 'Sign out of this browser or delete your account for good.', supportBadge: 'Optional',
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

  const avisos = [
    sp.bemvindo && { tom: 'destaque', texto: t.welcome },
    (sp.download === 'licenca' || sp.download === 'fila') && { tom: 'neutro', texto: t.queued },
    sp.compra === 'ok' && !perfil.comprado_em && { tom: 'destaque', texto: t.bought },
    sp.doacao === 'ok' && { tom: 'destaque', texto: t.thanks },
    sp.doacao === 'erro' && { tom: 'erro', texto: t.donateError },
    sp.compra === 'ja' && { tom: 'neutro', texto: t.already },
    sp.compra === 'erro' && { tom: 'erro', texto: t.buyError },
    resgate && { tom: 'neutro', texto: resgateMessage(resgate, lang) },
  ].filter((a): a is { tom: string; texto: string } => !!a);
  const nav = (['licenca', 'apoiar', 'perfil', 'contas', 'beta', 'sessao'] as const).map((id) => ({ id, nome: t.nav[id] }));
  const selo = licenca === 'paga' ? t.badge.paga : licenca === 'brinde' ? t.badge.brinde : t.badge.nenhuma;

  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <div className="grid grid-cols-[minmax(0,1fr)] gap-8 md:grid-cols-[15rem_minmax(0,1fr)] md:gap-12">
        {/* Lateral: quem é você e o menu das seções. No celular vira um cartão com o menu em pílulas. */}
        <aside className="min-w-0 md:sticky md:top-24 md:self-start">
          <div className="flex items-center gap-4 md:flex-col md:items-start">
            <div className="size-16 shrink-0 overflow-hidden rounded-full bg-surface ring-1 ring-line md:size-20">
              {perfil.avatar_url
                // eslint-disable-next-line @next/next/no-img-element -- foto do Storage, Google ou Discord
                ? <img src={perfil.avatar_url} alt="" referrerPolicy="no-referrer" className="size-full object-cover" />
                : <span className="flex size-full items-center justify-center text-heading font-semibold">{perfil.username[0].toUpperCase()}</span>}
            </div>
            <div className="min-w-0">
              <h1 className="truncate text-title font-semibold">@{perfil.username}</h1>
              <p className="truncate text-small text-muted">{auth.user.email}</p>
              <span className={`mt-2 inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-caption font-medium ${licenca ? 'border-accent/40 text-accent' : 'border-line text-muted'}`}>
                <span aria-hidden className={`size-1.5 rounded-full ${licenca ? 'bg-accent' : 'bg-muted'}`} />
                {selo}
              </span>
            </div>
          </div>
          <div className="mt-6 border-t border-line pt-4 md:mt-8">
            <ContaNav itens={nav} />
          </div>
          {ehAdmin === true && (
            <Link href="/admin" className="mt-4 hidden rounded-tile border border-line px-3.5 py-2 text-small font-medium transition-colors hover:border-accent hover:text-accent md:block">
              {t.admin}
            </Link>
          )}
          <p className="mt-6 hidden text-caption text-muted md:block">{t.member(data(auth.user.created_at, lang))}</p>
        </aside>

        <div className="flex min-w-0 flex-col gap-6">
          {avisos.map((a) => (
            <p key={a.texto} role="status" className={`rounded-tile border px-4 py-3 text-small ${a.tom === 'destaque' ? 'border-accent/40' : a.tom === 'erro' ? 'border-danger/40 text-danger' : 'border-line'}`}>{a.texto}</p>
          ))}

          <section id="licenca" aria-labelledby="licenca-titulo" className="scroll-mt-24">
            <CardLuz className="bg-bg">
              <div aria-hidden className="absolute inset-0 bg-pixels" />
              <PixelRastro />
              <div className="relative p-6 sm:p-8">
                <p className="text-small font-medium text-accent">{selo}</p>
                <h2 id="licenca-titulo" className="mt-1 text-heading font-semibold tracking-tight">{t.license}</h2>
                <p className="mt-3 max-w-text text-muted">
                  {licenca === 'paga' ? t.owned(data(perfil.comprado_em!, lang)) : licenca === 'brinde' ? t.gift : t.notOwned}
                </p>
                {licenca ? (
                  <div className="mt-6 flex flex-wrap items-center gap-x-4 gap-y-2">
                    {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- /baixar é route handler (redirect para o instalador), não página; o catch-all [...resto] confunde a regra */}
                    <a href="/baixar" className="rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg transition-colors hover:bg-fg">
                      {t.download}{ultima ? ` v${ultima.version}` : ''}
                    </a>
                    <Link href={withLang('/versoes', lang)} className="text-small text-muted hover:text-accent">{t.changes}</Link>
                  </div>
                ) : (
                  // eslint-disable-next-line @next/next/no-html-link-for-pages -- /comprar é route handler (redirect para o Stripe), não página
                  <a href="/comprar" className="mt-6 inline-flex rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg transition-colors hover:bg-fg">{t.buy(precoTexto(lang))}</a>
                )}
              </div>
            </CardLuz>
          </section>

          <Secao id="apoiar" titulo={t.support} lead={t.supportText(dolares(DOACAO.minimo, lang))} selo={t.supportBadge}>
            {doado > 0 && <p className="text-small">{t.donated(dolares(doado, lang))}</p>}
            {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- /doar é route handler (redirect para o Stripe), não página */}
            <a href="/doar" className="inline-flex self-start rounded-full border border-line px-5 py-2.5 text-small font-medium transition-colors hover:border-accent hover:text-accent">{t.donate}</a>
          </Secao>

          <Secao id="perfil" titulo={t.profile} lead={t.profileLead}>
            <AvatarForm url={perfil.avatar_url} username={perfil.username} />
            <ProfileForm username={perfil.username} email={auth.user.email ?? ''} />
          </Secao>

          <Secao id="contas" titulo={t.connected} lead={t.connectedLead}>
            {vinculo && (
              <p role="status" className={`rounded-tile border px-4 py-3 text-small ${vinculo.ok ? 'border-line' : 'border-danger/40 text-danger'}`}>{vinculo.message}</p>
            )}
            <ConnectedAccounts conectados={identities.map((i) => i.provider)} total={identities.length} />
          </Secao>

          <Secao id="beta" titulo={t.nav.beta} lead={t.betaLead}>
            <p className="text-muted">
              {liberado
                ? t.released(perfil.liberado_em ? data(perfil.liberado_em, lang) : '')
                : posicao ? t.position(posicao.posicao, posicao.total) : t.inQueue}
            </p>
            {liberado && (
              <div>
                <h3 className="mb-3 font-medium">{t.invites}</h3>
                <Invites convites={(convites as Convite[] | null) ?? []} saldo={perfil.convites} origin={origin} />
              </div>
            )}
          </Secao>

          <Secao id="sessao" titulo={t.nav.sessao} lead={t.sessionLead}>
            <form action={signOut}><button type="submit" className="rounded-full border border-line px-5 py-2.5 text-small font-medium transition-colors hover:border-accent hover:text-accent">{t.signOut}</button></form>
            <div className="border-t border-line pt-5"><DeleteAccount username={perfil.username} /></div>
          </Secao>
        </div>
      </div>
    </div>
  );
}

// Uma seção da conta: um cartão com título, uma linha explicando e o conteúdo.
function Secao({ id, titulo, lead, selo, children }: { id: string; titulo: string; lead: string; selo?: string; children: React.ReactNode }) {
  return (
    <section id={id} aria-labelledby={`${id}-titulo`} className="scroll-mt-24 rounded-island border border-line bg-surface p-6 sm:p-8">
      <div className="flex items-start justify-between gap-4">
        <div>
          <h2 id={`${id}-titulo`} className="text-title font-semibold">{titulo}</h2>
          <p className="mt-1 max-w-text text-small text-muted">{lead}</p>
        </div>
        {selo && <span className="shrink-0 rounded-full border border-line px-2.5 py-0.5 text-caption text-muted">{selo}</span>}
      </div>
      <div className="mt-6 flex flex-col gap-5">{children}</div>
    </section>
  );
}
