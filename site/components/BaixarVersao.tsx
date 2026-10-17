'use client';

import { useMe } from '@/lib/auth/useMe';

// A página de versões é estática; o botão só aparece para quem já está liberado.
export function BaixarVersao({ version }: { version: string }) {
  const me = useMe();
  if (!me?.liberado) return null;
  return (
    <a href="/baixar" className="mt-6 w-auto! inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">
      Baixar o Tamashi v{version}
    </a>
  );
}
