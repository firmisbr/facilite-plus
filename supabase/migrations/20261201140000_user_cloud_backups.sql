-- Snapshots de backup do usuário (ponto no tempo) em Storage privado.
-- Caminho: user-backups/{auth.uid()}/facilite-backup_*.json

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'user-backups',
  'user-backups',
  false,
  20971520, -- 20 MB
  array['application/json', 'text/plain', 'application/octet-stream']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Lista / download: só a pasta do próprio usuário
drop policy if exists user_backups_select_own on storage.objects;
create policy user_backups_select_own
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'user-backups'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- Upload
drop policy if exists user_backups_insert_own on storage.objects;
create policy user_backups_insert_own
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'user-backups'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- Upsert / replace
drop policy if exists user_backups_update_own on storage.objects;
create policy user_backups_update_own
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'user-backups'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  )
  with check (
    bucket_id = 'user-backups'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- Excluir
drop policy if exists user_backups_delete_own on storage.objects;
create policy user_backups_delete_own
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'user-backups'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
