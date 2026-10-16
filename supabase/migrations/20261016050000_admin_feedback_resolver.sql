-- Feedback no painel admin: a lista (filtrada por status), as versões
-- publicadas para escolher, e trocar o status de um feedback (com a versão em
-- que entrou, quando resolvido) registrando em admin_log. Toda função começa
-- por admin_exigir() (quem não é admin leva 42501).

-- Feedbacks, mais novos primeiro. p_status: abertos (novo, lido, em
-- andamento) | todos | um status. p_limite 1..100, p_offset >= 0.
-- total = quantos passam no filtro.
create function public.admin_feedback_lista(p_status text, p_limite int, p_offset int)
  returns table (
    id bigint,
    created_at timestamptz,
    kind text,
    message text,
    app_version text,
    os_version text,
    status text,
    status_at timestamptz,
    fixed_in text,
    public boolean,
    total bigint
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_limite int := least(greatest(coalesce(p_limite, 50), 1), 100);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
begin
  perform public.admin_exigir();

  if p_status is null or p_status not in ('abertos', 'todos', 'novo', 'lido', 'em andamento', 'resolvido', 'rejeitado') then
    raise exception 'filtro inválido: %', p_status using errcode = '22023';
  end if;

  return query
  select f.id, f.created_at, f.kind, f.message, f.app_version, f.os_version,
         f.status, f.status_at, f.fixed_in, f.public,
         count(*) over ()
  from public.feedback f
  where p_status = 'todos'
     or (p_status = 'abertos' and f.status in ('novo', 'lido', 'em andamento'))
     or f.status = p_status
  order by f.created_at desc, f.id desc
  limit v_limite offset v_offset;
end;
$$;

revoke execute on function public.admin_feedback_lista(text, int, int) from public, anon;
grant execute on function public.admin_feedback_lista(text, int, int) to authenticated;

-- As versões publicadas, mais novas primeiro (para o "entrou em").
create function public.admin_feedback_versoes()
  returns table (version text, published_at timestamptz)
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.admin_exigir();

  return query
  select r.version, r.published_at
  from public.releases r
  order by r.published_at desc, r.version desc;
end;
$$;

revoke execute on function public.admin_feedback_versoes() from public, anon;
grant execute on function public.admin_feedback_versoes() to authenticated;

-- Troca o status de um feedback. p_versao (só com resolvido; vazio = sem
-- versão) é uma das releases publicadas. Fora de resolvido, fixed_in fica
-- vazio. Devolve ok | inexistente | status_invalido | versao_invalida.
create function public.admin_feedback_status(p_id bigint, p_status text, p_versao text)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_versao text := btrim(coalesce(p_versao, ''));
  v_antes text;
begin
  perform public.admin_exigir();

  if p_status is null or p_status not in ('novo', 'lido', 'em andamento', 'resolvido', 'rejeitado') then
    return 'status_invalido';
  end if;
  if p_status <> 'resolvido' then
    v_versao := '';
  elsif v_versao <> '' and not exists (select 1 from public.releases r where r.version = v_versao) then
    return 'versao_invalida';
  end if;

  select f.status into v_antes from public.feedback f where f.id = p_id for update;
  if not found then
    return 'inexistente';
  end if;

  update public.feedback f set status = p_status, fixed_in = v_versao where f.id = p_id;
  insert into public.admin_log (admin, acao, detalhes)
  values (auth.uid(), 'feedback',
          jsonb_build_object('id', p_id, 'de', v_antes, 'para', p_status, 'versao', v_versao));
  return 'ok';
end;
$$;

revoke execute on function public.admin_feedback_status(bigint, text, text) from public, anon;
grant execute on function public.admin_feedback_status(bigint, text, text) to authenticated;
