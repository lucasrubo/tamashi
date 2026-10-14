import { supabaseEnv, restHeaders } from './supabase';

export type Release = { version: string; notes: string[]; publishedAt: Date };
type Row = { version: string; notes: string; published_at: string };

// Só o que o site mostra: a url do instalador nunca sai do banco por aqui.
export const RELEASES_QUERY = 'select=version,notes,published_at&order=published_at.desc';

export function splitNotes(notes: string): string[] {
  const lines = notes.split(/\r?\n/).map((l) => l.replace(/^\s*[-*•]\s*/, '').trim()).filter(Boolean);
  const items = lines.length === 1 ? lines[0].split(/;\s+/).map((s) => s.trim()).filter(Boolean) : lines;
  return items.length ? items : ['Melhorias e correções'];
}

export function toRelease(row: Row): Release {
  return { version: row.version, notes: splitNotes(row.notes ?? ''), publishedAt: new Date(row.published_at) };
}

export function formatDate(d: Date): string {
  return new Intl.DateTimeFormat('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' }).format(d);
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
    return ((await res.json()) as Row[]).map(toRelease);
  } catch {
    return null;
  }
}
