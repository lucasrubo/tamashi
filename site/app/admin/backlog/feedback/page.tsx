import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { fatiasPizza } from '@/lib/admin/periodos';
import { isStatusFeedback, NOME_STATUS, STATUS_FEEDBACK } from '@/lib/admin/feedback';
import { Pizza } from '@/components/admin/Pizza';
import { FeedbackStatus } from '@/components/admin/FeedbackStatus';
import { BacklogAbas } from '@/components/admin/BacklogAbas';
import { BacklogNovo } from '@/components/admin/BacklogNovo';
import { isStatusBacklog, NOME_STATUS_BACKLOG, tituloDoFeedback } from '@/lib/admin/backlog';

type Linha = { dimensao: string; valor: string; total: number | string };
type Feedback = {
  id: number | string; created_at: string; kind: string; message: string; app_version: string | null;
  os_version: string | null; status: string; fixed_in: string; public: boolean;
  autor_username: string | null; autor_avatar: string | null; autor_email: string | null; print: string | null;
  total: number | string;
};
type Params = { status?: string | string[]; pagina?: string | string[] };

const POR_PAGINA = 30;
const ERRO = 'Não deu para carregar agora.';
const FILTROS: { valor: string; nome: string }[] = [
  { valor: 'abertos', nome: 'Abertos' },
  { valor: 'todos', nome: 'Todos' },
  ...STATUS_FEEDBACK.map((s) => ({ valor: s, nome: NOME_STATUS[s] })),
];
const nomeBacklog = (s: string | undefined) => (isStatusBacklog(s) ? NOME_STATUS_BACKLOG[s] : s);
const um = (v: string | string[] | undefined) => (typeof v === 'string' ? v : '');
const diaBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' });

function linkPagina(filtro: string, pagina: number): string {
  const q = new URLSearchParams();
  if (filtro !== 'abertos') q.set('status', filtro);
  if (pagina > 1) q.set('pagina', String(pagina));
  const s = q.toString();
  return s ? `/admin/backlog/feedback?${s}` : '/admin/backlog/feedback';
}

export default async function FeedbackPage({ searchParams }: { searchParams: Promise<Params> }) {
  const supabase = await requireAdmin();
  const sp = await searchParams;
  const f = um(sp.status);
  const filtro = FILTROS.some((x) => x.valor === f) ? f : 'abertos';
  const pagina = Math.min(Math.max(Math.floor(Number(um(sp.pagina))) || 1, 1), 10000);

  let linhas: { dimensao: string; valor: string; total: number }[] | null = null;
  let lista: Feedback[] | null = null;
  let versoes: string[] = [];
  // feedback que já virou item: o status do item no lugar do botão
  const noBacklog = new Map<number, string>();
  const [resumo, itens, rels, backlog] = await Promise.allSettled([
    adminRpc<Linha[] | null>(supabase, 'admin_feedback_resumo'),
    adminRpc<Feedback[] | null>(supabase, 'admin_feedback_lista', {
      p_status: filtro, p_limite: POR_PAGINA, p_offset: (pagina - 1) * POR_PAGINA,
    }),
    adminRpc<{ version: string }[] | null>(supabase, 'admin_feedback_versoes'),
    adminRpc<{ feedback_id: number | string | null; status: string }[] | null>(supabase, 'admin_backlog_lista', { p_status: 'todos' }),
  ]);
  if (backlog.status === 'fulfilled')
    for (const b of backlog.value ?? []) if (b.feedback_id !== null) noBacklog.set(Number(b.feedback_id), b.status);
  if (resumo.status === 'fulfilled')
    linhas = (resumo.value ?? []).map((l) => ({ dimensao: l.dimensao, valor: l.valor, total: Number(l.total) }));
  if (itens.status === 'fulfilled') lista = itens.value ?? [];
  // Prints ficam no bucket privado: link temporário só para esta página.
  const prints = new Map<string, string>();
  const caminhos = (lista ?? []).flatMap((x) => (x.print ? [x.print] : []));
  if (caminhos.length > 0) {
    const { data } = await supabase.storage.from('feedback-prints').createSignedUrls(caminhos, 60 * 60);
    for (const d of data ?? []) if (d.path && d.signedUrl) prints.set(d.path, d.signedUrl);
  }
  if (rels.status === 'fulfilled') versoes = (rels.value ?? []).map((r) => r.version);

  const tipo = linhas ? fatiasPizza(linhas, 'tipo') : [];
  const status = linhas ? fatiasPizza(linhas, 'status') : [];
  const total = tipo.reduce((s, x) => s + x.valor, 0);
  const totalLista = lista && lista.length > 0 ? Number(lista[0].total) : 0;
  const temProxima = pagina * POR_PAGINA < totalLista;

  return (
    <div className="flex flex-col gap-6">
      <BacklogAbas atual="/admin/backlog/feedback" />
      <div>
        <h2 className="text-title font-semibold">Feedbacks</h2>
        {linhas !== null && total > 0 && (
          <p className="mt-1 text-small text-muted">
            {total.toLocaleString('pt-BR')} {total === 1 ? 'feedback enviado' : 'feedbacks enviados'}
          </p>
        )}
      </div>
      {linhas === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : total === 0 ? (
        <p className="text-muted">Nenhum feedback ainda.</p>
      ) : (
        <div className="grid gap-6 md:grid-cols-2">
          <Pizza titulo="Por tipo" fatias={tipo} />
          <Pizza titulo="Por status" fatias={status} />
        </div>
      )}

      <nav aria-label="Filtro por status" className="flex flex-wrap gap-2">
        {FILTROS.map((x) => (
          <Link key={x.valor} href={linkPagina(x.valor, 1)} aria-current={x.valor === filtro ? 'page' : undefined}
            className={`rounded-full border px-3 py-1 text-small ${x.valor === filtro ? 'border-accent bg-accent text-bg' : 'border-line hover:border-accent'}`}>
            {x.nome}
          </Link>
        ))}
      </nav>

      {lista === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : lista.length === 0 ? (
        <p className="text-muted">{filtro === 'todos' ? 'Nenhum feedback ainda.' : 'Nada com esse status.'}</p>
      ) : (
        <>
          <p className="text-small text-muted">{totalLista.toLocaleString('pt-BR')} {totalLista === 1 ? 'feedback' : 'feedbacks'}</p>
          <ul className="divide-y divide-line">
            {lista.map((x) => (
              <li key={x.id} className="flex flex-col gap-3 py-4 md:flex-row md:items-start md:justify-between">
                <div className="min-w-0 flex-1">
                  {/* Quem mandou (pelo app logado); antes do login no app, anônimo. */}
                  <div className="mb-2 flex items-center gap-3">
                    {x.autor_avatar ? (
                      // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
                      <img src={x.autor_avatar} alt="" referrerPolicy="no-referrer" className="size-8 rounded-full object-cover" />
                    ) : (
                      <span aria-hidden className="size-8 rounded-full bg-line" />
                    )}
                    {x.autor_username || x.autor_email ? (
                      <span className="min-w-0 text-small">
                        <span className="block font-medium">{x.autor_username ? `@${x.autor_username}` : 'sem username'}</span>
                        {x.autor_email && <span className="block break-all text-muted">{x.autor_email}</span>}
                      </span>
                    ) : (
                      <span className="text-small text-muted">Anônimo (antes do login no app)</span>
                    )}
                  </div>
                  <p className="flex flex-wrap items-center gap-x-3 gap-y-1 text-small text-muted">
                    <span className={`rounded-full px-2 py-0.5 font-medium ${x.kind === 'bug' ? 'bg-danger/15 text-danger' : 'bg-accent/15 text-accent'}`}>
                      {x.kind === 'bug' ? 'Bug' : 'Ideia'}
                    </span>
                    <span className="whitespace-nowrap">{diaBr(x.created_at)}</span>
                    {x.app_version && <span>app v{x.app_version}</span>}
                    {x.os_version && <span>{x.os_version}</span>}
                    {x.public && <span>no mural</span>}
                  </p>
                  <p className="mt-2 whitespace-pre-wrap break-words">{x.message}</p>
                  {x.print && prints.has(x.print) && (
                    <a href={prints.get(x.print)} target="_blank" rel="noreferrer" className="mt-3 inline-block">
                      {/* eslint-disable-next-line @next/next/no-img-element -- link assinado e temporário do Supabase */}
                      <img src={prints.get(x.print)} alt="Print enviado com o feedback"
                        className="max-h-48 max-w-full rounded-md border border-line object-contain hover:border-accent" />
                    </a>
                  )}
                </div>
                <div className="flex shrink-0 flex-col items-end gap-2">
                  {isStatusFeedback(x.status) && (
                    <FeedbackStatus id={Number(x.id)} status={x.status} versao={x.fixed_in ?? ''} versoes={versoes} />
                  )}
                  {noBacklog.has(Number(x.id)) ? (
                    <Link href="/admin/backlog?status=todos" className="text-small text-muted hover:text-accent">
                      No backlog: {nomeBacklog(noBacklog.get(Number(x.id)))}
                    </Link>
                  ) : backlog.status === 'fulfilled' && (
                    <BacklogNovo feedbackId={Number(x.id)} titulo={tituloDoFeedback(x.message)} tipo={x.kind === 'bug' ? 'bug' : 'ideia'} />
                  )}
                </div>
              </li>
            ))}
          </ul>
          {(pagina > 1 || temProxima) && (
            <nav aria-label="Páginas" className="flex items-center justify-between text-small">
              {pagina > 1 ? <Link href={linkPagina(filtro, pagina - 1)} className="text-accent underline">← Anterior</Link> : <span />}
              <span className="text-muted">Página {pagina}</span>
              {temProxima ? <Link href={linkPagina(filtro, pagina + 1)} className="text-accent underline">Próxima →</Link> : <span />}
            </nav>
          )}
        </>
      )}
    </div>
  );
}
