'use client';

import { Bar, CartesianGrid, ComposedChart, Legend, Line, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { rotuloPeriodo, type Grao, type Ponto } from '@/lib/admin/periodos';

export function GraficoCrescimento({ pontos, grao }: { pontos: Ponto[]; grao: Grao }) {
  const dados = pontos.map((p) => ({ ...p, rotulo: rotuloPeriodo(p.periodo, grao) }));
  return (
    <div className="h-80 w-full">
      <ResponsiveContainer width="100%" height={320}>
        <ComposedChart data={dados} margin={{ top: 8, right: 8, bottom: 0, left: -16 }}>
          <CartesianGrid stroke="var(--color-line)" vertical={false} />
          <XAxis dataKey="rotulo" stroke="var(--color-muted)" tick={{ fontSize: 12 }} minTickGap={16} />
          <YAxis stroke="var(--color-muted)" tick={{ fontSize: 12 }} allowDecimals={false} />
          <Tooltip
            contentStyle={{ background: 'var(--color-surface)', border: '1px solid var(--color-line)', borderRadius: 8, color: 'var(--color-fg)' }}
            labelStyle={{ color: 'var(--color-fg)' }}
            itemStyle={{ color: 'var(--color-fg)' }}
            cursor={{ fill: 'var(--color-line)', opacity: 0.4 }}
          />
          <Legend wrapperStyle={{ color: 'var(--color-muted)', fontSize: 13 }} />
          <Bar dataKey="cadastros" name="Cadastros" fill="var(--color-accent)" radius={[4, 4, 0, 0]} />
          <Line dataKey="ativos" name="Ativos" type="monotone" stroke="var(--color-muted)" strokeWidth={2} dot={false} />
        </ComposedChart>
      </ResponsiveContainer>
    </div>
  );
}
