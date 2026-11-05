'use client';
import { useActionState, useRef } from 'react';
import { uploadAvatar, type FieldState } from '@/app/conta/actions';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { change: 'Trocar foto', sending: 'Enviando…', hint: 'PNG, JPG ou WebP, até 2 MB.' },
  en: { change: 'Change photo', sending: 'Uploading…', hint: 'PNG, JPG or WebP, up to 2 MB.' },
});

// A própria foto é o botão: clicar escolhe a imagem e já envia. Passando o mouse aparece a câmera.
export function AvatarForm({ url, username }: { url: string | null; username: string }) {
  const [state, action, pending] = useActionState(uploadAvatar, { ok: true, message: '' } as FieldState);
  const form = useRef<HTMLFormElement>(null);
  const t = T[useLang()];
  return (
    <form ref={form} action={action} className="flex flex-col items-start gap-1.5">
      <label title={t.change} className="group relative block size-16 shrink-0 cursor-pointer overflow-hidden rounded-full bg-surface ring-1 ring-line transition-shadow hover:ring-accent focus-within:ring-2 focus-within:ring-accent md:size-20">
        {url
          // Foto de usuário vem do Storage do Supabase; <img> evita configurar domínio no next/image.
          // eslint-disable-next-line @next/next/no-img-element
          ? <img src={url} alt="" referrerPolicy="no-referrer" className="size-full object-cover" />
          : <span className="flex size-full items-center justify-center text-heading font-semibold">{username[0].toUpperCase()}</span>}
        <span aria-hidden className={`absolute inset-0 flex items-center justify-center bg-bg/60 transition-opacity ${pending ? 'opacity-100' : 'opacity-0 group-hover:opacity-100'}`}>
          {pending
            ? <span className="size-5 animate-spin rounded-full border-2 border-fg/30 border-t-fg" />
            : <svg viewBox="0 0 24 24" className="size-5 fill-none stroke-current" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round"><path d="M4 8.5a2 2 0 0 1 2-2h1.5l1.5-2h6l1.5 2H18a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z" /><circle cx="12" cy="12.5" r="3.5" /></svg>}
        </span>
        <span className="sr-only">{pending ? t.sending : t.change}</span>
        <input type="file" name="foto" accept="image/png,image/jpeg,image/webp" className="sr-only"
          onChange={() => form.current?.requestSubmit()} />
      </label>
      {(state.message || pending) && (
        <span aria-live="polite" className={`text-caption ${state.ok ? 'text-muted' : 'text-danger'}`}>{pending ? t.sending : state.message || t.hint}</span>
      )}
    </form>
  );
}
