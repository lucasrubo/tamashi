'use server';
import { cookies } from 'next/headers';
import { joinWaitlist, type InsertResult, type WaitlistState } from '@/lib/waitlist';
import { supabaseEnv, restHeaders } from '@/lib/supabase';
import { VOTER_COOKIE, isVoterId, sendVote, type Vote } from '@/lib/feedback';

// Curtir (1), não curtir (-1) ou tirar o voto (0). Quem vota pela primeira
// vez ganha um id anônimo em cookie.
export async function voteFeedback(id: number, value: Vote): Promise<boolean> {
  if (!Number.isInteger(id) || ![-1, 0, 1].includes(value)) return false;
  const jar = await cookies();
  let voter = jar.get(VOTER_COOKIE)?.value;
  if (!isVoterId(voter)) {
    voter = crypto.randomUUID();
    jar.set(VOTER_COOKIE, voter, {
      httpOnly: true, sameSite: 'lax', secure: process.env.NODE_ENV === 'production', maxAge: 60 * 60 * 24 * 365 * 2,
    });
  }
  return sendVote(id, voter, value);
}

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
