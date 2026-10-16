begin;

-- 1) device_seen grava um dia de uso por dispositivo, sem duplicar
select public.device_seen('00000000-0000-0000-0000-00000000f001', '0.1.16', 'Windows 11');
select public.device_seen('00000000-0000-0000-0000-00000000f001', '0.1.16', 'Windows 11');
do $$ begin
  if (select count(*) from public.device_days where device_id = '00000000-0000-0000-0000-00000000f001') is distinct from 1 then raise exception 'device_days duplicou ou não gravou'; end if;
  if (select dia from public.device_days where device_id = '00000000-0000-0000-0000-00000000f001') is distinct from (now() at time zone 'America/Sao_Paulo')::date then raise exception 'dia errado em device_days'; end if;
  if public.dias_historico_uso() is distinct from 1830 then raise exception 'dias_historico_uso'; end if;
end $$;

-- 2) usuário comum: admin_exigir recusa; tabelas fechadas
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000c1', 'comum@teste.dev', '{"name":"Comum"}', 'authenticated', 'authenticated', now());

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.admin_exigir();
    raise exception 'admin_exigir deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.device_days;
    raise exception 'authenticated leu device_days';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.admin_log;
    raise exception 'authenticated leu admin_log';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- 3) o mesmo usuário como admin passa
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000c1';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$ begin
  perform public.admin_exigir();
end $$;
reset role;

-- 4) métricas (como postgres monta os dados; o banco é o de verdade, então
-- feedback e cadastros comparam com o que já existe)
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000c2', 'metricas1@teste.dev', '{"name":"Metricas Um"}', 'authenticated', 'authenticated', now()),
       ('00000000-0000-0000-0000-0000000000c3', 'metricas2@teste.dev', '{"name":"Metricas Dois"}', 'authenticated', 'authenticated', now());
update public.profiles set created_at = now() - interval '2 days' where id = '00000000-0000-0000-0000-0000000000c2';
update public.profiles set created_at = now() - interval '4 days' where id = '00000000-0000-0000-0000-0000000000c3';

-- cadastros esperados por dia (dia de São Paulo) na janela dos últimos 7 dias
select set_config('teste.cadastros', (
  select json_object_agg(g.ts::date, (
    select count(*) from public.profiles p
    where (p.created_at at time zone 'America/Sao_Paulo')::date = g.ts::date
  ))::text
  from generate_series((current_date - 6)::timestamp, current_date::timestamp, interval '1 day') as g(ts)
), true);

-- um dispositivo com 3 dias de uso na mesma semana (2001-01-01 é segunda)
insert into public.device_days (device_id, dia)
values ('00000000-0000-0000-0000-00000000f002', '2001-01-01'),
       ('00000000-0000-0000-0000-00000000f002', '2001-01-02'),
       ('00000000-0000-0000-0000-00000000f002', '2001-01-03');

-- grupo A: 3 crashes recentes + 1 de 100 dias atrás (fora dos 90); grupo B: 1;
-- grupo C: 25, para o limite do detalhe
insert into public.crashes (created_at, device_id, app_version, exception, location)
select now() - make_interval(hours => n), '00000000-0000-0000-0000-00000000f002', '0.0.0-teste', 'TESTE_A', 'teste/metricas.qml:1'
from generate_series(1, 3) as n;
insert into public.crashes (created_at, device_id, app_version, exception, location)
values (now() - interval '100 days', '00000000-0000-0000-0000-00000000f002', '0.0.0-teste', 'TESTE_A', 'teste/metricas.qml:1'),
       (now() - interval '5 hours', '00000000-0000-0000-0000-00000000f002', '0.0.0-teste', 'TESTE_B', 'teste/metricas.qml:2');
insert into public.crashes (created_at, device_id, app_version, exception, location)
select now() - make_interval(mins => n), '00000000-0000-0000-0000-00000000f002', '0.0.0-teste', 'TESTE_C', 'teste/metricas.qml:3'
from generate_series(1, 25) as n;

select set_config('teste.bug_antes', (select count(*) from public.feedback where kind = 'bug')::text, true);
select set_config('teste.resolvido_antes', (select count(*) from public.feedback where status = 'resolvido')::text, true);
insert into public.feedback (kind, message, status)
values ('bug', 'teste metricas 1', 'novo'),
       ('bug', 'teste metricas 2', 'novo'),
       ('ideia', 'teste metricas 3', 'resolvido');

-- como admin
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$
declare
  esperado json := current_setting('teste.cadastros')::json;
  r record;
  soma bigint := 0;
  soma_esperada bigint := 0;
begin
  -- cadastros por dia: 7 linhas, cada dia bate com a contagem direta (0 nos vazios)
  if (select count(*) from public.admin_serie('cadastros', 'dia', current_date - 6, current_date)) is distinct from 7 then
    raise exception 'admin_serie cadastros/dia não tem 7 linhas';
  end if;
  for r in select * from public.admin_serie('cadastros', 'dia', current_date - 6, current_date) loop
    if r.valor is distinct from (esperado->>(r.periodo::text))::bigint then
      raise exception 'admin_serie cadastros em %: % (esperado %)', r.periodo, r.valor, esperado->>(r.periodo::text);
    end if;
    soma := soma + r.valor;
  end loop;
  select sum(v::bigint) into soma_esperada from json_each_text(esperado) as e(k, v);
  if soma is distinct from soma_esperada or soma < 2 then
    raise exception 'admin_serie cadastros soma % (esperado %)', soma, soma_esperada;
  end if;
  if not exists (select 1 from public.admin_serie('cadastros', 'dia', '2001-01-01', '2001-01-07') s where s.valor = 0) then
    raise exception 'admin_serie sem linha 0 num período vazio';
  end if;

  -- ativos por semana: 3 dias na mesma semana contam 1 dispositivo
  if (select count(*) from public.admin_serie('ativos', 'semana', '2001-01-01', '2001-01-07')) is distinct from 1 then
    raise exception 'admin_serie ativos/semana não tem 1 linha';
  end if;
  if (select s.valor from public.admin_serie('ativos', 'semana', '2001-01-01', '2001-01-07') s
      where s.periodo = '2001-01-01') is distinct from 1::bigint then
    raise exception 'admin_serie ativos/semana contou o dispositivo mais de uma vez';
  end if;

  -- métrica ou grão inválido: 22023
  begin
    perform public.admin_serie('x', 'dia', current_date - 6, current_date);
    raise exception 'admin_serie aceitou métrica x';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.admin_serie('cadastros', 'hora', current_date - 6, current_date);
    raise exception 'admin_serie aceitou grão hora';
  exception when invalid_parameter_value then null;
  end;

  -- 10 anos pedidos viram no máximo 5
  if (select count(*) from public.admin_serie('cadastros', 'dia', current_date - 3650, current_date)) > 5 * 366 + 1 then
    raise exception 'admin_serie passou de 5 anos';
  end if;

  -- crashes agrupados: 9999 dias vale 90 (o crash de 100 dias fica de fora)
  if (select g.total from public.admin_crash_grupos(9999) g
      where g.location = 'teste/metricas.qml:1' and g.exception = 'TESTE_A' and g.app_version = '0.0.0-teste') is distinct from 3::bigint then
    raise exception 'admin_crash_grupos: grupo A não tem total 3';
  end if;
  if (select g.dispositivos from public.admin_crash_grupos(9999) g
      where g.location = 'teste/metricas.qml:1' and g.exception = 'TESTE_A') is distinct from 1::bigint then
    raise exception 'admin_crash_grupos: grupo A não tem 1 dispositivo';
  end if;
  if (select g.total from public.admin_crash_grupos(9999) g
      where g.location = 'teste/metricas.qml:2' and g.exception = 'TESTE_B') is distinct from 1::bigint then
    raise exception 'admin_crash_grupos: grupo B não tem total 1';
  end if;

  -- detalhe: 999 vira 20
  if (select count(*) from public.admin_crash_detalhe('teste/metricas.qml:3', 'TESTE_C', '0.0.0-teste', 999)) is distinct from 20::bigint then
    raise exception 'admin_crash_detalhe não limitou a 20';
  end if;

  -- feedback: os 2 bugs e o 1 resolvido somam ao que já havia
  if not exists (select 1 from public.admin_feedback_resumo() f
                 where f.dimensao = 'tipo' and f.valor = 'bug'
                   and f.total = current_setting('teste.bug_antes')::bigint + 2) then
    raise exception 'admin_feedback_resumo: tipo bug errado';
  end if;
  if not exists (select 1 from public.admin_feedback_resumo() f
                 where f.dimensao = 'status' and f.valor = 'resolvido'
                   and f.total = current_setting('teste.resolvido_antes')::bigint + 1) then
    raise exception 'admin_feedback_resumo: status resolvido errado';
  end if;

  -- resumo: uma linha; o uso mais antigo é o de 2001
  if (select count(*) from public.admin_resumo()) is distinct from 1 then
    raise exception 'admin_resumo não devolveu uma linha';
  end if;
  if (select r2.uso_desde from public.admin_resumo() r2) is distinct from '2001-01-01'::date then
    raise exception 'admin_resumo: uso_desde errado';
  end if;
end $$;
reset role;

-- usuário comum: as cinco funções recusam com 42501
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.admin_resumo();
    raise exception 'admin_resumo deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_serie('cadastros', 'dia', current_date - 6, current_date);
    raise exception 'admin_serie deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_crash_grupos(30);
    raise exception 'admin_crash_grupos deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_crash_detalhe('teste/metricas.qml:1', 'TESTE_A', '0.0.0-teste', 5);
    raise exception 'admin_crash_detalhe deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_feedback_resumo();
    raise exception 'admin_feedback_resumo deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- 5) usuários, liberar e últimas ações. c4 fica na fila para ser liberado;
-- c5 e c6 têm usernames que só diferem onde a busca teria um curinga.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000c4', 'liberar@teste.dev', '{"user_name":"tst.liberar"}', 'authenticated', 'authenticated', now()),
       ('00000000-0000-0000-0000-0000000000c5', 'busca1@teste.dev', '{"user_name":"tst.axb"}', 'authenticated', 'authenticated', now()),
       ('00000000-0000-0000-0000-0000000000c6', 'busca2@teste.dev', '{"user_name":"tst.a_b"}', 'authenticated', 'authenticated', now());
update public.profiles set username = 'tst.axb' where id = '00000000-0000-0000-0000-0000000000c5';
update public.profiles set username = 'tst.a_b' where id = '00000000-0000-0000-0000-0000000000c6';
do $$ begin
  if (select beta from public.profiles where id = '00000000-0000-0000-0000-0000000000c4') is distinct from 'fila' then
    raise exception 'perfil novo não nasceu na fila';
  end if;
end $$;
select set_config('teste.admin_username', (select username from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'), true);
select set_config('teste.alvo_username', (select username from public.profiles where id = '00000000-0000-0000-0000-0000000000c4'), true);
select set_config('teste.log_antes', (select count(*) from public.admin_log)::text, true);

-- como admin: primeira liberação
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
select set_config('teste.liberar1', public.admin_liberar('00000000-0000-0000-0000-0000000000c4'), true);
reset role;

do $$ begin
  if current_setting('teste.liberar1') is distinct from 'ok' then
    raise exception 'admin_liberar não devolveu ok: %', current_setting('teste.liberar1');
  end if;
  if (select beta from public.profiles where id = '00000000-0000-0000-0000-0000000000c4') is distinct from 'liberado' then
    raise exception 'admin_liberar não liberou';
  end if;
  if (select convites from public.profiles where id = '00000000-0000-0000-0000-0000000000c4') is distinct from public.convites_ao_liberar() then
    raise exception 'admin_liberar não deu os convites';
  end if;
  if (select liberado_em from public.profiles where id = '00000000-0000-0000-0000-0000000000c4') is null then
    raise exception 'admin_liberar não marcou liberado_em';
  end if;
  if (select count(*) from public.admin_log) is distinct from current_setting('teste.log_antes')::bigint + 1 then
    raise exception 'admin_liberar não gravou uma linha em admin_log';
  end if;
  if not exists (select 1 from public.admin_log
                 where acao = 'liberar'
                   and admin = '00000000-0000-0000-0000-0000000000c1'
                   and alvo = '00000000-0000-0000-0000-0000000000c4') then
    raise exception 'admin_log sem a linha liberar certa';
  end if;
end $$;

-- como admin: segunda liberação, uuid que não existe, busca, filtro e log
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
select set_config('teste.liberar2', public.admin_liberar('00000000-0000-0000-0000-0000000000c4'), true);
do $$ begin
  if public.admin_liberar(gen_random_uuid()) is distinct from 'inexistente' then
    raise exception 'admin_liberar com uuid novo não devolveu inexistente';
  end if;

  -- _ e % no termo valem como texto
  if not exists (select 1 from public.admin_usuarios('a_b', 'todos', 50, 0) u
                 where u.id = '00000000-0000-0000-0000-0000000000c6') then
    raise exception 'admin_usuarios não achou tst.a_b';
  end if;
  if exists (select 1 from public.admin_usuarios('a_b', 'todos', 50, 0) u
             where u.id = '00000000-0000-0000-0000-0000000000c5') then
    raise exception 'admin_usuarios tratou _ como curinga';
  end if;
  if exists (select 1 from public.admin_usuarios('a%b', 'todos', 50, 0) u
             where u.id in ('00000000-0000-0000-0000-0000000000c5', '00000000-0000-0000-0000-0000000000c6')) then
    raise exception 'admin_usuarios tratou %% como curinga';
  end if;

  -- busca pelo e-mail traz e-mail e provedores; total bate com as linhas
  if (select u.email from public.admin_usuarios('busca1@teste', 'todos', 50, 0) u
      where u.id = '00000000-0000-0000-0000-0000000000c5') is distinct from 'busca1@teste.dev' then
    raise exception 'admin_usuarios não achou pelo e-mail';
  end if;
  if (select u.provedores from public.admin_usuarios('busca1@teste', 'todos', 50, 0) u
      where u.id = '00000000-0000-0000-0000-0000000000c5') is distinct from '{}'::text[] then
    raise exception 'admin_usuarios: provedores de quem não tem identidade não é vazio';
  end if;
  if (select max(u.total) from public.admin_usuarios('tst.a', 'todos', 50, 0) u)
     is distinct from (select count(*) from public.admin_usuarios('tst.a', 'todos', 50, 0)) then
    raise exception 'admin_usuarios: total não bate com as linhas';
  end if;

  -- limite e offset fora da faixa viram 100 e 0; só a fila aparece
  if (select count(*) from public.admin_usuarios(null, 'fila', 999, -5)) > 100 then
    raise exception 'admin_usuarios passou de 100 linhas';
  end if;
  if exists (select 1 from public.admin_usuarios(null, 'fila', 999, -5) u where u.beta is distinct from 'fila') then
    raise exception 'admin_usuarios fila trouxe quem não está na fila';
  end if;
  if not exists (select 1 from public.admin_usuarios(null, 'fila', 999, -5) u
                 where u.id = '00000000-0000-0000-0000-0000000000c6') then
    raise exception 'admin_usuarios fila com offset -5 não começou do início';
  end if;
  if exists (select 1 from public.admin_usuarios(null, 'fila', 999, -5) u
             where u.id = '00000000-0000-0000-0000-0000000000c4') then
    raise exception 'admin_usuarios fila trouxe o perfil liberado';
  end if;

  begin
    perform public.admin_usuarios(null, 'x', 50, 0);
    raise exception 'admin_usuarios aceitou filtro x';
  exception when invalid_parameter_value then null;
  end;

  -- últimas ações: a liberação com o username do admin e do alvo
  if not exists (select 1 from public.admin_log_recente(10) l
                 where l.acao = 'liberar'
                   and l.admin_username = current_setting('teste.admin_username')
                   and l.alvo_username = current_setting('teste.alvo_username')) then
    raise exception 'admin_log_recente sem os usernames da liberação';
  end if;
  if (select count(*) from public.admin_log_recente(999)) > 50 then
    raise exception 'admin_log_recente passou de 50 linhas';
  end if;
end $$;
reset role;

do $$ begin
  if current_setting('teste.liberar2') is distinct from 'ja_liberado' then
    raise exception 'segunda liberação não devolveu ja_liberado: %', current_setting('teste.liberar2');
  end if;
  if (select convites from public.profiles where id = '00000000-0000-0000-0000-0000000000c4') is distinct from public.convites_ao_liberar() then
    raise exception 'segunda liberação mudou os convites';
  end if;
  if (select count(*) from public.admin_log) is distinct from current_setting('teste.log_antes')::bigint + 1 then
    raise exception 'segunda liberação gravou em admin_log';
  end if;
end $$;

-- feedback: lista por status, versões e trocar status com a versão
insert into public.releases (version, url, sha256, published_at)
values ('9.0.1', 'https://x/1.exe', repeat('a', 64), now() - interval '1 day'),
       ('9.0.2', 'https://x/2.exe', repeat('b', 64), now());
insert into public.feedback (kind, message, app_version, os_version, status)
values ('bug', 'teste feedback aberto', '9.0.1', 'Windows 11', 'novo'),
       ('ideia', 'teste feedback rejeitado', '9.0.1', 'Windows 11', 'rejeitado');
select set_config('teste.fb', (select id::text from public.feedback where message = 'teste feedback aberto'), true);
select set_config('teste.log_fb', (select count(*)::text from public.admin_log), true);

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$
declare
  v_id bigint := current_setting('teste.fb')::bigint;
begin
  if not exists (select 1 from public.admin_feedback_lista('abertos', 100, 0) where id = v_id) then
    raise exception 'abertos não trouxe o feedback novo';
  end if;
  if exists (select 1 from public.admin_feedback_lista('abertos', 100, 0) where message = 'teste feedback rejeitado') then
    raise exception 'abertos trouxe um rejeitado';
  end if;
  if not exists (select 1 from public.admin_feedback_lista('rejeitado', 100, 0) where message = 'teste feedback rejeitado') then
    raise exception 'filtro rejeitado não trouxe o rejeitado';
  end if;
  begin
    perform public.admin_feedback_lista('apagado', 10, 0);
    raise exception 'admin_feedback_lista aceitou filtro inválido';
  exception when invalid_parameter_value then null;
  end;
  if (select array_agg(version order by published_at desc) from public.admin_feedback_versoes() where version like '9.0.%') is distinct from array['9.0.2', '9.0.1'] then
    raise exception 'admin_feedback_versoes fora de ordem';
  end if;

  if public.admin_feedback_status(v_id, 'resolvido', '1.2.3') <> 'versao_invalida' then raise exception 'aceitou versão não publicada'; end if;
  if public.admin_feedback_status(v_id, 'apagado', '') <> 'status_invalido' then raise exception 'aceitou status inválido'; end if;
  if public.admin_feedback_status(-1, 'lido', '') <> 'inexistente' then raise exception 'id inexistente não devolveu inexistente'; end if;
  if public.admin_feedback_status(v_id, 'resolvido', ' 9.0.2 ') <> 'ok' then raise exception 'não resolveu'; end if;
end $$;
reset role;

do $$
declare
  v_id bigint := current_setting('teste.fb')::bigint;
begin
  if (select status || '/' || fixed_in from public.feedback where id = v_id) is distinct from 'resolvido/9.0.2' then
    raise exception 'resolvido não gravou status e versão';
  end if;
  if (select count(*) from public.admin_log) is distinct from current_setting('teste.log_fb')::bigint + 1 then
    raise exception 'só o ok devia gravar em admin_log';
  end if;
  if not exists (select 1 from public.admin_log where acao = 'feedback' and admin = '00000000-0000-0000-0000-0000000000c1'
                 and detalhes = jsonb_build_object('id', v_id, 'de', 'novo', 'para', 'resolvido', 'versao', '9.0.2')) then
    raise exception 'admin_log sem o feedback resolvido';
  end if;
end $$;

-- voltar de resolvido limpa a versão
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$ begin
  if public.admin_feedback_status(current_setting('teste.fb')::bigint, 'em andamento', '9.0.2') <> 'ok' then raise exception 'não reabriu'; end if;
end $$;
reset role;
do $$ begin
  if (select fixed_in from public.feedback where id = current_setting('teste.fb')::bigint) <> '' then
    raise exception 'reabrir manteve a versão';
  end if;
end $$;

-- usuário comum: as funções admin recusam com 42501
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.admin_usuarios(null, 'todos', 10, 0);
    raise exception 'admin_usuarios deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_liberar('00000000-0000-0000-0000-0000000000c5');
    raise exception 'admin_liberar deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_log_recente(10);
    raise exception 'admin_log_recente deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_feedback_lista('todos', 10, 0);
    raise exception 'admin_feedback_lista deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_feedback_versoes();
    raise exception 'admin_feedback_versoes deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_feedback_status(1, 'lido', '');
    raise exception 'admin_feedback_status deixou usuário comum passar';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

select 'admin ok' as resultado;
rollback;
