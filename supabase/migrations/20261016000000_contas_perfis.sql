-- Contas do site: um perfil por usuário do Supabase Auth, criado no primeiro
-- login, e o e-mail entra na lista de espera. O usuário edita só username e
-- foto; papel, status no beta e convites só o banco (ou o admin pelo SQL).
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique
    check (username ~ '^[a-z0-9_.]{3,20}$' and username !~ '^\.|\.$'),
  avatar_url text check (avatar_url is null or char_length(avatar_url) <= 500),
  role text not null default 'user' check (role in ('user', 'admin')),
  beta text not null default 'fila' check (beta in ('fila', 'liberado')),
  liberado_em timestamptz,
  convites int not null default 0 check (convites >= 0),
  convidado_por uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (username, avatar_url) on public.profiles to authenticated;

create function public.is_admin() returns boolean
  language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'admin');
$$;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

create policy "lê o próprio perfil" on public.profiles
  for select to authenticated using (id = (select auth.uid()) or public.is_admin());
create policy "edita o próprio perfil" on public.profiles
  for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Username a partir do nome do provedor ou do e-mail, sempre válido e livre.
create function public.sugerir_username(base text) returns text
  language plpgsql set search_path = ''
as $$
declare
  s text := lower(coalesce(base, ''));
  cand text;
  n int := 0;
begin
  s := translate(s, 'áàâãäéèêëíìîïóòôõöúùûüçñ', 'aaaaaeeeeiiiiooooouuuucn');
  s := regexp_replace(s, '[^a-z0-9_.]+', '', 'g');
  s := regexp_replace(left(regexp_replace(s, '^\.+|\.+$', '', 'g'), 16), '^\.+|\.+$', '', 'g');
  if length(s) < 3 then s := 'tama' || s; end if;
  cand := s;
  while exists (select 1 from public.profiles where username = cand) loop
    n := n + 1;
    cand := left(s, 20 - length(n::text)) || n::text;
  end loop;
  return cand;
end;
$$;
revoke execute on function public.sugerir_username(text) from public, anon, authenticated;

-- Quantos convites a conta ganha ao ser liberada.
create function public.convites_ao_liberar() returns int
  language sql immutable set search_path = ''
as $$ select 3 $$;

create function public.profiles_ao_liberar() returns trigger
  language plpgsql set search_path = ''
as $$
begin
  if new.beta = 'liberado' and old.beta is distinct from 'liberado' then
    new.liberado_em := now();
    new.convites := new.convites + public.convites_ao_liberar();
  end if;
  return new;
end;
$$;
create trigger profiles_liberar before update of beta on public.profiles
  for each row execute function public.profiles_ao_liberar();

-- A lista de espera passa a saber de quem é cada e-mail.
alter table public.waitlist
  add column user_id uuid unique references public.profiles (id) on delete cascade;

create function public.handle_new_user() returns trigger
  language plpgsql security definer set search_path = ''
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  base text := coalesce(meta->>'user_name', meta->>'preferred_username', meta->>'full_name',
                        meta->>'name', split_part(coalesce(new.email, ''), '@', 1));
begin
  insert into public.profiles (id, username, avatar_url)
  values (new.id, public.sugerir_username(base), coalesce(meta->>'avatar_url', meta->>'picture'));
  if new.email is not null then
    insert into public.waitlist (email, source, user_id)
    values (lower(new.email), 'conta', new.id)
    on conflict (email) do update set user_id = excluded.user_id;
  end if;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();
