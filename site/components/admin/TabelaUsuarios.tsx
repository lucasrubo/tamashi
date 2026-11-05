'use client';

import {
  createColumnHelper,
  createSortedRowModel,
  rowSortingFeature,
  sortFn_alphanumeric,
  sortFn_basic,
  tableFeatures,
  useTable,
  type SortingState,
} from '@tanstack/react-table';
import { useState } from 'react';
import { isProvider } from '@/lib/auth/identities';
import { ProviderIcon } from '@/components/auth/ProviderIcon';
import { LiberarButton } from './LiberarButton';
import { BrindeButton } from './BrindeButton';

export type Usuario = {
  id: string; username: string | null; email: string | null; avatar_url: string | null;
  beta: string; liberado_em: string | null; convites: number | null; created_at: string;
  provedores: string[] | null; dispositivos: number | null; ultimo_uso: string | null; versao: string | null;
  comprado_em: string | null; brinde_em: string | null;
  convidado_por: string | null; convidados: number | null;
  total: number | string;
};

const diaBr = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'America/Sao_Paulo' });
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
const tempo = (s: string | null) => (s ? new Date(s).getTime() : 0);

// Ordena só a página que veio do servidor; busca, filtros e páginas continuam lá.
const features = tableFeatures({
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { alphanumeric: sortFn_alphanumeric, basic: sortFn_basic },
});
const col = createColumnHelper<typeof features, Usuario>();

const columns = col.columns([
  col.accessor((u) => u.username ?? '', {
    id: 'usuario', header: 'Usuário', sortFn: 'alphanumeric',
    cell: ({ row: { original: u } }) => (
      <span className="flex items-center gap-3 whitespace-nowrap">
        {u.avatar_url ? (
          // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
          <img src={u.avatar_url} alt="" referrerPolicy="no-referrer" className="size-8 rounded-full object-cover" />
        ) : (
          <span aria-hidden className="size-8 rounded-full bg-line" />
        )}
        {u.username ? `@${u.username}` : <span className="text-muted">sem username</span>}
      </span>
    ),
  }),
  col.accessor((u) => u.email ?? '', {
    id: 'email', header: 'E-mail', sortFn: 'alphanumeric',
    cell: ({ row: { original: u } }) => <span className="whitespace-nowrap">{u.email ?? '—'}</span>,
  }),
  col.accessor((u) => tempo(u.created_at), {
    id: 'cadastro', header: 'Cadastro', sortFn: 'basic',
    cell: ({ row: { original: u } }) => <span className="whitespace-nowrap">{diaBr(u.created_at)}</span>,
  }),
  col.display({
    id: 'provedores', header: 'Entra com',
    cell: ({ row: { original: u } }) => (
      <span className="flex items-center gap-2">
        {(u.provedores ?? []).map((p) =>
          isProvider(p) ? <ProviderIcon key={p} provider={p} className="size-4" /> : <span key={p} className="text-muted">{p === 'email' ? 'e-mail' : p}</span>,
        )}
      </span>
    ),
  }),
  // Pagou > brinde > nada; entre iguais, o mais recente primeiro.
  col.accessor((u) => (u.comprado_em ? 2e13 + tempo(u.comprado_em) : u.brinde_em ? 1e13 + tempo(u.brinde_em) : 0), {
    id: 'licenca', header: 'Licença', sortFn: 'basic',
    cell: ({ row: { original: u } }) => (
      <span className="whitespace-nowrap">
        {u.comprado_em
          ? <span className="text-accent">Pagou em {diaBr(u.comprado_em)}</span>
          : u.brinde_em ? `Brinde desde ${diaBr(u.brinde_em)}` : <span className="text-muted">Não pagou</span>}
      </span>
    ),
  }),
  col.accessor((u) => (u.beta === 'liberado' ? 1e13 + tempo(u.liberado_em) : 0), {
    id: 'beta', header: 'Beta', sortFn: 'basic',
    cell: ({ row: { original: u } }) => (
      <span className="whitespace-nowrap">
        {u.beta === 'liberado' ? (u.liberado_em ? `Liberado em ${diaBr(u.liberado_em)}` : 'Liberado') : 'Na fila'}
      </span>
    ),
  }),
  // Indicação: quantos entraram pelo link da pessoa e quem a convidou (para prêmios e badges).
  col.accessor((u) => u.convidados ?? 0, {
    id: 'indicacao', header: 'Indicação', sortFn: 'basic',
    cell: ({ row: { original: u } }) => (
      <span className="flex flex-col whitespace-nowrap">
        <span className={u.convidados ? 'tabular-nums' : 'text-muted'}>{u.convidados ? `trouxe ${u.convidados}` : '—'}</span>
        {u.convidado_por && <span className="text-caption text-muted">por @{u.convidado_por}</span>}
      </span>
    ),
  }),
  col.accessor((u) => tempo(u.ultimo_uso), {
    id: 'dispositivos', header: 'Dispositivos', sortFn: 'basic',
    cell: ({ row: { original: u } }) => (
      <span className="block text-right">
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
      </span>
    ),
  }),
  col.display({
    id: 'acoes', header: () => <span className="sr-only">Ações</span>,
    cell: ({ row: { original: u } }) => (
      <span className="flex items-center justify-end gap-2">
        {u.beta === 'fila' && <LiberarButton userId={u.id} />}
        {!u.comprado_em && <BrindeButton userId={u.id} temBrinde={!!u.brinde_em} />}
      </span>
    ),
  }),
]);

const DIREITA = new Set(['dispositivos']);

export function TabelaUsuarios({ usuarios }: { usuarios: Usuario[] }) {
  const [sorting, setSorting] = useState<SortingState>([]);
  const table = useTable({ features, columns, data: usuarios, state: { sorting }, onSortingChange: setSorting });

  return (
    <div className="overflow-x-auto">
      <table className="w-full text-left text-small">
        <thead className="text-muted">
          {table.getHeaderGroups().map((group) => (
            <tr key={group.id}>
              {group.headers.map((header) => {
                const ordem = header.column.getIsSorted();
                const alterna = header.column.getToggleSortingHandler();
                return (
                  <th key={header.id} className={`py-2 pr-4 font-medium ${DIREITA.has(header.id) ? 'text-right' : ''}`}
                    aria-sort={ordem === 'asc' ? 'ascending' : ordem === 'desc' ? 'descending' : undefined}>
                    {header.isPlaceholder ? null : header.column.getCanSort() ? (
                      <button type="button" onClick={alterna} className="inline-flex items-center gap-1 hover:text-fg">
                        <table.FlexRender header={header} />
                        <span aria-hidden className="w-3 text-caption">{ordem === 'asc' ? '↑' : ordem === 'desc' ? '↓' : ''}</span>
                      </button>
                    ) : (
                      <table.FlexRender header={header} />
                    )}
                  </th>
                );
              })}
            </tr>
          ))}
        </thead>
        <tbody className="divide-y divide-line">
          {table.getRowModel().rows.map((row) => (
            <tr key={row.id}>
              {row.getAllCells().map((cell) => (
                <td key={cell.id} className="py-3 pr-4 last:pr-0">
                  <table.FlexRender cell={cell} />
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
