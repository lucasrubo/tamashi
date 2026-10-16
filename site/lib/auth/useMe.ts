'use client';
import { useEffect, useState } from 'react';
import { usePathname } from 'next/navigation';

export type Me = { username: string; avatar_url: string | null };

// Quem está logado, lido no cliente para as páginas públicas seguirem estáticas.
// Relê a cada troca de página (entrar/sair muda a resposta).
export function useMe(): Me | null | undefined {
  const [me, setMe] = useState<Me | null | undefined>(undefined);
  const pathname = usePathname();
  useEffect(() => {
    let vivo = true;
    fetch('/api/eu', { cache: 'no-store' })
      .then((r) => (r.status === 200 ? r.json() : null))
      .then((d) => vivo && setMe(d))
      .catch(() => vivo && setMe(null));
    return () => { vivo = false; };
  }, [pathname]);
  return me;
}
