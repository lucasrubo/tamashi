begin;

-- Print no feedback: o app envia ao bucket privado, grava o caminho e só admin lê.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000e1', 'print@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000e2', 'print-admin@teste.dev', '{}', 'authenticated', 'authenticated', now());
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000e2';
select set_config('teste.token', repeat('e', 64), true);
insert into public.app_sessoes (token_hash, user_id)
values (public.app_hash(current_setting('teste.token')), '00000000-0000-0000-0000-0000000000e1');

-- o app (anon) envia o print com nome no formato; fora dele, não; e não lê
set local role anon;
insert into storage.objects (bucket_id, name)
  values ('feedback-prints', 'app/00000000-0000-0000-0000-00000000f001.png');
do $$ begin
  begin
    insert into storage.objects (bucket_id, name) values ('feedback-prints', 'outro/x.png');
    raise exception 'gravou fora de app/';
  exception when insufficient_privilege then null;
  end;
  if (select count(*) from storage.objects where bucket_id = 'feedback-prints') <> 0 then
    raise exception 'anon leu os prints';
  end if;
  if not public.app_feedback(current_setting('teste.token'), 'bug', 'com print', '0.4.3', 'Windows 11', null,
                             'app/00000000-0000-0000-0000-00000000f001.png') then
    raise exception 'app_feedback recusou o print';
  end if;
  if not public.app_feedback(current_setting('teste.token'), 'ideia', 'sem print', '0.4.3', 'Windows 11', null) then
    raise exception 'app_feedback sem print (versão antiga) falhou';
  end if;
  begin
    perform public.app_feedback(current_setting('teste.token'), 'bug', 'print torto', '', '', null, '../x.png');
    raise exception 'aceitou print fora do formato';
  exception when check_violation then null;
  end;
end $$;
reset role;

-- usuário comum não lê; admin lê o print e vê o caminho na lista
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
do $$ begin
  if (select count(*) from storage.objects where bucket_id = 'feedback-prints') <> 0 then
    raise exception 'usuário comum leu os prints';
  end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}', true);
do $$ begin
  if (select count(*) from storage.objects where bucket_id = 'feedback-prints'
        and name = 'app/00000000-0000-0000-0000-00000000f001.png') <> 1 then
    raise exception 'admin não leu o print';
  end if;
  if (select print from public.admin_feedback_lista('todos', 100, 0) where message = 'com print')
       is distinct from 'app/00000000-0000-0000-0000-00000000f001.png' then
    raise exception 'lista do admin sem o print';
  end if;
  if (select print from public.admin_feedback_lista('todos', 100, 0) where message = 'sem print') is not null then
    raise exception 'print onde não tem';
  end if;
end $$;
reset role;

do $$ begin
  if coalesce((select public from storage.buckets where id = 'feedback-prints'), true) is not false then
    raise exception 'bucket público';
  end if;
  if (select allowed_mime_types from storage.buckets where id = 'feedback-prints') is distinct from array['image/png'] then
    raise exception 'mime types';
  end if;
end $$;
select 'feedback_print ok' as resultado;
rollback;
