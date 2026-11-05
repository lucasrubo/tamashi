begin;

-- Compras: só o service_role registra; a compra libera a conta e é idempotente.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000c1', 'compra@teste.dev', '{}', 'authenticated', 'authenticated', now());

-- o próprio usuário não registra compra nem lê a tabela
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.registrar_compra('cs_test_1', '00000000-0000-0000-0000-0000000000c1', 599, 'usd');
    raise exception 'authenticated registrou compra';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.compras;
    raise exception 'authenticated leu compras';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set local role service_role;
do $$ begin
  if public.registrar_compra('cs_test_1', '00000000-0000-0000-0000-0000000000c1', 599, 'USD') <> 'ok' then
    raise exception 'primeira compra não deu ok';
  end if;
  if public.registrar_compra('cs_test_1', '00000000-0000-0000-0000-0000000000c1', 599, 'usd') <> 'repetida' then
    raise exception 'evento repetido registrou de novo';
  end if;
  if public.registrar_compra('cs_test_2', '00000000-0000-0000-0000-0000000000ff', 599, 'usd') <> 'sem_conta' then
    raise exception 'conta inexistente não deu sem_conta';
  end if;
end $$;
reset role;

do $$ begin
  if (select beta from public.profiles where id = '00000000-0000-0000-0000-0000000000c1') <> 'liberado' then
    raise exception 'compra não liberou o beta';
  end if;
  if (select comprado_em from public.profiles where id = '00000000-0000-0000-0000-0000000000c1') is null then
    raise exception 'sem comprado_em';
  end if;
  if (select count(*) from public.compras where user_id = '00000000-0000-0000-0000-0000000000c1') <> 1 then
    raise exception 'compras duplicadas';
  end if;
end $$;

select 'compras ok' as resultado;
rollback;
