import { redeemInvite } from '@/app/auth/actions';

export function RedeemButton({ codigo }: { codigo: string }) {
  return (
    <form action={redeemInvite.bind(null, codigo)}>
      <button type="submit" className="rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">Usar convite</button>
    </form>
  );
}
