begin;

-- Login no app: código de uso único com desafio PKCE, token, perfil e sair.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at)
values ('00000000-0000-0000-0000-0000000000a1', 'app@teste.dev', '{"name":"App Teste"}', 'authenticated', 'authenticated', now());
insert into public.devices (id, app_version, os_version)
values ('00000000-0000-0000-0000-00000000d001', '0.1.19', 'Windows 11');

-- verificador do app e o desafio dele (base64url do sha256, sem =)
select set_config('teste.verificador', 'segredo-do-app-com-mais-de-quarenta-e-tres-caracteres-0123', true);
select set_config('teste.desafio',
  rtrim(translate(encode(extensions.digest(convert_to(current_setting('teste.verificador'), 'UTF8'), 'sha256'), 'base64'), '+/', '-_'), '='),
  true);

-- sem login, não cria código
set local role anon;
do $$ begin
  begin
    perform public.app_login_criar(current_setting('teste.desafio'));
    raise exception 'anon chamou app_login_criar';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.app_sessoes;
    raise exception 'anon leu app_sessoes';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- logado no site: cria o código (desafio fora do formato não)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
do $$ begin
  if public.app_login_criar('curto') is not null then raise exception 'aceitou desafio fora do formato'; end if;
end $$;
select set_config('teste.codigo', public.app_login_criar(current_setting('teste.desafio')), true);
reset role;

do $$ begin
  if current_setting('teste.codigo') !~ '^[0-9a-f]{48}$' then raise exception 'código fora do formato: %', current_setting('teste.codigo'); end if;
  if exists (select 1 from public.app_login_codigos where codigo_hash = current_setting('teste.codigo')) then
    raise exception 'código guardado sem hash';
  end if;
end $$;

-- o app (anon) troca: verificador errado não, certo sim, de novo não
set local role anon;
do $$
declare
  v_token text;
begin
  if public.app_login_trocar(current_setting('teste.codigo'), repeat('x', 50), '00000000-0000-0000-0000-00000000d001') is not null then
    raise exception 'trocou com verificador errado';
  end if;
  v_token := public.app_login_trocar(current_setting('teste.codigo'), current_setting('teste.verificador'), '00000000-0000-0000-0000-00000000d001');
  if v_token is null or v_token !~ '^[0-9a-f]{64}$' then raise exception 'não trocou: %', v_token; end if;
  perform set_config('teste.token', v_token, true);
  if public.app_login_trocar(current_setting('teste.codigo'), current_setting('teste.verificador'), null) is not null then
    raise exception 'código usado duas vezes';
  end if;

  if (select count(*) from public.app_eu(v_token)) <> 1 then raise exception 'app_eu não achou a sessão'; end if;
  if (select beta from public.app_eu(v_token)) <> 'fila' then raise exception 'beta errado'; end if;
  if (select email from public.app_eu(v_token)) <> 'app@teste.dev' then raise exception 'e-mail errado'; end if;
  if (select total from public.app_eu(v_token)) is null then raise exception 'na fila sem total'; end if;
  if (select count(*) from public.app_eu(repeat('0', 64))) <> 0 then raise exception 'token qualquer passou'; end if;
  if (select count(*) from public.app_eu('nao-e-token')) <> 0 then raise exception 'token fora do formato passou'; end if;
end $$;
reset role;

do $$ begin
  if (select user_id from public.devices where id = '00000000-0000-0000-0000-00000000d001') is distinct from '00000000-0000-0000-0000-0000000000a1' then
    raise exception 'dispositivo não ficou ligado ao usuário';
  end if;
  if exists (select 1 from public.app_sessoes where token_hash = current_setting('teste.token')) then
    raise exception 'token guardado sem hash';
  end if;
end $$;

-- código vencido não troca
update public.app_login_codigos set usado_em = null, created_at = now() - interval '6 minutes';
set local role anon;
do $$ begin
  if public.app_login_trocar(current_setting('teste.codigo'), current_setting('teste.verificador'), null) is not null then
    raise exception 'trocou código vencido';
  end if;
end $$;

-- liberado: sem posição na fila; sair revoga
reset role;
update public.profiles set beta = 'liberado' where id = '00000000-0000-0000-0000-0000000000a1';
set local role anon;
do $$ begin
  if (select beta from public.app_eu(current_setting('teste.token'))) <> 'liberado' then raise exception 'não viu o liberado'; end if;
  if (select total from public.app_eu(current_setting('teste.token'))) is not null then raise exception 'liberado com total da fila'; end if;
  if not public.app_feedback(current_setting('teste.token'), 'bug', ' quebrou ', '0.1.19', 'Windows 11', '00000000-0000-0000-0000-00000000d001') then
    raise exception 'app_feedback recusou token válido';
  end if;
  if public.app_feedback(repeat('0', 64), 'bug', 'x', '', '', null) then raise exception 'app_feedback aceitou token qualquer'; end if;
  perform public.app_sair(current_setting('teste.token'));
  if (select count(*) from public.app_eu(current_setting('teste.token'))) <> 0 then raise exception 'token valeu depois de sair'; end if;
end $$;
reset role;

do $$ begin
  if (select user_id from public.feedback where message = 'quebrou') is distinct from '00000000-0000-0000-0000-0000000000a1' then
    raise exception 'feedback do app sem a conta';
  end if;
end $$;

select 'app_login ok' as resultado;
rollback;
