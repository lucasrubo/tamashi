import { linkProvider, unlinkProvider } from '@/app/conta/actions';
import { PROVIDERS, PROVIDER_LABEL, canUnlink } from '@/lib/auth/identities';
import { ProviderIcon } from '@/components/auth/ProviderIcon';
import { localized } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: { connected: 'conectado', disconnect: 'Desconectar', connect: 'Conectar' },
  en: { connected: 'connected', disconnect: 'Disconnect', connect: 'Connect' },
});

// Google e Discord ligados à conta. Desconectar só aparece com outra forma de entrar.
export async function ConnectedAccounts({ conectados, total }: { conectados: string[]; total: number }) {
  const t = T[await getLang()];
  return (
    <ul className="divide-y divide-line border-y border-line">
      {PROVIDERS.map((p) => {
        const ligado = conectados.includes(p);
        return (
          <li key={p} className="flex items-center justify-between gap-4 py-3">
            <span className="flex items-center gap-3 text-small">
              <ProviderIcon provider={p} />
              {PROVIDER_LABEL[p]}
              {ligado && <span className="text-muted">{t.connected}</span>}
            </span>
            <form action={ligado ? unlinkProvider : linkProvider}>
              <input type="hidden" name="provider" value={p} />
              {ligado ? (
                canUnlink(total) && <button type="submit" className="text-small text-muted hover:text-danger">{t.disconnect}</button>
              ) : (
                <button type="submit" className="rounded-full border border-line px-3 py-1 text-small font-medium hover:border-accent">{t.connect}</button>
              )}
            </form>
          </li>
        );
      })}
    </ul>
  );
}
