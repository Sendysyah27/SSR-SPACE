# AUDIT PERFORMA — Animasi Perpindahan Menu Lambat + Load Supabase Lambat

| | |
|---|---|
| Repo | SSR-SPACE, clone `~/workspace/ssr-space-audit` |
| HEAD | `2417d2a` — v2.83.0+298 |
| Tanggal audit | 1 Des 2026, 21:24 WIB |
| Pelapor gejala | Sendy: "animasi perpindahan display menu nya masih lambat, load data dari supabase nya" |
| Sifat | **Audit baca-kode saja. TIDAK ada file `lib/` yang diubah, TIDAK ada push, TIDAK ada akses HP/bridge.** |

## Ringkasan eksekutif

**Verdict: animasinya sendiri TIDAK lambat — yang lambat adalah data di baliknya.**
Pindah tab di `MainShell` memakai `IndexedStack` (ganti tab instan, tanpa animasi
halaman) dan `AnimatedSwitcher` Beranda cuma 200 ms (`SsrMotion.base`,
`lib/theme/app_theme.dart:73`). Yang dirasakan Sendy sebagai "animasi lambat"
sebenarnya adalah urutan ini, yang terjadi di **setiap** ketukan tab:

1. Ketuk tab → `_select()` → `_reloadTab()` → `reload()` → `_load()` tab tujuan.
2. `_load()` langsung `setState(loading: true)` **dan membuang data lama**
   (`snapBudgetLeft = null`, `dashBudgets = []`, `dashNet = null`).
3. Layar berkedip ke skeleton shimmer (`BerandaSkeleton`) lewat cross-fade 200 ms.
4. `_load()` Beranda lalu menunggu **rantai ~11–13 round-trip Supabase yang
   dieksekusi sekuensial** (satu per satu, saling menunggu), termasuk
   **fetch yang sama diulang 2–3 kali**.
5. Baru setelah rantai terakhir selesai, `loading = false` dan konten muncul.

Perkiraan kasar: tiap round-trip HP (Indonesia) → Supabase ~100–300 ms
(tergantung jaringan + cold start PostgREST/RPC). 11–13 round-trip sekuensial =
**~1,5–4 detik layar skeleton di tiap pindah tab** — persis gejala "pindah menu
lambat". Transaksi dan Budget jauh lebih ringan (1–3 query), jadi Beranda dan
Laporan adalah tab yang terasa paling lambat.

---

## 1. Penyebab lambat, peringkat 1–5

### #1 — Beranda `_load()`: rantai sekuensial ~11–13 round-trip, dengan duplikat
`lib/screens/beranda/beranda_screen.dart:239–632` (`_load()`, dipanggil
`initState:146` dan `reload():149`)

Urutan `await` yang saling menunggu (bulan berjalan, semua berhasil):

| # | Panggilan | File:line | Keterangan |
|---|---|---|---|
| 1 | `SharedPreferences.getInstance()` | 251 | lokal, murah |
| 2 | `TransactionService().listMonthPage(orgId, month)` | 273 | `select()` semua kolom, limit 100 |
| 3 | `TransactionService().monthMix(orgId, month)` | 276 | RPC `month_mix`; gagal → fallback `listMonth` (200 baris penuh) |
| 4 | `loadBills()` / `loadDebts()` | 293, 295 | lokal (prefs), murah |
| 5 | `WalletService().list(orgId)` | 302 | query `wallets` |
| 6 | `WalletService().balances(orgId)` | 303 | query view `wallet_balance` |
| 7 | `fetchGamification(orgId)` | 328 | RPC `gamification_status` |
| 8 | `syncAchievements(gameStatus)` | 339 | RPC ack bila ada badge baru |
| 9 | `monthMix(orgId, prevMonth)` | 351–352 | RPC kedua; gagal → `listMonth(prevMonth)` |
| 10 | `fetchBudgetLimits(orgId)` | 374 | query `budgets` bulan berjalan |
| 11 | `listRange(12 bulan, limit 500)` | 458–463 | `select()` **semua kolom, 500 baris** |
| 12 | `loadGoals()` | 529 | lokal (prefs), murah |
| 13 | `fetchBudgetLimits(orgId)` **LAGI** | 564 | **duplikat #10** |
| 14 | `listMonth(orgId, currentMonth())` **LAGI** | 565–566 | **duplikat #2/#3 — bulan yang sama diambil ke-3 kalinya** (untuk cek `clean30`) |
| — | `_pushTodaySnapshot` + 2 widget snapshot | 623+ | fire-and-forget (benar), tapi tetap query |

**Duplikat yang paling mahal:** transaksi bulan berjalan diambil **3 kali**
(`listMonthPage` + `monthMix` + `listMonth`), dan `fetchBudgetLimits`
**2 kali**. Semuanya sekuensial — padahal #2, #3, #5, #6, #7, #9, #10, #11
tidak saling bergantung dan bisa jalan paralel (`Future.wait`).

Perbandingan tab lain (per `_load()`):
- **Transaksi** (`transactions_screen.dart:135–153`): 1 query (`listMonthPage`)
  + favs lokal → ringan, seharusnya terasa cepat.
- **Budget** (`budgets_screen.dart:69–105`): 3 query sekuensial
  (`fetchBudgets`, `fetchAlerts`, `budgetAlertsSeen`) → sedang.
- **Laporan** (`reports_screen.dart:108–151`): `_figuresFor` (RPC/fallback)
  → `WalletService.list` → `listMonthPage` → `_loadYearFlow` (**12×
  `monthMix` paralel via `Future.wait` — ini pola yang benar**, `:165–167`)
  + insight AI (unawaited, benar). Tetap berat di awal karena 3 query
  pertamanya sekuensial sebelum 12 RPC paralel itu jalan.

### #2 — Setiap pindah tab selalu reload penuh, tanpa syarat
`lib/screens/shell/main_shell.dart`

- `_select()` → `_reloadTab(i)` (`:343–350`): **tiap ketukan tab** memicu
  `reload()` tab tujuan, tanpa cek apakah datanya baru saja dimuat.
  `IndexedStack` (`:405–422`) sebenarnya sudah menyimpan state ke-4 tab
  tetap hidup — keuntungan itu dibuang oleh reload paksa ini.
- `didChangeAppLifecycleState(resumed)` (`:153–171`): tiap kembali dari
  background → `_ensureRealtime()` + `_checkBudgetAlerts()` +
  `_checkAnnouncements()` + `budgetKey.reload()` + `_reloadTab(index)`.
- `_reloadAll()` (`:128–133`): dipanggil dari `_onNetChanged`, burst realtime
  (`RealtimeSync`, debounce 2 dtk — bagus), simpan quick-entry, simpan
  detail. **Tidak ada debounce/throttle di `_reloadTab` / `_reloadAll`.**
- **Tidak ada in-flight guard:** `_load()` Beranda tidak punya generation
  counter / token. Bolak-balik tab cepat = beberapa `_load()` tumpang
  tindih; yang menang adalah yang **selesai terakhir**, bukan yang terbaru
  (last-writer-wins bisa menampilkan data bulan yang salah sesaat).

Akibat: pengguna yang sekadar menengok tab lain lalu kembali harus menunggu
satu `_load()` penuh lagi, padahal datanya sama persis seperti 3 detik lalu.

### #3 — Cache ada, tapi hanya jadi fallback offline — tidak pernah cache-first
`lib/services/offline_cache.dart`, `lib/services/transaction_service.dart`,
`lib/services/wallet_service.dart:107–145`

- `readTxCache` / `readMixCache` hanya dipanggil di blok `catch` saat
  **network error** (`transaction_service.dart:124, 197, 279, 288`). Selama
  online, cache **ditulis tapi tidak pernah dibaca dulu** — tiap `_load`
  menunggu jaringan dari nol.
- `WalletCache` (TTL 60 detik, in-memory) **sudah ada dan sudah terbukti
  polanya benar** — tapi hanya dipakai form catat
  (`ollo_entry_sheet.dart:215`, `tx_input_sheet.dart:79`). Beranda
  memanggil `WalletService().list()` + `balances()` langsung tiap reload
  (`beranda_screen.dart:302–303`), melewati cache yang sudah disediakan.
- Tidak ada cache sama sekali untuk `budgets`, `gamification_status`,
  maupun `listRange` 12 bulan — ketiganya di-fetch ulang tiap pindah tab.

### #4 — Konten lama dibuang di awal `_load`, jadi layar berkedip ke skeleton
`lib/screens/beranda/beranda_screen.dart:239–250, 922–944`,
`lib/widgets/skeletons.dart:12–22, 47–60`

- Awal `_load()`: `snapBudgetLeft = null; dashBudgets = []; dashNet = null;
  dashDebts = []; setState(loading: true)`.
- `build()` membungkus body dengan `AnimatedSwitcher(duration:
  SsrMotion.base = 200 ms)`; saat `loading`, `_body()` mengembalikan
  `BerandaSkeleton` (shimmer `Skeletonizer`, animasi shimmer jalan terus di
  main thread selama loading).
- Pola yang sama di tab lain: `reports_screen.dart:535`
  (`ReportSkeleton`), `budgets_screen.dart:345`, `transactions_screen.dart:353`.

Artinya: data Beranda yang **sudah tampil dan masih valid** dihapus dulu,
diganti skeleton kosong selama 1,5–4 detik, baru konten muncul lagi dengan
cross-fade. Inilah yang terlihat sebagai "animasi perpindahan lambat" —
bukan durasi animasinya (200 ms), melainkan **layar kosong yang lama**.

### #5 — Payload besar + kerja main-thread + indeks DB yang kurang
- `.select()` **tanpa daftar kolom** di semua query transaksi
  (`transaction_service.dart:94, 108, 140, 166, 210, 230, 246`): setiap
  baris membawa semua kolom (termasuk `note` panjang). `listRange` 12 bulan
  mengambil **sampai 500 baris penuh** (`beranda_screen.dart:458–463`)
  hanya untuk agregat insight/dana darurat/goal — padahal agregatnya bisa
  dihitung server-side seperti `month_mix`.
- Parse di UI thread setelah jaringan: `SaasTransaction.tryFromMap` per
  baris (500× di `listRange` + 200× di `listMonth` + 100× di
  `listMonthPage`), `DateTime.tryParse(t.date)` **per baris di dalam loop**
  (insight mingguan `:479–493`; loop goal `O(goals × hist)` `:539–556`
  dengan `tryParse` ganda per iterasi), `topOf()` per baris. JSON decode
  Supabase juga di main isolate. Ini menunda frame pertama konten muncul
  setelah data tiba.
- **Indeks DB:** di `supabase/migration_squashed.sql` hanya ada indeks
  `transactions(org_id, source_hash)` (partial, `:116`) dan
  `transactions(org_id, created_at)` partial auto (`:384–386`). **Tidak ada
  indeks `(org_id, date)`** — padahal semua query bulan (`listMonth`,
  `listMonthPage`, `listRange`) dan RPC `month_mix` (agregat `where org_id
  … group by type, category`, `:1251–1311`, dua kali scan tabel per
  panggilan) memfilter `org_id + rentang date + order by date`. Postgres
  kemungkinan bitmap/seq scan + sort. Perlu verifikasi `EXPLAIN` di
  Supabase sebelum menuduh — lihat §4 F6.

**Bonus — bukan penyebab nav, tapi biaya startup:** `main.dart:147–149`
menjalankan `TransactionService().backfillMissingCodes(orgId)` di tiap
start app (select 100 id + RPC mint per baris yang kosong). Bila banyak
kode kosong, startup ikut lambat. Bukan fokus laporan ini, dicatat saja.

**Yang sudah benar (jangan dirusak):** `main.dart:62–80` init paralel
(`Future.wait` Supabase + prefs + settings); `_loadYearFlow` 12 RPC paralel;
insight AI Laporan unawaited; widget snapshot fire-and-forget; debounce
burst realtime 2 detik; `monthMix` RPC agregat (jauh lebih ringan daripada
tarik 200 baris — fallback `listMonth`-nya yang mahal).

---

## 2. Alur sekarang vs alur seharusnya

```
SEKARANG (tiap pindah tab):
ketuk tab → _reloadTab → _load()
  → buang data lama, tampil skeleton
  → await Q1 → await Q2 → … → await Q13 (sekuensial, ada duplikat)
  → parse 500+200+100 baris di UI thread
  → setState konten muncul (+ cross-fade 200 ms)
  Total: ~1,5–4 dtk layar kosong per pindah tab

SEHARUSNYA:
ketuk tab → tampil INSTAN data terakhir (IndexedStack sudah menyimpannya)
  → refresh diam-diam di background (paralel, dedup, cache-first)
  → bila data berubah: update halus tanpa skeleton;
     bila belum ada data sama sekali: skeleton hanya saat itu
  → indikator kecil "memperbarui…" bila refresh > 1 dtk
  Total yang dirasakan: ~0 dtk (konten lama) + update senyap
```

Prinsip: **navigasi tidak boleh menunggu jaringan; jaringan mengikuti
navigasi.**

---

## 3. Rencana perbaikan konkret (tanpa ubah logika bisnis)

### F1 — Paralelkan + dedup `_load()` Beranda (dampak terbesar)
`lib/screens/beranda/beranda_screen.dart:239–632`
- Gabungkan query independen dalam satu `Future.wait`: `listMonthPage`,
  `monthMix(cur)`, `monthMix(prev)`, `fetchGamification`, `WalletService.list`
  + `balances`, `listRange`, `fetchBudgetLimits` (sekali). Perkiraan: 11–13
  round-trip sekuensial → **~3–4 round-trip efektif** (yang terpanjang
  yang menang).
- Hapus duplikat: `fetchBudgetLimits` kedua (`:564`) pakai hasil `:374`;
  `listMonth(cur)` kedua (`:565–566`, untuk `clean30`) pakai `txs` dari
  `:273` yang sudah dimuat — jangan fetch ulang bulan yang sama.
- `monthMix(prev)` hanya dibutuhkan bila `month == currentMonth()` —
  sudah begitu; pertahankan.

### F2 — Cache-first + stale-while-revalidate
`lib/services/transaction_service.dart`, `lib/services/offline_cache.dart`,
`lib/screens/beranda/beranda_screen.dart`
- Saat `_load`: tampilkan dulu `readTxCache` / `readMixCache` bila ada
  (tampilkan seketika, `loading = false`), lalu fetch jaringan di
  background dan update bila berubah.
- Beranda pakai `WalletCache.peek(orgId)` (TTL 60 dtk sudah ada) untuk
  `list` + `balances`; isi cache lewat `WalletCache.store` sesudah fetch
  (cek siapa yang memanggil `store` saat ini — bila belum ada pemanggil,
  tambahkan di jalur fetch dompet).
- Tambah cache memori TTL singkat (60 dtk, pola `WalletCache`) untuk
  `fetchBudgetLimits` dan `fetchGamification` — keduanya berubah jarang.
- Invalidasi: tiap simpan/edit/hapus transaksi, budget, dompet, dan tiap
  burst realtime → tandai cache kotor supaya refresh berikutnya fetch
  jaringan (jangan andalkan TTL saja).

### F3 — Jangan buang konten lama; skeleton hanya saat benar-benar kosong
`lib/screens/beranda/beranda_screen.dart:239–250, 937–944` (pola sama di
`reports_screen.dart:535`, `budgets_screen.dart:345`,
`transactions_screen.dart:353`)
- `_load()`: jangan reset `snapBudgetLeft/dashBudgets/dashNet/dashDebts`
  dan jangan `setState(loading: true)` bila `items` sudah ada. Tambah
  state terpisah, mis. `refreshing` — tampilkan indikator kecil
  (mis. `LinearProgressIndicator` tipis / teks "memperbarui…") di atas
  konten lama, bukan menggantinya dengan skeleton.
- `BerandaSkeleton` hanya bila `loading && items.isEmpty` (first load /
  ganti workspace / ganti bulan).

### F4 — Reload tab hanya bila kotor, + guard in-flight
`lib/screens/shell/main_shell.dart:343–350, 128–133, 153–171`
- `_select()`: jangan `_reloadTab` membabi buta. Reload hanya bila:
  (a) tab belum pernah dimuat, (b) ada flag kotor (diset oleh
  `_reloadAll`/burst realtime/simpan), atau (c) TTL sejak load terakhir
  habis (mis. 60 dtk). Jika tidak, pindah tab = ganti `index` saja.
- `_reloadAll()`: debounce (mis. gabungkan panggilan < 500 ms) supaya
  burst realtime + resume + net-change tidak memicu 3× `_load` beruntun.
- Tiap `_load()` (Beranda/Transaksi/Budget/Laporan): tambah generation
  counter — abaikan hasil `_load` lama bila `_load` yang lebih baru sudah
  dimulai (cegah last-writer-wins saat bolak-balik tab cepat).

### F5 — Kecilkan payload + pindahkan parse berat dari UI thread
`lib/services/transaction_service.dart`, `lib/screens/beranda/beranda_screen.dart`
- `listRange` 12 bulan: `select()` hanya kolom yang dipakai agregat
  (`type, category, amount, date`) — bukan semua kolom; pertimbangkan
  turunkan limit 500 → sesuai kebutuhan agregat, atau ganti dengan RPC
  agregat 12-bulan (seperti `month_mix`, sekali panggil).
- `listMonthPage`/`listMonth`: `select()` kolom yang dipakai list +
  agregat saja.
- Di loop insight/goal/clean30: parse `t.date` **sekali** per transaksi
  (simpan hasil parse), jangan `DateTime.tryParse` berulang di loop
  bersarang; `topOf()` dihitung sekali per kategori unik bila memungkinkan.
- Bila masih berat: `compute()` (isolate) untuk `foldMonthMix` +
  `tryFromMap` atas 500 baris — ukur dulu (§5), jangan optimasi buta.

### F6 — Indeks DB (migration baru, verifikasi dulu)
`supabase/migration_XX_*.sql` (baru, jangan edit history)
- Di Supabase Dashboard → SQL Editor, jalankan `EXPLAIN (ANALYZE,
  BUFFERS)` untuk `month_mix` dan query `listMonth` di org Sendy.
  Bila terbukti seq scan / sort mahal, tambah:
  `CREATE INDEX IF NOT EXISTS transactions_org_date_idx
   ON transactions (org_id, date DESC, created_at DESC);`
  Catatan: user yang menjalankan migration di Dashboard (sesuai workflow
  repo); jangan klaim sudah diterapkan sebelum ada bukti.

### F7 — Opsi besar (bila F1–F5 belum cukup)
- Satu RPC `dashboard_summary(p_org_id, p_month)` yang mengembalikan
  mix bulan ini + mix bulan lalu + saldo dompet + gamifikasi + budget
  limits dalam satu round-trip. Ini perubahan server + client yang lebih
  besar — lakukan hanya bila pengukuran §5 menunjukkan round-trip count
  masih jadi bottleneck setelah F1.

---

## 4. Risiko yang dijaga

| Risiko | Mitigasi |
|---|---|
| Data basi (cache-first menampilkan angka lama) | TTL 60 dtk + invalidasi saat simpan/edit/hapus + burst realtime menandai kotor; angka otoritatif tetap dari server; beri label waktu update bila perlu |
| Duplikasi fetch (paralel `Future.wait` + refresh background) | Satu sumber pemanggil per data; dedup hasil (F1); jangan panggil `listMonth` + `monthMix` untuk data yang sama |
| Race last-writer-wins (tab cepat) | Generation counter di tiap `_load` (F4); `mounted` check tetap |
| Skeleton hilang → layar "kosong" saat first load | Skeleton tetap dipakai bila benar-benar belum ada data (F3) |
| Realtime burst memicu reload saat user sedang scroll/input | Debounce `_reloadAll` (F4); reload background tanpa reset scroll (konten lama dipertahankan, F3) |
| Indeks baru memperlambat insert | Indeks `(org_id, date, created_at)` kecil; ukur `EXPLAIN` dulu; insert auto-track sudah rate-limited (10/60 dtk) |
| Perubahan `select()` kolom memecahkan `tryFromMap` | `tryFromMap` sudah fail-soft (`whereType`); tambah test untuk kolom minimal |

---

## 5. Cara mengukur sebelum/sesudah di HP (langkah sederhana)

Catatan: `DiagLog.write` (`lib/utils/diag_log.dart:13–15`) **tidak menulis
di APK release** (`if (kReleaseMode) return`) — jadi pengukuran harus
manual di HP, atau tambah log timestamp sementara di build debug.

**Ukur yang dirasakan user (stopwatch HP lain / jam):**
1. Di Beranda, ketuk tab Transaksi → kembali ke Beranda. Catat detik dari
   ketukan sampai angka saldo + kartu tampil penuh (bukan skeleton).
   Ulangi 3×, ambil rata-rata. Lakukan untuk tiap pasangan tab
   (Beranda↔Transaksi, Beranda↔Budget, Beranda↔Laporan).
2. Target sesudah perbaikan: **pindah tab menampilkan konten lama seketika
   (< 0,3 dtk)**; refresh diam-diam selesai < 2 dtk tanpa skeleton ulang.
3. Uji skenario: (a) online Wi-Fi, (b) data seluler, (c) bolak-balik tab
   5× cepat — pastikan tidak ada konten bulan yang salah / dobel.
4. Uji stale: catat transaksi baru di HP lain / web, kembali ke Beranda —
   pastikan angka berubah ≤ 60 dtk atau setelah tarik-muat-ulang.

**Ukur sisi server (bila sempat, di Supabase Dashboard):**
5. Dashboard → API → Logs: hitung request PostgREST/RPC per satu kali
   pindah ke Beranda sebelum vs sesudah (target: dari ~11–13 → ~3–4
   efektif setelah F1; idealnya 1 setelah F7).
6. SQL Editor: `EXPLAIN (ANALYZE, BUFFERS) select … from transactions
   where org_id = … and date >= …` — pastikan memakai indeks, bukan
   seq scan (dasar F6).

**Checklist penerimaan (definisi "selesai"):**
- [ ] Pindah tab menampilkan konten lama seketika, tanpa skeleton,
      bila data sudah pernah dimuat.
- [ ] Skeleton hanya muncul saat first load / ganti workspace / ganti bulan.
- [ ] Satu `_load()` Beranda ≤ 4 round-trip efektif (tidak ada fetch bulan
      yang sama 2×).
- [ ] Bolak-balik tab cepat tidak menampilkan data bulan yang salah.
- [ ] Data baru (transaksi/budget/dompet) tetap muncul ≤ 60 dtk atau
      setelah simpan, tanpa perlu keluar-masuk app.
