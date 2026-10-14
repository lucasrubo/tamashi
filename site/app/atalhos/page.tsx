import type { Metadata } from 'next';
import { ATALHOS, GESTOS } from '@/content/atalhos';
import { ShortcutDemo } from '@/components/ShortcutDemo';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Atalhos · Tamashi' };

export default function AtalhosPage() {
  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <BetaBadge />
      <h1 className="mt-6 text-headline font-semibold tracking-tight">Atalhos</h1>
      <p className="mt-4 max-w-text text-lead text-muted">O Tamashi foi feito para o teclado. Estes são os atalhos que já funcionam no beta.</p>

      <div className="mt-block space-y-12">
        {ATALHOS.map((a) => (
          <ShortcutDemo key={a.title} keys={a.keys} result={a.result}>
            <h2 className="mt-4 text-title font-semibold">{a.title}</h2>
            <p className="mt-2 max-w-text text-muted">{a.text}</p>
          </ShortcutDemo>
        ))}
      </div>

      <section className="mt-section">
        <h2 className="text-heading font-semibold tracking-tight">Gestos com o mouse</h2>
        <dl className="mt-8 grid gap-x-12 sm:grid-cols-2">
          {GESTOS.map((g) => (
            <div key={g.title} className="border-t border-line py-6">
              <dt className="font-medium">{g.title}</dt>
              <dd className="mt-1 text-muted">{g.text}</dd>
            </div>
          ))}
        </dl>
      </section>
    </div>
  );
}
