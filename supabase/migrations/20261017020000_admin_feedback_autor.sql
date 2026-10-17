-- Feedback no admin com o autor: foto, username e e-mail de quem mandou
-- pelo app logado (feedback.user_id). Sem conta (versões antigas), vazio.
drop function public.admin_feedback_lista(text, int, int);

create function public.admin_feedback_lista(p_status text, p_limite int, p_offset int)
  returns table (
    id bigint,
    created_at timestamptz,
    kind text,
    message text,
    app_version text,
    os_version text,
    status text,
    status_at timestamptz,
    fixed_in text,
    public boolean,
    autor_username text,
    autor_avatar text,
    autor_email text,
    total bigint
  )
  language plpgsql stable security definer
  set search_path = ''
as $$
#variable_conflict use_column
declare
  v_limite int := least(greatest(coalesce(p_limite, 50), 1), 100);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
begin
  perform public.admin_exigir();

  if p_status is null or p_status not in ('abertos', 'todos', 'novo', 'lido', 'em andamento', 'resolvido', 'rejeitado') then
    raise exception 'filtro inválido: %', p_status using errcode = '22023';
  end if;

  return query
  select f.id, f.created_at, f.kind, f.message, f.app_version, f.os_version,
         f.status, f.status_at, f.fixed_in, f.public,
         p.username, p.avatar_url, u.email::text,
         count(*) over ()
  from public.feedback f
  left join public.profiles p on p.id = f.user_id
  left join auth.users u on u.id = f.user_id
  where p_status = 'todos'
     or (p_status = 'abertos' and f.status in ('novo', 'lido', 'em andamento'))
     or f.status = p_status
  order by f.created_at desc, f.id desc
  limit v_limite offset v_offset;
end;
$$;

revoke execute on function public.admin_feedback_lista(text, int, int) from public, anon;
grant execute on function public.admin_feedback_lista(text, int, int) to authenticated;
