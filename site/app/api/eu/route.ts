import { NextResponse } from 'next/server';
import { createClient } from '@/lib/auth/server';

export const dynamic = 'force-dynamic';

export async function GET() {
  const headers = { 'Cache-Control': 'no-store' };
  try {
    const supabase = await createClient();
    const { data: auth } = await supabase.auth.getClaims();
    const id = auth?.claims?.sub;
    if (!id) return new NextResponse(null, { status: 204, headers });
    const { data } = await supabase.from('profiles').select('username, avatar_url, beta').eq('id', id).single();
    if (!data) return new NextResponse(null, { status: 204, headers });
    return NextResponse.json({ username: data.username, avatar_url: data.avatar_url, liberado: data.beta === 'liberado' }, { headers });
  } catch {
    return new NextResponse(null, { status: 204, headers });
  }
}
