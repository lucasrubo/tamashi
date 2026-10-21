// Os status e tipos de um item do backlog (os checks da tabela) e como aparecem no painel.
export const STATUS_BACKLOG = ['a fazer', 'fazendo', 'feito', 'descartado'] as const;
export type StatusBacklog = (typeof STATUS_BACKLOG)[number];

export const NOME_STATUS_BACKLOG: Record<StatusBacklog, string> = {
  'a fazer': 'A fazer',
  fazendo: 'Fazendo',
  feito: 'Feito',
  descartado: 'Descartado',
};

export const TIPOS_BACKLOG = ['bug', 'ideia', 'tarefa'] as const;
export type TipoBacklog = (typeof TIPOS_BACKLOG)[number];

export const NOME_TIPO_BACKLOG: Record<TipoBacklog, string> = { bug: 'Bug', ideia: 'Ideia', tarefa: 'Tarefa' };

export function isStatusBacklog(s: unknown): s is StatusBacklog {
  return typeof s === 'string' && (STATUS_BACKLOG as readonly string[]).includes(s);
}

export function isTipoBacklog(s: unknown): s is TipoBacklog {
  return typeof s === 'string' && (TIPOS_BACKLOG as readonly string[]).includes(s);
}

// Título sugerido a partir da mensagem de um feedback: a primeira linha, até 120 caracteres.
export function tituloDoFeedback(message: string): string {
  const linha = message.trim().split(/\r?\n/)[0].trim();
  return linha.length > 120 ? `${linha.slice(0, 119).trimEnd()}…` : linha;
}
