-- Quantos aparelhos abriram o Tamashi hoje (fuso de São Paulo), para a home.
-- Só o número sai: device_days continua fechada. É o mesmo ativos_hoje do
-- admin_resumo; quem desligou os relatórios em Config › Sistema não conta.
create function public.ativos_hoje() returns bigint
  language sql stable security definer set search_path = ''
as $$
  select count(distinct d.device_id)
    from public.device_days d
   where d.dia = (now() at time zone 'America/Sao_Paulo')::date;
$$;
revoke execute on function public.ativos_hoje() from public;
grant execute on function public.ativos_hoje() to anon, authenticated;
