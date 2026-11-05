-- Convite vira indicação: cada conta tem um link fixo (codigo_convite), que
-- serve quantas vezes for. Quem entra por ele só fica ligado a quem convidou
-- (convidado_por, convidado_em), para prêmios ou badges no futuro; não libera
-- nada. Códigos antigos de public.convites continuam valendo e ligam ao dono.
alter table public.profiles
  add column codigo_convite text unique default public.gerar_codigo()
    check (codigo_convite ~ '^[A-HJ-NP-Za-km-z2-9]{10}$'),
  add column convidado_em timestamptz;

-- Quem já foi ligado por um convite antigo guarda a data do uso.
update public.profiles p set convidado_em = c.usado_em
  from public.convites c
 where c.usado_por = p.id and p.convidado_por is not null and p.convidado_em is null;

-- Dono de um código: o link fixo ou um convite antigo.
create function public.dono_do_convite(p_codigo text) returns uuid
  language sql stable security definer set search_path = ''
as $$
  select coalesce(
    (select id from public.profiles where codigo_convite = p_codigo),
    (select dono from public.convites where codigo = p_codigo)
  );
$$;
revoke execute on function public.dono_do_convite(text) from public, anon, authenticated;

-- A página do convite: de quem é. usado fica sempre falso (o link não se gasta).
create or replace function public.convite_info(p_codigo text)
  returns table (dono_username text, dono_avatar text, usado boolean)
  language sql stable security definer set search_path = ''
as $$
  select p.username, p.avatar_url, false
    from public.profiles p
   where p.id = public.dono_do_convite(p_codigo);
$$;

-- Liga a conta a quem convidou. Devolve ok | invalido | proprio | ja_vinculado.
create or replace function public.resgatar_convite(p_codigo text) returns text
  language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  v_dono uuid;
  v_atual uuid;
begin
  if uid is null then return 'invalido'; end if;
  v_dono := public.dono_do_convite(p_codigo);
  if v_dono is null then return 'invalido'; end if;
  if v_dono = uid then return 'proprio'; end if;
  select convidado_por into v_atual from public.profiles where id = uid for update;
  if v_atual is not null then return 'ja_vinculado'; end if;
  update public.profiles set convidado_por = v_dono, convidado_em = now() where id = uid;
  return 'ok';
end;
$$;

-- O link da própria pessoa e quem entrou por ele, mais novo primeiro.
create function public.meu_link_convite() returns text
  language sql stable security definer set search_path = ''
as $$
  select codigo_convite from public.profiles where id = (select auth.uid());
$$;
create function public.meus_convidados()
  returns table (username text, avatar_url text, convidado_em timestamptz)
  language sql stable security definer set search_path = ''
as $$
  select p.username, p.avatar_url, p.convidado_em
    from public.profiles p
   where p.convidado_por = (select auth.uid())
   order by p.convidado_em desc nulls last;
$$;
revoke execute on function public.meu_link_convite(), public.meus_convidados() from public, anon;
grant execute on function public.meu_link_convite(), public.meus_convidados() to authenticated;

-- O saldo de convites não existe mais.
revoke execute on function public.criar_convite() from authenticated;

-- A lista do admin ganha quem convidou cada um e quantos cada um trouxe.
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
    convidado_por text,
    convidados int,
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
         (select c.username from public.profiles c where c.id = p.convidado_por),
         (select count(*)::int from public.profiles c where c.convidado_por = p.id),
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
