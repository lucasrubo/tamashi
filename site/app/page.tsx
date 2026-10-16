import Link from 'next/link';
import { BetaBadge } from '@/components/BetaBadge';
import { MagicLinkForm } from '@/components/auth/MagicLinkForm';
import { AuthButtons } from '@/components/auth/AuthButtons';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandLoop, IslandDemo } from '@/components/IslandDemo';
import { FeatureCard } from '@/components/FeatureCard';
import { Soul } from '@/components/Soul';
import { fetchReleases, formatDate } from '@/lib/releases';
import { JsonLd } from '@/components/JsonLd';
import { homeStructuredData } from '@/lib/structured';
import { Faq } from '@/components/Faq';

export const revalidate = 600;

const HERO_SCENES = [
  { expanded: false },
  { expanded: true, tab: 'Apps' },
  { expanded: true, tab: 'Pesquisa' },
  { expanded: true, tab: 'Controles' },
];

const FEATURES = [
  { take: 'pesquisa', tab: 'Pesquisa', title: 'Aperte Win e digite', text: 'A ilha abre direto na Pesquisa: apps, arquivos e Configurações do Windows.', href: '/recursos#pesquisa' },
  { take: 'apps', tab: 'Apps', title: 'Seus apps, do seu jeito', text: 'Fixe, arraste para reordenar e veja as janelas abertas. Clique direito traz a Jump List.', href: '/recursos#apps' },
  { take: 'controles', tab: 'Controles', title: 'Controles na mão', text: 'Saída de som, Bluetooth e Wi-Fi sem abrir as Configurações.', href: '/recursos#controles' },
  { take: 'config', tab: undefined, title: 'Do seu jeito', text: 'Cinco temas de cor, transparência ajustável e abrir só com clique.', href: '/recursos#config' },
] as const;

export default async function Home() {
  const latest = (await fetchReleases())?.[0];

  return (
    <div className="mx-auto max-w-page px-4 sm:px-6">
      <JsonLd data={homeStructuredData(latest?.version)} />
      <section aria-labelledby="hero-titulo" className="pt-block md:pt-24">
        <div className="flex flex-col gap-6 md:flex-row md:items-center md:justify-between md:gap-12">
          <div>
            <BetaBadge />
            <h1 id="hero-titulo" className="mt-6 max-w-3xl text-headline font-semibold tracking-tight md:text-display">
              A barra do Windows virou uma <span className="text-accent">ilha viva</span>.
            </h1>
            <p className="mt-6 max-w-text text-lead text-muted">
              Tamashi troca a barra de tarefas por uma ilha que abre quando você precisa: apps, pesquisa, controles e mídia, tudo com animação de verdade.
            </p>
            <div id="lista" className="mt-8 scroll-mt-24">
              <div className="flex flex-col gap-3">
                <MagicLinkForm />
                <AuthButtons />
              </div>
            </div>
          </div>
          <Soul budget="tiny" interactive label="A alma do Tamashi" className="order-first hidden h-28 w-14 shrink-0 sm:block md:order-none md:mr-8 md:h-56 md:w-28" />
        </div>
        <div className="mt-block">
          <DemoVideo
            take="hero" priority
            fallback={<div className="rounded-island bg-surface px-4 pt-4 pb-8 sm:px-8 sm:pt-8 md:pb-16"><IslandLoop scenes={HERO_SCENES} /></div>}
          />
        </div>
      </section>

      <section aria-labelledby="recursos-titulo" className="mt-section">
        <h2 id="recursos-titulo" className="text-heading font-semibold tracking-tight">Tudo a um gesto de distância</h2>
        {/* Celular: carrossel com rolagem lateral e encaixe; a partir do md, grade de 2. */}
        <div className="-mx-4 mt-block flex snap-x snap-mandatory scroll-px-4 gap-4 overflow-x-auto px-4 pb-2 sm:scroll-px-6 [scrollbar-width:none] sm:-mx-6 sm:px-6 md:mx-0 md:grid md:snap-none md:grid-cols-2 md:gap-x-12 md:gap-y-16 md:overflow-visible md:px-0 md:pb-0 [&::-webkit-scrollbar]:hidden">
          {FEATURES.map((f) => (
            <FeatureCard
              key={f.title} title={f.title} text={f.text} href={f.href}
              media={<DemoVideo take={f.take} fallback={<div className="rounded-island bg-surface p-4 sm:p-6"><IslandDemo scene={{ expanded: true, tab: f.tab }} /></div>} />}
            />
          ))}
        </div>
        <p className="mt-12">
          <Link href="/recursos" className="font-medium text-accent hover:underline">Ver todos os recursos →</Link>
        </p>
      </section>

      <section id="em-breve" aria-labelledby="em-breve-titulo" className="mt-section grid scroll-mt-24 items-center gap-8 border-t border-line pt-12 md:grid-cols-4">
        <div className="md:col-span-3">
          <p className="text-caption font-medium uppercase tracking-wider text-accent">Em breve</p>
          <h2 id="em-breve-titulo" className="mt-2 text-heading font-semibold tracking-tight">A Tama-chan vai te guiar</h2>
          <p className="mt-4 max-w-text text-muted">
            A alma do Tamashi ganha um papel novo: um passo a passo guiado para você conhecer cada canto da ilha, e um chat com IA para tirar dúvidas e fazer as coisas por você.
          </p>
        </div>
        <Soul budget="lite" cycle={['calm', 'thinking', 'happy']} interactive label="A alma do Tamashi" className="h-72 w-36 justify-self-center md:h-96 md:w-48 md:justify-self-end" />
      </section>

      <section id="faq" aria-labelledby="faq-titulo" className="mt-section scroll-mt-24">
        <h2 id="faq-titulo" className="text-heading font-semibold tracking-tight">Perguntas frequentes</h2>
        <Faq />
      </section>

      <section aria-labelledby="beta-titulo" className="mt-section border-t border-line pt-12">
        <h2 id="beta-titulo" className="text-heading font-semibold tracking-tight">Quer testar antes de todo mundo?</h2>
        <p className="mt-4 max-w-text text-muted">O beta é fechado e as vagas abrem aos poucos. Deixe seu e-mail e a gente te chama.</p>
        <div className="mt-8">
          <div className="flex flex-col gap-3">
            <MagicLinkForm />
            <AuthButtons />
          </div>
        </div>
        {latest && (
          <p className="mt-4 text-small text-muted">
            Última versão: <Link href="/versoes" className="text-fg hover:text-accent">v{latest.version}</Link> · {formatDate(latest.publishedAt)}
          </p>
        )}
      </section>
    </div>
  );
}
