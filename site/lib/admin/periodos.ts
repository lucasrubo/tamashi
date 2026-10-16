export type Grao = 'dia' | 'semana' | 'mes' | 'ano';
export const GRAOS: readonly Grao[] = ['dia', 'semana', 'mes', 'ano'];

export function isGrao(s: string | undefined): s is Grao {
  return s !== undefined && (GRAOS as readonly string[]).includes(s);
}

const MESES = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

// Data de hoje em São Paulo, como 'YYYY-MM-DD'.
function hojeSp(hoje: Date): string {
  const p = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(hoje);
  const v = (t: string) => p.find((x) => x.type === t)?.value ?? '';
  return `${v('year')}-${v('month')}-${v('day')}`;
}

function paraUtc(ymd: string): Date {
  const [a, m, d] = ymd.split('-').map(Number);
  return new Date(Date.UTC(a, m - 1, d));
}

function iso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function somarDias(ymd: string, n: number): string {
  const d = paraUtc(ymd);
  d.setUTCDate(d.getUTCDate() + n);
  return iso(d);
}

export function janelaPadrao(grao: Grao, hoje: Date): { de: string; ate: string } {
  const ate = hojeSp(hoje);
  const [a, m] = ate.split('-').map(Number);
  let de: string;
  if (grao === 'dia') de = somarDias(ate, -29);
  else if (grao === 'semana') {
    const diasDesdeSegunda = (paraUtc(ate).getUTCDay() + 6) % 7;
    de = somarDias(ate, -diasDesdeSegunda - 77);
  } else if (grao === 'mes') de = iso(new Date(Date.UTC(a, m - 1 - 11, 1)));
  else de = iso(new Date(Date.UTC(a - 4, 0, 1)));
  return { de, ate };
}

export function rotuloPeriodo(periodo: string, grao: Grao): string {
  const [a, m, d] = periodo.split('-').map(Number);
  const mes = MESES[m - 1];
  if (grao === 'dia') return `${d} ${mes}`;
  if (grao === 'semana') return `sem. ${d} ${mes}`;
  if (grao === 'mes') return `${mes} ${a}`;
  return String(a);
}

export type Ponto = { periodo: string; cadastros: number; ativos: number };

export function juntarSeries(
  cadastros: { periodo: string; valor: number }[],
  ativos: { periodo: string; valor: number }[],
): Ponto[] {
  const mapa = new Map<string, Ponto>();
  const ponto = (periodo: string) => {
    let p = mapa.get(periodo);
    if (!p) mapa.set(periodo, (p = { periodo, cadastros: 0, ativos: 0 }));
    return p;
  };
  for (const c of cadastros) ponto(c.periodo).cadastros = c.valor;
  for (const a of ativos) ponto(a.periodo).ativos = a.valor;
  return [...mapa.values()].sort((x, y) => x.periodo.localeCompare(y.periodo));
}

const ROTULOS: Record<'tipo' | 'status', [string, string][]> = {
  tipo: [['bug', 'Bug'], ['ideia', 'Ideia']],
  status: [
    ['novo', 'Novo'],
    ['lido', 'Lido'],
    ['em andamento', 'Em andamento'],
    ['resolvido', 'Resolvido'],
    ['rejeitado', 'Rejeitado'],
  ],
};

export function fatiasPizza(
  linhas: { dimensao: string; valor: string; total: number }[],
  dimensao: 'tipo' | 'status',
): { nome: string; valor: number }[] {
  const fatias: { nome: string; valor: number }[] = [];
  for (const [chave, nome] of ROTULOS[dimensao]) {
    const valor = linhas.filter((l) => l.dimensao === dimensao && l.valor === chave).reduce((s, l) => s + l.total, 0);
    if (valor > 0) fatias.push({ nome, valor });
  }
  return fatias;
}

// Um ponto por dia, de `ate` - (n - 1) até `ate`; dias que faltam na série entram com zero.
export function diasCompletos(
  serie: { periodo: string; valor: number }[],
  ate: string,
  n: number,
): { periodo: string; valor: number }[] {
  const valores = new Map(serie.map((r) => [r.periodo.slice(0, 10), r.valor]));
  const pontos: { periodo: string; valor: number }[] = [];
  for (let i = n - 1; i >= 0; i--) {
    const periodo = somarDias(ate, -i);
    pontos.push({ periodo, valor: valores.get(periodo) ?? 0 });
  }
  return pontos;
}
