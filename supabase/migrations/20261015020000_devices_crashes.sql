-- Cada Tamashi instalado ganha um id (UUID gerado na primeira subida, no
-- registro do Windows). Ele vai junto no feedback e nos crashes, para saber
-- quem mandou o quê; mais para frente os usuários com login se ligam aos
-- dispositivos. Ninguém lê nada disto pela chave publicável: é para o
-- painel (e um futuro admin).

create table public.devices (
  id uuid primary key,
  first_seen timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  app_version text not null default '' check (char_length(app_version) <= 32),
  os_version text not null default '' check (char_length(os_version) <= 64)
);

alter table public.devices enable row level security;

-- O app avisa que está vivo a cada subida: cria ou atualiza a linha dele.
create function public.device_seen(p_id uuid, p_version text, p_os text)
  returns void
  language sql security definer
  set search_path = ''
as $$
  insert into public.devices (id, app_version, os_version)
  values (p_id, left(coalesce(p_version, ''), 32), left(coalesce(p_os, ''), 64))
  on conflict (id) do update
    set last_seen = now(), app_version = excluded.app_version, os_version = excluded.os_version;
$$;

revoke execute on function public.device_seen(uuid, text, text) from public;
grant execute on function public.device_seen(uuid, text, text) to anon, authenticated;

alter table public.feedback add column device_id uuid;
comment on column public.feedback.device_id is 'Dispositivo que mandou (devices.id)';

-- Crash: o vigia do app (tamashi.exe --watchdog) manda quando o shell cai,
-- com onde caiu, a pilha e o final do log. O app só insere.
create table public.crashes (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  device_id uuid,
  app_version text not null default '' check (char_length(app_version) <= 32),
  os_version text not null default '' check (char_length(os_version) <= 64),
  exit_code text not null default '' check (char_length(exit_code) <= 16),
  exception text not null default '' check (char_length(exception) <= 16),
  location text not null default '' check (char_length(location) <= 300),
  stack text not null default '' check (char_length(stack) <= 6000),
  log_tail text not null default '' check (char_length(log_tail) <= 20000),
  uptime_s integer not null default 0,
  crashed_at timestamptz
);

create index crashes_created_at_idx on public.crashes (created_at desc);
create index crashes_device_idx on public.crashes (device_id);

alter table public.crashes enable row level security;

create policy "app envia crash"
  on public.crashes for insert
  to anon, authenticated
  with check (true);

-- Log do app: grava em arquivo (funciona offline) e de tempos em tempos
-- sobe o trecho novo, quando tem internet.
create table public.device_logs (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  device_id uuid,
  app_version text not null default '' check (char_length(app_version) <= 32),
  content text not null check (char_length(content) between 1 and 65536)
);

create index device_logs_device_idx on public.device_logs (device_id, created_at desc);

alter table public.device_logs enable row level security;

create policy "app envia log"
  on public.device_logs for insert
  to anon, authenticated
  with check (true);
