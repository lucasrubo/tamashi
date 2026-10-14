'use server';
import { joinWaitlist, type InsertResult, type WaitlistState } from '@/lib/waitlist';
import { supabaseEnv, restHeaders } from '@/lib/supabase';

async function insertEmail(email: string): Promise<InsertResult> {
  const env = supabaseEnv();
  if (!env) throw new Error('SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY ausentes');
  const res = await fetch(`${env.url}/rest/v1/waitlist`, {
    method: 'POST',
    headers: { ...restHeaders(env.key), Prefer: 'return=minimal' },
    body: JSON.stringify({ email, source: 'site' }),
    cache: 'no-store',
  });
  if (res.ok) return { ok: true };
  const body = await res.json().catch(() => ({}));
  if (res.status === 409 || body?.code === '23505') return { ok: false, duplicate: true };
  throw new Error(`waitlist ${res.status}: ${JSON.stringify(body)}`);
}

export async function submitWaitlist(_prev: WaitlistState, form: FormData): Promise<WaitlistState> {
  return joinWaitlist(
    { email: String(form.get('email') ?? ''), honeypot: String(form.get('site') ?? '') },
    insertEmail,
  );
}
