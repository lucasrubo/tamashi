-- Backlog do painel admin: a lista do que fazer. Um item nasce à mão ou de um
-- feedback (feedback_id); virar item põe o feedback em andamento, e o item
-- feito (com a versão) resolve o feedback junto. Só funções security definer
-- leem e escrevem: RLS ligado e sem políticas de propósito.
create table public.backlog (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  titulo text not null check (char_length(btrim(titulo)) between 1 and 200),
  notas text not null default '' check (char_length(notas) <= 4000),
  tipo text not null default 'tarefa' check (tipo in ('bug', 'ideia', 'tarefa')),
  status text not null default 'a fazer' check (status in ('a fazer', 'fazendo', 'feito', 'descartado')),
  versao text not null default '',
  feedback_id bigint unique references public.feedback (id) on delete set null
);

alter table public.backlog enable row level security;
revoke all on public.backlog from anon, authenticated;

-- Itens, abertos primeiro (fazendo, a fazer) e mais novos primeiro. p_status:
-- abertos (a fazer, fazendo) | todos | um status. Traz a mensagem do feedback
-- de origem, quando tem.
create function public.admin_backlog_lista(p_status text)
  returns table (
    id bigint,
    created_at timestamptz,
    titulo text,
    notas text,
    tipo text,
    status text,
    versao text,
    feedback_id bigint,
    feedback_message text
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.admin_exigir();

  if p_status is null or p_status not in ('abertos', 'todos', 'a fazer', 'fazendo', 'feito', 'descartado') then
    raise exception 'filtro inválido: %', p_status using errcode = '22023';
  end if;

  return query
  select b.id, b.created_at, b.titulo, b.notas, b.tipo, b.status, b.versao, b.feedback_id, f.message
  from public.backlog b
  left join public.feedback f on f.id = b.feedback_id
  where p_status = 'todos'
     or (p_status = 'abertos' and b.status in ('a fazer', 'fazendo'))
     or b.status = p_status
  order by array_position(array['fazendo', 'a fazer', 'feito', 'descartado'], b.status),
           b.created_at desc, b.id desc
  limit 500;
end;
$$;

revoke execute on function public.admin_backlog_lista(text) from public, anon;
grant execute on function public.admin_backlog_lista(text) to authenticated;

-- Cria um item. p_feedback (opcional) é o feedback de origem: cada feedback
-- vira no máximo um item, e um feedback novo ou lido passa a em andamento.
-- Devolve ok | titulo_invalido | tipo_invalido | feedback_inexistente | ja_no_backlog.
create function public.admin_backlog_criar(p_titulo text, p_notas text, p_tipo text, p_feedback bigint)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_titulo text := btrim(coalesce(p_titulo, ''));
  v_notas text := btrim(coalesce(p_notas, ''));
  v_id bigint;
begin
  perform public.admin_exigir();

  if char_length(v_titulo) not between 1 and 200 or char_length(v_notas) > 4000 then
    return 'titulo_invalido';
  end if;
  if p_tipo is null or p_tipo not in ('bug', 'ideia', 'tarefa') then
    return 'tipo_invalido';
  end if;
  if p_feedback is not null then
    perform 1 from public.feedback f where f.id = p_feedback for update;
    if not found then
      return 'feedback_inexistente';
    end if;
    if exists (select 1 from public.backlog b where b.feedback_id = p_feedback) then
      return 'ja_no_backlog';
    end if;
    update public.feedback f set status = 'em andamento'
     where f.id = p_feedback and f.status in ('novo', 'lido');
  end if;

  insert into public.backlog (titulo, notas, tipo, feedback_id)
  values (v_titulo, v_notas, p_tipo, p_feedback)
  returning id into v_id;
  insert into public.admin_log (admin, acao, detalhes)
  values (auth.uid(), 'backlog', jsonb_build_object('id', v_id, 'criado', true, 'feedback', p_feedback));
  return 'ok';
end;
$$;

revoke execute on function public.admin_backlog_criar(text, text, text, bigint) from public, anon;
grant execute on function public.admin_backlog_criar(text, text, text, bigint) to authenticated;

-- Troca o status de um item. p_versao (só com feito; vazio = sem versão) é uma
-- das releases publicadas. Feito resolve o feedback de origem com a mesma
-- versão. Devolve ok | inexistente | status_invalido | versao_invalida.
create function public.admin_backlog_status(p_id bigint, p_status text, p_versao text)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_versao text := btrim(coalesce(p_versao, ''));
  v_antes text;
  v_feedback bigint;
begin
  perform public.admin_exigir();

  if p_status is null or p_status not in ('a fazer', 'fazendo', 'feito', 'descartado') then
    return 'status_invalido';
  end if;
  if p_status <> 'feito' then
    v_versao := '';
  elsif v_versao <> '' and not exists (select 1 from public.releases r where r.version = v_versao) then
    return 'versao_invalida';
  end if;

  select b.status, b.feedback_id into v_antes, v_feedback from public.backlog b where b.id = p_id for update;
  if not found then
    return 'inexistente';
  end if;

  update public.backlog b set status = p_status, versao = v_versao where b.id = p_id;
  if p_status = 'feito' and v_feedback is not null then
    update public.feedback f set status = 'resolvido', fixed_in = v_versao where f.id = v_feedback;
  end if;
  insert into public.admin_log (admin, acao, detalhes)
  values (auth.uid(), 'backlog',
          jsonb_build_object('id', p_id, 'de', v_antes, 'para', p_status, 'versao', v_versao));
  return 'ok';
end;
$$;

revoke execute on function public.admin_backlog_status(bigint, text, text) from public, anon;
grant execute on function public.admin_backlog_status(bigint, text, text) to authenticated;
