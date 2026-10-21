-- Ordem da galeria sem empates: adicionar trava a release antes de calcular a
-- próxima posição, e mover renumera a release toda (0..n) já com a troca feita.

create or replace function public.admin_release_midia_adicionar(p_release bigint, p_caminho text, p_legenda text, p_item int)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_versao text;
  v_ext text;
begin
  perform public.admin_exigir();

  -- Trava a release: dois envios ao mesmo tempo não pegam a mesma posição.
  select version into v_versao from public.releases where id = p_release for update;
  if v_versao is null then
    return 'inexistente';
  end if;
  if p_caminho is null
     or p_caminho !~ '^[0-9]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp|gif|mp4|webm)$'
     or split_part(p_caminho, '/', 1) <> p_release::text then
    return 'caminho_invalido';
  end if;
  if char_length(coalesce(p_legenda, '')) > 280 then
    return 'legenda_longa';
  end if;
  if p_item is not null and p_item not between 1 and 50 then
    return 'item_invalido';
  end if;
  if not exists (select 1 from storage.objects where bucket_id = 'release-media' and name = p_caminho) then
    return 'sem_arquivo';
  end if;
  if exists (select 1 from public.release_media where path = p_caminho) then
    return 'ok';
  end if;

  v_ext := substring(p_caminho from '\.([a-z0-9]+)$');
  insert into public.release_media (release_id, path, kind, legenda, item, posicao)
  values (p_release, p_caminho, case when v_ext in ('mp4', 'webm') then 'video' else 'imagem' end,
          btrim(coalesce(p_legenda, '')), p_item,
          coalesce((select max(posicao) + 1 from public.release_media where release_id = p_release), 0));

  insert into public.admin_log (admin, acao, detalhes)
  values (auth.uid(), 'midia', jsonb_build_object('versao', v_versao, 'caminho', p_caminho, 'operacao', 'adicionar'));
  return 'ok';
end;
$$;

-- Troca de lugar com a vizinha de cima (-1) ou de baixo (1) e grava a release
-- inteira como 0..n na nova ordem.
create or replace function public.admin_release_midia_mover(p_id bigint, p_direcao int)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_release bigint;
  v_ids bigint[];
  v_i int;
  v_j int;
begin
  perform public.admin_exigir();

  if p_direcao is null or p_direcao not in (-1, 1) then
    return 'direcao_invalida';
  end if;
  select release_id into v_release from public.release_media where id = p_id;
  if v_release is null then
    return 'inexistente';
  end if;
  perform 1 from public.releases where id = v_release for update;

  select array_agg(id order by posicao, id) into v_ids from public.release_media where release_id = v_release;
  v_i := array_position(v_ids, p_id);
  v_j := v_i + p_direcao;
  if v_j between 1 and cardinality(v_ids) then
    v_ids[v_i] := v_ids[v_j];
    v_ids[v_j] := p_id;
  end if;

  update public.release_media m set posicao = o.n - 1
    from unnest(v_ids) with ordinality as o(id, n)
   where m.id = o.id and m.posicao is distinct from o.n - 1;
  return 'ok';
end;
$$;
