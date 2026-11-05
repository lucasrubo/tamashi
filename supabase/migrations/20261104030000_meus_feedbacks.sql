-- Os feedbacks que a própria pessoa mandou pelo app logado (feedback.user_id),
-- para a aba da conta. Devolve o texto dela e o andamento; a nota interna do
-- admin (note) e o print ficam de fora. Mais novo primeiro.
create function public.meus_feedbacks()
  returns table (id bigint, created_at timestamptz, kind text, message text, status text, fixed_in text, public boolean)
  language sql stable security definer set search_path = ''
as $$
  select f.id, f.created_at, f.kind, f.message, f.status, f.fixed_in, f.public
    from public.feedback f
   where f.user_id = (select auth.uid())
   order by f.created_at desc
   limit 200;
$$;
revoke execute on function public.meus_feedbacks() from public, anon;
grant execute on function public.meus_feedbacks() to authenticated;
