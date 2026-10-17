-- Login no app desktop (parte 4 das contas). O app abre o site com um
-- desafio (PKCE: base64url do sha256 de um segredo que só ele tem); logado,
-- o site cria um código de uso único e abre tamashi://entrar?codigo=...; o
-- app troca código + segredo por um token de sessão próprio, guardado no PC
-- (o banco só tem o hash). Com o token o app lê o perfil e sai da conta.
-- O dispositivo fica ligado ao usuário (devices.user_id).

create table public.app_login_codigos (
  codigo_hash text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  desafio text not null check (desafio ~ '^[A-Za-z0-9_-]{43}$'),
  created_at timestamptz not null default now(),
  usado_em timestamptz
);

alter table public.app_login_codigos enable row level security;
revoke all on public.app_login_codigos from anon, authenticated;

create table public.app_sessoes (
  id bigint generated always as identity primary key,
  token_hash text not null unique,
  user_id uuid not null references public.profiles (id) on delete cascade,
  device_id uuid,
  created_at timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  revogada_em timestamptz
);

create index app_sessoes_user_idx on public.app_sessoes (user_id);

alter table public.app_sessoes enable row level security;
revoke all on public.app_sessoes from anon, authenticated;

alter table public.devices
  add column user_id uuid references public.profiles (id) on delete set null;

create index devices_user_idx on public.devices (user_id);

-- sha256 em hex (o que fica no banco no lugar do código e do token).
create function public.app_hash(p text) returns text
  language sql immutable set search_path = ''
as $$
  select encode(extensions.digest(convert_to(p, 'UTF8'), 'sha256'), 'hex');
$$;

revoke execute on function public.app_hash(text) from public, anon, authenticated;

-- Logado no site: cria o código que o site manda para o app. Vale 5 minutos
-- e uma vez só. Devolve null sem login ou com desafio fora do formato.
create function public.app_login_criar(p_desafio text)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_codigo text;
begin
  if v_user is null or p_desafio is null or p_desafio !~ '^[A-Za-z0-9_-]{43}$' then
    return null;
  end if;
  -- Códigos velhos (usados ou vencidos) não servem para nada.
  delete from public.app_login_codigos c
   where c.user_id = v_user and (c.usado_em is not null or c.created_at < now() - interval '5 minutes');
  v_codigo := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.app_login_codigos (codigo_hash, user_id, desafio)
  values (public.app_hash(v_codigo), v_user, p_desafio);
  return v_codigo;
end;
$$;

revoke execute on function public.app_login_criar(text) from public, anon;
grant execute on function public.app_login_criar(text) to authenticated;

-- O app troca o código pelo token: só com o segredo do desafio, dentro de 5
-- minutos e uma vez. Liga o dispositivo ao usuário. Devolve null se algo
-- não bate (o app pede para entrar de novo).
create function public.app_login_trocar(p_codigo text, p_verificador text, p_dispositivo uuid)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_row public.app_login_codigos;
  v_desafio text;
  v_token text;
begin
  if p_codigo is null or p_verificador is null or char_length(p_verificador) not between 43 and 128 then
    return null;
  end if;
  select * into v_row from public.app_login_codigos c
   where c.codigo_hash = public.app_hash(p_codigo) for update;
  if not found or v_row.usado_em is not null or v_row.created_at < now() - interval '5 minutes' then
    return null;
  end if;
  v_desafio := rtrim(translate(encode(extensions.digest(convert_to(p_verificador, 'UTF8'), 'sha256'), 'base64'),
                               '+/', '-_'), '=');
  if v_desafio <> v_row.desafio then
    return null;
  end if;

  update public.app_login_codigos c set usado_em = now() where c.codigo_hash = v_row.codigo_hash;
  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.app_sessoes (token_hash, user_id, device_id)
  values (public.app_hash(v_token), v_row.user_id, p_dispositivo);
  if p_dispositivo is not null then
    update public.devices d set user_id = v_row.user_id where d.id = p_dispositivo;
  end if;
  return v_token;
end;
$$;

revoke execute on function public.app_login_trocar(text, text, uuid) from public;
grant execute on function public.app_login_trocar(text, text, uuid) to anon, authenticated;

-- Perfil de quem está logado no app, pelo token. Sem linha = token inválido
-- ou revogado (o app sai da conta). Na fila, a posição e o total.
create function public.app_eu(p_token text)
  returns table (
    username text,
    avatar_url text,
    email text,
    beta text,
    liberado_em timestamptz,
    posicao bigint,
    total bigint
  )
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_user uuid;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return;
  end if;
  update public.app_sessoes s set last_seen = now()
   where s.token_hash = public.app_hash(p_token) and s.revogada_em is null
  returning s.user_id into v_user;
  if v_user is null then
    return;
  end if;

  return query
  with fila as (
    select w.user_id, row_number() over (order by w.created_at, w.id) as pos
      from public.waitlist w
      left join public.profiles p on p.id = w.user_id
     where p.id is null or p.beta = 'fila'
  )
  select p.username, p.avatar_url, u.email::text, p.beta, p.liberado_em,
         (select f.pos from fila f where f.user_id = p.id),
         case when p.beta = 'fila' then (select count(*) from fila) end
    from public.profiles p
    left join auth.users u on u.id = p.id
   where p.id = v_user;
end;
$$;

revoke execute on function public.app_eu(text) from public;
grant execute on function public.app_eu(text) to anon, authenticated;

-- Sair da conta no app: o token deixa de valer.
create function public.app_sair(p_token text)
  returns void
  language sql security definer
  set search_path = ''
as $$
  update public.app_sessoes s set revogada_em = now()
   where s.token_hash = public.app_hash(p_token) and s.revogada_em is null;
$$;

revoke execute on function public.app_sair(text) from public;
grant execute on function public.app_sair(text) to anon, authenticated;

-- Feedback mandado pelo app logado vai com a conta (e o dispositivo).
alter table public.feedback
  add column user_id uuid references public.profiles (id) on delete set null;

create function public.app_feedback(p_token text, p_kind text, p_message text, p_app_version text,
                                    p_os_version text, p_dispositivo uuid)
  returns boolean
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_user uuid;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return false;
  end if;
  select s.user_id into v_user from public.app_sessoes s
   where s.token_hash = public.app_hash(p_token) and s.revogada_em is null;
  if v_user is null then
    return false;
  end if;
  insert into public.feedback (kind, message, app_version, os_version, device_id, user_id)
  values (case when p_kind = 'bug' then 'bug' else 'ideia' end, left(btrim(p_message), 2000),
          left(coalesce(p_app_version, ''), 32), left(coalesce(p_os_version, ''), 64), p_dispositivo, v_user);
  return true;
end;
$$;

revoke execute on function public.app_feedback(text, text, text, text, text, uuid) from public;
grant execute on function public.app_feedback(text, text, text, text, text, uuid) to anon, authenticated;
