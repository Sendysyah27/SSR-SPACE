-- SSR SPACE migration 44: sinkron memori Mang AI antar HP (+369).
-- Jalankan di Supabase Dashboard -> SQL Editor (sekali; idempotent).
-- Sudah live di produksi + terverifikasi; file ini cermin skema live
-- supaya install fresh / suite RLS menghasilkan bentuk yang sama.
--
-- Isi:
-- 1) user_merchant_aliases + deleted_at/updated_at: hapus alias jadi
--    tombstone (baris tetap ada dengan deleted_at terisi), bukan
--    delete-row, supaya HP lain yang masih menyimpan salinan basi
--    ikut melupakan alias itu saat sinkron.
-- 2) user_ai_memory: fakta + ringkasan + persona Mang AI per
--    org/user. kind in (fact, summary, persona); fakta/ringkasan
--    item_key = item_text = teks item, persona item_key='persona'
--    dan item_text = JSON persona. Hapus = tombstone (deleted_at
--    terisi, item_text dikosongkan). Unik per org+user+kind+item_key
--    (kunci upsert klien).
-- RLS own select/insert/update/delete: memori bersifat pribadi per
-- user (bukan data workspace bersama), jadi anggota org lain pun
-- tidak bisa membaca/menulis memori user ini. Riwayat chat, kunci
-- API, PIN, dan QRIS TIDAK masuk tabel ini.

alter table user_merchant_aliases
  add column if not exists deleted_at timestamptz;
alter table user_merchant_aliases
  add column if not exists updated_at timestamptz not null default now();

create table if not exists user_ai_memory (
  org_id uuid not null,
  user_id uuid not null,
  kind text not null check (kind in ('fact', 'summary', 'persona')),
  item_key text not null,
  item_text text not null default '',
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (org_id, user_id, kind, item_key)
);

alter table user_ai_memory enable row level security;

grant select, insert, update, delete on user_ai_memory to authenticated;

drop policy if exists user_ai_memory_select_own on user_ai_memory;
create policy user_ai_memory_select_own on user_ai_memory
  for select
  to authenticated
  using (user_id = auth.uid());

drop policy if exists user_ai_memory_insert_own on user_ai_memory;
create policy user_ai_memory_insert_own on user_ai_memory
  for insert
  to authenticated
  with check (user_id = auth.uid());

drop policy if exists user_ai_memory_update_own on user_ai_memory;
create policy user_ai_memory_update_own on user_ai_memory
  for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists user_ai_memory_delete_own on user_ai_memory;
create policy user_ai_memory_delete_own on user_ai_memory
  for delete
  to authenticated
  using (user_id = auth.uid());
