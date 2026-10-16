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

select 'admin ok' as resultado;
rollback;
