import antigas from '@/content/versoes-antigas.json';
import { HTML_LANG, type Lang } from './i18n';
import { REPO } from './site';

export type Release = { version: string; notes: string[]; publishedAt: Date };
type GithubRelease = { tag_name: string; body: string | null; published_at: string | null; draft: boolean; prerelease: boolean };

export const RELEASES_API = `https://api.github.com/repos/${REPO}/releases?per_page=100`;

// Até a 0.7.8 as versões não saíam pelo GitHub: as notas delas ficam no repositório.
export const ANTIGAS: Release[] = antigas.map((r) => ({
  version: r.version, notes: splitNotes(r.notes), publishedAt: new Date(r.publishedAt),
}));

export function splitNotes(notes: string): string[] {
  const lines = notes.split(/\r?\n/).map((l) => l.replace(/^\s*[-*•]\s*/, '').trim()).filter(Boolean);
  const items = lines.length === 1 ? lines[0].split(/;\s+/).map((s) => s.trim()).filter(Boolean) : lines;
  return items.length ? items : ['Melhorias e correções'];
}

export function toRelease(r: GithubRelease): Release {
  return { version: r.tag_name.replace(/^v/, ''), notes: splitNotes(r.body ?? ''), publishedAt: new Date(r.published_at ?? 0) };
}

export function formatDate(d: Date, lang: Lang = 'pt'): string {
  return new Intl.DateTimeFormat(HTML_LANG[lang], { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' }).format(d);
}

// As versões do GitHub e, depois delas, as antigas. Sem resposta do GitHub, só as antigas.
// GITHUB_TOKEN é opcional: sem ele a API aceita 60 consultas por hora por IP.
export async function fetchReleases(fetcher: typeof fetch = fetch): Promise<Release[]> {
  const token = process.env.GITHUB_TOKEN;
  try {
    const res = await fetcher(RELEASES_API, {
      headers: { Accept: 'application/vnd.github+json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      next: { revalidate: 600 },
    } as RequestInit);
    if (!res.ok) return ANTIGAS;
    const novas = ((await res.json()) as GithubRelease[]).filter((r) => !r.draft && !r.prerelease).map(toRelease);
    const vistas = new Set(novas.map((r) => r.version));
    return [...novas, ...ANTIGAS.filter((r) => !vistas.has(r.version))];
  } catch {
    return ANTIGAS;
  }
}

// Ritmo de lançamentos para a home: quantas versões saíram na janela que termina agora.
export function releasesNosUltimosDias(releases: Release[], dias: number, agora = new Date()): number {
  const desde = agora.getTime() - dias * 86_400_000;
  return releases.filter((r) => r.publishedAt.getTime() >= desde && r.publishedAt <= agora).length;
}
