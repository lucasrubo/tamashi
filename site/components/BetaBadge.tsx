export function BetaBadge({ className = '' }: { className?: string }) {
  return (
    <span className={`inline-flex items-center gap-2 rounded-full border border-accent/40 bg-accent/10 px-3 py-1 text-xs font-medium text-accent ${className}`}>
      <span className="size-1.5 animate-pulse rounded-full bg-accent" />
      Beta fechado · lançamento em breve
    </span>
  );
}
