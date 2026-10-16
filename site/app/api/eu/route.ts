import { NextResponse } from 'next/server';
import { createClient } from '@/lib/auth/server';

export const dynamic = 'force-dynamic';

export async function GET() {
  const headers = { 'Cache-Control': 'no-store' };
  try {
    const supabase = await createClient();
    const { data: auth } = await supabase.auth.getUser();
    if (!auth.user) return new NextResponse(null, { status: 204, headers });
    const { data } = await supabase.from('profiles').select('username, avatar_url').eq('id', auth.user.id).single();
    if (!data) return new NextResponse(null, { status: 204, headers });
    return NextResponse.json(data, { headers });
  } catch {
    return new NextResponse(null, { status: 204, headers });
  }
}
