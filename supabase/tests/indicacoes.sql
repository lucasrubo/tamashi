begin;

-- Indicações: link fixo por conta, liga uma vez só, não libera nada.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000a1', 'quem-convida@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000a2', 'convidado@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000a3', 'outro@teste.dev', '{}', 'authenticated', 'authenticated', now());

do $$ begin
  if (select codigo_convite from public.profiles where id = '00000000-0000-0000-0000-0000000000a1') is null then
    raise exception 'conta nova sem link';
  end if;
end $$;
select set_config('teste.codigo', (select codigo_convite from public.profiles where id = '00000000-0000-0000-0000-0000000000a1'), true);
select set_config('teste.codigo3', (select codigo_convite from public.profiles where id = '00000000-0000-0000-0000-0000000000a3'), true);

-- a página do convite abre sem login
set local role anon;
do $$ begin
  if (select count(*) from public.convite_info(current_setting('teste.codigo'))) <> 1 then raise exception 'convite_info'; end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
do $$ begin
  if public.resgatar_convite(current_setting('teste.codigo')) <> 'proprio' then raise exception 'proprio'; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
do $$ begin
  if public.resgatar_convite('AAAAAAAAAA') <> 'invalido' then raise exception 'invalido'; end if;
  if public.resgatar_convite(current_setting('teste.codigo')) <> 'ok' then raise exception 'ok'; end if;
  if public.resgatar_convite(current_setting('teste.codigo3')) <> 'ja_vinculado' then raise exception 'trocou de padrinho'; end if;
  begin
    perform public.criar_convite();
    raise exception 'criar_convite ainda liberado';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
do $$ begin
  if (select count(*) from public.meus_convidados()) <> 1 then raise exception 'meus_convidados'; end if;
  if public.meu_link_convite() <> current_setting('teste.codigo') then raise exception 'meu_link_convite'; end if;
end $$;
reset role;

do $$ begin
  if (select beta from public.profiles where id = '00000000-0000-0000-0000-0000000000a2') <> 'fila' then
    raise exception 'convite liberou o beta';
  end if;
  if (select convidado_por from public.profiles where id = '00000000-0000-0000-0000-0000000000a2') <> '00000000-0000-0000-0000-0000000000a1' then
    raise exception 'não ligou';
  end if;
end $$;

select 'indicacoes ok' as resultado;
rollback;
