import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { StatCard } from '@/components/admin/StatCard';

type Resumo = {
  cadastros_hoje: number | string; cadastros_7d: number | string; cadastros_30d: number | string;
  cadastros_total: number | string; ativos_hoje: number | string; ativos_7d: number | string;
  ativos_30d: number | string; dispositivos_total: number | string; crashes_24h: number | string;
  crashes_7d: number | string; feedback_novos: number | string; fila: number | string;
  liberados: number | string; uso_desde: string | null;
};
type Acao = { created_at: string; admin_username: string | null; acao: string; alvo_username: string | null };

const n = (v: number | string | undefined) => Number(v ?? 0);
const fmt = (v: number | string | undefined) => n(v).toLocaleString('pt-BR');
const dataBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'America/Sao_Paulo' });
const diaBr = (s: string) => new Date(`${s.slice(0, 10)}T12:00:00Z`).toLocaleDateString('pt-BR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });

const ERRO = 'Não deu para carregar agora.';

function descreve(a: Acao): string {
  const admin = `@${a.admin_username ?? 'admin'}`;
  const alvo = a.alvo_username ? ` @${a.alvo_username}` : '';
  return a.acao === 'liberar' ? `${admin} liberou${alvo}` : `${admin} ${a.acao}${alvo}`;
}

export default async function AdminPage() {
  const supabase = await requireAdmin();

  let resumo: Resumo | null = null;
  let acoes: Acao[] | null = null;
  try {
    const rows = await adminRpc<Resumo[] | Resumo | null>(supabase, 'admin_resumo');
    resumo = (Array.isArray(rows) ? rows[0] : rows) ?? null;
  } catch { resumo = null; }
  try {
    acoes = (await adminRpc<Acao[] | null>(supabase, 'admin_log_recente', { p_limite: 10 })) ?? [];
  } catch { acoes = null; }

  const desde = resumo?.uso_desde ? `desde ${diaBr(resumo.uso_desde)}` : 'histórico começa hoje';

  return (
    <div className="flex flex-col gap-10">
      {resumo ? (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <StatCard titulo="Cadastros hoje" valor={fmt(resumo.cadastros_hoje)} />
          <StatCard titulo="Cadastros em 7 dias" valor={fmt(resumo.cadastros_7d)} />
          <StatCard titulo="Cadastros em 30 dias" valor={fmt(resumo.cadastros_30d)} />
          <StatCard titulo="Cadastros no total" valor={fmt(resumo.cadastros_total)} />
          <StatCard titulo="Ativos hoje" valor={fmt(resumo.ativos_hoje)} detalhe="dispositivos que enviam diagnóstico" />
          <StatCard titulo="Ativos em 7 dias" valor={fmt(resumo.ativos_7d)} detalhe={desde} />
          <StatCard titulo="Ativos em 30 dias" valor={fmt(resumo.ativos_30d)} detalhe={desde} />
          <StatCard titulo="Dispositivos" valor={fmt(resumo.dispositivos_total)} />
          <StatCard titulo="Crashes em 24 horas" valor={fmt(resumo.crashes_24h)} destaque={n(resumo.crashes_24h) > 0} />
          <StatCard titulo="Crashes em 7 dias" valor={fmt(resumo.crashes_7d)} destaque={n(resumo.crashes_7d) > 0} />
          <StatCard titulo="Feedback novos" valor={fmt(resumo.feedback_novos)} />
          <StatCard titulo="Na fila" valor={fmt(resumo.fila)} />
          <StatCard titulo="Liberados" valor={fmt(resumo.liberados)} />
        </div>
      ) : (
        <p role="alert" className="text-danger">{ERRO}</p>
      )}

      <section className="border-t border-line pt-8">
        <h2 className="text-title font-semibold">Últimas ações</h2>
        {acoes === null ? (
          <p role="alert" className="mt-4 text-danger">{ERRO}</p>
        ) : acoes.length === 0 ? (
          <p className="mt-4 text-muted">Nenhuma ação ainda.</p>
        ) : (
          <ul className="mt-4 divide-y divide-line">
            {acoes.map((a) => (
              <li key={`${a.created_at}-${a.acao}-${a.alvo_username}`} className="flex flex-wrap justify-between gap-x-6 gap-y-1 py-3">
                <span>{descreve(a)}</span>
                <time dateTime={a.created_at} className="text-small text-muted">{dataBr(a.created_at)}</time>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
