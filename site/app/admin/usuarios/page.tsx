import Link from 'next/link';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { TabelaUsuarios, type Usuario } from '@/components/admin/TabelaUsuarios';

type Filtro = 'todos' | 'fila' | 'liberado' | 'pago' | 'brinde' | 'sem_licenca';
type Licencas = { pagos: number | string; brinde: number | string; sem_licenca: number | string };
type Doacoes = { quantas: number | string; doadores: number | string; total: number | string };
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

  const [usuarios, licencas, doacoes] = await Promise.all([
    adminRpc<Usuario[] | null>(supabase, 'admin_usuarios', {
      p_busca: busca, p_filtro: filtro, p_limite: POR_PAGINA, p_offset: (pagina - 1) * POR_PAGINA,
    }).then((rows) => rows ?? []).catch((): Usuario[] | null => null),
    adminRpc<Licencas[] | null>(supabase, 'admin_licencas').then((rows) => rows?.[0] ?? null).catch(() => null),
    adminRpc<Doacoes[] | null>(supabase, 'admin_doacoes').then((rows) => rows?.[0] ?? null).catch(() => null),
  ]);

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
            {doacoes && Number(doacoes.quantas) > 0 && ` · ${Number(doacoes.quantas).toLocaleString('pt-BR')} doações de ${Number(doacoes.doadores).toLocaleString('pt-BR')} pessoas, ${(Number(doacoes.total) / 100).toLocaleString('pt-BR', { style: 'currency', currency: 'USD' })}`}
          </p>
          {usuarios.length === 0 ? (
            <p className="text-muted">{busca || filtro !== 'todos' ? 'Ninguém encontrado com esse filtro.' : 'Nenhum usuário ainda.'}</p>
          ) : (
            <TabelaUsuarios usuarios={usuarios} />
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
