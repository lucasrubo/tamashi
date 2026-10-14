import { BetaBadge } from './BetaBadge';

export function SiteFooter() {
  return (
    <footer className="mt-section border-t border-line">
      <div className="mx-auto flex max-w-page flex-col gap-4 px-4 py-8 text-small text-muted sm:flex-row sm:items-center sm:justify-between sm:px-6">
        <p>Tamashi · uma nova casa para o seu Windows.</p>
        <BetaBadge />
      </div>
    </footer>
  );
}
