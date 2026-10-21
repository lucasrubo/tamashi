-- Mídia das versões: imagens e vídeos que a página /versoes mostra na galeria
-- da versão em destaque. O arquivo fica no bucket público release-media, em
-- <id da release>/<uuid>.<ext>; a linha liga o arquivo à release, com legenda
-- e, se quiser, o número do item das notas que ela mostra.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('release-media', 'release-media', true, 52428800,
        array['image/png', 'image/jpeg', 'image/webp', 'image/gif', 'video/mp4', 'video/webm']);

-- Leitura é pela URL pública; enviar e apagar, só admin (o painel envia direto
-- do navegador por um link assinado, sem passar o vídeo pelo servidor).
create policy "release media: admin envia" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'release-media' and public.is_admin()
              and name ~ '^[0-9]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp|gif|mp4|webm)$');
create policy "release media: admin lê" on storage.objects
  for select to authenticated
  using (bucket_id = 'release-media' and public.is_admin());
create policy "release media: admin apaga" on storage.objects
  for delete to authenticated
  using (bucket_id = 'release-media' and public.is_admin());

create table public.release_media (
  id bigint generated always as identity primary key,
  release_id bigint not null references public.releases (id) on delete cascade,
  path text not null unique
    check (path ~ '^[0-9]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp|gif|mp4|webm)$'),
  kind text not null check (kind in ('imagem', 'video')),
  legenda text not null default '' check (char_length(legenda) <= 280),
  item int check (item between 1 and 50),
  posicao int not null default 0,
  created_at timestamptz not null default now()
);

create index release_media_release_idx on public.release_media (release_id, posicao);

-- Pública para leitura, como releases; escrever só pelas funções admin_*.
alter table public.release_media enable row level security;
revoke insert, update, delete on public.release_media from anon, authenticated;

create policy "mídia das versões é pública para leitura"
  on public.release_media for select
  to anon, authenticated
  using (true);

-- Liga um arquivo já enviado à release, no fim da galeria.
create function public.admin_release_midia_adicionar(p_release bigint, p_caminho text, p_legenda text, p_item int)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_versao text;
  v_ext text;
begin
  perform public.admin_exigir();

  select version into v_versao from public.releases where id = p_release;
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

revoke execute on function public.admin_release_midia_adicionar(bigint, text, text, int) from public, anon;
grant execute on function public.admin_release_midia_adicionar(bigint, text, text, int) to authenticated;

-- Troca a legenda e o item citado.
create function public.admin_release_midia_editar(p_id bigint, p_legenda text, p_item int)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
begin
  perform public.admin_exigir();

  if char_length(coalesce(p_legenda, '')) > 280 then
    return 'legenda_longa';
  end if;
  if p_item is not null and p_item not between 1 and 50 then
    return 'item_invalido';
  end if;
  update public.release_media set legenda = btrim(coalesce(p_legenda, '')), item = p_item where id = p_id;
  return case when found then 'ok' else 'inexistente' end;
end;
$$;

revoke execute on function public.admin_release_midia_editar(bigint, text, int) from public, anon;
grant execute on function public.admin_release_midia_editar(bigint, text, int) to authenticated;

-- Troca de lugar com a vizinha de cima (-1) ou de baixo (1) na galeria.
create function public.admin_release_midia_mover(p_id bigint, p_direcao int)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_release bigint;
  v_pos int;
  v_vizinha bigint;
  v_pos_vizinha int;
begin
  perform public.admin_exigir();

  if p_direcao is null or p_direcao not in (-1, 1) then
    return 'direcao_invalida';
  end if;
  select release_id, posicao into v_release, v_pos from public.release_media where id = p_id;
  if v_release is null then
    return 'inexistente';
  end if;

  if p_direcao < 0 then
    select id, posicao into v_vizinha, v_pos_vizinha from public.release_media
     where release_id = v_release and (posicao, id) < (v_pos, p_id)
     order by posicao desc, id desc limit 1;
  else
    select id, posicao into v_vizinha, v_pos_vizinha from public.release_media
     where release_id = v_release and (posicao, id) > (v_pos, p_id)
     order by posicao, id limit 1;
  end if;
  if v_vizinha is null then
    return 'ok';
  end if;

  -- Posições iguais (linhas antigas) viram distintas antes de trocar.
  if v_pos_vizinha = v_pos then
    v_pos_vizinha := v_pos + p_direcao;
  end if;
  update public.release_media set posicao = v_pos_vizinha where id = p_id;
  update public.release_media set posicao = v_pos where id = v_vizinha;
  return 'ok';
end;
$$;

revoke execute on function public.admin_release_midia_mover(bigint, int) from public, anon;
grant execute on function public.admin_release_midia_mover(bigint, int) to authenticated;

-- Tira a mídia da release e devolve o caminho, para o painel apagar o arquivo
-- (o Storage só apaga pela API). Vazio quando não existe.
create function public.admin_release_midia_remover(p_id bigint)
  returns text
  language plpgsql security definer
  set search_path = ''
as $$
declare
  v_caminho text;
  v_versao text;
begin
  perform public.admin_exigir();

  delete from public.release_media m using public.releases r
   where m.id = p_id and r.id = m.release_id
  returning m.path, r.version into v_caminho, v_versao;
  if v_caminho is null then
    return '';
  end if;

  insert into public.admin_log (admin, acao, detalhes)
  values (auth.uid(), 'midia', jsonb_build_object('versao', v_versao, 'caminho', v_caminho, 'operacao', 'remover'));
  return v_caminho;
end;
$$;

revoke execute on function public.admin_release_midia_remover(bigint) from public, anon;
grant execute on function public.admin_release_midia_remover(bigint) to authenticated;
