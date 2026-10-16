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

select 'admin ok' as resultado;
rollback;
