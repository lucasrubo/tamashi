begin;

-- Backlog: itens à mão e de feedback, status com versão e o feedback acompanhando.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000b1', 'backlog@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000b2', 'backlog-admin@teste.dev', '{}', 'authenticated', 'authenticated', now());
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000b2';
insert into public.releases (version, url, sha256, published_at)
values ('9.1.0', 'https://x/9.1.0.exe', repeat('a', 64), now());
insert into public.feedback (kind, message, status) values ('bug', 'teste backlog origem', 'novo');
select set_config('teste.fb', (select id::text from public.feedback where message = 'teste backlog origem'), true);

-- usuário comum não lê a tabela nem chama as funções
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', true);
do $$ begin
  begin
    perform 1 from public.backlog;
    raise exception 'authenticated leu backlog';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_backlog_criar('x', '', 'tarefa', null);
    raise exception 'admin_backlog_criar deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
end $$;

-- admin cria à mão e de feedback; feedback vai a em andamento e vira um item só
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true);
do $$
declare
  v_fb bigint := current_setting('teste.fb')::bigint;
  v_id bigint;
begin
  if public.admin_backlog_criar('  ', '', 'tarefa', null) <> 'titulo_invalido' then raise exception 'aceitou título vazio'; end if;
  if public.admin_backlog_criar('x', '', 'outro', null) <> 'tipo_invalido' then raise exception 'aceitou tipo inválido'; end if;
  if public.admin_backlog_criar('x', '', 'bug', -1) <> 'feedback_inexistente' then raise exception 'aceitou feedback inexistente'; end if;
  if public.admin_backlog_criar('teste backlog manual', '', 'tarefa', null) <> 'ok' then raise exception 'não criou à mão'; end if;
  if public.admin_backlog_criar(' teste backlog do feedback ', 'nota', 'bug', v_fb) <> 'ok' then raise exception 'não criou do feedback'; end if;
  if public.admin_backlog_criar('de novo', '', 'bug', v_fb) <> 'ja_no_backlog' then raise exception 'feedback virou dois itens'; end if;
  if (select status from public.admin_feedback_lista('todos', 100, 0) where id = v_fb) <> 'em andamento' then
    raise exception 'feedback não foi a em andamento';
  end if;

  select id into v_id from public.admin_backlog_lista('abertos') where feedback_id = v_fb;
  if v_id is null then raise exception 'lista não trouxe o item do feedback'; end if;
  if (select titulo || '/' || feedback_message from public.admin_backlog_lista('todos') where id = v_id)
     is distinct from 'teste backlog do feedback/teste backlog origem' then
    raise exception 'lista sem título aparado ou mensagem do feedback';
  end if;
  begin
    perform public.admin_backlog_lista('apagado');
    raise exception 'admin_backlog_lista aceitou filtro inválido';
  exception when invalid_parameter_value then null;
  end;

  if public.admin_backlog_status(v_id, 'feito', '1.2.3') <> 'versao_invalida' then raise exception 'aceitou versão não publicada'; end if;
  if public.admin_backlog_status(v_id, 'pronto', '') <> 'status_invalido' then raise exception 'aceitou status inválido'; end if;
  if public.admin_backlog_status(-1, 'feito', '') <> 'inexistente' then raise exception 'id inexistente'; end if;
  if public.admin_backlog_status(v_id, 'fazendo', '9.1.0') <> 'ok' then raise exception 'não foi a fazendo'; end if;
  if (select versao from public.admin_backlog_lista('todos') where id = v_id) <> '' then raise exception 'versão fora de feito'; end if;
  if public.admin_backlog_status(v_id, 'feito', ' 9.1.0 ') <> 'ok' then raise exception 'não foi a feito'; end if;
  if exists (select 1 from public.admin_backlog_lista('abertos') where id = v_id) then raise exception 'feito ficou em abertos'; end if;
  perform set_config('teste.item', v_id::text, true);
end $$;
reset role;

-- o que o admin não lê direto: a versão no feedback e o registro em admin_log
do $$ begin
  if (select status || '/' || fixed_in from public.feedback where id = current_setting('teste.fb')::bigint)
     is distinct from 'resolvido/9.1.0' then
    raise exception 'feito não resolveu o feedback';
  end if;
  if not exists (select 1 from public.admin_log where acao = 'backlog' and (detalhes->>'id') = current_setting('teste.item')) then
    raise exception 'sem admin_log';
  end if;
end $$;

select 'backlog ok' as resultado;
rollback;
