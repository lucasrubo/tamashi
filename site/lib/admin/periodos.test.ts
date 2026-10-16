import { describe, it, expect } from 'vitest';
import { diasCompletos, fatiasPizza, isGrao, janelaPadrao, juntarSeries, rotuloPeriodo } from './periodos';

const hoje = new Date('2026-10-16T12:00:00-03:00');

describe('janelaPadrao', () => {
  it('dia: 30 dias contando hoje', () => {
    expect(janelaPadrao('dia', hoje)).toEqual({ de: '2026-09-17', ate: '2026-10-16' });
  });
  it('semana, mês e ano', () => {
    expect(janelaPadrao('semana', hoje)).toEqual({ de: '2026-07-27', ate: '2026-10-16' });
    expect(janelaPadrao('mes', hoje)).toEqual({ de: '2025-11-01', ate: '2026-10-16' });
    expect(janelaPadrao('ano', hoje)).toEqual({ de: '2022-01-01', ate: '2026-10-16' });
  });
  it('usa o dia de São Paulo, não o de UTC', () => {
    const tarde = new Date('2026-10-16T23:30:00-03:00');
    expect(janelaPadrao('dia', tarde).ate).toBe('2026-10-16');
  });
});

describe('rotuloPeriodo', () => {
  it('formata por grão', () => {
    expect(rotuloPeriodo('2026-10-16', 'dia')).toBe('16 out');
    expect(rotuloPeriodo('2026-10-12', 'semana')).toBe('sem. 12 out');
    expect(rotuloPeriodo('2026-10-01', 'mes')).toBe('out 2026');
    expect(rotuloPeriodo('2026-01-01', 'ano')).toBe('2026');
  });
});

describe('juntarSeries', () => {
  it('alinha por período e completa com 0', () => {
    expect(
      juntarSeries(
        [{ periodo: '2026-10-01', valor: 3 }, { periodo: '2026-10-02', valor: 1 }],
        [{ periodo: '2026-10-02', valor: 5 }, { periodo: '2026-10-03', valor: 2 }],
      ),
    ).toEqual([
      { periodo: '2026-10-01', cadastros: 3, ativos: 0 },
      { periodo: '2026-10-02', cadastros: 1, ativos: 5 },
      { periodo: '2026-10-03', cadastros: 0, ativos: 2 },
    ]);
  });
});

describe('fatiasPizza', () => {
  const linhas = [
    { dimensao: 'tipo', valor: 'ideia', total: 4 },
    { dimensao: 'tipo', valor: 'bug', total: 7 },
    { dimensao: 'status', valor: 'resolvido', total: 2 },
    { dimensao: 'status', valor: 'novo', total: 5 },
    { dimensao: 'status', valor: 'em andamento', total: 0 },
  ];
  it('traduz e ordena', () => {
    expect(fatiasPizza(linhas, 'tipo')).toEqual([{ nome: 'Bug', valor: 7 }, { nome: 'Ideia', valor: 4 }]);
  });
  it('tira zeros e segue a ordem fixa', () => {
    expect(fatiasPizza(linhas, 'status')).toEqual([{ nome: 'Novo', valor: 5 }, { nome: 'Resolvido', valor: 2 }]);
  });
});

describe('isGrao', () => {
  it('valida', () => {
    expect(isGrao('mes')).toBe(true);
    expect(isGrao('hora')).toBe(false);
    expect(isGrao(undefined)).toBe(false);
  });
});

describe('diasCompletos', () => {
  it('preenche os dias sem dado com zero, atravessando o mês', () => {
    const r = diasCompletos([{ periodo: '2026-03-01T00:00:00', valor: 4 }], '2026-03-02', 4);
    expect(r).toEqual([
      { periodo: '2026-02-27', valor: 0 },
      { periodo: '2026-02-28', valor: 0 },
      { periodo: '2026-03-01', valor: 4 },
      { periodo: '2026-03-02', valor: 0 },
    ]);
  });
});
