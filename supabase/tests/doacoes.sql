begin;

-- Doações: só o service_role registra, é idempotente e não dá licença.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000e1', 'doacao@teste.dev', '{}', 'authenticated', 'authenticated', now());

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.registrar_doacao('cs_test_d1', '00000000-0000-0000-0000-0000000000e1', 1000, 'usd');
    raise exception 'authenticated registrou doação';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.doacoes;
    raise exception 'authenticated leu doacoes';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_doacoes();
    raise exception 'usuário comum viu admin_doacoes';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set local role service_role;
do $$ begin
  if public.registrar_doacao('cs_test_d1', '00000000-0000-0000-0000-0000000000e1', 1000, 'USD') <> 'ok' then raise exception 'primeira doação'; end if;
  if public.registrar_doacao('cs_test_d1', '00000000-0000-0000-0000-0000000000e1', 1000, 'usd') <> 'repetida' then raise exception 'doação repetida'; end if;
  if public.registrar_doacao('cs_test_d2', '00000000-0000-0000-0000-0000000000ff', 500, 'usd') <> 'ok' then raise exception 'doação sem conta'; end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
do $$ begin
  if (select total from public.minhas_doacoes()) <> 1000 then raise exception 'minhas_doacoes'; end if;
end $$;
reset role;

do $$ begin
  if (select comprado_em from public.profiles where id = '00000000-0000-0000-0000-0000000000e1') is not null then
    raise exception 'doação deu licença';
  end if;
  if (select user_id from public.doacoes where stripe_session = 'cs_test_d2') is not null then
    raise exception 'doação sem conta ganhou dono';
  end if;
end $$;

select 'doacoes ok' as resultado;
rollback;
