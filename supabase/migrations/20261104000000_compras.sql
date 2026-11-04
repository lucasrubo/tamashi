-- Licença vitalícia paga pelo Stripe Checkout. Só o webhook do site (chave
-- secreta) registra a compra: a conta vira dona e entra liberada no beta.
-- RLS ligada e sem políticas em public.compras é intencional: o acesso é só
-- pela função security definer abaixo.
create table public.compras (
  stripe_session text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  valor int not null check (valor >= 0),
  moeda text not null check (moeda ~ '^[a-z]{3}$'),
  created_at timestamptz not null default now()
);
alter table public.compras enable row level security;
revoke all on public.compras from anon, authenticated;

alter table public.profiles add column comprado_em timestamptz;

-- Idempotente: o Stripe pode mandar o mesmo evento mais de uma vez. Conta que
-- não existe mais (excluída entre pagar e o webhook chegar) não é erro, senão o
-- Stripe tentaria de novo para sempre.
create function public.registrar_compra(p_session text, p_user uuid, p_valor int, p_moeda text) returns text
  language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from public.profiles where id = p_user) then return 'sem_conta'; end if;
  insert into public.compras (stripe_session, user_id, valor, moeda)
  values (p_session, p_user, p_valor, lower(p_moeda))
  on conflict (stripe_session) do nothing;
  if not found then return 'repetida'; end if;
  update public.profiles set comprado_em = coalesce(comprado_em, now()), beta = 'liberado' where id = p_user;
  return 'ok';
end;
$$;
revoke execute on function public.registrar_compra(text, uuid, int, text) from public, anon, authenticated;
grant execute on function public.registrar_compra(text, uuid, int, text) to service_role;
