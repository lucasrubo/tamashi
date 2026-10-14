-- Acompanhamento do feedback: em que pé está cada um. Muda-se pelo painel
-- do Supabase (Table Editor); o app continua só inserindo, sempre "novo".
alter table public.feedback
  add column status text not null default 'novo'
    check (status in ('novo', 'lido', 'em andamento', 'resolvido', 'rejeitado')),
  add column status_at timestamptz not null default now(),
  add column note text not null default '';

comment on column public.feedback.status is 'novo | lido | em andamento | resolvido | rejeitado';
comment on column public.feedback.note is 'Anotação interna (versão em que foi resolvido, motivo da rejeição...)';

-- status_at acompanha cada troca de status.
create function public.feedback_touch_status() returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    new.status_at := now();
  end if;
  return new;
end;
$$;

create trigger feedback_status_at
  before update on public.feedback
  for each row execute function public.feedback_touch_status();

-- O app (anon) não escolhe o status: o que ele mandar vira "novo".
create or replace function public.feedback_force_new() returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  if current_user = 'anon' then
    new.status := 'novo';
    new.note := '';
  end if;
  return new;
end;
$$;

create trigger feedback_insert_new
  before insert on public.feedback
  for each row execute function public.feedback_force_new();
