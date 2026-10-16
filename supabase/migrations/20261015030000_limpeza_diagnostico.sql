-- Diagnóstico não fica para sempre: crashes e logs saem com 90 dias, e o
-- dispositivo que não aparece há 180 dias também. Roda uma vez por dia
-- (pg_cron, às 3h UTC).

create extension if not exists pg_cron with schema pg_catalog;

-- O índice de device_logs começa pelo dispositivo; a limpeza vai pela data.
create index device_logs_created_at_idx on public.device_logs (created_at);

create function public.limpar_diagnostico()
  returns void
  language sql security definer
  set search_path = ''
as $$
  delete from public.crashes where created_at < now() - interval '90 days';
  delete from public.device_logs where created_at < now() - interval '90 days';
  delete from public.devices where last_seen < now() - interval '180 days';
$$;

-- Só o agendador chama; ninguém de fora.
revoke execute on function public.limpar_diagnostico() from public, anon, authenticated;

select cron.schedule('limpar-diagnostico', '0 3 * * *', 'select public.limpar_diagnostico()');
