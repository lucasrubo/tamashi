-- Usuários no painel admin: a lista (com busca e filtro do beta), liberar
-- alguém da fila (o trigger profiles_liberar dá os convites) com registro em
-- admin_log, e as últimas ações dos admins. Toda função começa por
-- admin_exigir() (quem não é admin leva 42501).

-- Perfis, mais novos primeiro. p_busca procura (ilike) no username ou no
-- e-mail; %, _ e \ do termo valem como texto. p_filtro: todos | fila |
-- liberado. p_limite 1..100, p_offset >= 0. total = quantos passam no filtro.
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

  if p_filtro is null or p_filtro not in ('todos', 'fila', 'liberado') then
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
         count(*) over ()
  from public.profiles p
  left join auth.users u on u.id = p.id
  where (p_filtro = 'todos' or p.beta = p_filtro)
    and (v_padrao is null
         or p.username ilike v_padrao escape '\'
         or u.email ilike v_padrao escape '\')
  order by p.created_at desc, p.id
  limit v_limite offset v_offset;
end;
$$;

revoke execute on function public.admin_usuarios(text, text, int, int) from public, anon;
grant execute on function public.admin_usuarios(text, text, int, int) to authenticated;

-- Libera um perfil da fila do beta e registra quem liberou.
-- Devolve ok | ja_liberado | inexistente.
create function public.admin_liberar(p_user uuid)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_beta text;
begin
  perform public.admin_exigir();

  select p.beta into v_beta from public.profiles p where p.id = p_user for update;
  if not found then
    return 'inexistente';
  end if;
  if v_beta = 'liberado' then
    return 'ja_liberado';
  end if;

  update public.profiles p set beta = 'liberado' where p.id = p_user;
  insert into public.admin_log (admin, acao, alvo) values (auth.uid(), 'liberar', p_user);
  return 'ok';
end;
$$;

revoke execute on function public.admin_liberar(uuid) from public, anon;
grant execute on function public.admin_liberar(uuid) to authenticated;

-- As últimas p_limite (1..50) ações dos admins, mais recentes primeiro.
create function public.admin_log_recente(p_limite int)
  returns table (created_at timestamptz, admin_username text, acao text, alvo_username text)
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_limite int := least(greatest(coalesce(p_limite, 10), 1), 50);
begin
  perform public.admin_exigir();

  return query
  select l.created_at, a.username, l.acao, t.username
  from public.admin_log l
  left join public.profiles a on a.id = l.admin
  left join public.profiles t on t.id = l.alvo
  order by l.created_at desc, l.id desc
  limit v_limite;
end;
$$;

revoke execute on function public.admin_log_recente(int) from public, anon;
grant execute on function public.admin_log_recente(int) to authenticated;
