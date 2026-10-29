import { describe, it, expect } from 'vitest';
import { MEDIA, mediaFor, type TakeId } from './media';
import takes from '../media-src/takes.json';

describe('mediaFor', () => {
  it('take pronto → caminhos webm/mp4/poster', () => {
    (MEDIA as Record<TakeId, { ready: boolean }>).hero.ready = true;
    expect(mediaFor('hero')).toEqual({
      webm: '/media/hero.webm', mp4: '/media/hero.mp4', poster: '/media/hero.jpg', alt: MEDIA.hero.alt.pt,
    });
  });
  it('take com versão por língua → arquivos -en em inglês', () => {
    expect(mediaFor('hero', 'en')).toMatchObject({ webm: '/media/hero-en.webm', mp4: '/media/hero-en.mp4', poster: '/media/hero-en.jpg' });
    expect(mediaFor('pesquisa', 'en')).toMatchObject({ webm: '/media/pesquisa.webm' });
  });
  it('take ainda não gravado → null (página usa a animação)', () => {
    const m = MEDIA as Record<TakeId, { ready: boolean }>;
    m['atalho-alt'].ready = false;
    expect(mediaFor('atalho-alt')).toBeNull();
    m['atalho-alt'].ready = true;
  });
  it('todo take pronto tem um corte em takes.json', () => {
    const cortes = new Set(takes.map((t) => t.id));
    const prontos = (Object.keys(MEDIA) as TakeId[]).filter((id) => MEDIA[id].ready);
    expect(prontos.filter((id) => !cortes.has(id))).toEqual([]);
  });
});
