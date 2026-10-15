-- Todo feedback novo já entra no mural. Para esconder um (ex.: falha de
-- segurança), desmarque "public" pelo painel.
alter table public.feedback alter column public set default true;

create or replace function public.feedback_force_new() returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  if current_user = 'anon' then
    new.status := 'novo';
    new.note := '';
    new.public := true;
    new.public_title := '';
    new.fixed_in := '';
  end if;
  return new;
end;
$$;
