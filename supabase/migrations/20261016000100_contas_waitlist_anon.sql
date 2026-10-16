-- O created_at da waitlist é o lugar na fila e user_id liga a lista à conta;
-- o anon só pode informar e-mail e origem, o resto é do banco.
revoke insert on public.waitlist from anon;
grant insert (email, source) on public.waitlist to anon;
