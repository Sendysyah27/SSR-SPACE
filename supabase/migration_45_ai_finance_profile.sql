-- SSR SPACE migration 45: profil keuangan terstruktur Mang AI (+371).
-- Jalankan di Supabase Dashboard -> SQL Editor (sekali; idempotent).
--
-- Profil keuangan (tanggal gajian, pola pemasukan, target menabung,
-- gaya budget, pengeluaran tetap utama) tersinkron antar HP sebagai
-- satu baris user_ai_memory kind='profile', item_key='profile',
-- item_text = JSON profil. Tabel + RLS own dari migration_44 tidak
-- berubah; yang dilonggarkan hanya constraint kind supaya 'profile'
-- sah. Hapus profil = tombstone (deleted_at terisi, item_text
-- dikosongkan) sama seperti memori lain. Tanpa data sensitif:
-- tidak ada nomor rekening, nominal gaji, PIN, atau kunci.

alter table user_ai_memory
  drop constraint if exists user_ai_memory_kind_check;

alter table user_ai_memory
  add constraint user_ai_memory_kind_check
  check (kind in ('fact', 'summary', 'persona', 'profile'));
