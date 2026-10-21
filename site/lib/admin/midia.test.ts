import { describe, expect, it } from 'vitest';
import { caminhoValido, itemValido, midiaCaminho, midiaErro } from './midia';

const UUID = '0b6f2c1e-6a1b-4f7e-9c1d-2a3b4c5d6e7f';

describe('midiaErro', () => {
  it('aceita os tipos do bucket até 50 MB', () => {
    expect(midiaErro({ type: 'image/png', size: 1 })).toBeNull();
    expect(midiaErro({ type: 'video/mp4', size: 50 * 1024 * 1024 })).toBeNull();
  });
  it('recusa vazio, tipo estranho e arquivo grande', () => {
    expect(midiaErro({ type: 'image/png', size: 0 })).toBe('Escolha um arquivo.');
    expect(midiaErro({ type: 'application/x-msdownload', size: 10 })).toBe('Use PNG, JPG, WebP, GIF, MP4 ou WebM.');
    expect(midiaErro({ type: 'toString', size: 10 })).toBe('Use PNG, JPG, WebP, GIF, MP4 ou WebM.');
    expect(midiaErro({ type: 'video/webm', size: 50 * 1024 * 1024 + 1 })).toBe('O arquivo pode ter até 50 MB.');
  });
});

describe('midiaCaminho / caminhoValido', () => {
  it('pasta da release, uuid e extensão do tipo', () => {
    expect(midiaCaminho(7, 'image/jpeg', UUID)).toBe(`7/${UUID}.jpg`);
    expect(midiaCaminho(7, 'video/webm', UUID)).toBe(`7/${UUID}.webm`);
  });
  it('só aceita caminho da própria release', () => {
    expect(caminhoValido(7, `7/${UUID}.mp4`)).toBe(true);
    expect(caminhoValido(7, `70/${UUID}.mp4`)).toBe(false);
    expect(caminhoValido(70, `7/${UUID}.mp4`)).toBe(false);
    expect(caminhoValido(7, `7/${UUID}.exe`)).toBe(false);
    expect(caminhoValido(7, `7/../${UUID}.png`)).toBe(false);
    expect(caminhoValido(7, 7)).toBe(false);
  });
});

describe('itemValido', () => {
  it('null ou de 1 até o total de notas', () => {
    expect(itemValido(null, 3)).toBe(true);
    expect(itemValido(3, 3)).toBe(true);
    expect(itemValido(4, 3)).toBe(false);
    expect(itemValido(0, 3)).toBe(false);
    expect(itemValido(1.5, 3)).toBe(false);
    expect(itemValido('1', 3)).toBe(false);
  });
});
