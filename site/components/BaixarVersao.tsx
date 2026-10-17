'use client';

import { useMe } from '@/lib/auth/useMe';

// A página de versões é estática; o link só aparece para quem já está liberado.
export function BaixarVersao({ version }: { version: string }) {
  const me = useMe();
  if (!me?.liberado) return null;
  return (
    <a href={`/baixar?v=${encodeURIComponent(version)}`} className="text-small font-medium hover:text-accent" aria-label={`Baixar o Tamashi v${version}`}>
      Baixar
    </a>
  );
}
