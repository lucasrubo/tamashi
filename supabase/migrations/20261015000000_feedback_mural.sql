-- Mural de feedback no site (/feedback): a comunidade vê o que foi pedido,
-- curte ou não curte, e acompanha se já entrou e em que versão.
-- "public" decide o que aparece (padrão em 20261015010000); "public_title"
-- reescreve o texto, senão aparece a mensagem original.
alter table public.feedback
  add column public boolean not null default false,
  add column public_title text not null default '' check (char_length(public_title) <= 200),
  add column fixed_in text not null default '' check (char_length(fixed_in) <= 32);

comment on column public.feedback.public is 'Aparece no mural do site';
comment on column public.feedback.public_title is 'Texto mostrado no mural (vazio = message)';
comment on column public.feedback.fixed_in is 'Versão em que entrou (ex.: 0.1.12)';

-- O app (anon) continua sem escolher nada disso.
create or replace function public.feedback_force_new() returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  if current_user = 'anon' then
    new.status := 'novo';
    new.note := '';
    new.public := false;
    new.public_title := '';
    new.fixed_in := '';
  end if;
  return new;
end;
$$;

-- Votos: um por visitante (id anônimo guardado em cookie pelo site) por
-- feedback. Sem políticas: só se lê e escreve pelas funções abaixo.
create table public.feedback_votes (
  feedback_id bigint not null references public.feedback (id) on delete cascade,
  voter uuid not null,
  value smallint not null check (value in (-1, 1)),
  created_at timestamptz not null default now(),
  primary key (feedback_id, voter)
);

alter table public.feedback_votes enable row level security;

-- O mural: só o que é público, com a contagem e o voto de quem está vendo.
create function public.feedback_board(p_voter uuid default null)
  returns table (
    id bigint, kind text, title text, status text, fixed_in text,
    created_at timestamptz, ups int, downs int, my_vote smallint
  )
  language sql stable security definer
  set search_path = ''
as $$
  select f.id, f.kind,
         coalesce(nullif(f.public_title, ''), f.message),
         f.status, f.fixed_in, f.created_at,
         count(*) filter (where v.value = 1)::int,
         count(*) filter (where v.value = -1)::int,
         max(v.value) filter (where v.voter = p_voter)
  from public.feedback f
  left join public.feedback_votes v on v.feedback_id = f.id
  where f.public
  group by f.id
  order by f.created_at desc;
$$;

-- Votar: 1 curte, -1 não curte, 0 tira o voto. Só em feedback público.
create function public.feedback_vote(p_id bigint, p_voter uuid, p_value smallint)
  returns void
  language plpgsql security definer
  set search_path = ''
as $$
begin
  if p_value not in (-1, 0, 1) then
    raise exception 'voto inválido';
  end if;
  if not exists (select 1 from public.feedback where id = p_id and public) then
    raise exception 'feedback não encontrado';
  end if;
  if p_value = 0 then
    delete from public.feedback_votes where feedback_id = p_id and voter = p_voter;
  else
    insert into public.feedback_votes (feedback_id, voter, value)
    values (p_id, p_voter, p_value)
    on conflict (feedback_id, voter) do update set value = excluded.value, created_at = now();
  end if;
end;
$$;

revoke execute on function public.feedback_board(uuid) from public;
revoke execute on function public.feedback_vote(bigint, uuid, smallint) from public;
grant execute on function public.feedback_board(uuid) to anon, authenticated;
grant execute on function public.feedback_vote(bigint, uuid, smallint) to anon, authenticated;
