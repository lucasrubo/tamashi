begin;

-- Licenças: conta nova nasce sem licença; só admin dá e revoga o brinde; a
-- lista do admin filtra por licença.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'licenca@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000d2', 'licenca-admin@teste.dev', '{}', 'authenticated', 'authenticated', now());
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000d2';

do $$ begin
  if (select brinde_em from public.profiles where id = '00000000-0000-0000-0000-0000000000d1') is not null then
    raise exception 'conta nova nasceu com brinde';
  end if;
end $$;

-- usuário comum não dá brinde a si mesmo
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.admin_brinde('00000000-0000-0000-0000-0000000000d1', true);
    raise exception 'usuário comum deu brinde';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set brinde_em = now() where id = '00000000-0000-0000-0000-0000000000d1';
    raise exception 'usuário comum editou brinde_em';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- admin dá, repete, filtra e revoga
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d2","role":"authenticated"}', true);
do $$ begin
  if public.admin_brinde('00000000-0000-0000-0000-0000000000d1', true) <> 'ok' then raise exception 'dar brinde'; end if;
  if public.admin_brinde('00000000-0000-0000-0000-0000000000d1', true) <> 'ja_estava' then raise exception 'brinde repetido'; end if;
  if not exists (select 1 from public.admin_usuarios('licenca@teste.dev', 'brinde', 10, 0)) then raise exception 'filtro brinde'; end if;
  if public.admin_brinde('00000000-0000-0000-0000-0000000000d1', false) <> 'ok' then raise exception 'revogar brinde'; end if;
  if not exists (select 1 from public.admin_usuarios('licenca@teste.dev', 'sem_licenca', 10, 0)) then raise exception 'filtro sem_licenca'; end if;
  if public.admin_brinde('00000000-0000-0000-0000-0000000000ff', true) <> 'inexistente' then raise exception 'inexistente'; end if;
  perform * from public.admin_licencas();
end $$;
reset role;

do $$ begin
  if (select count(*) from public.admin_log where alvo = '00000000-0000-0000-0000-0000000000d1' and acao in ('dar_brinde', 'revogar_brinde')) <> 2 then
    raise exception 'admin_log sem as duas ações';
  end if;
end $$;

select 'licencas ok' as resultado;
rollback;
