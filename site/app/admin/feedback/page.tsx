import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { fatiasPizza } from '@/lib/admin/periodos';
import { Pizza } from '@/components/admin/Pizza';

type Linha = { dimensao: string; valor: string; total: number | string };

const ERRO = 'Não deu para carregar agora.';

export default async function FeedbackPage() {
  const supabase = await requireAdmin();

  let linhas: { dimensao: string; valor: string; total: number }[] | null = null;
  try {
    const rows = (await adminRpc<Linha[] | null>(supabase, 'admin_feedback_resumo')) ?? [];
    linhas = rows.map((l) => ({ dimensao: l.dimensao, valor: l.valor, total: Number(l.total) }));
  } catch { linhas = null; }

  const tipo = linhas ? fatiasPizza(linhas, 'tipo') : [];
  const status = linhas ? fatiasPizza(linhas, 'status') : [];
  const total = tipo.reduce((s, f) => s + f.valor, 0);

  return (
    <div className="flex flex-col gap-6">
      <div>
        <h2 className="text-title font-semibold">Feedback</h2>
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
    </div>
  );
}
