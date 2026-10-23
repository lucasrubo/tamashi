'use client';
import { useLang } from '@/lib/i18n-client';

const TEXT = { pt: 'Beta fechado · lançamento em breve', en: 'Closed beta · launching soon' };

export function BetaBadge() {
  return (
    <span className="inline-flex items-center gap-2 rounded-full border border-accent/40 px-3 py-1 text-caption font-medium text-accent">
      <span aria-hidden className="size-1.5 animate-pulse rounded-full bg-accent" />
      {TEXT[useLang()]}
    </span>
  );
}
