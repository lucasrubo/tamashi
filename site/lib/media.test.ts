import { describe, it, expect } from 'vitest';
import { MEDIA, mediaFor, type TakeId } from './media';
import takes from '../media-src/takes.json';

describe('mediaFor', () => {
  it('take pronto → caminhos webm/mp4/poster', () => {
    (MEDIA as Record<TakeId, { ready: boolean; alt: string }>).hero.ready = true;
    expect(mediaFor('hero')).toEqual({
      webm: '/media/hero.webm', mp4: '/media/hero.mp4', poster: '/media/hero.jpg', alt: MEDIA.hero.alt,
    });
  });
  it('take ainda não gravado → null (página usa a animação)', () => {
    (MEDIA as Record<TakeId, { ready: boolean; alt: string }>).alt.ready = false;
    expect(mediaFor('alt')).toBeNull();
  });
  it('todo take pronto tem um corte em takes.json', () => {
    const cortes = new Set(takes.map((t) => t.id));
    const prontos = (Object.keys(MEDIA) as TakeId[]).filter((id) => MEDIA[id].ready);
    expect(prontos.filter((id) => !cortes.has(id))).toEqual([]);
  });
});
