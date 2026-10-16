-- Base do painel admin: histórico de uso por dia, registro das ações do admin
-- e a checagem de admin que toda função admin_* chama primeiro.

-- Um dispositivo ativo num dia = uma linha. É daqui que saem os ativos por
-- período. Só funções security definer leem e escrevem: RLS ligado e sem
-- políticas de propósito (o aviso rls_enabled_no_policy do advisor é esperado).
create table public.device_days (
  device_id uuid not null,
  dia date not null,
  primary key (device_id, dia)
);

alter table public.device_days enable row level security;
revoke all on public.device_days from anon, authenticated;

-- Quantos dias o histórico de uso fica guardado (5 anos).
create function public.dias_historico_uso() returns int
  language sql immutable
  set search_path = ''
as $$ select 1830 $$;

-- Igual à anterior, mais o registro do dia de hoje (fuso de São Paulo).
create or replace function public.device_seen(p_id uuid, p_version text, p_os text)
  returns void
  language sql security definer
  set search_path = ''
as $$
  insert into public.devices (id, app_version, os_version)
  values (p_id, left(coalesce(p_version, ''), 32), left(coalesce(p_os, ''), 64))
  on conflict (id) do update
    set last_seen = now(), app_version = excluded.app_version, os_version = excluded.os_version;

  insert into public.device_days (device_id, dia)
  values (p_id, (now() at time zone 'America/Sao_Paulo')::date)
  on conflict do nothing;
$$;

revoke execute on function public.device_seen(uuid, text, text) from public;
grant execute on function public.device_seen(uuid, text, text) to anon, authenticated;

-- A limpeza diária passa a apagar também o histórico de uso vencido.
create or replace function public.limpar_diagnostico()
  returns void
  language sql security definer
  set search_path = ''
as $$
  delete from public.crashes where created_at < now() - interval '90 days';
  delete from public.device_logs where created_at < now() - interval '90 days';
  delete from public.devices where last_seen < now() - interval '180 days';
  delete from public.device_days where dia < current_date - public.dias_historico_uso();
$$;

revoke execute on function public.limpar_diagnostico() from public, anon, authenticated;

-- O que cada admin fez (liberações etc.). Sem políticas, como device_days:
-- só as funções admin_* mexem aqui.
create table public.admin_log (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  admin uuid references public.profiles (id) on delete set null,
  acao text not null,
  alvo uuid references public.profiles (id) on delete set null,
  detalhes jsonb not null default '{}'
);

alter table public.admin_log enable row level security;
revoke all on public.admin_log from anon, authenticated;

-- Primeira linha de toda função admin_*: quem não é admin leva 42501.
create function public.admin_exigir() returns void
  language plpgsql security definer
  set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'proibido' using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.admin_exigir() from public, anon;
grant execute on function public.admin_exigir() to authenticated;
