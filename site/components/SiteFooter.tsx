import { BetaBadge } from './BetaBadge';

export function SiteFooter() {
  return (
    <footer className="mt-24 border-t border-line/60">
      <div className="mx-auto flex max-w-6xl flex-col gap-3 px-4 py-8 text-sm text-muted sm:flex-row sm:items-center sm:justify-between">
        <p>Tamashi · uma nova casa para o seu Windows.</p>
        <BetaBadge />
      </div>
    </footer>
  );
}
