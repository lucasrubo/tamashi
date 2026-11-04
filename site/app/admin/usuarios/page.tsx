import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { isProvider } from '@/lib/auth/identities';
import { ProviderIcon } from '@/components/auth/ProviderIcon';
import { LiberarButton } from '@/components/admin/LiberarButton';
import { BrindeButton } from '@/components/admin/BrindeButton';

type Usuario = {
  id: string; username: string | null; email: string | null; avatar_url: string | null;
  beta: string; liberado_em: string | null; convites: number | null; created_at: string;
  provedores: string[] | null; dispositivos: number | null; ultimo_uso: string | null; versao: string | null;
  comprado_em: string | null; brinde_em: string | null;
  total: number | string;
};
type Filtro = 'todos' | 'fila' | 'liberado' | 'pago' | 'brinde' | 'sem_licenca';
type Licencas = { pagos: number | string; brinde: number | string; sem_licenca: number | string };
type Params = { busca?: string | string[]; filtro?: string | string[]; pagina?: string | string[] };

const POR_PAGINA = 50;
const ERRO = 'Não deu para carregar agora.';
const FILTROS: { valor: Filtro; nome: string }[] = [
  { valor: 'todos', nome: 'Todos' },
  { valor: 'fila', nome: 'Na fila' },
  { valor: 'liberado', nome: 'Liberados' },
  { valor: 'pago', nome: 'Pagaram' },
  { valor: 'brinde', nome: 'Brinde' },
  { valor: 'sem_licenca', nome: 'Sem licença' },
];
const um = (v: string | string[] | undefined) => (typeof v === 'string' ? v : '');
// "agora", "há 5 min", "há 3 h", "há 2 dias" ou a data.
function quando(s: string): string {
  const min = Math.max(0, Math.round((Date.now() - new Date(s).getTime()) / 60000));
  if (min < 2) return 'agora';
  if (min < 60) return `há ${min} min`;
  const h = Math.round(min / 60);
  if (h < 24) return `há ${h} h`;
  const d = Math.round(h / 24);
  return d < 30 ? `há ${d} ${d === 1 ? 'dia' : 'dias'}` : diaBr(s);
}
const diaBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' });

function linkPagina(busca: string, filtro: Filtro, pagina: number): string {
  const q = new URLSearchParams();
  if (busca) q.set('busca', busca);
  if (filtro !== 'todos') q.set('filtro', filtro);
  if (pagina > 1) q.set('pagina', String(pagina));
  const s = q.toString();
  return s ? `/admin/usuarios?${s}` : '/admin/usuarios';
}

export default async function UsuariosPage({ searchParams }: { searchParams: Promise<Params> }) {
  const supabase = await requireAdmin();
  const sp = await searchParams;
  const busca = um(sp.busca).trim().slice(0, 200);
  const f = um(sp.filtro);
  const filtro: Filtro = FILTROS.find((x) => x.valor === f)?.valor ?? 'todos';
  const pagina = Math.min(Math.max(Math.floor(Number(um(sp.pagina))) || 1, 1), 10000);

  let usuarios: Usuario[] | null = null;
  try {
    usuarios = (await adminRpc<Usuario[] | null>(supabase, 'admin_usuarios', {
      p_busca: busca, p_filtro: filtro, p_limite: POR_PAGINA, p_offset: (pagina - 1) * POR_PAGINA,
    })) ?? [];
  } catch { usuarios = null; }
  let licencas: Licencas | null = null;
  try {
    licencas = (await adminRpc<Licencas[] | null>(supabase, 'admin_licencas'))?.[0] ?? null;
  } catch { licencas = null; }

  const total = usuarios && usuarios.length > 0 ? Number(usuarios[0].total) : 0;
  const temProxima = pagina * POR_PAGINA < total;

  return (
    <div className="flex flex-col gap-6">
      <h2 className="text-title font-semibold">Usuários</h2>

      <form method="get" action="/admin/usuarios" className="flex flex-wrap items-center gap-3">
        <input type="search" name="busca" defaultValue={busca} placeholder="Username ou e-mail" aria-label="Buscar"
          className="min-w-0 flex-1 rounded-full border border-line bg-surface px-4 py-2 text-small outline-none focus:border-accent" />
        <select name="filtro" defaultValue={filtro} aria-label="Filtro"
          className="rounded-full border border-line bg-surface px-4 py-2 text-small outline-none focus:border-accent">
          {FILTROS.map((x) => <option key={x.valor} value={x.valor}>{x.nome}</option>)}
        </select>
        <button type="submit" className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg">Buscar</button>
      </form>

      {usuarios === null ? (
        <p role="alert" className="text-danger">{ERRO}</p>
      ) : (
        <>
          <p className="text-small text-muted">
            {total.toLocaleString('pt-BR')} {total === 1 ? 'usuário' : 'usuários'}
            {licencas && ` · ${Number(licencas.pagos).toLocaleString('pt-BR')} pagaram · ${Number(licencas.brinde).toLocaleString('pt-BR')} com brinde · ${Number(licencas.sem_licenca).toLocaleString('pt-BR')} sem licença`}
          </p>
          {usuarios.length === 0 ? (
            <p className="text-muted">{busca || filtro !== 'todos' ? 'Ninguém encontrado com esse filtro.' : 'Nenhum usuário ainda.'}</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-small">
                <thead className="text-muted">
                  <tr>
                    <th className="py-2 pr-4 font-medium">Usuário</th>
                    <th className="py-2 pr-4 font-medium">E-mail</th>
                    <th className="py-2 pr-4 font-medium">Cadastro</th>
                    <th className="py-2 pr-4 font-medium">Entra com</th>
                    <th className="py-2 pr-4 font-medium">Licença</th>
                    <th className="py-2 pr-4 font-medium">Beta</th>
                    <th className="py-2 pr-4 text-right font-medium">Convites</th>
                    <th className="py-2 pr-4 text-right font-medium">Dispositivos</th>
                    <th className="py-2"><span className="sr-only">Ações</span></th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-line">
                  {usuarios.map((u) => (
                    <tr key={u.id}>
                      <td className="py-3 pr-4">
                        <span className="flex items-center gap-3 whitespace-nowrap">
                          {u.avatar_url ? (
                            // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
                            <img src={u.avatar_url} alt="" referrerPolicy="no-referrer" className="size-8 rounded-full object-cover" />
                          ) : (
                            <span aria-hidden className="size-8 rounded-full bg-line" />
                          )}
                          {u.username ? `@${u.username}` : <span className="text-muted">sem username</span>}
                        </span>
                      </td>
                      <td className="py-3 pr-4 break-all">{u.email ?? '—'}</td>
                      <td className="py-3 pr-4 whitespace-nowrap">{diaBr(u.created_at)}</td>
                      <td className="py-3 pr-4">
                        <span className="flex items-center gap-2">
                          {(u.provedores ?? []).map((p) =>
                            isProvider(p) ? <ProviderIcon key={p} provider={p} className="size-4" /> : <span key={p} className="text-muted">{p === 'email' ? 'e-mail' : p}</span>,
                          )}
                        </span>
                      </td>
                      <td className="py-3 pr-4 whitespace-nowrap">
                        {u.comprado_em
                          ? <span className="text-accent">Pagou em {diaBr(u.comprado_em)}</span>
                          : u.brinde_em ? `Brinde desde ${diaBr(u.brinde_em)}` : <span className="text-muted">Não pagou</span>}
                      </td>
                      <td className="py-3 pr-4 whitespace-nowrap">
                        {u.beta === 'liberado' ? (u.liberado_em ? `Liberado em ${diaBr(u.liberado_em)}` : 'Liberado') : 'Na fila'}
                      </td>
                      <td className="py-3 pr-4 text-right tabular-nums">{u.convites ?? 0}</td>
                      <td className="py-3 pr-4 text-right">
                        {u.dispositivos ? (
                          <span className="flex flex-col items-end whitespace-nowrap">
                            <span className="tabular-nums">{u.dispositivos}</span>
                            <span className="text-caption text-muted">
                              {[u.versao ? `v${u.versao}` : '', u.ultimo_uso ? `usou ${quando(u.ultimo_uso)}` : ''].filter(Boolean).join(' · ')}
                            </span>
                          </span>
                        ) : (
                          <span className="text-muted" title="Ainda não entrou no app">—</span>
                        )}
                      </td>
                      <td className="py-3 text-right">
                        <span className="inline-flex items-center gap-2">
                          {u.beta === 'fila' && <LiberarButton userId={u.id} />}
                          {!u.comprado_em && <BrindeButton userId={u.id} temBrinde={!!u.brinde_em} />}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          {(pagina > 1 || temProxima) && (
            <nav aria-label="Páginas" className="flex items-center justify-between text-small">
              {pagina > 1 ? <Link href={linkPagina(busca, filtro, pagina - 1)} className="text-accent underline">← Anterior</Link> : <span />}
              <span className="text-muted">Página {pagina}</span>
              {temProxima ? <Link href={linkPagina(busca, filtro, pagina + 1)} className="text-accent underline">Próxima →</Link> : <span />}
            </nav>
          )}
        </>
      )}
    </div>
  );
}
