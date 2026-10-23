import Link from 'next/link';
import { HOME } from '@/content/home';
import { withLang, type Lang } from '@/lib/i18n';
import { formatDate, releasesNosUltimosDias, type Release } from '@/lib/releases';

// O caminho de um pedido e, ao lado, as versões de verdade. Sem versões (banco fora), só o caminho.
export function FeitoJunto({ releases, lang }: { releases: Release[] | null; lang: Lang }) {
  const { JUNTO } = HOME[lang];
  const ultimas = releases?.slice(0, 3) ?? [];
  return (
    <div className={`grid gap-x-16 gap-y-12 ${ultimas.length ? 'md:grid-cols-2' : ''}`}>
      <div>
        <h2 id="junto-titulo" className="text-headline font-semibold tracking-tight">{JUNTO.titulo}</h2>
        <p className="mt-4 max-w-text text-lead text-muted">{JUNTO.texto}</p>
        <ol className="mt-8 grid gap-3">
          {JUNTO.caminho.map((passo, i) => (
            <li key={passo} className="flex items-center gap-4">
              <span className="grid size-8 shrink-0 place-items-center rounded-full bg-surface text-small text-muted ring-1 ring-line tabular-nums">{i + 1}</span>
              <span>{passo}</span>
            </li>
          ))}
        </ol>
        <Link href={withLang('/feedback', lang)} className="mt-8 inline-flex font-medium text-accent hover:underline">{JUNTO.link}</Link>
      </div>
      {ultimas.length > 0 && releases && (
        <div className="md:pt-3">
          <h3 className="text-title font-semibold">{JUNTO.versoesTitulo}</h3>
          <p className="mt-1 text-small text-muted">{JUNTO.ritmo(releasesNosUltimosDias(releases, 30))}</p>
          <ul className="mt-6 border-t border-line">
            {ultimas.map((r) => (
              <li key={r.version} className="grid grid-cols-[4.5rem_minmax(0,1fr)] gap-4 border-b border-line py-4">
                <Link href={withLang('/versoes', lang)} className="font-medium tabular-nums hover:text-accent">v{r.version}</Link>
                <div className="min-w-0">
                  <p className="truncate">{r.notes[0]}</p>
                  <p className="mt-0.5 text-small text-muted">{formatDate(r.publishedAt, lang)}</p>
                </div>
              </li>
            ))}
          </ul>
          <Link href={withLang('/versoes', lang)} className="mt-4 inline-flex text-small font-medium text-accent hover:underline">{JUNTO.todas}</Link>
        </div>
      )}
    </div>
  );
}
