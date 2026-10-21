import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { isStatusBacklog, isTipoBacklog, NOME_STATUS_BACKLOG, NOME_TIPO_BACKLOG, STATUS_BACKLOG } from '@/lib/admin/backlog';
import { BacklogAbas } from '@/components/admin/BacklogAbas';
import { BacklogNovo } from '@/components/admin/BacklogNovo';
import { BacklogStatus } from '@/components/admin/BacklogStatus';

type Item = {
  id: number | string; created_at: string; titulo: string; notas: string; tipo: string; status: string;
  versao: string; feedback_id: number | string | null; feedback_message: string | null;
};
type Params = { status?: string | string[] };

const ERRO = 'Não deu para carregar agora.';
const FILTROS: { valor: string; nome: string }[] = [
  { valor: 'abertos', nome: 'Abertos' },
  { valor: 'todos', nome: 'Todos' },
  ...STATUS_BACKLOG.map((s) => ({ valor: s, nome: NOME_STATUS_BACKLOG[s] })),
];
const COR_TIPO: Record<string, string> = { bug: 'bg-danger/15 text-danger', ideia: 'bg-accent/15 text-accent', tarefa: 'bg-line text-fg' };
const um = (v: string | string[] | undefined) => (typeof v === 'string' ? v : '');
const diaBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' });
const link = (filtro: string) => (filtro === 'abertos' ? '/admin/backlog' : `/admin/backlog?status=${encodeURIComponent(filtro)}`);

export default async function BacklogPage({ searchParams }: { searchParams: Promise<Params> }) {
  const supabase = await requireAdmin();
  const f = um((await searchParams).status);
  const filtro = FILTROS.some((x) => x.valor === f) ? f : 'abertos';

  let lista: Item[] | null = null;
  let versoes: string[] = [];
  const [itens, rels] = await Promise.allSettled([
    adminRpc<Item[] | null>(supabase, 'admin_backlog_lista', { p_status: filtro }),
    adminRpc<{ version: string }[] | null>(supabase, 'admin_feedback_versoes'),
  ]);
  if (itens.status === 'fulfilled') lista = itens.value ?? [];
  if (rels.status === 'fulfilled') versoes = (rels.value ?? []).map((r) => r.version);

  return (
    <div className="flex flex-col gap-6">
      <BacklogAbas atual="/admin/backlog" />
      <div>
        <h2 className="text-title font-semibold">Backlog</h2>
        <p className="mt-1 text-small text-muted">O que fazer. Um feedback vira item na aba Feedbacks; item feito resolve o feedback junto.</p>
      </div>

      <BacklogNovo />

      <nav aria-label="Filtro por status" className="flex flex-wrap gap-2">
        {FILTROS.map((x) => (
          <Link key={x.valor} href={link(x.valor)} aria-current={x.valor === filtro ? 'page' : undefined}
            className={`rounded-full border px-3 py-1 text-small ${x.valor === filtro ? 'border-accent bg-accent text-bg' : 'border-line hover:border-accent'}`}>
            {x.nome}
          </Link>
        ))}
      </nav>

      {lista === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : lista.length === 0 ? (
        <p className="text-muted">{filtro === 'abertos' ? 'Nada para fazer.' : 'Nada com esse status.'}</p>
      ) : (
        <ul className="divide-y divide-line">
          {lista.map((x) => (
            <li key={x.id} className="flex flex-col gap-3 py-4 md:flex-row md:items-start md:justify-between">
              <div className="min-w-0 flex-1">
                <p className="flex flex-wrap items-center gap-x-3 gap-y-1 text-small text-muted">
                  {isTipoBacklog(x.tipo) && (
                    <span className={`rounded-full px-2 py-0.5 font-medium ${COR_TIPO[x.tipo]}`}>{NOME_TIPO_BACKLOG[x.tipo]}</span>
                  )}
                  <span className="whitespace-nowrap">{diaBr(x.created_at)}</span>
                  {x.versao && <span>entrou na v{x.versao}</span>}
                </p>
                <p className="mt-2 font-medium break-words">{x.titulo}</p>
                {x.notas && <p className="mt-1 whitespace-pre-wrap break-words text-muted">{x.notas}</p>}
                {x.feedback_message && (
                  <blockquote className="mt-2 border-l-2 border-line pl-3 text-small whitespace-pre-wrap break-words text-muted">
                    <span className="font-medium">Do feedback:</span> {x.feedback_message}
                  </blockquote>
                )}
              </div>
              <div className="shrink-0">
                {isStatusBacklog(x.status) && (
                  <BacklogStatus id={Number(x.id)} status={x.status} versao={x.versao ?? ''} versoes={versoes} />
                )}
              </div>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
