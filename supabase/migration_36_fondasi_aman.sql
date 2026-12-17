-- SSR SPACE migration 36: fondasi aman (P0-1, 2026-12-17).
-- 1) RPC delete_my_account: hapus akun sendiri (auth.uid()) + data.
--    - Workspace milik tunggal (satu-satunya anggota): ikut terhapus
--      (cascade dompet/transaksi/dll).
--    - Workspace bersama: tetap hidup untuk anggota lain; bila
--      penghapus owner, anggota tertua lain naik jadi owner.
--      Transaksi buatan penghapus di workspace bersama dipertahankan
--      (created_by -> null) agar buku kas bersama tidak bolong.
--    - Baris user-scoped lain terhapus via FK cascade auth.users.
-- 2) app_config: anon boleh membaca kunci min_version_* saja
--    (kill-switch harus jalan sebelum login / mode tamu).
-- 3) Seed min-version aman: 320 (di bawah rilis 2.88.6+326, tidak
--    mematikan versi yang sedang dipakai). Naikkan nanti dengan:
--    update app_config set value='NNN', updated_at=now()
--      where key='min_version_code';
-- Idempotent; dijalankan via Management API / SQL Editor.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  org record;
begin
  if uid is null then
    raise exception 'tidak ada sesi';
  end if;

  -- Workspace bersama: pindahkan kepemilikan bila perlu.
  for org in
    select m.org_id
    from org_members m
    where m.user_id = uid and m.role = 'owner'
      and exists (
        select 1 from org_members o
        where o.org_id = m.org_id and o.user_id <> uid
      )
  loop
    update org_members
    set role = 'owner'
    where org_id = org.org_id
      and user_id = (
        select user_id from org_members
        where org_id = org.org_id and user_id <> uid
        order by user_id
        limit 1
      );
  end loop;

  -- Lepas jejak pembuat di data bersama (FK tanpa cascade).
  update transactions set created_by = null where created_by = uid;
  update organizations set created_by = null where created_by = uid;
  update org_invites set created_by = null where created_by = uid;

  -- Hapus workspace milik tunggal (cascade isi workspace).
  delete from organizations o
  where exists (
      select 1 from org_members m
      where m.org_id = o.id and m.user_id = uid
    )
    and not exists (
      select 1 from org_members m
      where m.org_id = o.id and m.user_id <> uid
    );

  -- Keanggotaan tersisa di workspace bersama.
  delete from org_members where user_id = uid;

  -- Akun auth: cascade baris user-scoped (entitlement, ai_usage,
  -- payment_orders, achievements, alias, feedback, dll).
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

drop policy if exists app_config_min_version_anon on app_config;
create policy app_config_min_version_anon on app_config
  for select
  to anon
  using (key like 'min_version%');

insert into app_config (key, value) values
  ('min_version_code', '320'),
  ('min_version_name', '2.88.0+320'),
  ('min_version_update_url', 'https://lynk.id/senzwh/0w7dzzkooz2r')
on conflict (key) do nothing;
