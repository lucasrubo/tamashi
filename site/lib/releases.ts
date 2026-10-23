import { supabaseEnv, restHeaders } from './supabase';
import { HTML_LANG, type Lang } from './i18n';

export type Midia = { src: string; kind: 'imagem' | 'video'; legenda: string; item: number | null };
export type Release = { version: string; notes: string[]; publishedAt: Date; media: Midia[] };
type MediaRow = { path: string; kind: string; legenda: string; item: number | null };
type Row = { version: string; notes: string; published_at: string; release_media?: MediaRow[] | null };

export const MEDIA_BUCKET = 'release-media';

// Só o que o site mostra: a url do instalador nunca sai do banco por aqui.
// A ordem da galeria vem pronta do banco, (posicao, id) como no painel.
export const RELEASES_QUERY =
  'select=version,notes,published_at,release_media(path,kind,legenda,item)' +
  '&order=published_at.desc&release_media.order=posicao.asc,id.asc';

export function splitNotes(notes: string): string[] {
  const lines = notes.split(/\r?\n/).map((l) => l.replace(/^\s*[-*•]\s*/, '').trim()).filter(Boolean);
  const items = lines.length === 1 ? lines[0].split(/;\s+/).map((s) => s.trim()).filter(Boolean) : lines;
  return items.length ? items : ['Melhorias e correções'];
}

export function mediaUrl(base: string, path: string): string {
  return `${base}/storage/v1/object/public/${MEDIA_BUCKET}/${path}`;
}

export function toRelease(row: Row, base = ''): Release {
  const media = (row.release_media ?? []).map((m): Midia => ({
    src: mediaUrl(base, m.path),
    kind: m.kind === 'video' ? 'video' : 'imagem',
    legenda: m.legenda ?? '',
    item: m.item ?? null,
  }));
  return { version: row.version, notes: splitNotes(row.notes ?? ''), publishedAt: new Date(row.published_at), media };
}

export function formatDate(d: Date, lang: Lang = 'pt'): string {
  return new Intl.DateTimeFormat(HTML_LANG[lang], { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' }).format(d);
}

export async function fetchReleases(fetcher: typeof fetch = fetch): Promise<Release[] | null> {
  const env = supabaseEnv();
  if (!env) return null;
  try {
    const res = await fetcher(`${env.url}/rest/v1/releases?${RELEASES_QUERY}`, {
      headers: restHeaders(env.key),
      next: { revalidate: 600 },
    } as RequestInit);
    if (!res.ok) return null;
    return ((await res.json()) as Row[]).map((r) => toRelease(r, env.url));
  } catch {
    return null;
  }
}

// Ritmo de lançamentos para a home: quantas versões saíram na janela que termina agora.
export function releasesNosUltimosDias(releases: Release[], dias: number, agora = new Date()): number {
  const desde = agora.getTime() - dias * 86_400_000;
  return releases.filter((r) => r.publishedAt.getTime() >= desde && r.publishedAt <= agora).length;
}
