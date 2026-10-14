export function BetaBadge() {
  return (
    <span className="inline-flex items-center gap-2 rounded-full border border-accent/40 px-3 py-1 text-caption font-medium text-accent">
      <span aria-hidden className="size-1.5 animate-pulse rounded-full bg-accent" />
      Beta fechado · lançamento em breve
    </span>
  );
}
