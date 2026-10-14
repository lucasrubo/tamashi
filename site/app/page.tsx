import Link from 'next/link';
import { BetaBadge } from '@/components/BetaBadge';
import { WaitlistForm } from '@/components/WaitlistForm';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandLoop, IslandDemo } from '@/components/IslandDemo';
import { FeatureCard } from '@/components/FeatureCard';
import { fetchReleases, formatDate } from '@/lib/releases';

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
  { take: 'config', tab: 'Apps', title: 'Do seu jeito', text: 'Cinco temas de cor, transparência ajustável e abrir só com clique.', href: '/recursos#config' },
] as const;

export default async function Home() {
  const latest = (await fetchReleases())?.[0];

  return (
    <>
      <section className="mx-auto flex max-w-6xl flex-col items-center px-4 pt-20 text-center">
        <BetaBadge />
        <h1 className="mt-6 max-w-3xl text-5xl font-semibold tracking-tight sm:text-6xl">
          A barra do Windows virou uma <span className="text-accent">ilha viva</span>.
        </h1>
        <p className="mt-5 max-w-xl text-lg text-muted">
          Tamashi troca a barra de tarefas por uma ilha que abre quando você precisa: apps, pesquisa, controles e mídia, tudo com animação de verdade.
        </p>
        <div id="lista" className="mt-8 flex w-full justify-center scroll-mt-24">
          <WaitlistForm />
        </div>
        <div className="mt-12 w-full">
          <DemoVideo take="hero" priority fallback={<div className="py-10"><IslandLoop scenes={HERO_SCENES} /></div>} />
        </div>
      </section>

      <section className="mx-auto mt-28 max-w-6xl px-4">
        <h2 className="text-3xl font-semibold tracking-tight">Tudo a um gesto de distância</h2>
        <div className="mt-8 grid gap-5 sm:grid-cols-2">
          {FEATURES.map((f) => (
            <FeatureCard
              key={f.title} title={f.title} text={f.text} href={f.href}
              media={<DemoVideo take={f.take} fallback={<div className="flex aspect-video items-center bg-bg p-4"><IslandDemo scene={{ expanded: true, tab: f.tab }} /></div>} />}
            />
          ))}
        </div>
        <p className="mt-6 text-center">
          <Link href="/recursos" className="text-accent hover:underline">Ver todos os recursos →</Link>
        </p>
      </section>

      <section id="em-breve" className="mx-auto mt-28 max-w-6xl scroll-mt-24 px-4">
        <div className="flex flex-col items-center gap-8 rounded-[22px] border border-line bg-surface/40 p-8 md:flex-row">
          <img src="/alma/branco/oi.webp" alt="Tama-chan" loading="lazy" className="size-28 shrink-0 object-contain" />
          <div>
            <span className="text-xs font-medium uppercase tracking-wider text-accent">Em breve</span>
            <h2 className="mt-2 text-2xl font-semibold">A Tama-chan vai te guiar</h2>
            <p className="mt-2 text-muted">
              A alma do Tamashi ganha um papel novo: um passo a passo guiado para você conhecer cada canto da ilha, e um chat com IA para tirar dúvidas e fazer as coisas por você.
            </p>
          </div>
        </div>
      </section>

      <section className="mx-auto mt-28 flex max-w-3xl flex-col items-center px-4 text-center">
        <h2 className="text-3xl font-semibold tracking-tight">Quer testar antes de todo mundo?</h2>
        <p className="mt-3 text-muted">O beta é fechado e as vagas abrem aos poucos. Deixe seu e-mail e a gente te chama.</p>
        <div className="mt-6 flex w-full justify-center"><WaitlistForm /></div>
        {latest && (
          <p className="mt-6 text-sm text-muted">
            Última versão: <Link href="/versoes" className="text-fg hover:text-accent">v{latest.version}</Link> · {formatDate(latest.publishedAt)}
          </p>
        )}
      </section>
    </>
  );
}
