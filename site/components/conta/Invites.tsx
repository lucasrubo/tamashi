'use client';
import { useState } from 'react';
import { inviteUrl } from '@/lib/auth/invite';
import { useLang } from '@/lib/i18n-client';
import { HTML_LANG, localized, type Lang } from '@/lib/i18n';

export type Convidado = { username: string; avatar_url: string | null; convidado_em: string | null };

const data = (s: string, lang: Lang) => new Date(s).toLocaleDateString(HTML_LANG[lang], { day: 'numeric', month: 'short', year: 'numeric' });

const T = localized({
  pt: {
    copy: 'Copiar link', copied: 'Copiado ✔', none: 'Ninguém entrou pelo seu link ainda.',
    count: (n: number) => (n === 1 ? '1 pessoa entrou pelo seu link' : `${n} pessoas entraram pelo seu link`),
    missing: 'Seu link de convite ainda não está pronto. Tenta de novo em instantes.',
  },
  en: {
    copy: 'Copy link', copied: 'Copied ✔', none: 'Nobody has joined through your link yet.',
    count: (n: number) => (n === 1 ? '1 person joined through your link' : `${n} people joined through your link`),
    missing: 'Your invite link isn’t ready yet. Try again in a moment.',
  },
});

// O link fixo de convite (serve quantas vezes for) e quem já entrou por ele.
export function Invites({ codigo, convidados, origin }: { codigo: string | null; convidados: Convidado[]; origin: string }) {
  const lang = useLang();
  const t = T[lang];
  const [copiado, setCopiado] = useState(false);
  if (!codigo) return <p className="text-small text-muted">{t.missing}</p>;

  const url = inviteUrl(origin, codigo);
  const copiar = async () => {
    await navigator.clipboard.writeText(url);
    setCopiado(true);
    setTimeout(() => setCopiado(false), 1500);
  };

  return (
    <div className="flex flex-col gap-5">
      <div className="flex min-w-0 items-center gap-2 rounded-full border border-line bg-bg py-1 pr-1 pl-4">
        <span className="min-w-0 flex-1 truncate font-mono text-small text-muted">{url.replace(/^https?:\/\//, '')}</span>
        <button type="button" onClick={copiar} className="shrink-0 rounded-full bg-accent px-4 py-1.5 text-small font-medium text-bg">
          {copiado ? t.copied : t.copy}
        </button>
      </div>
      <div>
        <p className="text-small text-muted">{convidados.length ? t.count(convidados.length) : t.none}</p>
        {convidados.length > 0 && (
          <ul className="mt-3 flex flex-col gap-2.5">
            {convidados.map((c) => (
              <li key={c.username} className="flex items-center gap-3 text-small">
                {c.avatar_url
                  // eslint-disable-next-line @next/next/no-img-element -- fotos vêm de domínios variados (Google, Discord, Supabase)
                  ? <img src={c.avatar_url} alt="" referrerPolicy="no-referrer" className="size-7 rounded-full object-cover" />
                  : <span aria-hidden className="flex size-7 items-center justify-center rounded-full bg-line text-caption font-semibold">{c.username[0].toUpperCase()}</span>}
                <span className="font-medium">@{c.username}</span>
                {c.convidado_em && <span className="ml-auto text-muted">{data(c.convidado_em, lang)}</span>}
              </li>
            ))}
          </ul>
        )}
      </div>
    </div>
  );
}
