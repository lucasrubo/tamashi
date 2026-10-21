-- Print no feedback: o app cola um print (Ctrl+V), sobe no bucket privado
-- feedback-prints e grava o caminho em feedback.print. O app só envia (nome
-- aleatório, sem sobrescrever); só admin lê, pelo painel, com link temporário.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback-prints', 'feedback-prints', false, 3145728, array['image/png']);

create policy "feedback print: app envia" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'feedback-prints' and name ~ '^app/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.png$');
create policy "feedback print: admin lê" on storage.objects
  for select to authenticated
  using (bucket_id = 'feedback-prints' and public.is_admin());

alter table public.feedback
  add column print text check (print ~ '^app/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.png$');

-- Igual à anterior, mais o print (opcional: versões antigas não mandam).
drop function public.app_feedback(text, text, text, text, text, uuid);

create function public.app_feedback(p_token text, p_kind text, p_message text, p_app_version text,
                                    p_os_version text, p_dispositivo uuid, p_print text default null)
  returns boolean
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_user uuid;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return false;
  end if;
  select s.user_id into v_user from public.app_sessoes s
   where s.token_hash = public.app_hash(p_token) and s.revogada_em is null;
  if v_user is null then
    return false;
  end if;
  insert into public.feedback (kind, message, app_version, os_version, device_id, user_id, print)
  values (case when p_kind = 'bug' then 'bug' else 'ideia' end, left(btrim(p_message), 2000),
          left(coalesce(p_app_version, ''), 32), left(coalesce(p_os_version, ''), 64), p_dispositivo, v_user,
          nullif(p_print, ''));
  return true;
end;
$$;

revoke execute on function public.app_feedback(text, text, text, text, text, uuid, text) from public;
grant execute on function public.app_feedback(text, text, text, text, text, uuid, text) to anon, authenticated;

-- Lista do admin com o caminho do print (vazio quando não tem).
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
    print text,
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
         p.username, p.avatar_url, u.email::text, f.print,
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
