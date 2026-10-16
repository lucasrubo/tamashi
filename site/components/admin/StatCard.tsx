export function StatCard({ titulo, valor, detalhe, destaque }: {
  titulo: string;
  valor: number | string;
  detalhe?: string;
  destaque?: boolean;
}) {
  return (
    <div className="rounded-island bg-surface p-5">
      <p className="text-small text-muted">{titulo}</p>
      <p className={`mt-1 text-title font-semibold tabular-nums ${destaque ? 'text-danger' : ''}`}>{valor}</p>
      {detalhe && <p className="mt-1 text-small text-muted">{detalhe}</p>}
    </div>
  );
}
