import { describe, it, expect } from 'vitest';
import { isInviteCode, inviteUrl } from './invite';

describe('convite', () => {
  it('reconhece o formato', () => {
    expect(isInviteCode('AbCdEfGh23')).toBe(true);
    expect(isInviteCode('AbCdEfGh2')).toBe(false);
    expect(isInviteCode('AbCdEfGh0O')).toBe(false); // 0 e O ficam de fora
    expect(isInviteCode('abc/../x12')).toBe(false);
  });
  it('monta o link sem barra dupla', () => {
    expect(inviteUrl('https://tamashi.app/', 'AbCdEfGh23')).toBe('https://tamashi.app/convite/AbCdEfGh23');
  });
});
