import { beforeEach, describe, expect, it, vi } from 'vitest';

const { requireAdmin, adminRpc } = vi.hoisted(() => ({ requireAdmin: vi.fn(), adminRpc: vi.fn() }));
vi.mock('@/lib/admin/guard', () => ({ requireAdmin, adminRpc }));
vi.mock('next/cache', () => ({ revalidatePath: vi.fn() }));

const { liberarUsuario, brindeUsuario, atualizarFeedback, criarBacklog, atualizarBacklog } = await import('./actions');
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

describe('brindeUsuario', () => {
  beforeEach(() => {
    requireAdmin.mockReset();
    adminRpc.mockReset();
  });

  it('quem não é admin não chega a chamar admin_brinde', async () => {
    requireAdmin.mockRejectedValue(new Error('NEXT_HTTP_ERROR_FALLBACK;404'));
    await expect(brindeUsuario(ID, true)).rejects.toThrow();
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('id que não é UUID não vai ao banco', async () => {
    requireAdmin.mockResolvedValue({});
    expect((await brindeUsuario('x', false)).message).toBe('Usuário não encontrado.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('traduz as respostas do banco', async () => {
    requireAdmin.mockResolvedValue({});
    adminRpc.mockResolvedValueOnce('ok').mockResolvedValueOnce('ok').mockResolvedValueOnce('ja_estava').mockResolvedValueOnce('inexistente').mockRejectedValueOnce(new Error('x'));
    expect((await brindeUsuario(ID, true)).message).toBe('Brinde dado.');
    expect((await brindeUsuario(ID, false)).message).toBe('Brinde revogado.');
    expect((await brindeUsuario(ID, true)).message).toBe('Já tinha brinde.');
    expect((await brindeUsuario(ID, true)).message).toBe('Usuário não encontrado.');
    expect((await brindeUsuario(ID, true)).message).toBe('Não deu para salvar agora.');
    expect(adminRpc).toHaveBeenCalledWith({}, 'admin_brinde', { p_user: ID, p_dar: true });
  });
});

describe('atualizarFeedback', () => {
  beforeEach(() => {
    requireAdmin.mockReset();
    adminRpc.mockReset();
  });

  it('quem não é admin não chega a chamar admin_feedback_status', async () => {
    requireAdmin.mockRejectedValue(new Error('NEXT_HTTP_ERROR_FALLBACK;404'));
    await expect(atualizarFeedback(1, 'resolvido', '0.1.18')).rejects.toThrow();
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('id ou status inválidos não vão ao banco', async () => {
    requireAdmin.mockResolvedValue({});
    expect((await atualizarFeedback(-1, 'lido', '')).message).toBe('Feedback não encontrado.');
    expect((await atualizarFeedback(1.5, 'lido', '')).message).toBe('Feedback não encontrado.');
    expect((await atualizarFeedback(1, 'apagado', '')).message).toBe('Status inválido.');
    expect((await atualizarFeedback(1, 'resolvido', 'x'.repeat(33))).message).toBe('Essa versão não foi publicada.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('a versão só vai junto com resolvido', async () => {
    requireAdmin.mockResolvedValue({});
    adminRpc.mockResolvedValue('ok');
    expect(await atualizarFeedback(7, 'resolvido', ' 0.1.18 ')).toEqual({ ok: true, message: 'Salvo.' });
    expect(adminRpc).toHaveBeenLastCalledWith({}, 'admin_feedback_status', { p_id: 7, p_status: 'resolvido', p_versao: '0.1.18' });
    await atualizarFeedback(7, 'lido', '0.1.18');
    expect(adminRpc).toHaveBeenLastCalledWith({}, 'admin_feedback_status', { p_id: 7, p_status: 'lido', p_versao: '' });
  });

  it('traduz as respostas do banco', async () => {
    requireAdmin.mockResolvedValue({});
    adminRpc.mockResolvedValueOnce('versao_invalida').mockResolvedValueOnce('inexistente').mockRejectedValueOnce(new Error('x'));
    expect((await atualizarFeedback(1, 'resolvido', '9.9.9')).message).toBe('Essa versão não foi publicada.');
    expect((await atualizarFeedback(1, 'lido', '')).message).toBe('Feedback não encontrado.');
    expect((await atualizarFeedback(1, 'lido', '')).message).toBe('Não deu para salvar agora.');
  });
});

describe('backlog', () => {
  beforeEach(() => {
    requireAdmin.mockReset();
    adminRpc.mockReset();
  });

  it('quem não é admin não cria nem muda item', async () => {
    requireAdmin.mockRejectedValue(new Error('NEXT_HTTP_ERROR_FALLBACK;404'));
    await expect(criarBacklog('x', '', 'tarefa', null)).rejects.toThrow();
    await expect(atualizarBacklog(1, 'feito', '')).rejects.toThrow();
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('entrada inválida não vai ao banco', async () => {
    requireAdmin.mockResolvedValue({});
    expect((await criarBacklog('  ', '', 'tarefa', null)).message).toBe('Dê um título de até 200 caracteres.');
    expect((await criarBacklog('x', 'n'.repeat(4001), 'tarefa', null)).message).toBe('As notas passam de 4000 caracteres.');
    expect((await criarBacklog('x', '', 'outro', null)).message).toBe('Tipo inválido.');
    expect((await criarBacklog('x', '', 'bug', 0)).message).toBe('Feedback não encontrado.');
    expect((await atualizarBacklog(1, 'resolvido', '')).message).toBe('Status inválido.');
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('cria do feedback e a versão só vai junto com feito', async () => {
    requireAdmin.mockResolvedValue({});
    adminRpc.mockResolvedValueOnce('ja_no_backlog').mockResolvedValue('ok');
    expect((await criarBacklog('a ilha some', '', 'bug', 7)).message).toBe('Esse feedback já está no backlog.');
    expect(adminRpc).toHaveBeenCalledWith({}, 'admin_backlog_criar', { p_titulo: 'a ilha some', p_notas: '', p_tipo: 'bug', p_feedback: 7 });
    expect((await atualizarBacklog(3, 'fazendo', '0.4.3')).ok).toBe(true);
    expect(adminRpc).toHaveBeenLastCalledWith({}, 'admin_backlog_status', { p_id: 3, p_status: 'fazendo', p_versao: '' });
    await atualizarBacklog(3, 'feito', ' 0.4.3 ');
    expect(adminRpc).toHaveBeenLastCalledWith({}, 'admin_backlog_status', { p_id: 3, p_status: 'feito', p_versao: '0.4.3' });
  });
});
