begin;

-- uma release de teste e dois usuários: um comum e um admin
insert into public.releases (version, url, sha256, notes)
values ('0.0.0-teste-midia', 'https://example.com/x.exe', repeat('0', 64), E'- Item um\n- Item dois');
select set_config('teste.release', (select id::text from public.releases where version = '0.0.0-teste-midia'), true);

insert into auth.users (id, email, raw_user_meta_data, aud, role, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000e1', 'midia-comum@teste.dev', '{"name":"Midia Comum"}', 'authenticated', 'authenticated', now()),
  ('00000000-0000-0000-0000-0000000000e2', 'midia-admin@teste.dev', '{"name":"Midia Admin"}', 'authenticated', 'authenticated', now());
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000e2';

-- 1) bucket público, com limite e tipos certos, e as três políticas
do $$ begin
  if coalesce((select public from storage.buckets where id = 'release-media'), false) is not true then
    raise exception 'bucket não público';
  end if;
  if (select file_size_limit from storage.buckets where id = 'release-media') is distinct from 52428800 then
    raise exception 'limite';
  end if;
  if (select allowed_mime_types from storage.buckets where id = 'release-media')
       is distinct from array['image/png', 'image/jpeg', 'image/webp', 'image/gif', 'video/mp4', 'video/webm'] then
    raise exception 'mime types';
  end if;
  if (select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects'
        and policyname like 'release media: %') is distinct from 3 then
    raise exception 'policies';
  end if;
end $$;

-- 2) usuário comum: não envia arquivo, não escreve na tabela, não chama as funções
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
do $$ begin
  begin
    insert into storage.objects (bucket_id, name, owner_id)
      values ('release-media', current_setting('teste.release') || '/00000000-0000-4000-8000-000000000001.png', '00000000-0000-0000-0000-0000000000e1');
    raise exception 'usuário comum enviou mídia';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.release_media (release_id, path, kind)
      values (current_setting('teste.release')::bigint, current_setting('teste.release') || '/00000000-0000-4000-8000-000000000001.png', 'imagem');
    raise exception 'usuário comum escreveu em release_media';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_release_midia_adicionar(current_setting('teste.release')::bigint,
      current_setting('teste.release') || '/00000000-0000-4000-8000-000000000001.png', '', null);
    raise exception 'usuário comum adicionou mídia';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_release_midia_remover(1);
    raise exception 'usuário comum removeu mídia';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- 3) admin: envia os arquivos e liga à release
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}', true);
insert into storage.objects (bucket_id, name, owner_id) values
  ('release-media', current_setting('teste.release') || '/00000000-0000-4000-8000-000000000001.png', '00000000-0000-0000-0000-0000000000e2'),
  ('release-media', current_setting('teste.release') || '/00000000-0000-4000-8000-000000000002.mp4', '00000000-0000-0000-0000-0000000000e2'),
  ('release-media', current_setting('teste.release') || '/00000000-0000-4000-8000-000000000003.webp', '00000000-0000-0000-0000-0000000000e2');
do $$
declare
  r bigint := current_setting('teste.release')::bigint;
  png text := r || '/00000000-0000-4000-8000-000000000001.png';
  mp4 text := r || '/00000000-0000-4000-8000-000000000002.mp4';
  webp text := r || '/00000000-0000-4000-8000-000000000003.webp';
  ids bigint[];
begin
  -- nome fora do padrão não entra no bucket
  begin
    insert into storage.objects (bucket_id, name, owner_id)
      values ('release-media', 'qualquer/coisa.exe', '00000000-0000-0000-0000-0000000000e2');
    raise exception 'admin enviou nome fora do padrão';
  exception when insufficient_privilege then null;
  end;

  if public.admin_release_midia_adicionar(-1, png, '', null) <> 'inexistente' then raise exception 'release inexistente'; end if;
  if public.admin_release_midia_adicionar(r, '999999/00000000-0000-4000-8000-000000000001.png', '', null) <> 'caminho_invalido' then raise exception 'pasta de outra release'; end if;
  if public.admin_release_midia_adicionar(r, r || '/x.png', '', null) <> 'caminho_invalido' then raise exception 'caminho torto'; end if;
  if public.admin_release_midia_adicionar(r, png, repeat('a', 281), null) <> 'legenda_longa' then raise exception 'legenda longa'; end if;
  if public.admin_release_midia_adicionar(r, png, '', 0) <> 'item_invalido' then raise exception 'item 0'; end if;
  if public.admin_release_midia_adicionar(r, r || '/00000000-0000-4000-8000-0000000000ff.png', '', null) <> 'sem_arquivo' then raise exception 'sem arquivo'; end if;

  if public.admin_release_midia_adicionar(r, png, '  A ilha nova  ', 1) <> 'ok' then raise exception 'png'; end if;
  if public.admin_release_midia_adicionar(r, mp4, 'Vídeo', 2) <> 'ok' then raise exception 'mp4'; end if;
  if public.admin_release_midia_adicionar(r, webp, '', null) <> 'ok' then raise exception 'webp'; end if;
  if public.admin_release_midia_adicionar(r, webp, '', null) <> 'ok' then raise exception 'repetir não é erro'; end if;

  if (select count(*) from public.release_media where release_id = r) <> 3 then raise exception 'contagem'; end if;
  if (select kind from public.release_media where path = mp4) <> 'video' then raise exception 'kind do vídeo'; end if;
  if (select kind from public.release_media where path = png) <> 'imagem' then raise exception 'kind da imagem'; end if;
  if (select legenda from public.release_media where path = png) <> 'A ilha nova' then raise exception 'legenda sem trim'; end if;
  if (select array_agg(path order by posicao) from public.release_media where release_id = r) is distinct from array[png, mp4, webp] then
    raise exception 'ordem de chegada';
  end if;

  -- mover: o vídeo sobe para o primeiro lugar; o primeiro não sobe mais
  select array_agg(id order by posicao) into ids from public.release_media where release_id = r;
  if public.admin_release_midia_mover(ids[2], -1) <> 'ok' then raise exception 'mover'; end if;
  if public.admin_release_midia_mover(ids[2], -1) <> 'ok' then raise exception 'mover no topo'; end if;
  if public.admin_release_midia_mover(ids[2], 2) <> 'direcao_invalida' then raise exception 'direção'; end if;
  if public.admin_release_midia_mover(-1, 1) <> 'inexistente' then raise exception 'mover inexistente'; end if;
  if (select array_agg(path order by posicao, id) from public.release_media where release_id = r) is distinct from array[mp4, png, webp] then
    raise exception 'ordem depois de mover';
  end if;

  -- editar
  if public.admin_release_midia_editar(ids[3], 'Tema novo', 2) <> 'ok' then raise exception 'editar'; end if;
  if public.admin_release_midia_editar(ids[3], '', 51) <> 'item_invalido' then raise exception 'editar item'; end if;
  if public.admin_release_midia_editar(-1, '', null) <> 'inexistente' then raise exception 'editar inexistente'; end if;
  if (select (legenda, item) from public.release_media where id = ids[3]) is distinct from ('Tema novo'::text, 2) then
    raise exception 'edição não gravou';
  end if;

  -- remover devolve o caminho e registra no log
  if public.admin_release_midia_remover(ids[3]) <> webp then raise exception 'remover'; end if;
  if public.admin_release_midia_remover(ids[3]) <> '' then raise exception 'remover duas vezes'; end if;
  if exists (select 1 from public.release_media where id = ids[3]) then raise exception 'não removeu'; end if;
end $$;
reset role;

-- 3b) empate de posições (linhas antigas): mover renumera a release toda,
-- sem colidir com uma terceira (como postgres; o jwt do admin continua valendo)
insert into storage.objects (bucket_id, name, owner_id) values
  ('release-media', current_setting('teste.release') || '/00000000-0000-4000-8000-000000000004.png', '00000000-0000-0000-0000-0000000000e2');
insert into public.release_media (release_id, path, kind, posicao)
values (current_setting('teste.release')::bigint, current_setting('teste.release') || '/00000000-0000-4000-8000-000000000004.png', 'imagem', 0);
update public.release_media set posicao = 0 where release_id = current_setting('teste.release')::bigint;
do $$
declare
  r bigint := current_setting('teste.release')::bigint;
  antes bigint[];
  depois bigint[];
begin
  select array_agg(id order by posicao, id) into antes from public.release_media where release_id = r;
  if public.admin_release_midia_mover(antes[3], -1) <> 'ok' then raise exception 'mover no empate'; end if;
  select array_agg(id order by posicao, id) into depois from public.release_media where release_id = r;
  if depois is distinct from array[antes[1], antes[3], antes[2]] then raise exception 'ordem depois do empate'; end if;
  if (select array_agg(posicao order by posicao) from public.release_media where release_id = r) is distinct from array[0, 1, 2] then
    raise exception 'posições não renumeradas';
  end if;
end $$;

do $$ begin
  if (select count(*) from public.admin_log
      where admin = '00000000-0000-0000-0000-0000000000e2' and acao = 'midia') <> 4 then
    raise exception 'admin_log';
  end if;
end $$;

-- 4) anon lê a mídia pela release, como o site pede
set local role anon;
do $$ begin
  if (select count(*) from public.release_media m join public.releases r on r.id = m.release_id
      where r.version = '0.0.0-teste-midia') <> 3 then
    raise exception 'anon não leu a mídia';
  end if;
  begin
    delete from public.release_media;
    raise exception 'anon apagou mídia';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- 5) apagar a release leva a mídia junto
delete from public.releases where version = '0.0.0-teste-midia';
do $$ begin
  if exists (select 1 from public.release_media where path like current_setting('teste.release') || '/%') then
    raise exception 'cascade';
  end if;
end $$;

select 'release_media ok' as resultado;
rollback;
