-- migration_34_transactions_org_date_idx.sql
--
-- Indeks untuk query bulan Beranda (listMonth / listMonthPage / listRange
-- + RPC month_mix): filter org_id + rentang date, order date/created_at
-- DESC. Sebelumnya hanya ada indeks (org_id, source_hash) dan
-- (org_id, created_at) — query bulan kemungkinan bitmap/seq scan + sort.
--
-- Idempotent (IF NOT EXISTS). Dijalankan MANUAL oleh user di Supabase
-- Dashboard -> SQL Editor, sesuai workflow repo (jangan edit history).
-- EXPLAIN live BELUM dijalankan (butuh akses Dashboard): sesudah
-- menjalankan migration ini, cek dengan
--   EXPLAIN (ANALYZE, BUFFERS)
--   SELECT id FROM transactions
--   WHERE org_id = '<org-id>' AND date >= '2026-12-01'
--     AND date < '2027-01-01'
--   ORDER BY date DESC, created_at DESC LIMIT 100;
-- dan pastikan rencananya memakai indeks ini, bukan seq scan.
CREATE INDEX IF NOT EXISTS transactions_org_date_idx
  ON transactions (org_id, date DESC, created_at DESC);
