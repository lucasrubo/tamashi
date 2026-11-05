begin;

-- meus_feedbacks: cada um vê só os seus; anônimo não chama.
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000f1', 'fb1@teste.dev', '{}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000f2', 'fb2@teste.dev', '{}', 'authenticated', 'authenticated', now());
insert into public.feedback (kind, message, status, user_id) values
  ('bug', 'do primeiro', 'novo', '00000000-0000-0000-0000-0000000000f1'),
  ('ideia', 'do segundo', 'novo', '00000000-0000-0000-0000-0000000000f2');

set local role anon;
do $$ begin
  begin
    perform public.meus_feedbacks();
    raise exception 'anon chamou meus_feedbacks';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
do $$ begin
  if (select count(*) from public.meus_feedbacks()) <> 1 then raise exception 'viu feedback dos outros'; end if;
  if (select message from public.meus_feedbacks()) <> 'do primeiro' then raise exception 'feedback errado'; end if;
end $$;
reset role;

select 'meus_feedbacks ok' as resultado;
rollback;
