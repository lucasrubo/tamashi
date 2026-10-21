import { beforeEach, describe, expect, it, vi } from 'vitest';

const { requireAdmin, adminRpc } = vi.hoisted(() => ({ requireAdmin: vi.fn(), adminRpc: vi.fn() }));
vi.mock('@/lib/admin/guard', () => ({ requireAdmin, adminRpc }));
vi.mock('next/cache', () => ({ revalidatePath: vi.fn() }));

const { prepararEnvio, adicionarMidia, descartarEnvio, limparSoltos, editarMidia, moverMidia, removerMidia } = await import('./actions');
const UUID = '0b6f2c1e-6a1b-4f7e-9c1d-2a3b4c5d6e7f';
const UUID2 = '1b6f2c1e-6a1b-4f7e-9c1d-2a3b4c5d6e7f';
const VELHO = '2026-01-01T00:00:00Z';

type Opcoes = {
  release?: boolean;           // a release 7 existe
  notas?: string;              // notas da release
  linha?: boolean | 'erro';    // a linha de release_media pelo path existe
  linhas?: { path: string }[]; // linhas da release, para limparSoltos
  arquivos?: { id: string | null; name: string; created_at: string }[];
  removeFalha?: boolean;
};

// Cliente falso: só o que as ações usam (consultas por tabela e o bucket).
function cliente(o: Opcoes = {}) {
  const { release = true, notas = 'a\nb\nc', linha = false, linhas = [], arquivos = [], removeFalha = false } = o;
  const bucket = {
    createSignedUploadUrl: vi.fn(async (path: string) => ({
      data: { signedUrl: `https://x.supabase.co/storage/v1/object/upload/sign/release-media/${path}?token=t`, path, token: 't' },
      error: null,
    })),
    remove: vi.fn(async () => (removeFalha ? { data: null, error: new Error('x') } : { data: [], error: null })),
    list: vi.fn(async () => ({ data: arquivos, error: null })),
  };
  const from = vi.fn((tabela: string) => {
    let campos = '';
    const q = {
      select: (c: string) => { campos = c; return q; },
      eq: () => q,
      maybeSingle: async () => {
        if (tabela === 'releases') return { data: release ? { id: 7, notes: notas } : null, error: null };
        if (campos === 'releases(notes)') return { data: release ? { releases: { notes: notas } } : null, error: null };
        if (linha === 'erro') return { data: null, error: new Error('x') };
        return { data: linha ? { id: 1 } : null, error: null };
      },
      then: (ok: (v: unknown) => void) => ok({ data: linhas, error: null }),
    };
    return q;
  });
  return { bucket, from, storage: { from: vi.fn(() => bucket) } };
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
  it('caminho de outra release, legenda longa ou item fora das notas não vão ao banco', async () => {
    requireAdmin.mockResolvedValue(cliente({ notas: 'a\nb' }));
    expect((await adicionarMidia(7, `8/${UUID}.png`, '', null)).message).toBe('Arquivo inválido.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, 'a'.repeat(281), null)).message).toBe('A legenda pode ter até 280 caracteres.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', 0)).message).toBe('Esse item não existe nas notas.');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', 3)).message).toBe('Esse item não existe nas notas.');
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

  it('recusa do banco tira o arquivo do bucket', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValue('sem_arquivo');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).message).toBe('O arquivo não chegou ao Storage.');
    expect(c.bucket.remove).toHaveBeenCalledWith([`7/${UUID}.png`]);
  });

  it('recusa com o arquivo preso no Storage avisa', async () => {
    requireAdmin.mockResolvedValue(cliente({ removeFalha: true }));
    adminRpc.mockResolvedValue('inexistente');
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).message).toMatch(/ficou no Storage/);
  });

  it('erro sem resposta: se a linha foi gravada, deu certo e o arquivo fica', async () => {
    const c = cliente({ linha: true });
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockRejectedValue(new Error('timeout'));
    expect(await adicionarMidia(7, `7/${UUID}.png`, '', null)).toEqual({ ok: true, message: 'Salvo.' });
    expect(c.bucket.remove).not.toHaveBeenCalled();
  });

  it('erro sem resposta e sem linha: tira o arquivo', async () => {
    const c = cliente({ linha: false });
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockRejectedValue(new Error('timeout'));
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).message).toBe('Não deu para salvar agora.');
    expect(c.bucket.remove).toHaveBeenCalledWith([`7/${UUID}.png`]);
  });

  it('erro sem resposta e sem como conferir: não apaga nada', async () => {
    const c = cliente({ linha: 'erro' });
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockRejectedValue(new Error('timeout'));
    expect((await adicionarMidia(7, `7/${UUID}.png`, '', null)).ok).toBe(false);
    expect(c.bucket.remove).not.toHaveBeenCalled();
  });
});

describe('descartarEnvio e limparSoltos', () => {
  it('descartar só apaga arquivo sem linha', async () => {
    const usado = cliente({ linha: true });
    requireAdmin.mockResolvedValue(usado);
    expect((await descartarEnvio(7, `7/${UUID}.png`)).ok).toBe(true);
    expect(usado.bucket.remove).not.toHaveBeenCalled();

    const solto = cliente({ linha: false });
    requireAdmin.mockResolvedValue(solto);
    expect(await descartarEnvio(7, `7/${UUID}.png`)).toEqual({ ok: true, message: 'Descartado.' });
    expect(solto.bucket.remove).toHaveBeenCalledWith([`7/${UUID}.png`]);
    expect((await descartarEnvio(7, `8/${UUID}.png`)).message).toBe('Arquivo inválido.');
  });

  it('limpar apaga só os antigos sem linha', async () => {
    const c = cliente({
      linhas: [{ path: `7/${UUID}.png` }],
      arquivos: [
        { id: 'a', name: `${UUID}.png`, created_at: VELHO },
        { id: 'b', name: `${UUID2}.mp4`, created_at: VELHO },
        { id: 'c', name: `${UUID2}.png`, created_at: new Date().toISOString() },
      ],
    });
    requireAdmin.mockResolvedValue(c);
    expect(await limparSoltos(7)).toEqual({ ok: true, message: '1 arquivo solto apagado.' });
    expect(c.bucket.list).toHaveBeenCalledWith('7', { limit: 1000 });
    expect(c.bucket.remove).toHaveBeenCalledWith([`7/${UUID2}.mp4`]);
  });

  it('limpar sem soltos não apaga nada', async () => {
    const c = cliente({ arquivos: [] });
    requireAdmin.mockResolvedValue(c);
    expect((await limparSoltos(7)).message).toBe('Nenhum arquivo solto.');
    expect(c.bucket.remove).not.toHaveBeenCalled();
  });
});

describe('editar, mover e remover', () => {
  it('validam antes do banco', async () => {
    requireAdmin.mockResolvedValue(cliente({ notas: 'a' }));
    expect((await editarMidia(0, '', null)).message).toBe('Não encontrado.');
    expect((await editarMidia(3, '', 2)).message).toBe('Esse item não existe nas notas.');
    expect((await moverMidia(1, 2)).message).toBe('Não deu para mover.');
    expect((await removerMidia(1.5)).message).toBe('Não encontrado.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('chamam as funções certas', async () => {
    const c = cliente();
    requireAdmin.mockResolvedValue(c);
    adminRpc.mockResolvedValue('ok');
    expect((await editarMidia(3, ' x ', 3)).ok).toBe(true);
    expect(adminRpc).toHaveBeenCalledWith(c, 'admin_release_midia_editar', { p_id: 3, p_legenda: 'x', p_item: 3 });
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

  it('remover avisa quando o arquivo não sai do Storage', async () => {
    requireAdmin.mockResolvedValue(cliente({ removeFalha: true }));
    adminRpc.mockResolvedValue(`7/${UUID}.mp4`);
    const r = await removerMidia(3);
    expect(r.ok).toBe(false);
    expect(r.message).toMatch(/ficou no Storage/);
  });
});
