-- Licença: criar conta é grátis; baixar o Tamashi exige licença, paga
-- (comprado_em, pelo Stripe) ou de brinde (brinde_em, dada pelo admin e
-- revogável). Quem já tinha conta quando o pagamento entrou ganha o brinde.
alter table public.profiles add column brinde_em timestamptz;

update public.profiles set brinde_em = now() where comprado_em is null;

-- Dá (p_dar) ou revoga o brinde de um perfil e registra em admin_log.
-- Devolve ok | ja_estava | inexistente. Revogar não mexe na compra.
create function public.admin_brinde(p_user uuid, p_dar boolean)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_brinde timestamptz;
begin
  perform public.admin_exigir();

  select p.brinde_em into v_brinde from public.profiles p where p.id = p_user for update;
  if not found then
    return 'inexistente';
  end if;
  if (v_brinde is not null) = p_dar then
    return 'ja_estava';
  end if;

  update public.profiles p set brinde_em = case when p_dar then now() end where p.id = p_user;
  insert into public.admin_log (admin, acao, alvo)
  values (auth.uid(), case when p_dar then 'dar_brinde' else 'revogar_brinde' end, p_user);
  return 'ok';
end;
$$;

revoke execute on function public.admin_brinde(uuid, boolean) from public, anon;
grant execute on function public.admin_brinde(uuid, boolean) to authenticated;

-- Quantos pagaram, quantos têm brinde e quantos não têm licença.
create function public.admin_licencas()
  returns table (pagos bigint, brinde bigint, sem_licenca bigint)
  language plpgsql stable security definer
  set search_path = ''
as $$
begin
  perform public.admin_exigir();
  return query
  select count(*) filter (where p.comprado_em is not null),
         count(*) filter (where p.comprado_em is null and p.brinde_em is not null),
         count(*) filter (where p.comprado_em is null and p.brinde_em is null)
  from public.profiles p;
end;
$$;

revoke execute on function public.admin_licencas() from public, anon;
grant execute on function public.admin_licencas() to authenticated;

-- A lista do admin ganha a licença de cada um e os filtros por licença:
-- todos | fila | liberado | pago | brinde | sem_licenca.
drop function public.admin_usuarios(text, text, int, int);

create function public.admin_usuarios(p_busca text, p_filtro text, p_limite int, p_offset int)
  returns table (
    id uuid,
    username text,
    email text,
    avatar_url text,
    beta text,
    liberado_em timestamptz,
    convites int,
    created_at timestamptz,
    provedores text[],
    dispositivos int,
    ultimo_uso timestamptz,
    versao text,
    comprado_em timestamptz,
    brinde_em timestamptz,
    total bigint
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_busca text := nullif(btrim(coalesce(p_busca, '')), '');
  v_padrao text;
  v_limite int := least(greatest(coalesce(p_limite, 50), 1), 100);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
begin
  perform public.admin_exigir();

  if p_filtro is null or p_filtro not in ('todos', 'fila', 'liberado', 'pago', 'brinde', 'sem_licenca') then
    raise exception 'filtro inválido: %', p_filtro using errcode = '22023';
  end if;

  if v_busca is not null then
    v_padrao := '%' || replace(replace(replace(v_busca, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  end if;

  return query
  select p.id, p.username, u.email::text, p.avatar_url, p.beta, p.liberado_em, p.convites, p.created_at,
         coalesce((select array_agg(distinct i.provider order by i.provider)
                   from auth.identities i
                   where i.user_id = p.id), '{}'::text[]),
         (select count(*)::int from (
            select d.id from public.devices d where d.user_id = p.id
            union
            select s.device_id from public.app_sessoes s
             where s.user_id = p.id and s.revogada_em is null and s.device_id is not null
          ) x),
         greatest((select max(d.last_seen) from public.devices d where d.user_id = p.id),
                  (select max(s.last_seen) from public.app_sessoes s where s.user_id = p.id and s.revogada_em is null)),
         (select d.app_version from public.devices d where d.user_id = p.id order by d.last_seen desc limit 1),
         p.comprado_em, p.brinde_em,
         count(*) over ()
  from public.profiles p
  left join auth.users u on u.id = p.id
  where (p_filtro = 'todos'
         or (p_filtro in ('fila', 'liberado') and p.beta = p_filtro)
         or (p_filtro = 'pago' and p.comprado_em is not null)
         or (p_filtro = 'brinde' and p.comprado_em is null and p.brinde_em is not null)
         or (p_filtro = 'sem_licenca' and p.comprado_em is null and p.brinde_em is null))
    and (v_padrao is null
         or p.username ilike v_padrao escape '\'
         or u.email ilike v_padrao escape '\')
  order by p.created_at desc, p.id
  limit v_limite offset v_offset;
end;
$$;

revoke execute on function public.admin_usuarios(text, text, int, int) from public, anon;
grant execute on function public.admin_usuarios(text, text, int, int) to authenticated;
