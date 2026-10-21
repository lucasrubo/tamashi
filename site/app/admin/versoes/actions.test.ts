import { beforeEach, describe, expect, it, vi } from 'vitest';

const { requireAdmin, adminRpc } = vi.hoisted(() => ({ requireAdmin: vi.fn(), adminRpc: vi.fn() }));
vi.mock('@/lib/admin/guard', () => ({ requireAdmin, adminRpc }));
vi.mock('next/cache', () => ({ revalidatePath: vi.fn() }));

const { prepararEnvio, adicionarMidia, editarMidia, moverMidia, removerMidia } = await import('./actions');
const UUID = '0b6f2c1e-6a1b-4f7e-9c1d-2a3b4c5d6e7f';

// Cliente falso: só o que as ações usam (releases por id e o bucket).
function cliente({ release = true } = {}) {
  const bucket = {
    createSignedUploadUrl: vi.fn(async (path: string) => ({
      data: { signedUrl: `https://x.supabase.co/storage/v1/object/upload/sign/release-media/${path}?token=t`, path, token: 't' },
      error: null,
    })),
    remove: vi.fn(async () => ({ data: [], error: null })),
  };
  const query = { select: () => query, eq: () => query, maybeSingle: async () => ({ data: release ? { id: 7 } : null, error: null }) };
  return { bucket, from: () => query, storage: { from: vi.fn(() => bucket) } };
}

beforeEach(() => {
  requireAdmin.mockReset();
  adminRpc.mockReset();
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

describe('prepararEnvio', () => {
  it('quem não é admin não chega ao Storage', async () => {
    requireAdmin.mockRejectedValue(new Error('NEXT_HTTP_ERROR_FALLBACK;404'));
    await expect(prepararEnvio(7, 'image/png', 10)).rejects.toThrow();
  });

  it('tipo, tamanho ou release inválidos não pedem link', async () => {
    const c = cliente({ release: false });
    requireAdmin.mockResolvedValue(c);
    expect(await prepararEnvio(7, 'text/html', 10)).toEqual({ ok: false, message: 'Use PNG, JPG, WebP, GIF, MP4 ou WebM.' });
    expect(await prepararEnvio(7, 'video/mp4', 60 * 1024 * 1024)).toEqual({ ok: false, message: 'O arquivo pode ter até 50 MB.' });
    expect(await prepararEnvio(-1, 'image/png', 10)).toEqual({ ok: false, message: 'Não encontrado.' });
    expect(await prepararEnvio(7, 'image/png', 10)).toEqual({ ok: false, message: 'Não encontrado.' });
    expect(c.bucket.createSignedUploadUrl).not.toHaveBeenCalled();
  });

  it('devolve o link assinado num caminho novo da release', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    const r = await prepararEnvio(7, 'video/mp4', 10);
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.caminho).toMatch(/^7\/[0-9a-f-]{36}\.mp4$/);
    expect(r.url).toContain(r.caminho);
    expect(r.chave).toBe('sb_publishable_x');
    expect(c.storage.from).toHaveBeenCalledWith('release-media');
  });
});

describe('adicionarMidia', () => {
  it('caminho de outra release, legenda longa ou item torto não vão ao banco', async () => {
    requireAdmin.mockResolvedValue(cliente());
    expect((await adicionarMidia(7, `8/${UUID}.png`, '', null)).message).toBe('Arquivo inválido.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, 'a'.repeat(281), null)).message).toBe('A legenda pode ter até 280 caracteres.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', 0)).message).toBe('Esse item não existe nas notas.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('salva com a legenda sem espaços nas pontas', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValue('ok');
    expect(await adicionarMidia(7, `7/${UUID}.png`, '  Ilha  ', 2)).toEqual({ ok: true, message: 'Salvo.' });
    expect(adminRpc).toHaveBeenCalledWith(c, 'admin_release_midia_adicionar', {
      p_release: 7, p_caminho: `7/${UUID}.png`, p_legenda: 'Ilha', p_item: 2,
    });
    expect(c.bucket.remove).not.toHaveBeenCalled();
  });

  it('banco recusou ou caiu: o arquivo sai do bucket', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValueOnce('sem_arquivo').mockRejectedValueOnce(new Error('x'));
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).message).toBe('O arquivo não chegou ao Storage.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).message).toBe('Não deu para salvar agora.');
    expect(c.bucket.remove).toHaveBeenCalledTimes(2);
    expect(c.bucket.remove).toHaveBeenCalledWith([`7/${UUID}.png`]);
  });
});

describe('editar, mover e remover', () => {
  it('validam antes do banco', async () => {
    requireAdmin.mockResolvedValue(cliente());
    expect((await editarMidia(0, '', null)).message).toBe('Não encontrado.');
    expect((await moverMidia(1, 2)).message).toBe('Não deu para mover.');
    expect((await removerMidia(1.5)).message).toBe('Não encontrado.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('chamam as funções certas', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValue('ok');
    expect((await editarMidia(3, ' x ', null)).ok).toBe(true);
    expect(adminRpc).toHaveBeenCalledWith(c, 'admin_release_midia_editar', { p_id: 3, p_legenda: 'x', p_item: null });
    expect((await moverMidia(3, -1)).ok).toBe(true);
    expect(adminRpc).toHaveBeenCalledWith(c, 'admin_release_midia_mover', { p_id: 3, p_direcao: -1 });
  });

  it('remover apaga o arquivo que o banco devolveu', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValueOnce(`7/${UUID}.mp4`).mockResolvedValueOnce('');
    expect(await removerMidia(3)).toEqual({ ok: true, message: 'Removido.' });
    expect(c.bucket.remove).toHaveBeenCalledWith([`7/${UUID}.mp4`]);
    expect((await removerMidia(3)).message).toBe('Não encontrado.');
    expect(c.bucket.remove).toHaveBeenCalledTimes(1);
  });
});
