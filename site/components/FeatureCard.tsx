import Link from 'next/link';
import type { ReactNode } from 'react';

export function FeatureCard({ title, text, href, media }: { title: string; text: string; href: string; media: ReactNode }) {
  return (
    <article className="border-t border-line pt-6">
      {media}
      <h3 className="mt-6 text-title font-semibold">
        <Link href={href} className="hover:text-accent">{title}</Link>
      </h3>
      <p className="mt-2 text-muted">{text}</p>
    </article>
  );
}
