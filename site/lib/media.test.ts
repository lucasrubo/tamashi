import { describe, it, expect } from 'vitest';
import { MEDIA, mediaFor, type TakeId } from './media';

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
  it('tem os 10 takes do roteiro', () => {
    expect(Object.keys(MEDIA)).toHaveLength(10);
  });
});
