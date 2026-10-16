begin;

-- 1) sugerir_username normaliza e desempata
do $$
begin
  if public.sugerir_username('Lucas Rubo') <> 'lucasrubo' then raise exception 'acento/espaço: %', public.sugerir_username('Lucas Rubo'); end if;
  if public.sugerir_username('Zé') !~ '^[a-z0-9_.]{3,20}$' then raise exception 'curto: %', public.sugerir_username('Zé'); end if;
  if public.sugerir_username('🙂') !~ '^[a-z0-9_.]{3,20}$' then raise exception 'emoji: %', public.sugerir_username('🙂'); end if;
  if public.sugerir_username('.a.b.') ~ '^\.|\.$' then raise exception 'ponto na borda'; end if;
  if length(public.sugerir_username(repeat('x', 40))) > 20 then raise exception 'longo demais'; end if;
end $$;

-- 2) quem já estava na lista mantém o lugar
insert into public.waitlist (email, source, created_at) values ('antigo@teste.dev', 'site', now() - interval '10 days');

insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000a1', 'antigo@teste.dev', '{"full_name":"Lucas Rubo","avatar_url":"https://x/a.png"}', 'authenticated', 'authenticated', now()),
       ('00000000-0000-0000-0000-0000000000b2', 'novo@teste.dev', '{"name":"Lucas Rubo"}', 'authenticated', 'authenticated', now());

do $$
declare p public.profiles; w public.waitlist;
begin
  select * into p from public.profiles where id = '00000000-0000-0000-0000-0000000000a1';
  if p.username is distinct from 'lucasrubo' or p.avatar_url is distinct from 'https://x/a.png' or p.beta is distinct from 'fila' or p.role is distinct from 'user' then raise exception 'perfil a1: %', row_to_json(p); end if;
  if (select username from public.profiles where id = '00000000-0000-0000-0000-0000000000b2') is distinct from 'lucasrubo1' then raise exception 'desempate'; end if;
  select * into w from public.waitlist where email = 'antigo@teste.dev';
  if w.user_id is distinct from p.id or w.created_at > now() - interval '9 days' then raise exception 'waitlist antigo: %', row_to_json(w); end if;
  if not exists (select 1 from public.waitlist where email = 'novo@teste.dev' and source = 'conta') then raise exception 'waitlist novo'; end if;
end $$;

-- 2a) pedir o link mágico (e-mail ainda não confirmado) não cria perfil nem lugar na fila
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000e1', 'pendente@teste.dev', '{"name":"pendente"}', 'authenticated', 'authenticated', null);
do $$ begin
  if exists (select 1 from public.profiles where id = '00000000-0000-0000-0000-0000000000e1') then raise exception 'perfil antes de confirmar'; end if;
  if exists (select 1 from public.waitlist where email = 'pendente@teste.dev') then raise exception 'fila antes de confirmar'; end if;
end $$;
update auth.users set email_confirmed_at = now() where id = '00000000-0000-0000-0000-0000000000e1';
do $$ begin
  if (select username from public.profiles where id = '00000000-0000-0000-0000-0000000000e1') is distinct from 'pendente' then raise exception 'perfil depois de confirmar'; end if;
  if (select user_id from public.waitlist where email = 'pendente@teste.dev') is distinct from '00000000-0000-0000-0000-0000000000e1'::uuid then raise exception 'fila depois de confirmar'; end if;
end $$;

-- 2a') outra conta com o mesmo e-mail não toma a linha da fila já ligada
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000e2', 'Antigo@Teste.dev', '{"name":"copia"}', 'authenticated', 'authenticated', now());
do $$ begin
  if (select user_id from public.waitlist where email = 'antigo@teste.dev') is distinct from '00000000-0000-0000-0000-0000000000a1'::uuid then raise exception 'roubou a linha da fila'; end if;
  if not exists (select 1 from public.profiles where id = '00000000-0000-0000-0000-0000000000e2') then raise exception 'perfil e2'; end if;
end $$;

-- 2a'') foto só com https
do $$ begin
  begin
    update public.profiles set avatar_url = 'javascript:alert(1)' where id = '00000000-0000-0000-0000-0000000000e2';
    raise exception 'aceitou avatar sem https';
  exception when check_violation then null;
  end;
end $$;
delete from auth.users where id in ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000e2');

-- 2b) anon só grava e-mail e origem na waitlist (nada de created_at ou user_id)
set local role anon;
do $$
begin
  begin
    insert into public.waitlist (email, source, created_at) values ('x@teste.dev', 'site', now());
    raise exception 'anon gravou created_at';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.waitlist (email, source, user_id) values ('y@teste.dev', 'site', '00000000-0000-0000-0000-0000000000a1');
    raise exception 'anon gravou user_id';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- 3) RLS: cada um só vê e edita o próprio perfil, e só username/avatar
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);

do $$
begin
  if (select count(*) from public.profiles) <> 1 then raise exception 'vê perfil alheio'; end if;
  update public.profiles set username = 'lucas.r' where id = '00000000-0000-0000-0000-0000000000a1';
  if (select username from public.profiles) <> 'lucas.r' then raise exception 'não editou o próprio username'; end if;
  begin
    update public.profiles set beta = 'liberado';
    raise exception 'conseguiu mudar beta';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set username = 'A!';
    raise exception 'aceitou username inválido';
  exception when check_violation then null;
  end;
  if (select count(*) from public.waitlist) <> 0 then raise exception 'lê a waitlist'; end if;
end $$;

-- 4) liberar dá convites e marca a data
reset role;
update public.profiles set beta = 'liberado' where id = '00000000-0000-0000-0000-0000000000a1';
do $$
declare p public.profiles;
begin
  select * into p from public.profiles where id = '00000000-0000-0000-0000-0000000000a1';
  if p.convites <> public.convites_ao_liberar() or p.liberado_em is null then raise exception 'liberar: %', row_to_json(p); end if;
end $$;

-- 5) excluir a conta tira da lista
delete from auth.users where id = '00000000-0000-0000-0000-0000000000b2';
do $$ begin
  if exists (select 1 from public.waitlist where email = 'novo@teste.dev') then raise exception 'waitlist ficou'; end if;
end $$;

select 'contas_perfis ok' as resultado;
rollback;
