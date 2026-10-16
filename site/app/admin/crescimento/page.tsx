import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { isGrao, janelaPadrao, juntarSeries, type Grao, type Ponto } from '@/lib/admin/periodos';
import { GraficoCrescimento } from '@/components/admin/GraficoCrescimento';
import { SeletorGrao } from '@/components/admin/SeletorGrao';

type Serie = { periodo: string; valor: number | string }[];

const ERRO = 'Não deu para carregar agora.';
const diaBr = (s: string) => new Date(`${s.slice(0, 10)}T12:00:00Z`).toLocaleDateString('pt-BR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });
const num = (s: Serie) => s.map((r) => ({ periodo: r.periodo.slice(0, 10), valor: Number(r.valor) }));

export default async function CrescimentoPage({ searchParams }: { searchParams: Promise<{ grao?: string }> }) {
  const supabase = await requireAdmin();
  const { grao: g } = await searchParams;
  const grao: Grao = isGrao(g) ? g : 'dia';
  const { de, ate } = janelaPadrao(grao, new Date());

  let pontos: Ponto[] | null = null;
  let usoDesde: string | null = null;
  try {
    const args = { p_grao: grao, p_de: de, p_ate: ate };
    const [cad, ativ] = await Promise.all([
      adminRpc<Serie | null>(supabase, 'admin_serie', { p_metrica: 'cadastros', ...args }),
      adminRpc<Serie | null>(supabase, 'admin_serie', { p_metrica: 'ativos', ...args }),
    ]);
    pontos = juntarSeries(num(cad ?? []), num(ativ ?? []));
  } catch { pontos = null; }
  try {
    const rows = await adminRpc<{ uso_desde: string | null }[] | { uso_desde: string | null } | null>(supabase, 'admin_resumo');
    usoDesde = ((Array.isArray(rows) ? rows[0] : rows)?.uso_desde ?? null);
  } catch { usoDesde = null; }

  const historicoCurto = usoDesde !== null && usoDesde.slice(0, 10) > de;

  return (
    <div className="flex flex-col gap-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <h2 className="text-title font-semibold">Crescimento</h2>
        <SeletorGrao atual={grao} />
      </div>
      {pontos === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : pontos.length === 0 ? (
        <p className="text-muted">Nenhum dado nesse período.</p>
      ) : (
        <GraficoCrescimento pontos={pontos} grao={grao} />
      )}
      {historicoCurto && usoDesde && <p className="text-small text-muted">Uso contado desde {diaBr(usoDesde)}.</p>}
    </div>
  );
}
