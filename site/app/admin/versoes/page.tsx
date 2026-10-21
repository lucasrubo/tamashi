import Link from 'next/link';
import { requireAdmin } from '@/lib/admin/guard';
import { supabaseEnv } from '@/lib/supabase';
import { formatDate, mediaUrl, splitNotes } from '@/lib/releases';
import { EnviarMidia, LimparSoltos, MidiaItem } from '@/components/admin/MidiaRelease';

type Midia = { id: number; path: string; kind: string; legenda: string; item: number | null };
type Linha = { id: number; version: string; notes: string; published_at: string; release_media: Midia[] | null };
type Params = { versao?: string | string[] };

const ERRO = 'Não deu para carregar agora.';

export default async function VersoesAdminPage({ searchParams }: { searchParams: Promise<Params> }) {
  const supabase = await requireAdmin();
  const sp = await searchParams;
  const pedida = typeof sp.versao === 'string' ? sp.versao : '';

  const { data, error } = await supabase
    .from('releases')
    .select('id,version,notes,published_at,release_media(id,path,kind,legenda,item)')
    .order('published_at', { ascending: false })
    .order('posicao', { referencedTable: 'release_media', ascending: true })
    .order('id', { referencedTable: 'release_media', ascending: true })
    .limit(100);
  const releases = (data ?? []) as Linha[];
  const base = supabaseEnv()?.url ?? '';

  if (error) return <p role="status" className="text-muted">{ERRO}</p>;
  if (!releases.length) return <p className="text-muted">Nenhuma versão publicada ainda.</p>;

  const atual = releases.find((r) => r.version === pedida) ?? releases[0];
  const notas = splitNotes(atual.notes ?? '');
  const midias = atual.release_media ?? [];

  return (
    <div className="grid gap-10 lg:grid-cols-[12rem_1fr]">
      <nav aria-label="Versões" className="flex flex-wrap gap-2 lg:flex-col lg:gap-1">
        {releases.map((r) => {
          const n = r.release_media?.length ?? 0;
          const sel = r.id === atual.id;
          return (
            <Link key={r.id} href={`/admin/versoes?versao=${encodeURIComponent(r.version)}`} aria-current={sel ? 'page' : undefined}
              className={`flex items-baseline justify-between gap-3 rounded-key px-3 py-1.5 text-small ${sel ? 'bg-surface font-medium text-accent' : 'text-muted hover:text-fg'}`}>
              <span>v{r.version}</span>
              {n > 0 && <span className="text-caption text-muted">{n}</span>}
            </Link>
          );
        })}
      </nav>

      <section className="flex min-w-0 flex-col gap-8">
        <header>
          <div className="flex flex-wrap items-baseline gap-x-3">
            <h2 className="text-title font-semibold">v{atual.version}</h2>
            <time className="text-small text-muted" dateTime={atual.published_at}>{formatDate(new Date(atual.published_at))}</time>
            <Link href="/versoes" className="text-small text-accent underline">Ver no site</Link>
          </div>
          <ol className="mt-4 list-decimal space-y-1 pl-5 text-small marker:text-muted">
            {notas.map((n, i) => <li key={i}>{n}</li>)}
          </ol>
        </header>

        <EnviarMidia releaseId={atual.id} notas={notas} />
        <LimparSoltos releaseId={atual.id} />

        {midias.length === 0 ? (
          <p className="text-small text-muted">Essa versão ainda não tem imagens nem vídeos.</p>
        ) : (
          <ul className="grid gap-6 sm:grid-cols-2">
            {midias.map((m, i) => (
              <MidiaItem key={`${m.id}:${m.legenda}:${m.item}`} id={m.id} src={mediaUrl(base, m.path)} kind={m.kind === 'video' ? 'video' : 'imagem'}
                legenda={m.legenda} item={m.item} notas={notas} primeira={i === 0} ultima={i === midias.length - 1} />
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
