'use client';

import { Cell, Pie, PieChart, ResponsiveContainer, Tooltip } from 'recharts';

// Sete tons tirados do tema, um por rótulo: a mesma fatia tem sempre a mesma cor,
// mesmo quando outra some por estar zerada.
const tom = (p: number) => `color-mix(in oklab, var(--color-accent) ${p}%, var(--color-bg))`;
const perigo = (p: number) => `color-mix(in oklab, var(--color-danger) ${p}%, var(--color-bg))`;
const CORES: Record<string, string> = {
  Bug: perigo(85),
  Ideia: tom(90),
  Novo: tom(100),
  Lido: tom(72),
  'Em andamento': tom(52),
  Resolvido: tom(34),
  Rejeitado: perigo(60),
};

const pct = (v: number, total: number) => `${Math.round((v / total) * 100).toLocaleString('pt-BR')}%`;

export function Pizza({ titulo, fatias }: { titulo: string; fatias: { nome: string; valor: number }[] }) {
  const total = fatias.reduce((s, f) => s + f.valor, 0);
  return (
    <section className="flex flex-col gap-4 rounded-island bg-surface p-5">
      <h3 className="text-small font-medium text-muted">{titulo}</h3>
      {total === 0 ? (
        <p className="text-muted">Nada aqui ainda.</p>
      ) : (
        <>
          <div className="h-56 w-full">
            <ResponsiveContainer width="100%" height={224}>
              <PieChart>
                <Pie data={fatias} dataKey="valor" nameKey="nome" innerRadius="55%" outerRadius="90%" stroke="var(--color-surface)" strokeWidth={2} isAnimationActive={false}>
                  {fatias.map((f) => <Cell key={f.nome} fill={CORES[f.nome] ?? tom(60)} />)}
                </Pie>
                <Tooltip
                  contentStyle={{ background: 'var(--color-bg)', border: '1px solid var(--color-line)', borderRadius: 8, color: 'var(--color-fg)' }}
                  itemStyle={{ color: 'var(--color-fg)' }}
                  formatter={(v) => `${Number(v).toLocaleString('pt-BR')} (${pct(Number(v), total)})`}
                />
              </PieChart>
            </ResponsiveContainer>
          </div>
          <ul className="flex flex-col gap-2 text-small">
            {fatias.map((f) => (
              <li key={f.nome} className="flex items-center gap-3">
                <span aria-hidden className="size-3 shrink-0 rounded-full" style={{ background: CORES[f.nome] ?? tom(60) }} />
                <span className="flex-1">{f.nome}</span>
                <span className="tabular-nums">{f.valor.toLocaleString('pt-BR')}</span>
                <span className="w-12 text-right tabular-nums text-muted">{pct(f.valor, total)}</span>
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  );
}
