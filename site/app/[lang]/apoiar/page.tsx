import type { Metadata } from 'next';
import { pageMeta, REPO_URL } from '@/lib/site';
import { DOACAO, dolares } from '@/lib/doacao';
import { localized } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/apoiar', await getLang());
}

const T = localized({
  pt: {
    title: 'Apoiar',
    lead: 'O Tamashi é grátis e de código aberto. Se ele te ajuda no dia a dia, você pode doar o valor que quiser.',
    how: (min: string) => `A partir de ${min}, pelo Stripe, sem criar conta. A doação é opcional e não libera nada a mais: o app é o mesmo para todo mundo.`,
    donate: 'Doar', other: 'Ajudar com código',
    ok: 'Doação recebida. Muito obrigado por apoiar o Tamashi!', error: 'Não deu para abrir a doação agora. Tente de novo em instantes.',
  },
  en: {
    title: 'Support',
    lead: 'Tamashi is free and open source. If it helps you day to day, you can donate any amount you like.',
    how: (min: string) => `From ${min}, through Stripe, no account needed. Donating is optional and unlocks nothing extra: the app is the same for everyone.`,
    donate: 'Donate', other: 'Help with code',
    ok: 'Donation received. Thank you so much for supporting Tamashi!', error: 'Couldn\u2019t open the donation page right now. Try again in a moment.',
  },
});

const BOTAO = 'inline-flex items-center justify-center rounded-full px-5 py-2.5 text-small font-medium transition-colors';

export default async function ApoiarPage({ searchParams }: { searchParams: Promise<{ doacao?: string }> }) {
  const lang = await getLang();
  const t = T[lang];
  const { doacao } = await searchParams;
  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 text-lead text-muted">{t.lead}</p>
      {doacao === 'ok' && <p role="status" className="mt-6 text-accent">{t.ok}</p>}
      {doacao === 'erro' && <p role="alert" className="mt-6 text-danger">{t.error}</p>}
      <p className="mt-6">{t.how(dolares(DOACAO.minimo, lang))}</p>
      <div className="mt-8 flex flex-wrap gap-3">
        {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- /doar é route handler (redirect para o Stripe), não página */}
        <a href="/doar" rel="nofollow" className={`${BOTAO} bg-accent text-bg hover:bg-fg`}>{t.donate}</a>
        <a href={REPO_URL} className={`${BOTAO} border border-line bg-surface hover:border-accent`}>{t.other}</a>
      </div>
    </div>
  );
}
