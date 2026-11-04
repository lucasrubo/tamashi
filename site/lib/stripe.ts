import 'server-only';
import Stripe from 'stripe';

// Criado na primeira chamada: no build a chave pode não existir.
let client: Stripe | null = null;

export function stripe(): Stripe {
  const key = process.env.STRIPE_SECRET_KEY;
  if (!key) throw new Error('STRIPE_SECRET_KEY ausente');
  client ??= new Stripe(key);
  return client;
}
