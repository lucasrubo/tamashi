import type { Metadata } from 'next';
import { ATALHOS, GESTOS } from '@/content/atalhos';
import { ShortcutDemo } from '@/components/ShortcutDemo';
import { Keycap } from '@/components/Keycap';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Atalhos · Tamashi' };

export default function AtalhosPage() {
  return (
    <div className="mx-auto max-w-6xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Atalhos</h1>
      <p className="mt-2 max-w-2xl text-muted">O Tamashi foi feito para o teclado. Estes são os atalhos que já funcionam no beta.</p>

      <div className="mt-12 overflow-x-auto rounded-[22px] border border-line">
        <table className="w-full text-left text-sm">
          <tbody>
            {ATALHOS.map((a) => (
              <tr key={a.title} className="border-b border-line last:border-0">
                <td className="whitespace-nowrap p-4">
                  <span className="flex gap-1">{a.keys.map((k) => <Keycap key={k} pressed={false}>{k}</Keycap>)}</span>
                </td>
                <td className="p-4 font-medium">{a.title}</td>
                <td className="p-4 text-muted">{a.text}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="mt-20 grid gap-6 md:grid-cols-2">
        {ATALHOS.map((a) => (
          <div key={a.title}>
            <ShortcutDemo keys={a.keys} result={a.result} />
            <h2 className="mt-3 font-semibold">{a.title}</h2>
            <p className="text-sm text-muted">{a.text}</p>
          </div>
        ))}
      </div>

      <h2 className="mt-20 text-2xl font-semibold">Gestos com o mouse</h2>
      <ul className="mt-6 grid gap-4 sm:grid-cols-2">
        {GESTOS.map((g) => (
          <li key={g.title} className="rounded-2xl border border-line bg-surface/40 p-4">
            <p className="font-medium">{g.title}</p>
            <p className="text-sm text-muted">{g.text}</p>
          </li>
        ))}
      </ul>
    </div>
  );
}
