-- Os default privileges do Supabase dão execute direto ao anon; revogar de public não o remove.
revoke execute on function public.criar_convite(), public.resgatar_convite(text), public.posicao_na_fila(),
  public.meus_convites() from anon;
