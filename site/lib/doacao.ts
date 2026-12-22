import type { Lang } from './i18n';

// Doação: a pessoa escolhe o valor no Checkout, a partir de US$ 1, começando em US$ 5.
export const DOACAO = { minimo: 100, sugerido: 500, maximo: 100000, moeda: 'usd', lookupKey: 'tamashi_doacao' } as const;

export function dolares(centavos: number, lang: Lang): string {
  return new Intl.NumberFormat(lang === 'en' ? 'en-US' : 'pt-BR', { style: 'currency', currency: 'USD' })
    .format(centavos / 100)
    .replace(/\s/g, ' ');
}
