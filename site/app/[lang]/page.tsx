import Link from 'next/link';
import { BetaBadge } from '@/components/BetaBadge';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandLoop } from '@/components/IslandDemo';
import { DiaDaIlha } from '@/components/home/DiaDaIlha';
import { PesquisaDemo, ControlesDemo } from '@/components/home/FacilDemos';
import { DockEstilos } from '@/components/home/DockEstilos';
import { CorDestaque } from '@/components/home/CorDestaque';
import { OrganizarWidgets } from '@/components/home/OrganizarWidgets';
import { FeitoJunto } from '@/components/home/FeitoJunto';
import { HOME } from '@/content/home';
import { Soul } from '@/components/Soul';
import { fetchReleases, formatDate } from '@/lib/releases';
import { JsonLd } from '@/components/JsonLd';
import { homeStructuredData } from '@/lib/structured';
import { Faq } from '@/components/Faq';
import { localized, withLang, type Lang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export const revalidate = 600;

const HERO_SCENES = [
  { expanded: false },
  { expanded: true, tab: 'Apps' },
  { expanded: true, tab: 'Pesquisa' },
  { expanded: true, tab: 'Controles' },
];

// O mesmo filme em 4:5 para o celular, onde o 16:9 encolhe demais para ler (site/videos, HeroVertical),
// com os textos na língua da página, como o 16:9 (lib/media, perLang).
const heroNarrow = (lang: Lang) => {
  const file = lang === 'pt' ? 'hero-vertical' : `hero-vertical-${lang}`;
  return { webm: `/media/${file}.webm`, mp4: `/media/${file}.mp4`, poster: `/media/${file}.jpg` };
};

// Textos da página fora dos capítulos (os capítulos estão em content/home).
const T = localized({
  pt: {
    hero: 'A barra do Windows virou uma ilha viva.',
    soul: 'A alma do Tamashi',
    soon: 'Em breve',
    soonTitle: 'A Tama vai te guiar',
    soonText: 'Um passo a passo guiado para você conhecer cada canto da ilha, e um chat com IA para tirar dúvidas e fazer as coisas por você.',
    faqTitle: 'Perguntas frequentes',
    faqMissing: 'Não achou sua dúvida?',
    faqAsk: 'Pergunte no feedback',
    faqAnswer: 'e a gente responde.',
    betaTitle: 'Quer testar antes de todo mundo?',
    betaText: 'O beta é fechado e as vagas abrem aos poucos. Deixe seu e-mail e a gente te chama.',
    latest: 'Última versão:',
    of: 'de',
  },
  en: {
    hero: 'The Windows taskbar, turned into a living island.',
    soul: 'Tamashi’s soul',
    soon: 'Coming soon',
    soonTitle: 'Tama will show you around',
    soonText: 'A guided walkthrough to get to know every corner of the island, and an AI chat to answer questions and get things done for you.',
    faqTitle: 'Frequently asked questions',
    faqMissing: 'Didn’t find your question?',
    faqAsk: 'Ask on the feedback board',
    faqAnswer: 'and we’ll answer.',
    betaTitle: 'Want to try it before everyone else?',
    betaText: 'The beta is closed and spots open up little by little. Leave your email and we’ll invite you.',
    latest: 'Latest version:',
    of: 'from',
  },
});

export default async function Home() {
  const lang = await getLang();
  const t = T[lang];
  const { VIVA, FACIL, JEITO, PRECO } = HOME[lang];
  const releases = await fetchReleases();
  const latest = releases?.[0];

  return (
    <div className="mx-auto max-w-page px-4 sm:px-6">
      <JsonLd data={homeStructuredData(lang, latest?.version)} />
      {/* O filme já apresenta a ilha (e termina na frase do título): o hero é o vídeo e o convite.
          O título fica para leitores de tela e busca. */}
      <section aria-labelledby="hero-titulo" className="pt-6 md:pt-8">
        <h1 id="hero-titulo" className="sr-only">{t.hero}</h1>
        {/* De ponta a ponta: a moldura do filme tem a cor do fundo da página, então o vídeo se
            funde com ela. A altura cabe na janela e o contain não corta a ilha em cima nem a
            Tama embaixo. O convite fica no menu ("Entrar na lista") e no fim da página. */}
        <div className="relative left-1/2 w-screen -translate-x-1/2">
          <DemoVideo
            take="hero" priority narrow={heroNarrow(lang)}
            className="mx-auto block aspect-[4/5] max-h-[calc(100svh-9rem)] w-full bg-bg object-contain sm:aspect-video"
            fallback={<div className="mx-auto max-w-page px-4 sm:px-6"><div className="rounded-island bg-surface px-4 pt-4 pb-8 sm:px-8 sm:pt-8 md:pb-16"><IslandLoop scenes={HERO_SCENES} /></div></div>}
          />
        </div>
        <div className="mt-6 flex justify-center"><BetaBadge /></div>
      </section>

      {/* Depois do filme, quatro capítulos com uma ideia cada: viva, fácil, do seu jeito, feito junto. */}
      <section aria-labelledby="viva-titulo" className="mt-section grid items-center gap-x-16 gap-y-12 md:grid-cols-[minmax(0,5fr)_minmax(0,6fr)]">
        <div>
          <h2 id="viva-titulo" className="text-headline font-semibold tracking-tight">{VIVA.titulo}</h2>
          <p className="mt-4 max-w-text text-lead text-muted">{VIVA.texto}</p>
          <dl className="mt-8 grid gap-5">
            {VIVA.pontos.map((p) => (
              <div key={p.titulo}>
                <dt className="font-medium">{p.titulo}</dt>
                <dd className="mt-1 text-muted">{p.texto}</dd>
              </div>
            ))}
          </dl>
        </div>
        <DiaDaIlha lang={lang} />
      </section>

      <section aria-labelledby="facil-titulo" className="mt-section">
        <div className="grid gap-x-16 gap-y-10 md:grid-cols-2">
          <div>
            <h2 id="facil-titulo" className="flex flex-wrap items-center gap-x-3 gap-y-2 text-headline font-semibold tracking-tight">
              <span>{FACIL.titulo.antes}</span>
              <kbd className="inline-flex items-center rounded-key border border-line bg-surface px-3 font-sans text-heading font-medium shadow-key">{FACIL.titulo.tecla}</kbd>
              <span>{FACIL.titulo.depois}</span>
            </h2>
            <p className="mt-4 max-w-text text-lead text-muted">{FACIL.texto}</p>
            <div className="mt-8"><PesquisaDemo lang={lang} /></div>
          </div>
          <div className="md:pt-24">
            <h3 className="text-title font-semibold">{FACIL.controlesTitulo}</h3>
            <p className="mt-1.5 text-muted">{FACIL.controlesTexto}</p>
            <div className="mt-6"><ControlesDemo lang={lang} /></div>
            <Link href={withLang('/recursos', lang)} className="mt-8 inline-flex font-medium text-accent hover:underline">{FACIL.link}</Link>
          </div>
        </div>
      </section>

      <section aria-labelledby="jeito-titulo" className="mt-section">
        <h2 id="jeito-titulo" className="text-headline font-semibold tracking-tight">{JEITO.titulo}</h2>
        <p className="mt-4 max-w-text text-lead text-muted">{JEITO.texto}</p>
        <div className="mt-block"><DockEstilos lang={lang} /></div>
        <p className="mt-6 text-small text-muted">{JEITO.emBreve}</p>
        <div className="mt-section grid gap-x-16 gap-y-12 md:grid-cols-2">
          <div>
            <h3 className="text-title font-semibold">{JEITO.corTitulo}</h3>
            <p className="mt-1.5 max-w-text text-muted">{JEITO.corTexto}</p>
            <div className="mt-6"><CorDestaque lang={lang} /></div>
          </div>
          <div>
            <h3 className="text-title font-semibold">{JEITO.organizarTitulo}</h3>
            <p className="mt-1.5 max-w-text text-muted">{JEITO.organizarTexto}</p>
            <div className="mt-6"><OrganizarWidgets lang={lang} /></div>
          </div>
        </div>
      </section>

      <section aria-labelledby="junto-titulo" className="mt-section">
        <FeitoJunto releases={releases} lang={lang} />
      </section>

      <section id="em-breve" aria-labelledby="em-breve-titulo" className="mt-section grid scroll-mt-24 items-center gap-8 rounded-island bg-surface px-6 py-10 sm:px-10 md:grid-cols-[auto_1fr] md:gap-12">
        <Soul budget="lite" cycle={['calm', 'thinking', 'happy']} interactive label={t.soul} className="h-56 w-28 justify-self-center md:h-64 md:w-32" />
        <div>
          <p className="text-small font-medium text-accent">{t.soon}</p>
          <h2 id="em-breve-titulo" className="mt-1 text-heading font-semibold tracking-tight">{t.soonTitle}</h2>
          <p className="mt-4 max-w-text text-muted">
            {t.soonText}
          </p>
        </div>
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

      <section id="lista" aria-labelledby="beta-titulo" className="mt-section flex scroll-mt-24 flex-col items-center text-center">
        <h2 id="beta-titulo" className="text-heading font-semibold tracking-tight">{t.betaTitle}</h2>
        <p className="mt-4 max-w-text text-muted">{t.betaText}</p>
        <p className="mt-6 max-w-text rounded-full border border-line px-5 py-2.5 text-small">{PRECO}</p>
        <div className="mt-8 flex w-full justify-center">
          <MagicLinkForm aside={<AuthButtons icones />} />
        </div>
        {latest && (
          <p className="mt-2 text-small text-muted">
            {t.latest} <Link href={withLang('/versoes', lang)} className="text-fg hover:text-accent">v{latest.version}</Link>, {t.of} {formatDate(latest.publishedAt, lang)}
          </p>
        )}
      </section>
    </div>
  );
}
