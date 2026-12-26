-- SSR SPACE migration 43: hapus alias merchant milik sendiri
-- (Fase 1 memori Mang AI, +368). UI pengaturan asisten kini bisa
-- melihat + menghapus kebiasaan merchant; migration_28 hanya
-- memberi select/insert/update own, jadi delete dari klien akan
-- ditolak RLS tanpa policy ini. Idempotent.

grant delete on table user_merchant_aliases to authenticated;

drop policy if exists user_merchant_aliases_delete_own
  on user_merchant_aliases;
create policy user_merchant_aliases_delete_own
  on user_merchant_aliases
  for delete
  to authenticated
  using (user_id = auth.uid());
