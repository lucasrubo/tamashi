-- Feedback enviado pela Config do Tamashi (bug ou ideia). O app só insere:
-- ninguém lê pela chave publicável; você lê pelo painel do Supabase.
create table public.feedback (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  kind text not null check (kind in ('bug', 'ideia')),
  message text not null check (char_length(message) between 1 and 2000),
  app_version text not null default '' check (char_length(app_version) <= 32),
  os_version text not null default '' check (char_length(os_version) <= 64)
);

alter table public.feedback enable row level security;

create policy "app envia feedback"
  on public.feedback for insert
  to anon, authenticated
  with check (true);
