-- Números do painel admin: resumo de cima, séries para os gráficos, crashes
-- agrupados e o resumo do feedback. Toda função começa por admin_exigir()
-- (quem não é admin leva 42501). Dias contados no fuso de São Paulo; a semana
-- começa na segunda (date_trunc('week')).

-- Uma linha com os números do topo do painel. "7d" = hoje e os 6 dias antes
-- (dias de São Paulo); crashes_24h/7d contam por horas corridas.
create function public.admin_resumo()
  returns table (
    cadastros_hoje bigint,
    cadastros_7d bigint,
    cadastros_30d bigint,
    cadastros_365d bigint,
    cadastros_total bigint,
    ativos_hoje bigint,
    ativos_7d bigint,
    ativos_30d bigint,
    dispositivos_total bigint,
    crashes_24h bigint,
    crashes_7d bigint,
    feedback_novos bigint,
    fila bigint,
    liberados bigint,
    uso_desde date
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_hoje date := (now() at time zone 'America/Sao_Paulo')::date;
begin
  perform public.admin_exigir();

  return query
  with cad as (
    select (p.created_at at time zone 'America/Sao_Paulo')::date as dia
    from public.profiles p
  )
  select
    (select count(*) from cad where cad.dia = v_hoje)::bigint,
    (select count(*) from cad where cad.dia >= v_hoje - 6)::bigint,
    (select count(*) from cad where cad.dia >= v_hoje - 29)::bigint,
    (select count(*) from cad where cad.dia >= v_hoje - 364)::bigint,
    (select count(*) from cad)::bigint,
    (select count(distinct d.device_id) from public.device_days d where d.dia = v_hoje)::bigint,
    (select count(distinct d.device_id) from public.device_days d where d.dia >= v_hoje - 6)::bigint,
    (select count(distinct d.device_id) from public.device_days d where d.dia >= v_hoje - 29)::bigint,
    (select count(*) from public.devices dv)::bigint,
    (select count(*) from public.crashes c where c.created_at >= now() - interval '24 hours')::bigint,
    (select count(*) from public.crashes c where c.created_at >= now() - interval '7 days')::bigint,
    (select count(*) from public.feedback f where f.status = 'novo')::bigint,
    ((select count(*) from public.profiles p where p.beta = 'fila')
      + (select count(*) from public.waitlist w where w.user_id is null))::bigint,
    (select count(*) from public.profiles p where p.beta = 'liberado')::bigint,
    (select min(d.dia) from public.device_days d)::date;
end;
$$;

revoke execute on function public.admin_resumo() from public, anon;
grant execute on function public.admin_resumo() to authenticated;

-- Série de um número por período, com 0 nos períodos sem dado.
-- p_metrica: cadastros | ativos | crashes. p_grao: dia | semana | mes | ano.
-- Vai do início do período de p_de (no máximo 5 anos antes de p_ate) até p_ate.
-- Ativos = dispositivos distintos com dia de uso no período.
create function public.admin_serie(p_metrica text, p_grao text, p_de date, p_ate date)
  returns table (periodo date, valor bigint)
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_unidade text;
  v_ate date;
  v_de date;
  v_ini date;
begin
  perform public.admin_exigir();

  if p_metrica is null or p_metrica not in ('cadastros', 'ativos', 'crashes') then
    raise exception 'métrica inválida: %', p_metrica using errcode = '22023';
  end if;

  v_unidade := case p_grao
    when 'dia' then 'day'
    when 'semana' then 'week'
    when 'mes' then 'month'
    when 'ano' then 'year'
  end;
  if v_unidade is null then
    raise exception 'grão inválido: %', p_grao using errcode = '22023';
  end if;

  v_ate := coalesce(p_ate, (now() at time zone 'America/Sao_Paulo')::date);
  v_de := greatest(coalesce(p_de, v_ate), (v_ate - interval '5 years')::date);
  v_ini := date_trunc(v_unidade, v_de::timestamp)::date;

  return query
  with eventos as (
    select (p.created_at at time zone 'America/Sao_Paulo')::date as dia, null::uuid as dispositivo
    from public.profiles p
    where p_metrica = 'cadastros'
      and (p.created_at at time zone 'America/Sao_Paulo')::date between v_ini and v_ate
    union all
    select d.dia, d.device_id
    from public.device_days d
    where p_metrica = 'ativos'
      and d.dia between v_ini and v_ate
    union all
    select (c.created_at at time zone 'America/Sao_Paulo')::date, null::uuid
    from public.crashes c
    where p_metrica = 'crashes'
      and (c.created_at at time zone 'America/Sao_Paulo')::date between v_ini and v_ate
  ),
  agregado as (
    select date_trunc(v_unidade, e.dia::timestamp)::date as inicio,
           case when p_metrica = 'ativos' then count(distinct e.dispositivo) else count(*) end as total
    from eventos e
    group by date_trunc(v_unidade, e.dia::timestamp)::date
  )
  select g.inicio::date, coalesce(a.total, 0)::bigint
  from generate_series(v_ini::timestamp, v_ate::timestamp, ('1 ' || v_unidade)::interval) as g(inicio)
  left join agregado a on a.inicio = g.inicio::date
  order by g.inicio;
end;
$$;

revoke execute on function public.admin_serie(text, text, date, date) from public, anon;
grant execute on function public.admin_serie(text, text, date, date) to authenticated;

-- Crashes dos últimos p_dias (1..90) agrupados por onde caiu, exceção e
-- versão; o grupo que caiu por último vem primeiro.
create function public.admin_crash_grupos(p_dias int)
  returns table (
    location text,
    exception text,
    app_version text,
    total bigint,
    dispositivos bigint,
    primeiro timestamptz,
    ultimo timestamptz
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_dias int := least(greatest(coalesce(p_dias, 30), 1), 90);
begin
  perform public.admin_exigir();

  return query
  select c.location, c.exception, c.app_version,
         count(*)::bigint,
         count(distinct c.device_id)::bigint,
         min(c.created_at),
         max(c.created_at)
  from public.crashes c
  where c.created_at >= now() - make_interval(days => v_dias)
  group by c.location, c.exception, c.app_version
  order by max(c.created_at) desc;
end;
$$;

revoke execute on function public.admin_crash_grupos(int) from public, anon;
grant execute on function public.admin_crash_grupos(int) to authenticated;

-- Os últimos crashes (1..20) de um grupo, mais recentes primeiro.
create function public.admin_crash_detalhe(p_location text, p_exception text, p_versao text, p_limite int)
  returns table (
    created_at timestamptz,
    os_version text,
    exit_code text,
    uptime_s int,
    stack text,
    log_tail text
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_limite int := least(greatest(coalesce(p_limite, 10), 1), 20);
begin
  perform public.admin_exigir();

  return query
  select c.created_at, c.os_version, c.exit_code, c.uptime_s::int, c.stack, c.log_tail
  from public.crashes c
  where c.location = p_location
    and c.exception = p_exception
    and c.app_version = p_versao
    and c.created_at >= now() - interval '90 days'
  order by c.created_at desc
  limit v_limite;
end;
$$;

revoke execute on function public.admin_crash_detalhe(text, text, text, int) from public, anon;
grant execute on function public.admin_crash_detalhe(text, text, text, int) to authenticated;

-- Quantos feedbacks por tipo (bug | ideia) e por status.
create function public.admin_feedback_resumo()
  returns table (dimensao text, valor text, total bigint)
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.admin_exigir();

  return query
  select 'tipo'::text, f.kind, count(*)::bigint
  from public.feedback f
  group by f.kind
  union all
  select 'status'::text, f.status, count(*)::bigint
  from public.feedback f
  group by f.status
  order by 1, 2;
end;
$$;

revoke execute on function public.admin_feedback_resumo() from public, anon;
grant execute on function public.admin_feedback_resumo() to authenticated;
