import Link from 'next/link';
import type { ReactNode } from 'react';

export function FeatureCard({ title, text, href, media }: { title: string; text: string; href: string; media: ReactNode }) {
  return (
    <Link href={href} className="group flex flex-col gap-4 rounded-[22px] border border-line bg-surface/40 p-4 transition-colors hover:border-accent/40">
      <div className="overflow-hidden rounded-2xl">{media}</div>
      <div className="px-1">
        <h3 className="font-semibold group-hover:text-accent">{title}</h3>
        <p className="mt-1 text-sm text-muted">{text}</p>
      </div>
    </Link>
  );
}
