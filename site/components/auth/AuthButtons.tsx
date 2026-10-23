import { signInWithProvider } from '@/app/auth/actions';
import { PROVIDERS, PROVIDER_LABEL } from '@/lib/auth/identities';
import { ProviderIcon } from './ProviderIcon';
import { getLang } from '@/lib/i18n-server';

const CONTINUAR = { pt: 'Continuar com', en: 'Continue with' };

type Props = { convite?: string; voltar?: string; stacked?: boolean; icones?: boolean };

function Campos({ provider, convite, voltar }: { provider: string; convite?: string; voltar?: string }) {
  return (
    <>
      <input type="hidden" name="provider" value={provider} />
      {convite && <input type="hidden" name="convite" value={convite} />}
      {voltar && <input type="hidden" name="voltar" value={voltar} />}
    </>
  );
}

export async function AuthButtons({ convite, voltar, stacked = false, icones = false }: Props) {
  const continuar = CONTINUAR[await getLang()];
  // Só o ícone, redondo, com a altura do campo de e-mail: vai ao lado dele.
  if (icones) {
    return (
      <div className="flex shrink-0 gap-2">
        {PROVIDERS.map((p) => (
          <form key={p} action={signInWithProvider}>
            <Campos provider={p} convite={convite} voltar={voltar} />
            <button
              type="submit" aria-label={`${continuar} ${PROVIDER_LABEL[p]}`} title={`${continuar} ${PROVIDER_LABEL[p]}`}
              className="flex size-12 items-center justify-center rounded-full border border-line bg-surface transition-colors hover:border-accent hover:bg-fg/5"
            >
              <ProviderIcon provider={p} />
            </button>
          </form>
        ))}
      </div>
    );
  }
  return (
    <div className={`flex w-full max-w-md flex-col gap-2 ${stacked ? '' : 'sm:flex-row'}`}>
      {PROVIDERS.map((p) => (
        <form key={p} action={signInWithProvider} className="flex-1">
          <Campos provider={p} convite={convite} voltar={voltar} />
          <button
            type="submit"
            className="flex w-full items-center justify-center gap-2.5 rounded-full border border-line bg-surface px-4 py-2.5 text-small font-medium transition-colors hover:border-accent hover:bg-fg/5"
          >
            <ProviderIcon provider={p} />
            {continuar} {PROVIDER_LABEL[p]}
          </button>
        </form>
      ))}
    </div>
  );
}
