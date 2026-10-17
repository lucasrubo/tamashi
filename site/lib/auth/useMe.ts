'use client';
import { useEffect, useMemo, useSyncExternalStore } from 'react';
import { usePathname } from 'next/navigation';

export type Me = { username: string; avatar_url: string | null; liberado?: boolean };

// O último "quem sou eu" fica no navegador. Na hidratação o React troca o valor
// do servidor (nada) por este antes de pintar, então o menu não pisca "Entrar"
// num refresh; /api/eu confirma logo depois e atualiza.
const CACHE = 'tamashi:eu';
const ouvintes = new Set<() => void>();
let memoria: string | null = null; // quando o localStorage está bloqueado

function ler(): string | null {
  try {
    return localStorage.getItem(CACHE);
  } catch {
    return memoria;
  }
}

function gravar(me: Me | null) {
  const raw = JSON.stringify(me);
  memoria = raw;
  try {
    localStorage.setItem(CACHE, raw);
  } catch {
    // modo anônimo ou armazenamento bloqueado: fica só na memória
  }
  for (const f of ouvintes) f();
}

function assinar(f: () => void) {
  ouvintes.add(f);
  return () => { ouvintes.delete(f); };
}

// Quem está logado, lido no cliente para as páginas públicas seguirem estáticas.
// undefined = ainda não se sabe (nada guardado e a resposta não chegou).
export function useMe(): Me | null | undefined {
  const raw = useSyncExternalStore(assinar, ler, () => null);
  const pathname = usePathname();

  useEffect(() => {
    let vivo = true;
    fetch('/api/eu', { cache: 'no-store' })
      .then((r) => (r.status === 200 ? r.json() : null))
      .then((d: Me | null) => { if (vivo) gravar(d); })
      .catch(() => {
        // Sem rede: mantém o que estava guardado; sem nada guardado, mostra "Entrar".
        if (vivo && ler() === null) gravar(null);
      });
    return () => { vivo = false; };
  }, [pathname]);

  return useMemo(() => {
    if (raw === null) return undefined;
    try {
      return JSON.parse(raw) as Me | null;
    } catch {
      return undefined;
    }
  }, [raw]);
}
