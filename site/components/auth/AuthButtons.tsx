import { signInWithProvider } from '@/app/auth/actions';

const PROVIDERS = [
  { id: 'google', label: 'Continuar com Google' },
  { id: 'discord', label: 'Continuar com Discord' },
] as const;

export function AuthButtons({ convite, voltar }: { convite?: string; voltar?: string }) {
  return (
    <div className="flex w-full max-w-md flex-col gap-2 sm:flex-row">
      {PROVIDERS.map((p) => (
        <form key={p.id} action={signInWithProvider} className="flex-1">
          <input type="hidden" name="provider" value={p.id} />
          {convite && <input type="hidden" name="convite" value={convite} />}
          {voltar && <input type="hidden" name="voltar" value={voltar} />}
          <button type="submit" className="w-full rounded-full border border-line bg-surface px-4 py-2.5 text-small font-medium hover:border-accent">
            {p.label}
          </button>
        </form>
      ))}
    </div>
  );
}
