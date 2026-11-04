// Enquanto a aba carrega: o esqueleto aparece na hora, sem a navegação parecer travada.
export default function Carregando() {
  return (
    <div aria-busy="true" aria-label="Carregando" className="flex animate-pulse flex-col gap-6">
      <div className="h-7 w-48 rounded-full bg-surface" />
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {Array.from({ length: 4 }, (_, i) => <div key={i} className="h-24 rounded-tile bg-surface" />)}
      </div>
      <div className="h-64 rounded-island bg-surface" />
    </div>
  );
}
