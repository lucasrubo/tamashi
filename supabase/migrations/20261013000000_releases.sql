-- Atualização automática: cada linha é uma versão publicada do Tamashi.
-- O app lê a mais recente (chave publicável); só o scripts\release.ps1, com a
-- chave secreta, escreve.
create table public.releases (
  id bigint generated always as identity primary key,
  version text not null unique,
  url text not null,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  notes text not null default '',
  published_at timestamptz not null default now()
);

create index releases_published_at_idx on public.releases (published_at desc);

alter table public.releases enable row level security;

create policy "releases são públicas para leitura"
  on public.releases for select
  to anon, authenticated
  using (true);

-- Instaladores no bucket updates (criado pelo painel): público para o
-- download não precisar de chave, até 50 MB, só .exe. Escrever continua
-- exigindo a chave secreta.
update storage.buckets
set public = true,
    file_size_limit = 52428800,
    allowed_mime_types = array['application/octet-stream', 'application/x-msdownload']
where id = 'updates';
