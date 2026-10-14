-- Lista de espera do site (beta fechado). O site só insere, com a chave
-- publicável; ler a lista exige a chave secreta (painel ou SQL).
create table public.waitlist (
  id bigint generated always as identity primary key,
  email text not null unique
    check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  source text not null default 'site',
  created_at timestamptz not null default now()
);

alter table public.waitlist enable row level security;

create policy "qualquer um entra na lista de espera"
  on public.waitlist for insert
  to anon
  with check (source = 'site');
