import type { NextRequest } from 'next/server';
import { buildLlmsTxt } from '@/lib/llms';

export const dynamic = 'force-static';

// /en/llms.txt: o resumo inteiro em inglês. O em português fica em /llms.txt
// (app/llms.txt); /pt/llms.txt o proxy já manda para lá.
export function generateStaticParams() {
  return [{ lang: 'en' }];
}
export const dynamicParams = false;

export async function GET(_req: NextRequest, ctx: RouteContext<'/[lang]/llms.txt'>) {
  const { lang } = await ctx.params;
  if (lang !== 'en') return new Response('Not found', { status: 404 });
  return new Response(buildLlmsTxt('en'), {
    headers: { 'Content-Type': 'text/markdown; charset=utf-8' },
  });
}
