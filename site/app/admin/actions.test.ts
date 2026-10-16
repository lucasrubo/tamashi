import { beforeEach, describe, expect, it, vi } from 'vitest';

const { requireAdmin, adminRpc } = vi.hoisted(() => ({ requireAdmin: vi.fn(), adminRpc: vi.fn() }));
vi.mock('@/lib/admin/guard', () => ({ requireAdmin, adminRpc }));
vi.mock('next/cache', () => ({ revalidatePath: vi.fn() }));

const { liberarUsuario } = await import('./actions');
const ID = '0b6f2c1e-6a1b-4f7e-9c1d-2a3b4c5d6e7f';

describe('liberarUsuario', () => {
  beforeEach(() => {
    requireAdmin.mockReset();
    adminRpc.mockReset();
  });

  it('quem não é admin não chega a chamar admin_liberar', async () => {
    requireAdmin.mockRejectedValue(new Error('NEXT_HTTP_ERROR_FALLBACK;404'));
    await expect(liberarUsuario(ID)).rejects.toThrow();
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('id que não é UUID não vai ao banco', async () => {
    requireAdmin.mockResolvedValue({});
    expect(await liberarUsuario("x' or 1=1")).toEqual({ ok: false, message: 'Usuário não encontrado.' });
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('traduz as respostas do banco', async () => {
    requireAdmin.mockResolvedValue({});
    adminRpc.mockResolvedValueOnce('ok').mockResolvedValueOnce('ja_liberado').mockResolvedValueOnce('inexistente').mockRejectedValueOnce(new Error('x'));
    expect((await liberarUsuario(ID)).message).toBe('Liberado.');
    expect((await liberarUsuario(ID)).message).toBe('Já estava liberado.');
    expect((await liberarUsuario(ID)).message).toBe('Usuário não encontrado.');
    expect((await liberarUsuario(ID)).message).toBe('Não deu para liberar agora.');
    expect(adminRpc).toHaveBeenCalledWith({}, 'admin_liberar', { p_user: ID });
  });
});
