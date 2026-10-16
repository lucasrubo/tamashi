import Link from 'next/link';
import { GRAOS, type Grao } from '@/lib/admin/periodos';

const NOMES: Record<Grao, string> = { dia: 'Dia', semana: 'Semana', mes: 'Mês', ano: 'Ano' };

export function SeletorGrao({ atual }: { atual: Grao }) {
  return (
    <nav aria-label="Agrupar por" className="flex gap-2">
      {GRAOS.map((g) => (
        <Link
          key={g}
          href={`?grao=${g}`}
          aria-current={g === atual ? 'page' : undefined}
          className={`rounded-island px-4 py-2 text-small ${g === atual ? 'bg-accent text-bg' : 'bg-surface text-muted hover:text-fg'}`}
        >
          {NOMES[g]}
        </Link>
      ))}
    </nav>
  );
}
