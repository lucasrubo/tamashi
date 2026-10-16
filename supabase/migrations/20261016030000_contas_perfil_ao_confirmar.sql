-- Perfil e lugar na fila só nascem quando o e-mail é confirmado, não quando
-- alguém só pede o link mágico (o Supabase cria o auth.users já no pedido,
-- com email_confirmed_at nulo). Quem entra por OAuth já chega confirmado.
create or replace function public.handle_new_user() returns trigger
  language plpgsql security definer set search_path = ''
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  base text := coalesce(meta->>'user_name', meta->>'preferred_username', meta->>'full_name',
                        meta->>'name', split_part(coalesce(new.email, ''), '@', 1));
begin
  if exists (select 1 from public.profiles where id = new.id) then
    return new;
  end if;
  insert into public.profiles (id, username, avatar_url)
  values (new.id, public.sugerir_username(base), coalesce(meta->>'avatar_url', meta->>'picture'));
  if new.email is not null then
    -- Linha já ligada a outra conta com o mesmo e-mail continua com a dona.
    insert into public.waitlist (email, source, user_id)
    values (lower(new.email), 'conta', new.id)
    on conflict (email) do update set user_id = excluded.user_id
      where public.waitlist.user_id is null;
  end if;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row when (new.email_confirmed_at is not null)
  execute function public.handle_new_user();
create trigger on_auth_user_confirmed after update of email_confirmed_at on auth.users
  for each row when (old.email_confirmed_at is null and new.email_confirmed_at is not null)
  execute function public.handle_new_user();

-- A foto aparece para visitantes anônimos (/convite): só https.
alter table public.profiles add constraint profiles_avatar_https
  check (avatar_url is null or avatar_url ~ '^https://');
