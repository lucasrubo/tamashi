import { describe, it, expect } from 'vitest';
import { avatarError, avatarPath } from './avatar';

describe('foto', () => {
  it('aceita png, jpeg e webp até 2 MB', () => {
    expect(avatarError({ type: 'image/png', size: 2097152 })).toBeNull();
    expect(avatarError({ type: 'image/webp', size: 10 })).toBeNull();
  });
  it('recusa outro tipo, vazio ou grande', () => {
    expect(avatarError({ type: 'image/gif', size: 10 })).toBe('Use PNG, JPG ou WebP.');
    expect(avatarError({ type: 'constructor', size: 10 })).toBe('Use PNG, JPG ou WebP.');
    expect(avatarError({ type: 'image/png', size: 0 })).toBe('Escolha uma imagem.');
    expect(avatarError({ type: 'image/png', size: 2097153 })).toBe('A foto pode ter até 2 MB.');
  });
  it('caminho na pasta do usuário', () => {
    expect(avatarPath('u-1', 'image/jpeg', 123)).toBe('u-1/123.jpg');
  });
});
