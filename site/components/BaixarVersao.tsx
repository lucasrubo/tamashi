'use client';

import { useMe } from '@/lib/auth/useMe';
import { useLang } from '@/lib/i18n-client';

// A página de versões é estática; o botão só aparece para quem já está liberado.
export function BaixarVersao({ version }: { version: string }) {
  const me = useMe();
  const lang = useLang();
  if (!me?.liberado) return null;
  return (
    // eslint-disable-next-line @next/next/no-html-link-for-pages -- /baixar é route handler, não página (o catch-all [...resto] confunde a regra)
    <a href="/baixar" className="mt-6 w-auto! inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">
      {lang === 'en' ? 'Download Tamashi' : 'Baixar o Tamashi'} v{version}
    </a>
  );
}
