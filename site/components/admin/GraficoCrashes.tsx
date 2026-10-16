'use client';

import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { rotuloPeriodo } from '@/lib/admin/periodos';

export function GraficoCrashes({ pontos }: { pontos: { periodo: string; valor: number }[] }) {
  const dados = pontos.map((p) => ({ ...p, rotulo: rotuloPeriodo(p.periodo, 'dia') }));
  return (
    <div className="h-64 w-full">
      <ResponsiveContainer width="100%" height={256}>
        <BarChart data={dados} margin={{ top: 8, right: 8, bottom: 0, left: -16 }}>
          <CartesianGrid stroke="var(--color-line)" vertical={false} />
          <XAxis dataKey="rotulo" stroke="var(--color-muted)" tick={{ fontSize: 12 }} minTickGap={24} />
          <YAxis stroke="var(--color-muted)" tick={{ fontSize: 12 }} allowDecimals={false} />
          <Tooltip
            contentStyle={{ background: 'var(--color-surface)', border: '1px solid var(--color-line)', borderRadius: 8, color: 'var(--color-fg)' }}
            labelStyle={{ color: 'var(--color-fg)' }}
            itemStyle={{ color: 'var(--color-fg)' }}
            cursor={{ fill: 'var(--color-line)', opacity: 0.4 }}
          />
          <Bar dataKey="valor" name="Crashes" fill="var(--color-accent)" radius={[4, 4, 0, 0]} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}
