-- migration_35_blu_bca_wallet_fix.sql
--
-- PERBAIKAN DATA: pisahkan transaksi BCA Mobile / myBCA yang telanjur
-- masuk dompet "Blue Bca".
--
-- KEPUTUSAN SENDY 1 Des 2026 21:33 WIB: dompet "Blue Bca" itu rekening BLU.
-- Berarti dompet itu SUDAH BENAR untuk transaksi Blu, dan yang salah adalah
-- transaksi bersumber BCA Mobile / myBCA yang ikut masuk ke sana (akibat
-- RC-1 + RC-2 di AUDIT-NOTIF-BLU-VS-BCA.md: prefix `com.bca` menelan
-- `com.bca.digital`, lalu alias + contains() melempar BCA/Blu/myBCA ke satu
-- dompet). Saldo "Blue Bca" selama ini = campuran 3 rekening.
--
-- CARA JALANKAN (manual, sesuai workflow repo AGENTS.md §3.4):
--   Supabase Dashboard -> SQL Editor -> tempel SELURUH file ini -> Run.
--   Jalankan sebagai pemilik project (role postgres di SQL Editor).
--   JANGAN lewat client app / RPC (RLS akan menolak).
--
-- URUTAN AMAN YANG DISARANKAN:
--   1. Jalankan dulu blok "LANGKAH 0 — VERIFIKASI (SELECT saja)" di bawah,
--      baca hasilnya, dan pastikan angkanya masuk akal.
--   2. Baru jalankan blok DO (Langkah 1-2). Bila ragu, kirim hasil
--      Langkah 0 ke Jhon dulu sebelum menjalankan DO.
--
-- YANG DILAKUKAN:
--   (1) Per org yang punya dompet "Blue Bca": cari dompet "BCA" (nama
--       persis, case-insensitive, yang paling awal dibuat). Bila belum ada,
--       BUAT dompet "BCA" (type 'bank') di org yang sama.
--   (2) Pindahkan wallet_id transaksi BCA Mobile / myBCA yang ada di dompet
--       "Blue Bca" ke dompet BCA, berdasarkan source_package (kebenaran
--       forensik — package asli tersimpan apa adanya di tiap transaksi):
--         BCA Mobile : 'com.bca', 'com.bankcentralasia', 'com.bca.main'
--         myBCA      : 'com.bca.mybca%' (LIKE, termasuk varian .omni.android)
--
-- YANG TIDAK DISENTUH (sengaja):
--   - Transaksi Blu di dompet "Blue Bca" (SUDAH BENAR — jangan dipindah).
--   - Baris type='transfer' (histori transfer yang sudah merge — jangan
--     diubah; pasangan BCA<->Blu yang tampil 2 baris dibetulkan manual
--     sesuai AUDIT-NOTIF-BLU-VS-BCA.md §5 P1-1 poin 3).
--   - Kolom to_wallet_id (tidak diubah — arah transfer gabungan ambigu
--     dari source_package saja).
--   - Transaksi manual (source_package NULL) di "Blue Bca": asal rekeningnya
--     tidak bisa ditentukan dari data — biarkan, perbaiki manual di app
--     bila memang salah dompet.
--
-- IDEMPOTENT: aman diulang. Jalankan kedua kali = 0 baris dipindah
-- (wallet_id sudah BCA; dompet BCA sudah ada sehingga tidak dibuat lagi).
--
-- EFEK SAMPING YANG BENAR (bukan bug): sesudah migrasi, saldo "Blue Bca"
-- berubah (turun/naik) karena campuran 3 rekening dibersihkan — itu saldo
-- Blu yang sebenarnya. Saldo dompet "BCA" (baru / yang sudah ada) naik
-- sebesar total transaksi BCA/myBCA yang dipindah.
--
-- BATAS SADAR: bila org sudah punya 7 dompet (kuota paket Gratis,
-- trigger trg_wallet_quota), pembuatan dompet "BCA" GAGAL — org itu
-- DILEWATI dengan NOTICE (transaksinya tidak dipindah) supaya script
-- tidak berhenti di tengah. Solusi: hapus/gabung satu dompet dulu, atau
-- naik Pro, lalu jalankan lagi file ini.
--
-- CATATAN NOMOR: file ini 35 karena 34 sudah dipakai migration index
-- (migration_34_transactions_org_date_idx.sql, workstream performa).
-- JANGAN edit migration lama (aturan repo).

-- =====================================================================
-- LANGKAH 0 — VERIFIKASI (SELECT saja, tanpa perubahan apa pun)
-- Jalankan blok ini dulu dan baca hasilnya sebelum menjalankan DO.
-- =====================================================================

-- 0a. Org mana saja yang punya dompet "Blue Bca", dan apakah dompet "BCA"
--     sudah ada di org itu?
select
  w.org_id,
  w.id as blue_bca_wallet_id,
  w.created_at as blue_bca_dibuat,
  (select w2.id from public.wallets w2
    where w2.org_id = w.org_id and lower(trim(w2.name)) = 'bca'
    order by w2.created_at asc nulls last, w2.id limit 1) as bca_wallet_id
from public.wallets w
where lower(trim(w.name)) = 'blue bca'
order by w.org_id;

-- 0b. Transaksi yang AKAN dipindah (BCA Mobile / myBCA di dompet "Blue Bca"):
--     hitung per source_package + total nominalnya.
select
  t.source_package,
  count(*) as jumlah_transaksi,
  sum(t.amount) as total_nominal
from public.transactions t
join public.wallets w on w.id = t.wallet_id
where lower(trim(w.name)) = 'blue bca'
  and t.type in ('in', 'out')
  and (
    t.source_package in ('com.bca', 'com.bankcentralasia', 'com.bca.main')
    or t.source_package like 'com.bca.mybca%'
  )
group by t.source_package
order by t.source_package;

-- 0c. Transaksi Blu di dompet "Blue Bca" (AKAN TETAP — jangan kaget
--     angkanya tetap sama sesudah migrasi; ini bukti Blu tidak disentuh).
select
  t.source_package,
  count(*) as jumlah_transaksi,
  sum(t.amount) as total_nominal
from public.transactions t
join public.wallets w on w.id = t.wallet_id
where lower(trim(w.name)) = 'blue bca'
  and t.type in ('in', 'out')
  and t.source_package in ('com.bca.digital', 'com.bcadigital.blu', 'id.co.bca.blu')
group by t.source_package
order by t.source_package;

-- 0d. Baris transfer di dompet "Blue Bca" (TIDAK DIUBAH — histori merge
--     dibiarkan; bila ada pasangan BCA<->Blu yang salah, betulkan manual).
select count(*) as jumlah_baris_transfer_tidak_disentuh
from public.transactions t
join public.wallets w on w.id = t.wallet_id
where lower(trim(w.name)) = 'blue bca'
  and t.type = 'transfer';

-- =====================================================================
-- LANGKAH 1-2 — MIGRASI (DO block; idempotent; per-org, gagal satu org
-- tidak menggagalkan org lain)
-- =====================================================================

do $$
declare
  r record;
  v_blue_id uuid;
  v_bca_id uuid;
  v_moved int;
begin
  for r in
    select distinct on (w.org_id) w.org_id, w.id as blue_id
    from public.wallets w
    where lower(trim(w.name)) = 'blue bca'
    order by w.org_id, w.created_at asc nulls last, w.id
  loop
    v_blue_id := r.blue_id;
    v_bca_id := null; -- jangan bawa nilai org sebelumnya bila SELECT di bawah kosong

    -- Cari dompet "BCA" yang sudah ada di org ini (nama persis,
    -- case-insensitive, yang paling awal dibuat bila ada duplikat).
    select w.id into v_bca_id
    from public.wallets w
    where w.org_id = r.org_id
      and lower(trim(w.name)) = 'bca'
    order by w.created_at asc nulls last, w.id
    limit 1;

    -- Belum ada dompet BCA: buat dulu. Bila kuota dompet Gratis (maks 7)
    -- sudah penuh, trigger trg_wallet_quota melempar QUOTA_EXCEEDED —
    -- tangkap, beri NOTICE, dan lewati org ini (jangan batalkan org lain).
    if v_bca_id is null then
      begin
        insert into public.wallets (org_id, name, type)
        values (r.org_id, 'BCA', 'bank')
        returning id into v_bca_id;
        raise notice 'org %: dompet "BCA" dibuat (id %)', r.org_id, v_bca_id;
      exception when others then
        if sqlerrm like '%QUOTA_EXCEEDED%' then
          raise notice 'org %: DILEWATI — kuota dompet penuh (maks 7, paket Gratis), tidak bisa membuat dompet "BCA". Hapus/gabung satu dompet dulu lalu jalankan lagi file ini.', r.org_id;
          continue;
        else
          raise;
        end if;
      end;
    end if;

    -- Pindahkan HANYA transaksi in/out bersumber BCA Mobile / myBCA.
    -- Transfer (type='transfer') sengaja TIDAK disentuh.
    update public.transactions t
    set wallet_id = v_bca_id
    where t.wallet_id = v_blue_id
      and t.type in ('in', 'out')
      and (
        t.source_package in ('com.bca', 'com.bankcentralasia', 'com.bca.main')
        or t.source_package like 'com.bca.mybca%'
      );
    get diagnostics v_moved = row_count;
    raise notice 'org %: % transaksi BCA/myBCA dipindah dari "Blue Bca" ke dompet "BCA" (%).', r.org_id, v_moved, v_bca_id;
  end loop;
end $$;

-- =====================================================================
-- LANGKAH 3 — CEK SESUDAH MIGRASI (harus 0 baris)
-- Bila masih ada baris di bawah, migrasi belum lengkap — kabari Jhon
-- dengan hasil query ini.
-- =====================================================================

-- 3a. Sisa transaksi BCA/myBCA di dompet "Blue Bca" (harus 0 baris).
select
  t.source_package,
  count(*) as sisa_yang_belum_pindah
from public.transactions t
join public.wallets w on w.id = t.wallet_id
where lower(trim(w.name)) = 'blue bca'
  and t.type in ('in', 'out')
  and (
    t.source_package in ('com.bca', 'com.bankcentralasia', 'com.bca.main')
    or t.source_package like 'com.bca.mybca%'
  )
group by t.source_package;

-- 3b. Saldo dompet sesudah migrasi (angka acuan untuk dicocokkan dengan app).
select
  w.name as dompet,
  count(t.id) as jumlah_transaksi,
  coalesce(sum(case
    when t.type = 'in' then t.amount
    when t.type = 'out' then -t.amount
    when t.type = 'transfer' and t.wallet_id = w.id then -t.amount
    when t.type = 'transfer' and t.to_wallet_id = w.id then t.amount
    else 0 end), 0) as saldo_hitung_ulang
from public.wallets w
left join public.transactions t
  on t.wallet_id = w.id or t.to_wallet_id = w.id
where lower(trim(w.name)) in ('blue bca', 'bca')
group by w.id, w.name
order by w.name;
