'use server';
import { cookies } from 'next/headers';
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
