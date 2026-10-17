-- Usuários no admin com os dispositivos de cada um (login no app, parte 4):
-- quantos, quando foi o último uso e a versão do app no mais recente.
-- Conta os ligados em devices.user_id e os das sessões do app ainda
-- válidas (quem desligou os relatórios não tem linha em devices).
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
         (select count(*)::int from (
            select d.id from public.devices d where d.user_id = p.id
            union
            select s.device_id from public.app_sessoes s
             where s.user_id = p.id and s.revogada_em is null and s.device_id is not null
          ) x),
         greatest((select max(d.last_seen) from public.devices d where d.user_id = p.id),
                  (select max(s.last_seen) from public.app_sessoes s where s.user_id = p.id and s.revogada_em is null)),
         (select d.app_version from public.devices d where d.user_id = p.id order by d.last_seen desc limit 1),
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
