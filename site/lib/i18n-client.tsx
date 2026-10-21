'use client';
import { createContext, useContext, type ReactNode } from 'react';
import { DEFAULT_LANG, type Lang } from './i18n';

// O idioma da página para os componentes de cliente; o layout de cada idioma fornece.
const LangContext = createContext<Lang>(DEFAULT_LANG);

export function LangProvider({ lang, children }: { lang: Lang; children: ReactNode }) {
  return <LangContext value={lang}>{children}</LangContext>;
}

export function useLang(): Lang {
  return useContext(LangContext);
}
