import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';

type Ocorrencia = {
  created_at: string; os_version: string | null; exit_code: number | string | null;
  uptime_s: number | string | null; stack: string | null; log_tail: string | null;
};
type Params = { location?: string | string[]; exception?: string | string[]; versao?: string | string[] };

const ERRO = 'Não deu para carregar agora.';
const dataBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'America/Sao_Paulo' });
const um = (v: string | string[] | undefined) => (typeof v === 'string' ? v : undefined);

function tempoLigado(s: number | string | null): string {
  if (s === null || s === undefined) return '—';
  const min = Math.round(Number(s) / 60);
  if (min < 60) return `${min} min`;
  const h = Math.floor(min / 60);
  const r = min % 60;
  return r === 0 ? `${h} h` : `${h} h ${r} min`;
}

export default async function GrupoPage({ searchParams }: { searchParams: Promise<Params> }) {
  const supabase = await requireAdmin();
  const sp = await searchParams;
  const location = um(sp.location);
  const exception = um(sp.exception);
  const versao = um(sp.versao);

  const voltar = <Link href="/admin/crashes" className="text-small text-accent underline">← Crashes</Link>;

  if (location === undefined || exception === undefined || versao === undefined) {
    return (
      <div className="flex flex-col gap-4">
        {voltar}
        <p className="text-muted">Grupo não encontrado.</p>
      </div>
    );
  }

  let itens: Ocorrencia[] | null = null;
  try {
    itens = (await adminRpc<Ocorrencia[] | null>(supabase, 'admin_crash_detalhe', {
      p_location: location, p_exception: exception, p_versao: versao, p_limite: 20,
    })) ?? [];
  } catch { itens = null; }

  return (
    <div className="flex flex-col gap-6">
      {voltar}
      <div>
        <h2 className="text-title font-semibold break-all">{location}</h2>
        <p className="mt-1 text-small text-muted break-all">{exception} · versão {versao}</p>
      </div>

      {itens === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : itens.length === 0 ? (
        <p className="text-muted">Esse grupo não tem mais crashes guardados.</p>
      ) : (
        <ul className="flex flex-col gap-8">
          {itens.map((o, i) => (
            <li key={`${o.created_at}-${i}`} className="flex flex-col gap-3 border-t border-line pt-6">
              <div className="flex flex-wrap gap-x-6 gap-y-1 text-small">
                <time dateTime={o.created_at}>{dataBr(o.created_at)}</time>
                <span className="text-muted">Windows {o.os_version ?? '—'}</span>
                <span className="text-muted">Código de saída {o.exit_code ?? '—'}</span>
                <span className="text-muted">Ligado por {tempoLigado(o.uptime_s)}</span>
              </div>
              <div>
                <h3 className="text-small font-medium">Pilha</h3>
                <pre className="mt-1 max-h-80 overflow-auto whitespace-pre rounded-lg border border-line bg-surface p-3 text-small">{o.stack ?? ''}</pre>
              </div>
              <div>
                <h3 className="text-small font-medium">Final do log</h3>
                <pre className="mt-1 max-h-80 overflow-auto whitespace-pre rounded-lg border border-line bg-surface p-3 text-small">{o.log_tail ?? ''}</pre>
              </div>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
