import { signInWithProvider } from '@/app/auth/actions';
import { PROVIDERS, PROVIDER_LABEL } from '@/lib/auth/identities';
import { ProviderIcon } from './ProviderIcon';

export function AuthButtons({ convite, voltar, stacked = false }: { convite?: string; voltar?: string; stacked?: boolean }) {
  return (
    <div className={`flex w-full max-w-md flex-col gap-2 ${stacked ? '' : 'sm:flex-row'}`}>
      {PROVIDERS.map((p) => (
        <form key={p} action={signInWithProvider} className="flex-1">
          <input type="hidden" name="provider" value={p} />
          {convite && <input type="hidden" name="convite" value={convite} />}
          {voltar && <input type="hidden" name="voltar" value={voltar} />}
          <button
            type="submit"
            className="flex w-full items-center justify-center gap-2.5 rounded-full border border-line bg-surface px-4 py-2.5 text-small font-medium transition-colors hover:border-accent hover:bg-fg/5"
          >
            <ProviderIcon provider={p} />
            Continuar com {PROVIDER_LABEL[p]}
          </button>
        </form>
      ))}
    </div>
  );
}
