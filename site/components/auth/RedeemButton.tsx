import { redeemInvite } from '@/app/auth/actions';
import { getLang } from '@/lib/i18n-server';

export async function RedeemButton({ codigo }: { codigo: string }) {
  const lang = await getLang();
  return (
    <form action={redeemInvite.bind(null, codigo)}>
      <button type="submit" className="rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">{lang === 'en' ? 'Use invite' : 'Usar convite'}</button>
    </form>
  );
}
