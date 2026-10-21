import Link from 'next/link';
import { BetaBadge } from '@/components/BetaBadge';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandLoop } from '@/components/IslandDemo';
import { FeatureCard } from '@/components/FeatureCard';
import { Soul } from '@/components/Soul';
import { fetchReleases, formatDate } from '@/lib/releases';
import { JsonLd } from '@/components/JsonLd';
import { homeStructuredData } from '@/lib/structured';
import { Faq } from '@/components/Faq';
import { localized, withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export const revalidate = 600;

const HERO_SCENES = [
  { expanded: false },
  { expanded: true, tab: 'Apps' },
  { expanded: true, tab: 'Pesquisa' },
  { expanded: true, tab: 'Controles' },
];

// O mesmo filme em 4:5 para o celular, onde o 16:9 encolhe demais para ler (site/videos, HeroVertical).
const HERO_NARROW = { webm: '/media/hero-vertical.webm', mp4: '/media/hero-vertical.mp4', poster: '/media/hero-vertical.jpg' };

// Cada recurso com um quadro do filme do hero (site/videos), para a página mostrar a ilha de hoje.
const FEATURES = [
  { image: '/media/recurso-pesquisa.jpg', href: '/recursos#pesquisa' },
  { image: '/media/recurso-apps.jpg', href: '/recursos#apps' },
  { image: '/media/recurso-controles.jpg', href: '/recursos#controles' },
  { image: '/media/recurso-claude.jpg', href: '/recursos' },
  { image: '/media/recurso-temas.jpg', href: '/recursos#config' },
  { image: '/media/recurso-widget.jpg', href: '/recursos#notificacoes' },
] as const;

// Textos na ordem da página; features segue a ordem de FEATURES.
const T = localized({
  pt: {
    hero: 'A barra do Windows virou uma ilha viva.',
    features: [
      { title: 'Aperte Win e digite', text: 'Apps, arquivos, contas e a web numa busca só.' },
      { title: 'Seus apps, do seu jeito', text: 'Fixe, arraste para reordenar e veja as janelas abertas.' },
      { title: 'Controles na mão', text: 'Som, Bluetooth e Wi-Fi sem abrir as Configurações.' },
      { title: 'O Claude na ilha', text: 'Veja o que ele está fazendo e responda pedidos de permissão num clique.' },
      { title: 'Com a sua cara', text: 'Cinco cores de destaque, tema e transparência.' },
      { title: 'Painéis na borda', text: 'Mande um painel para um canto da tela e ele vira widget.' },
    ],
    featuresTitle: 'Tudo a um gesto de distância',
    allFeatures: 'Ver todos os recursos',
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
    features: [
      { title: 'Press Win and type', text: 'Apps, files, accounts and the web in a single search.' },
      { title: 'Your apps, your way', text: 'Pin, drag to reorder and see your open windows.' },
      { title: 'Controls at hand', text: 'Sound, Bluetooth and Wi-Fi without opening Settings.' },
      { title: 'Claude on the island', text: 'See what it’s doing and answer permission requests in one click.' },
      { title: 'Make it yours', text: 'Five accent colors, theme and transparency.' },
      { title: 'Panels on the edge', text: 'Send a panel to a corner of the screen and it becomes a widget.' },
    ],
    featuresTitle: 'Everything one gesture away',
    allFeatures: 'See all features',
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
  const latest = (await fetchReleases())?.[0];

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
            take="hero" priority narrow={HERO_NARROW}
            className="mx-auto block aspect-[4/5] max-h-[calc(100svh-9rem)] w-full bg-bg object-contain sm:aspect-video"
            fallback={<div className="mx-auto max-w-page px-4 sm:px-6"><div className="rounded-island bg-surface px-4 pt-4 pb-8 sm:px-8 sm:pt-8 md:pb-16"><IslandLoop scenes={HERO_SCENES} /></div></div>}
          />
        </div>
        <div className="mt-6 flex justify-center"><BetaBadge /></div>
      </section>

      <section aria-labelledby="recursos-titulo" className="mt-section">
        <div className="flex flex-wrap items-end justify-between gap-x-8 gap-y-3">
          <h2 id="recursos-titulo" className="text-heading font-semibold tracking-tight">{t.featuresTitle}</h2>
          <Link href={withLang('/recursos', lang)} className="font-medium text-accent hover:underline">{t.allFeatures}</Link>
        </div>
        {/* Celular: carrossel com rolagem lateral e encaixe; tablet, grade de 2; computador, de 3. */}
        <div className="-mx-4 mt-block flex snap-x snap-mandatory scroll-px-4 gap-4 overflow-x-auto px-4 pb-2 sm:scroll-px-6 [scrollbar-width:none] sm:-mx-6 sm:px-6 md:mx-0 md:grid md:snap-none md:grid-cols-2 md:gap-x-8 md:gap-y-12 md:overflow-visible md:px-0 md:pb-0 lg:grid-cols-3 [&::-webkit-scrollbar]:hidden">
          {FEATURES.map((f, i) => <FeatureCard key={f.image} image={f.image} href={withLang(f.href, lang)} {...t.features[i]} />)}
        </div>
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
