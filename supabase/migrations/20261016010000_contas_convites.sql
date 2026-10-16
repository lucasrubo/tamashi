-- Convites: quem é liberado no beta ganha alguns e chama amigos, que entram
-- já liberados. Tabela sem acesso direto; só pelas funções.
-- RLS ligada e sem políticas em public.convites é intencional: o acesso é só
-- pelas funções security definer abaixo.
create table public.convites (
  codigo text primary key check (codigo ~ '^[A-HJ-NP-Za-km-z2-9]{10}$'),
  dono uuid not null references public.profiles (id) on delete cascade,
  usado_por uuid unique references public.profiles (id) on delete set null,
  usado_em timestamptz,
  created_at timestamptz not null default now()
);
alter table public.convites enable row level security;
revoke all on public.convites from anon, authenticated;

create function public.gerar_codigo() returns text
  language plpgsql volatile set search_path = ''
as $$
declare
  alfabeto constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  bytes bytea := extensions.gen_random_bytes(10);
  c text := '';
begin
  for i in 0..9 loop
    c := c || substr(alfabeto, 1 + (get_byte(bytes, i) % length(alfabeto)), 1);
  end loop;
  return c;
end;
$$;
revoke execute on function public.gerar_codigo() from public, anon, authenticated;

create function public.criar_convite() returns text
  language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  c text;
begin
  update public.profiles set convites = convites - 1
   where id = uid and beta = 'liberado' and convites > 0;
  if not found then raise exception 'sem convites'; end if;
  loop
    c := public.gerar_codigo();
    begin
      insert into public.convites (codigo, dono) values (c, uid);
      exit;
    exception when unique_violation then
      -- código repetido: tenta outro
    end;
  end loop;
  return c;
end;
$$;

create function public.resgatar_convite(p_codigo text) returns text
  language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  conv public.convites;
  meu_beta text;
begin
  if uid is null then return 'invalido'; end if;
  select * into conv from public.convites where codigo = p_codigo for update;
  if not found then return 'invalido'; end if;
  if conv.dono = uid then return 'proprio'; end if;
  -- usado_em decide: usado_por vira nulo se quem usou excluir a conta.
  if conv.usado_em is not null then return 'usado'; end if;
  select beta into meu_beta from public.profiles where id = uid for update;
  if meu_beta = 'liberado' then return 'ja_liberado'; end if;
  update public.convites set usado_por = uid, usado_em = now() where codigo = p_codigo;
  update public.profiles set beta = 'liberado', convidado_por = conv.dono where id = uid;
  return 'ok';
end;
$$;

create function public.posicao_na_fila() returns table (posicao bigint, total bigint)
  language sql stable security definer set search_path = ''
as $$
  with fila as (
    select w.user_id, row_number() over (order by w.created_at, w.id) as pos
      from public.waitlist w
      left join public.profiles p on p.id = w.user_id
     where p.id is null or p.beta = 'fila'
  )
  select f.pos, (select count(*) from fila) from fila f where f.user_id = (select auth.uid());
$$;

create function public.meus_convites()
  returns table (codigo text, created_at timestamptz, usado_em timestamptz, usado_por_username text)
  language sql stable security definer set search_path = ''
as $$
  select c.codigo, c.created_at, c.usado_em, p.username
    from public.convites c
    left join public.profiles p on p.id = c.usado_por
   where c.dono = (select auth.uid())
   order by c.created_at desc;
$$;

create function public.convite_info(p_codigo text)
  returns table (dono_username text, dono_avatar text, usado boolean)
  language sql stable security definer set search_path = ''
as $$
  select p.username, p.avatar_url, c.usado_em is not null
    from public.convites c join public.profiles p on p.id = c.dono
   where c.codigo = p_codigo;
$$;

revoke execute on function public.criar_convite(), public.resgatar_convite(text), public.posicao_na_fila(),
  public.meus_convites(), public.convite_info(text) from public;
grant execute on function public.criar_convite(), public.resgatar_convite(text), public.posicao_na_fila(),
  public.meus_convites(), public.convite_info(text) to authenticated;
grant execute on function public.convite_info(text) to anon;
