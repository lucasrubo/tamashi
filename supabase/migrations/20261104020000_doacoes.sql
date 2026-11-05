-- Doações: além da licença, quem quiser apoia com o valor que escolher no
-- Stripe Checkout. Só o webhook do site (chave secreta) registra; doar não
-- dá licença. RLS ligada e sem políticas é intencional: acesso só pelas funções.
create table public.doacoes (
  stripe_session text primary key,
  user_id uuid references public.profiles (id) on delete set null,
  valor int not null check (valor > 0),
  moeda text not null check (moeda ~ '^[a-z]{3}$'),
  created_at timestamptz not null default now()
);
alter table public.doacoes enable row level security;
revoke all on public.doacoes from anon, authenticated;

-- Idempotente como registrar_compra. Conta excluída antes do webhook chegar
-- não perde a doação: fica sem dono. Devolve ok | repetida.
create function public.registrar_doacao(p_session text, p_user uuid, p_valor int, p_moeda text) returns text
  language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.doacoes (stripe_session, user_id, valor, moeda)
  values (p_session, (select id from public.profiles where id = p_user), p_valor, lower(p_moeda))
  on conflict (stripe_session) do nothing;
  if not found then return 'repetida'; end if;
  return 'ok';
end;
$$;
revoke execute on function public.registrar_doacao(text, uuid, int, text) from public, anon, authenticated;
grant execute on function public.registrar_doacao(text, uuid, int, text) to service_role;

-- Quanto a própria pessoa já doou (para o agradecimento na conta).
create function public.minhas_doacoes() returns table (quantas bigint, total bigint)
  language sql stable security definer set search_path = ''
as $$
  select count(*), coalesce(sum(valor), 0) from public.doacoes where user_id = (select auth.uid());
$$;
revoke execute on function public.minhas_doacoes() from public, anon;
grant execute on function public.minhas_doacoes() to authenticated;

-- Resumo para o admin: quantas doações e o total, em centavos de dólar.
create function public.admin_doacoes() returns table (quantas bigint, doadores bigint, total bigint)
  language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.admin_exigir();
  return query select count(*), count(distinct d.user_id), coalesce(sum(d.valor), 0)::bigint from public.doacoes d;
end;
$$;
revoke execute on function public.admin_doacoes() from public, anon;
grant execute on function public.admin_doacoes() to authenticated;
