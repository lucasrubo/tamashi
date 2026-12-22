import type { Lang } from '@/lib/i18n';
import { DOWNLOAD_URL } from '@/lib/site';

// Baixa o instalador do último GitHub Release.
export function BaixarVersao({ version, lang }: { version?: string; lang: Lang }) {
  return (
    <a href={DOWNLOAD_URL} className="mt-6 w-auto! inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">
      {lang === 'en' ? 'Download Tamashi' : 'Baixar o Tamashi'}{version && ` v${version}`}
    </a>
  );
}
