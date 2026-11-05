import Link from 'next/link';
import type { ReactNode } from 'react';
import { DiaDaIlha } from '@/components/home/DiaDaIlha';
import { PesquisaDemo, ControlesDemo } from '@/components/home/FacilDemos';
import { DockEstilos } from '@/components/home/DockEstilos';
import { CorDestaque } from '@/components/home/CorDestaque';
import { OrganizarWidgets } from '@/components/home/OrganizarWidgets';
import { FeitoJunto } from '@/components/home/FeitoJunto';
import { HeroFilme } from '@/components/home/HeroFilme';
import { Letreiro, type ItemLetreiro } from '@/components/home/Letreiro';
import { CardLuz, LinhaCores, PixelCanto, PixelRastro } from '@/components/home/Pixels';
import { HOME } from '@/content/home';
import { Soul } from '@/components/Soul';
import { fetchReleases, formatDate, type Release } from '@/lib/releases';
import { fetchAtivosHoje } from '@/lib/ativos';
import { JsonLd } from '@/components/JsonLd';
import { homeStructuredData } from '@/lib/structured';
import { Faq } from '@/components/Faq';
import { precoTexto } from '@/lib/compra';
import { localized, withLang, type Lang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export const revalidate = 600;

// O mesmo filme em 4:5 para o celular, onde o 16:9 encolhe demais para ler (site/videos, HeroVertical),
// com os textos na língua da página, como o 16:9 (lib/media, perLang).
const heroNarrow = (lang: Lang) => {
  const file = lang === 'pt' ? 'hero-vertical' : `hero-vertical-${lang}`;
  return { webm: `/media/${file}.webm`, mp4: `/media/${file}.mp4`, poster: `/media/${file}.jpg` };
};

// Textos da página fora dos capítulos (os capítulos estão em content/home).
const T = localized({
  pt: {
    hero: 'A barra do Windows virou uma ilha viva',
    heroLead: 'Apps, pesquisa, controles, mídia e o Claude numa ilha que abre quando você precisa e some quando não.',
    novo: 'Novo na',
    buy: (p: string) => `Comprar por ${p}`,
    features: 'Ver recursos',
    heroNote: 'Pagamento único · Windows 11 · todas as versões futuras',
    ticker: 'Últimas versões do Tamashi',
    releasesCount: (n: number): string => (n === 1 ? 'versão lançada' : 'versões lançadas'),
    activeToday: (n: number): string => (n === 1 ? 'computador com o Tamashi hoje' : 'computadores com o Tamashi hoje'),
    platform: 'Tudo na ilha',
    platformLead: 'Cada canto da barra de tarefas, repensado para caber num gesto.',
    soul: 'A alma do Tamashi',
    soon: 'Em breve',
    soonTitle: 'A Tama vai te guiar',
    soonText: 'Um passo a passo guiado para você conhecer cada canto da ilha, e um chat com IA para tirar dúvidas e fazer as coisas por você.',
    priceEyebrow: 'Licença vitalícia',
    priceTitle: 'Pague uma vez. É seu.',
    priceOnce: 'pagamento único, em dólar',
    priceItems: ['Todas as versões futuras, sem assinatura', 'Download na hora, direto na sua conta', 'Atualiza sozinho e avisa na ilha', 'Ideias e bugs viram versões novas'],
    latest: 'Última versão:',
    of: 'de',
    faqTitle: 'Perguntas frequentes',
    faqMissing: 'Não achou sua dúvida?',
    faqAsk: 'Pergunte no feedback',
    faqAnswer: 'e a gente responde.',
  },
  en: {
    hero: 'The Windows taskbar, turned into a living island',
    heroLead: 'Apps, search, controls, media and Claude on an island that opens when you need it and gets out of the way when you don’t.',
    novo: 'New in',
    buy: (p: string) => `Buy for ${p}`,
    features: 'See features',
    heroNote: 'One-time payment · Windows 11 · every future version',
    ticker: 'Latest Tamashi releases',
    releasesCount: (n: number): string => (n === 1 ? 'release shipped' : 'releases shipped'),
    activeToday: (n: number): string => (n === 1 ? 'PC running Tamashi today' : 'PCs running Tamashi today'),
    platform: 'Everything on the island',
    platformLead: 'Every corner of the taskbar, rethought to fit in a single gesture.',
    soul: 'Tamashi’s soul',
    soon: 'Coming soon',
    soonTitle: 'Tama will show you around',
    soonText: 'A guided walkthrough to get to know every corner of the island, and an AI chat to answer questions and get things done for you.',
    priceEyebrow: 'Lifetime license',
    priceTitle: 'Pay once. It’s yours.',
    priceOnce: 'one-time payment, in US dollars',
    priceItems: ['Every future version, no subscription', 'Download right away, from your account', 'Updates itself and lets you know on the island', 'Ideas and bugs turn into new releases'],
    latest: 'Latest version:',
    of: 'from',
    faqTitle: 'Frequently asked questions',
    faqMissing: 'Didn’t find your question?',
    faqAsk: 'Ask on the feedback board',
    faqAnswer: 'and we’ll answer.',
  },
});

const BOTAO = 'inline-flex items-center justify-center rounded-full px-5 py-2.5 text-small font-medium transition-colors';
const PRIMARIO = `${BOTAO} bg-accent text-bg hover:bg-fg`;
const SECUNDARIO = `${BOTAO} border border-line bg-surface hover:border-accent`;

// /comprar é route handler (redirect para o Stripe), não página: <a>, não <Link>.
function Comprar({ lang, className = PRIMARIO }: { lang: Lang; className?: string }) {
  // eslint-disable-next-line @next/next/no-html-link-for-pages -- route handler; o catch-all [...resto] confunde a regra
  return <a href="/comprar" className={className}>{T[lang].buy(precoTexto(lang))}</a>;
}

// Uma célula da grade "Tudo na ilha": a demo num card que acende com o cursor, e o texto embaixo.
function Recurso({ titulo, texto, demo, link, id }: { titulo: ReactNode; texto: string; demo: ReactNode; link?: ReactNode; id?: string }) {
  return (
    <div className="flex min-w-0 flex-col py-6 sm:p-8 md:p-10">
      <CardLuz className="bg-bg">
        <div aria-hidden className="absolute inset-0 bg-pixels" />
        <PixelRastro />
        <div className="relative p-3 sm:p-6">{demo}</div>
      </CardLuz>
      <div className="mt-8 text-center">
        <h3 id={id} className="text-heading font-semibold tracking-tight">{titulo}</h3>
        <p className="mx-auto mt-3 max-w-text text-muted">{texto}</p>
        {link && <div className="mt-6 flex flex-wrap justify-center gap-3">{link}</div>}
      </div>
    </div>
  );
}

// O letreiro: quantos usam hoje (só se já tem alguém), quantas versões e as notas das últimas.
function letreiro(releases: Release[] | null, ativos: number | null, lang: Lang): ItemLetreiro[] {
  const t = T[lang];
  return [
    ...(ativos ? [{ titulo: ativos.toLocaleString(lang === 'en' ? 'en-US' : 'pt-BR'), detalhe: t.activeToday(ativos), destaque: true }] : []),
    ...(releases?.length ? [{ titulo: `+${releases.length}`, detalhe: t.releasesCount(releases.length), destaque: true }] : []),
    ...(releases ?? []).slice(0, 12).map((r) => ({ titulo: r.notes[0] ?? `v${r.version}`, detalhe: `v${r.version} · ${formatDate(r.publishedAt, lang)}` })),
  ];
}

export default async function Home() {
  const lang = await getLang();
  const t = T[lang];
  const { VIVA, FACIL, JEITO } = HOME[lang];
  const [releases, ativos] = await Promise.all([fetchReleases(), fetchAtivosHoje()]);
  const latest = releases?.[0];

  return (
    <div className="mx-auto max-w-page px-4 sm:px-6">
      <JsonLd data={homeStructuredData(lang, latest?.version)} />

      <section aria-labelledby="hero-titulo" className="flex flex-col items-center pt-10 text-center md:pt-16">
        {latest && (
          <Link href={withLang('/versoes', lang)} className="group inline-flex max-w-full items-center gap-2 rounded-full sm:max-w-xl border border-line bg-surface py-1 pr-2 pl-3 text-small transition-colors hover:border-accent">
            <span aria-hidden className="size-1.5 shrink-0 animate-pulse rounded-full bg-accent" />
            <span className="truncate"><span className="text-muted">{t.novo} v{latest.version}:</span> {latest.notes[0]}</span>
            <span aria-hidden className="grid size-5 shrink-0 place-items-center rounded-full bg-fg/10 transition-transform group-hover:translate-x-0.5">›</span>
          </Link>
        )}
        <h1 id="hero-titulo" className="mt-6 max-w-[16ch] text-headline font-semibold tracking-tight text-balance sm:text-display md:text-[4.5rem] md:leading-[1.05]">{t.hero}</h1>
        <p className="mt-6 max-w-text text-lead text-muted text-balance">{t.heroLead}</p>
        <div className="mt-8 flex w-full max-w-md flex-col gap-3 sm:w-auto sm:max-w-none sm:flex-row">
          <Comprar lang={lang} />
          <Link href={withLang('/recursos', lang)} className={SECUNDARIO}>{t.features}</Link>
        </div>
        <p className="mt-4 text-small text-muted">{t.heroNote}</p>
      </section>

      {/* A Tama espia por trás do filme, como o mascote em cima de um card. */}
      <section aria-label={t.hero} className="mt-12">
        <HeroFilme narrow={heroNarrow(lang)} />
      </section>

      <Letreiro itens={letreiro(releases, ativos, lang)} rotulo={t.ticker} />

      <section aria-labelledby="ilha-titulo" className="mt-section">
        <div className="text-center">
          <h2 id="ilha-titulo" className="text-headline font-semibold tracking-tight sm:text-display">{t.platform}</h2>
          <p className="mx-auto mt-4 max-w-text text-lead text-muted">{t.platformLead}</p>
        </div>

        {/* As linhas-guia verticais emolduram a grade; a linha colorida separa as faixas. */}
        <div className="mt-block border-x border-line">
          <div className="grid md:grid-cols-2 md:divide-x md:divide-line">
            <Recurso
              titulo={VIVA.titulo} texto={VIVA.texto} demo={<DiaDaIlha lang={lang} />}
              link={<ul className="grid gap-2 text-left text-small sm:grid-cols-3">{VIVA.pontos.map((p) => <li key={p.titulo} className="rounded-tile border border-line px-3 py-2"><span className="font-medium">{p.titulo}</span></li>)}</ul>}
            />
            <Recurso
              titulo={<span className="inline-flex flex-wrap items-center justify-center gap-x-3 gap-y-2">
                <span>{FACIL.titulo.antes}</span>
                <kbd className="inline-flex items-center rounded-key border border-line bg-surface px-3 font-sans text-title font-medium shadow-key">{FACIL.titulo.tecla}</kbd>
                <span>{FACIL.titulo.depois}</span>
              </span>}
              texto={FACIL.texto} demo={<PesquisaDemo lang={lang} />}
              link={<Link href={withLang('/atalhos', lang)} className={SECUNDARIO}>{lang === 'en' ? 'Shortcuts' : 'Atalhos'}</Link>}
            />
          </div>
          <LinhaCores />
          <div className="grid md:grid-cols-2 md:divide-x md:divide-line">
            <Recurso
              titulo={FACIL.controlesTitulo} texto={FACIL.controlesTexto} demo={<ControlesDemo lang={lang} />}
              link={<Link href={withLang('/recursos', lang)} className={SECUNDARIO}>{FACIL.link}</Link>}
            />
            <Recurso titulo={JEITO.corTitulo} texto={JEITO.corTexto} demo={<CorDestaque lang={lang} />} />
          </div>
          <LinhaCores />
          <Recurso titulo={JEITO.titulo} texto={`${JEITO.texto} ${JEITO.emBreve}`} demo={<DockEstilos lang={lang} />} />
          <LinhaCores />
          <div className="grid md:grid-cols-2 md:divide-x md:divide-line">
            <Recurso titulo={JEITO.organizarTitulo} texto={JEITO.organizarTexto} demo={<OrganizarWidgets lang={lang} />} />
            <Recurso
              id="em-breve" titulo={t.soonTitle} texto={t.soonText}
              demo={<div className="flex flex-col items-center py-4">
                <span className="rounded-full border border-accent/40 px-3 py-1 text-caption font-medium text-accent">{t.soon}</span>
                <Soul budget="lite" cycle={['calm', 'thinking', 'happy']} interactive label={t.soul} className="mt-4 h-56 w-28" />
              </div>}
            />
          </div>
        </div>
      </section>

      <section aria-labelledby="junto-titulo" className="mt-section">
        <FeitoJunto releases={releases} lang={lang} />
      </section>

      <section id="preco" aria-labelledby="preco-titulo" className="mt-section scroll-mt-24">
        <CardLuz className="bg-bg">
          <div aria-hidden className="absolute inset-0 bg-pixels" />
          <PixelRastro />
          <PixelCanto lado="esquerda" className="absolute top-5 left-5" />
          <PixelCanto lado="direita" className="absolute top-5 right-5" />
          <div className="relative grid gap-10 px-6 py-12 sm:px-12 md:grid-cols-2 md:items-center md:py-16">
            <div>
              <p className="text-small font-medium text-accent">{t.priceEyebrow}</p>
              <h2 id="preco-titulo" className="mt-2 text-headline font-semibold tracking-tight">{t.priceTitle}</h2>
              <p className="mt-6 flex items-baseline gap-3">
                <span className="text-[4rem] leading-none font-semibold tracking-tight tabular-nums">{precoTexto(lang)}</span>
              </p>
              <p className="mt-2 text-small text-muted">{t.priceOnce}</p>
              <Comprar lang={lang} className={`${PRIMARIO} mt-8`} />
            </div>
            <div>
              <ul className="grid gap-4">
                {t.priceItems.map((item) => (
                  <li key={item} className="flex items-start gap-3">
                    <svg viewBox="0 0 16 16" aria-hidden className="mt-1 size-4 shrink-0 text-accent"><path d="M3 8.5 6.5 12 13 4.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" /></svg>
                    <span>{item}</span>
                  </li>
                ))}
              </ul>
              {latest && (
                <p className="mt-8 border-t border-line pt-6 text-small text-muted">
                  {t.latest} <Link href={withLang('/versoes', lang)} className="text-fg hover:text-accent">v{latest.version}</Link>, {t.of} {formatDate(latest.publishedAt, lang)}
                </p>
              )}
            </div>
          </div>
        </CardLuz>
      </section>

      <section id="faq" aria-labelledby="faq-titulo" className="mt-section grid scroll-mt-24 gap-x-16 gap-y-8 md:grid-cols-[minmax(0,1fr)_minmax(0,2fr)]">
        <div className="md:sticky md:top-24 md:self-start">
          <h2 id="faq-titulo" className="text-heading font-semibold tracking-tight">{t.faqTitle}</h2>
          <p className="mt-4 text-muted">
            {t.faqMissing} <Link href={withLang('/feedback', lang)} className="font-medium text-fg hover:text-accent">{t.faqAsk}</Link> {t.faqAnswer}
          </p>
        </div>
        <Faq lang={lang} />
      </section>
    </div>
  );
}
