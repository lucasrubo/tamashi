begin;

insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000c1', 'dono@teste.dev', '{"name":"dono"}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000c2', 'amigo@teste.dev', '{"name":"amigo"}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000c3', 'outro@teste.dev', '{"name":"outro"}', 'authenticated', 'authenticated', now());
update public.profiles set beta = 'liberado' where id = '00000000-0000-0000-0000-0000000000c1';

create temp table t (codigo text) on commit drop;
grant all on t to authenticated;
grant select on t to anon;

-- dono cria um convite
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
insert into t select public.criar_convite();
do $$ begin
  if not coalesce((select codigo from t) ~ '^[A-HJ-NP-Za-km-z2-9]{10}$', false) then raise exception 'formato do código'; end if;
  if (select convites from public.profiles) is distinct from public.convites_ao_liberar() - 1 then raise exception 'saldo'; end if;
  if public.resgatar_convite((select codigo from t)) is distinct from 'proprio' then raise exception 'resgatou o próprio'; end if;
  if (select count(*) from public.meus_convites()) is distinct from 1 then raise exception 'meus_convites'; end if;
  begin
    perform * from public.convites;
    raise exception 'lê a tabela convites direto';
  exception when insufficient_privilege then null;
  end;
end $$;

-- quem está na fila não cria convite
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true);
do $$ begin
  begin
    perform public.criar_convite();
    raise exception 'criou sem saldo';
  exception when raise_exception then
    if sqlerrm is distinct from 'sem convites' then raise; end if;
  end;
  if (select count(*) from public.posicao_na_fila()) is distinct from 1 then raise exception 'posição na fila'; end if;
  if public.resgatar_convite('naoexiste1') is distinct from 'invalido' then raise exception 'inválido'; end if;
end $$;

-- amigo resgata; segundo resgate devolve usado
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}', true);
do $$ begin
  if public.resgatar_convite((select codigo from t)) is distinct from 'ok' then raise exception 'resgate'; end if;
  if (select beta from public.profiles) is distinct from 'liberado' then raise exception 'não liberou'; end if;
  if (select convidado_por from public.profiles) is distinct from '00000000-0000-0000-0000-0000000000c1'::uuid then raise exception 'convidado_por'; end if;
  if (select count(*) from public.posicao_na_fila()) is distinct from 0 then raise exception 'liberado ainda na fila'; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true);
do $$ begin
  if public.resgatar_convite((select codigo from t)) is distinct from 'usado' then raise exception 'reuso'; end if;
end $$;

-- convite usado por conta excluída continua usado
reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000000000c2';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true);
do $$ begin
  if public.resgatar_convite((select codigo from t)) is distinct from 'usado' then raise exception 'convite voltou a valer'; end if;
end $$;

-- página pública do convite (anon)
set local role anon;
do $$ begin
  if (select dono_username from public.convite_info((select codigo from t))) is distinct from 'dono' then raise exception 'convite_info'; end if;
  if (select usado from public.convite_info((select codigo from t))) is not true then raise exception 'convite_info usado'; end if;
end $$;

reset role;
select 'contas_convites ok' as resultado;
rollback;
