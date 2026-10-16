// Os status de um feedback (o check da tabela) e como aparecem no painel.
export const STATUS_FEEDBACK = ['novo', 'lido', 'em andamento', 'resolvido', 'rejeitado'] as const;
export type StatusFeedback = (typeof STATUS_FEEDBACK)[number];

export const NOME_STATUS: Record<StatusFeedback, string> = {
  novo: 'Novo',
  lido: 'Lido',
  'em andamento': 'Em andamento',
  resolvido: 'Resolvido',
  rejeitado: 'Rejeitado',
};

export function isStatusFeedback(s: unknown): s is StatusFeedback {
  return typeof s === 'string' && (STATUS_FEEDBACK as readonly string[]).includes(s);
}
