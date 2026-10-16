import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { diasCompletos, janelaPadrao } from '@/lib/admin/periodos';
import { GraficoCrashes } from '@/components/admin/GraficoCrashes';

type Serie = { periodo: string; valor: number | string }[];
type Grupo = {
  location: string; exception: string; app_version: string;
  total: number | string; dispositivos: number | string; primeiro: string; ultimo: string;
};

const ERRO = 'Não deu para carregar agora.';
const dataBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'America/Sao_Paulo' });

function linkGrupo(g: Grupo): string {
  const q = new URLSearchParams({ location: g.location, exception: g.exception, versao: g.app_version });
  return `/admin/crashes/grupo?${q.toString()}`;
}

export default async function CrashesPage() {
  const supabase = await requireAdmin();
  const { ate } = janelaPadrao('dia', new Date());
  const de = diasCompletos([], ate, 90)[0].periodo;

  let pontos: { periodo: string; valor: number }[] | null = null;
  let grupos: Grupo[] | null = null;
  try {
    const serie = await adminRpc<Serie | null>(supabase, 'admin_serie', { p_metrica: 'crashes', p_grao: 'dia', p_de: de, p_ate: ate });
    pontos = diasCompletos((serie ?? []).map((r) => ({ periodo: r.periodo, valor: Number(r.valor) })), ate, 90);
  } catch { pontos = null; }
  try {
    grupos = (await adminRpc<Grupo[] | null>(supabase, 'admin_crash_grupos', { p_dias: 90 })) ?? [];
  } catch { grupos = null; }

  return (
    <div className="flex flex-col gap-8">
      <div>
        <h2 className="text-title font-semibold">Crashes</h2>
        <p className="mt-1 text-small text-muted">Crashes ficam guardados 90 dias.</p>
      </div>

      {pontos === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : (
        <GraficoCrashes pontos={pontos} />
      )}

      <section className="border-t border-line pt-8">
        {grupos === null ? (
          <p role="alert" className="text-danger">{ERRO}</p>
        ) : grupos.length === 0 ? (
          <p className="text-muted">Nenhum crash nos últimos 90 dias.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-small">
              <thead className="text-muted">
                <tr>
                  <th className="py-2 pr-4 font-medium">Local</th>
                  <th className="py-2 pr-4 font-medium">Exceção</th>
                  <th className="py-2 pr-4 font-medium">Versão</th>
                  <th className="py-2 pr-4 text-right font-medium">Total</th>
                  <th className="py-2 pr-4 text-right font-medium">Dispositivos</th>
                  <th className="py-2 pr-4 font-medium">Primeiro</th>
                  <th className="py-2 font-medium">Último</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line">
                {grupos.map((g) => (
                  <tr key={`${g.location}|${g.exception}|${g.app_version}`}>
                    <td className="py-3 pr-4 break-all">
                      <Link href={linkGrupo(g)} className="text-accent underline">{g.location}</Link>
                    </td>
                    <td className="py-3 pr-4 break-all">{g.exception}</td>
                    <td className="py-3 pr-4">{g.app_version}</td>
                    <td className="py-3 pr-4 text-right">{Number(g.total).toLocaleString('pt-BR')}</td>
                    <td className="py-3 pr-4 text-right">{Number(g.dispositivos).toLocaleString('pt-BR')}</td>
                    <td className="py-3 pr-4 whitespace-nowrap">{dataBr(g.primeiro)}</td>
                    <td className="py-3 whitespace-nowrap">{dataBr(g.ultimo)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
