import { FAQ } from '@/content/faq';

// Acordeão nativo (<details>): abre sem JavaScript e o texto fica no HTML para os buscadores.
export function Faq() {
  return (
    <div className="mt-block divide-y divide-line border-y border-line">
      {FAQ.map((f) => (
        <details key={f.q} className="group">
          <summary className="flex cursor-pointer list-none items-center justify-between gap-6 py-5 font-medium [&::-webkit-details-marker]:hidden">
            {f.q}
            <span aria-hidden className="relative size-4 shrink-0 text-muted transition-transform duration-200 group-open:rotate-45">
              <span className="absolute inset-x-0 top-1/2 h-px -translate-y-1/2 bg-current" />
              <span className="absolute inset-y-0 left-1/2 w-px -translate-x-1/2 bg-current" />
            </span>
          </summary>
          <p className="max-w-text pb-6 text-muted">{f.a}</p>
        </details>
      ))}
    </div>
  );
}
