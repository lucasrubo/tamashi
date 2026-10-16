'use client';
import { useActionState, useRef } from 'react';
import { uploadAvatar, type FieldState } from '@/app/conta/actions';

export function AvatarForm({ url, username }: { url: string | null; username: string }) {
  const [state, action, pending] = useActionState(uploadAvatar, { ok: true, message: '' } as FieldState);
  const form = useRef<HTMLFormElement>(null);
  return (
    <form ref={form} action={action} className="flex items-center gap-4">
      <div className="size-20 shrink-0 overflow-hidden rounded-full bg-surface ring-1 ring-line">
        {url
          // Foto de usuário vem do Storage do Supabase; <img> evita configurar domínio no next/image.
          // eslint-disable-next-line @next/next/no-img-element
          ? <img src={url} alt="Sua foto" referrerPolicy="no-referrer" className="size-full object-cover" />
          : <span className="flex size-full items-center justify-center text-heading font-semibold">{username[0].toUpperCase()}</span>}
      </div>
      <div className="flex flex-col gap-1">
        <label className="cursor-pointer text-small font-medium text-accent hover:underline">
          {pending ? 'Enviando…' : 'Trocar foto'}
          <input type="file" name="foto" accept="image/png,image/jpeg,image/webp" className="sr-only"
            onChange={() => form.current?.requestSubmit()} />
        </label>
        <span aria-live="polite" className={`text-small ${state.ok ? 'text-muted' : 'text-danger'}`}>{state.message || 'PNG, JPG ou WebP, até 2 MB.'}</span>
      </div>
    </form>
  );
}
