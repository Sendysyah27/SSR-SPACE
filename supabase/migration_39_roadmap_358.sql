-- Migration 39: roadmap server disamakan aset +358 (5 item) + pengumuman
-- Widget Catat Cepat/NFC. Idempotent. User wajib jalankan manual sekali
-- di Supabase SQL editor (pola migration_24); tidak ada RPC tulis admin,
-- tabel RLS deny untuk client.

insert into roadmap_items (id, title, description, status, sort_order)
values
  ('rm-card-physical-verify', 'Verifikasi kartu e-money fisik', 'Tes tap langsung kartu Flazz, Brizzi, TapCash, dan JakCard di perangkat.', 'in_progress', 10),
  ('rm-cloud-sync-verify', 'Sinkron cloud', 'Sinkronisasi sudah rilis; verifikasi pemakaian nyata antar perangkat.', 'in_progress', 20),
  ('rm-widget-quick-record', 'Widget layar utama + Catat Cepat', 'Widget Hari Ini/Budget/Saldo dan Catat Cepat Bicara/Scan Struk tampil melayang tanpa PIN.', 'done', 30),
  ('rm-emoney-nfc', 'E-Money NFC kartu Indonesia', 'Baca saldo dan histori kartu e-money lalu tautkan ke dompet, hanya membaca.', 'done', 40),
  ('rm-mang-ai-voice', 'Mang AI asisten suara', 'Catat transaksi cukup dengan bicara, AI menyusun drafnya.', 'done', 50)
on conflict (id) do update set
  title = excluded.title,
  description = excluded.description,
  status = excluded.status,
  sort_order = excluded.sort_order,
  updated_at = now();

-- 5 item lama dipangkas dari roadmap publik (+358, keputusan Sendy).
delete from roadmap_items where id in (
  'rm-announcements', 'rm-roadmap', 'rm-update-log',
  'rm-i18n', 'rm-multicurrency'
);

insert into announcements (id, title, body, kind, pinned, published_at)
values (
  '2026-12-19-widget-catat-cepat-nfc',
  'Widget Catat Cepat + E-Money NFC',
  'Catat transaksi langsung dari layar utama: Bicara, Scan Struk, Keluar, '
    || 'Masuk, dan NFC tampil melayang tanpa PIN. Kartu e-money yang sudah '
    || 'tersimpan juga kini otomatis terpilih dompetnya saat dicek ulang.',
  'update', false, '2026-12-19T00:00:00Z'
)
on conflict (id) do nothing;
