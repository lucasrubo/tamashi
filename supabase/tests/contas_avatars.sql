begin;
insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'foto@teste.dev', '{}', 'authenticated', 'authenticated', now());

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);
insert into storage.objects (bucket_id, name, owner_id)
  values ('avatars', '00000000-0000-0000-0000-0000000000d1/1.png', '00000000-0000-0000-0000-0000000000d1');
do $$ begin
  if coalesce((select count(*) from storage.objects
               where bucket_id = 'avatars' and name = '00000000-0000-0000-0000-0000000000d1/1.png'), 0) <> 1 then
    raise exception 'não leu a própria foto';
  end if;
  begin
    insert into storage.objects (bucket_id, name, owner_id)
      values ('avatars', '00000000-0000-0000-0000-0000000000ff/1.png', '00000000-0000-0000-0000-0000000000d1');
    raise exception 'gravou na pasta de outro';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
do $$ begin
  if coalesce((select public from storage.buckets where id = 'avatars'), false) is not true then
    raise exception 'bucket não público';
  end if;
  if (select file_size_limit from storage.buckets where id = 'avatars') is distinct from 2097152 then
    raise exception 'limite';
  end if;
  if (select allowed_mime_types from storage.buckets where id = 'avatars')
       is distinct from array['image/png', 'image/jpeg', 'image/webp'] then
    raise exception 'mime types';
  end if;
  if (select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects'
        and policyname like 'avatar: %') is distinct from 4 then
    raise exception 'policies';
  end if;
end $$;
select 'contas_avatars ok' as resultado;
rollback;
