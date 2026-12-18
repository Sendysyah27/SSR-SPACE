# AUDIT.md — SSR SPACE

Audit keamanan & kualitas fitur **auto-track notifikasi bank / dompet digital**.  
Tanggal audit: **2026-09-24** · Versi saat audit: 2.3.2+14 → dieksekusi sampai **2.3.6+19**.  
Lensa: OWASP / RLS Supabase / input hostile (isi notif pihak ketiga).

**Update 2026-09-24/25 (sesi lanjutan):**
- Bug **input manual gagal** (`date` null eksplisit → default `current_date` tak dipakai) fixed di `385489a` + test `tx_payload_test.dart`.
- **Redesign UI/UX** anti-slop selesai (`a0cf623`): dial `ENERGY 2 / RHYTHM 2 / MOTION 2`, 5 widget baru (`SectionCard`, `StatusChip`, `TxRow`, `PrimaryButton`, `PinField`), 16 layar diredesain, `dashboard_screen` dihapus (dead code), kontras hero zamrud diperbaiki (WCAG AA). Delivery Gate antislop PASS.
- Fix build CI (`4693c88`): `ExtendedFloatingActionButton` sudah tak ada di Flutter stable + `NavigationBar` tak punya param `iconTheme` (dipindah ke `NavigationBarTheme`). **Pelajaran: `flutter test` tak menangkap error layar yang tak di-import test; `flutter build apk` wajib hijau sebelum dibilang selesai.**
- **BRI**: diverifikasi user di device → deteksi notif **aman** (sebagian A6).
- **Bug sisa belum diidentifikasi** — BRI lolos tapi user masih melaporkan bug; detail + root cause = sesi baru.
- APK rilis: `/sdcard/Download/SSR-SPACE/SSR-SPACE-2.3.5-18-redesign.apk`
- **Fase 1 scale** (invite workspace + foreground service): kode + docs commit lokal; CI milestone 1 run `36069820717` dan milestone 2 run `36075349074` hijau. Changelog commit di §7.
- APK rilis Fase 1: `/sdcard/Download/SSR-SPACE/SSR-SPACE-2.3.6-19-fase1-scale.apk` (diunduh dari run CI setelah push docs ini)
- **Fase 2 D1** (2026-09-25): CI kini wajib lulus `flutter analyze` sebelum test; 26 temuan lama dibersihkan sekali jalan (`739fbb4` + `e7e88e8`), run `36090886163` hijau penuh (analyze → test → APK).
- **Fase 2 hardening** (2026-09-25): A3 rate limit auto-insert + A4 audit log (`migration_11_hardening.sql`), error monitoring in-house (`client_errors` + `ErrorReporter`), D5 backup manual multi-CSV. CI run `36098447278` hijau penuh; APK `SSR-SPACE-2.3.7-20-fase2-hardening.apk`. **User wajib jalankan migration_11 di Supabase.**
- **Fase 3 awal** (2026-09-25): spike limit plan Supabase (hasil §4) + D4 dependabot & pin actions by SHA (D2 sekalian selesai).
- **A0 bug sisa pasca-redesign — SELESAI** (2026-09-25): root cause = **prefix package salah**. App **SeaBank** (Play Store) pakai `id.co.bankbkemobile.digitalbank` → kena label "KEB Hana"; **KEB Hana asli** (`co.id.myhana.app`) tidak terpantau sama sekali. Fix: pindahkan prefix BKE (`id.co.bankbkemobile`, `id.co.bankbke`) ke SeaBank, KEB Hana → `id.co.kebhana` + `co.id.myhana.app`, test dibalik. **Fitur baru: privacy mode "Samarkan nominal"** (`mask.dart` + `amt()`, toggle mata di Beranda + tile Lainnya, `test/mask_test.dart`).
- **Fase 3 F3-c/F3-d** (2026-09-25): **test RLS server-side di CI** (`rls-test.yml` + `supabase/test/`, 40+ assert, lulus lokal + CI) → **nemukan 2 temuan** → `migration_12_join_fixes.sql` (**[P0] bikin workspace baru gagal sejak migration_07** — subquery `organizations` di policy `join own org` kena RLS "member read org" (chicken-and-egg); + [minor] `join_org_by_invite` cek EXHAUSTED sebelum idempoten); **F3-d**: `migration_13_retention.sql` (pg_cron retention) + `backup-db.yml` (pg_dump mingguan, butuh secret `SUPABASE_DB_URL`). **Migrasi 12 + 13 sudah dijalankan user (2026-09-25)**; secret `SUPABASE_DB_URL` diset → backup mingguan aktif (run `36110689118` hijau, artifact 63 KB).
- **Sesi tagline + intro consent + font premium** (2026-09-25, v2.3.9+22): tagline resmi **"Simple. Secure. Reliable. Your Finance Space."** (kata Offline dibuang; D3 pubspec description ditutup); **IntroConsentScreen** carousel 4 halaman + checkbox persetujuan (prefs `consent_v1`, gate di splash sebelum workspace); **font global** Plus Jakarta Sans + Anton (wordmark) + Phosphor Fill (intro) dari `sdcard/Assets/` → `assets/fonts/`; DESIGN.md tipografi/ikon ditulis ulang. Changelog commit di §7.

---

## Ringkasan eksekutif

| Area | Sebelum | Sesudah (commit `9634116`…`d4aec58`) |
|------|---------|----------------------------------------|
| Join workspace | User manapun bisa insert `org_members` utk org apa pun | Hanya pembuat (`created_by`) atau owner/admin via `is_org_admin` |
| `mint_tx_code` | SECURITY DEFINER tanpa authz | Wajib member org tsb |
| Mapping dompet | Notif otomatis **tanpa** `wallet_id` | Pref per-app + auto-match nama wallet |
| Kategori | = nama app (`DANA`) | Pref `track_cat_*`, default null |
| Tanggal transaksi | Selalu `current_date` server | `date` = hari saat notif diterima |
| Match app | Substring bebas | Allowlist **prefix package** |
| Dedup hash | Permanen (tanpa hari) | Per **hari** + content + package |
| Urutan TX code | Mint dulu → insert bisa gagal → lubang nomor | Insert dulu → mint → update |
| Regression 07 | — | Policy SELECT org_members self-ref → recursion dompet → **migration_08** |

**Status CI setelah fix:** green · 11 file test · APK `ssr-space-apk` sukses (build `4693c88`).

---

## 1. Peta ancaman auto-track (threat model singkat)

### Trust boundary
| Boundary | Arah data | Risiko |
|----------|-----------|--------|
| Notifikasi Android → app | Hostile text (attacker bisa push notif dari app mirip nama) | Salah nominal, salah jenis, spam insert |
| App → Supabase (anon key + user JWT) | Semi-trusted client | IDOR org, tulis lintas workspace |
| Supabase RLS | Server-side gate | Policy salah = bocor massal |
| Isi notif ke UI recent | Local only | Screenshot / screen share bocor PII transaksi |

### Aset
- Saldo & mutasi nyata user (wallets, transactions)
- Membership workspace (org_members)
- Sequence kode TX
- Token keystore release (CI secrets — sudah benar di GitHub Secrets)

### STRIDE ringkas
| T | Temuan | Mitigasi sekarang |
|---|--------|-------------------|
| Spoofing | App package mirip bank | Allowlist prefix; masih bisa typosquat prefix panjang → monitor |
| Tampering | Insert tx org lain | RLS member-only + `created_by` join |
| Repudiation | “Saya tidak catat itu” | `source_package`, `source_hash`, `note` “Otomatis dari X”; belum ada audit log server |
| Info disclosure | Baca tx org lain | RLS + **migration_08** hilangkan recursion / policy longgar |
| DoS | Flood notif → insert | Unique hash/hari; **belum** rate limit |
| Elevation | Join org korban; mint code org lain | Fixed P0 |

---

## 2. Temuan detail & status

### P0 — Keamanan (SELESAI)

#### A1. RLS join org terlalu longgar
**Lokasi (lama):** `migration_02` / `schema.sql`  
`with check (user_id = auth.uid())` tanpa cek siapa yang boleh join.

**Eksploitasi:** attacker login → `insert into org_members (org_id=victim, user_id=self, role=member)` → RLS `member wallets` / `member tx` lolos → baca/tulis buku kas korban (termasuk hasil auto-track).

**Fix:** `migration_07_security.sql`
- kolom `organizations.created_by`
- insert org: `created_by = auth.uid()`
- insert membership: self jika pembuat, ATAU `public.is_org_admin(org_id)`

**Verifikasi:** user lama tanpa `created_by` di-backfill dari owner pertama.

#### A2. `mint_tx_code` tanpa authorization
**Lama:** siapa pun `authenticated` bisa `rpc('mint_tx_code', {p_org_id: org_lain})` → increment sequence korban.

**Fix:** di dalam function  
`if not exists (select from org_members where org_id=p and user_id=auth.uid()) then raise …`

#### A3. RLS recursion (regression setelah 07)
**Gejala:** app → Dompet → **“Gagal memuat dompet. Periksa koneksi.”**  
**Akar:** policy  
`member read org_members` USING `(… or exists (select from org_members …))`  
→ Postgres re-enter policy → *infinite recursion detected in policy for relation org_members* → query `wallets` (RLS-nya juga baca `org_members`) ikut gagal.

**Fix:** `migration_08_fix_rls_recursion.sql`
1. `drop policy "member read org_members"`
2. SELECT cukup `own memberships` (`user_id = auth.uid()`)
3. Helper `is_org_admin(uuid)` SECURITY DEFINER untuk INSERT join
4. Error UI wallets kini menyebut recursion bila masih terjadi

**Lesson (wajib di AGENTS):**  
> Jangan pernah bikin policy SELECT `org_members` yang subquery ke `org_members`.

---

### P1 — Integritas auto-track (SELESAI di `9634116`)

#### B1. Transaksi otomatis tidak nempel dompet
`notif_track_service` dulu insert tanpa `wallet_id`.

**Fix:**
- Pref `track_wallet_<Label>` (dropdown di Pengaturan pelacakan)
- Fallback: cocok `wallet.name` mengandung label / alias (`myBCA`→BCA, `Livin Mandiri`→Mandiri, …)
- Status bila gagal: `Tersimpan (dompet belum cocok)`

#### B2. Kategori = nama aplikasi
`category: appLabel` → budget “Makan” tidak kena; muncul budget aneh “DANA”.

**Fix:** `category` dari `track_cat_<Label>` (opsional). Default `null` → agregat “Lainnya”.  
Note tetap `Otomatis dari <Label>`; sumber app via `source_package`.

#### B3. Tanggal selalu hari ini (server)
**Fix:** kirim `date: ymd(capture.at)`.  
**Limitasi:** plugin tidak kasih `when` notif asli → “hari ini” = saat event diterima. Scan ulang shade lama bisa salah hari → backlog parse tanggal dari teks / ganti plugin.

#### B4. Match package substring
Dulu: `p.contains('dana')`, `contains('blu')`, `contains('btn')` → `com.example.danagame`, bluetooth, dll ikut.

**Fix:** `WatchedApp.packagePrefixes` + `==` atau `startsWith(prefix + '.')`.  
Test: `com.example.danagame` → null; `com.bluetooth…` → null; `id.dana.debug` → DANA.

**Sisa risiko:** prefix masih bisa terlalu umum (`com.shopee`, `com.bri.browser`) — audit prefix vs package asli rilis Play Store perlu diverifikasi di device.

#### B5. Dedup hash tanpa waktu
Dulu: `sha256(pkg|title|content)` unique per org → notif promo identik besok ditolak.

**Fix:** `sha256(YYYY-MM-DD|pkg|title|content)`.

#### B6. Burn sequence TX
Dulu: `mintCode()` → `add()`; insert gagal (23505 / RLS) → nomor hilang.

**Fix:** `TransactionService.add`:
1. insert tanpa code  
2. bila `code == null` → mint → `update set code`  
3. kegagalan mint ditelan (transaksi tetap ada)

---

### P2 — Kualitas (SELESAI sebagian)

| ID | Temuan | Status |
|----|--------|--------|
| C1 | Field `createdAt` tanpa init constructor | ✅ model lengkap + `fromMap created_at` |
| C2 | Helper `dayLabel`/`txTime` tak terpakai | ✅ dipakai beranda |
| C3 | Test hanya parse amount | ✅ + hash hari, allowlist, ymd, CapturedNotif, pref key |
| C4 | Spec docs bilang offline sqflite | ✅ header spec diupdate |
| C5 | `forceSave` skip gate amount≤0 | ✅ dipersempit; master toggle masih bisa “manual save” (by design) |
| C6 | Input manual gagal “Gagal menyimpan” (2.3.4+) | ✅ `385489a`: `txInsertPayload` selalu isi `date` (default hari ini), error Postgrest transparan, test `tx_payload_test.dart` |
| C7 | Build APK gagal di CI padahal test hijau | ✅ `4693c88`: API Flutter stable (`FloatingActionButton.extended` + `NavigationBarTheme`) |

---

### P3 — Terbuka (belum dikerjakan)

Lihat **Backlog** di bawah.

---

## 3. Pipeline auto-track (referensi kode)

```
lib/main.dart
  SupabaseConfig.init()
lib/screens/shell/main_shell.dart:26
  NotifTrack.ensureListening()
lib/services/notif_track_service.dart
  notificationsStream → _onEvent
lib/services/notif_parse.dart
  matchWatchedApp / parseNotifAmount / classifyNotif / notifHash / ymd
lib/services/transaction_service.dart
  add() → insert → mint_tx_code → update code
lib/screens/lainnya/notif_settings_screen.dart
  master + per-app + wallet mapping + recent + forceSave
supabase/migration_06_notif_source.sql
  source_package, source_hash, unique_tx_hash
supabase/migration_07 + 08
  RLS join + is_org_admin + drop recursion policy
```

### Gate `_onEvent` (order)
1. `hasRemoved` → skip  
2. package kosong / == `com.ssr.space.ssr_space` → skip  
3. `matchWatchedApp == null` → status “Bukan app terpantau”  
4. `track_master` false → skip  
5. `track_<Label>` false → skip  
6. no session → skip  
7. no `active_org_id` → skip  
8. amount null / ≤0 / type null → skip  
9. resolve wallet + category → `add(...)`  
10. `PostgrestException 23505` → “Sudah pernah dicatat”

---

## 4. Backlog / update lanjutan (jelas & terurut)

### Sprint A — P0/P1 sisa (disarankan berikutnya)

| # | Item | Detail “done when” |
|---|------|---------------------|
| A0 | **Bug sisa pasca-redesign** | ✅ **SELESAI 2026-09-25** — root cause: allowlist salah. SeaBank (`id.co.bankbkemobile.digitalbank`) dilabel "KEB Hana"; MyHana (`co.id.myhana.app`) tak terpantau. Fix di `notif_parse.dart` + test dibalik. Sisa A6 (verifikasi prefix bank lain) terpisah. |
| A1 | **Edit transaksi** (wallet, kategori, tanggal, amount) | ✅ done `2.3.4+16` edit in-place + hapus berkonfirmasi (`transactions_screen`, `TransactionService.update`/`delete`) |
| A2 | **Saldo dompet** | ✅ done `2.3.4+16` view `wallet_balance` (`migration_09`, `security_invoker`); tampil di Dompet + dropdown form |
| A3 | **Rate limit auto-insert** | ✅ done `2.3.7+20`: trigger `before insert` di `transactions` (migration_11), maks 10 auto-insert/60 detik/org → `RATE_LIMITED` → status recent "Dibatasi, terlalu banyak. Coba lagi."; form manual bebas limit |
| A4 | **Audit log server** | ✅ done `2.3.7+20`: tabel `audit_logs` + trigger SECURITY DEFINER `tx_auto_insert` & `org_join` (migration_11); RLS SELECT member saja, client write deny total; tanpa UI (baca via Dashboard) |
| A5 | **Invite workspace** | ✅ done `2.3.6+19` (migration_10, token hash + RPC `join_org_by_invite`); UX Lainnya → Undang anggota |
| A6 | **Verifikasi package Play Store** | Di device: catat `packageName` asli tiap bank di allowlist; perbaiki prefix yang meleset. **BRI ✅ aman (user device, 2026-09-24); SeaBank ✅ + KEB Hana ✅ (Play Store + App info device, 2026-09-25)**; sisa: myBCA/BCA/DANA/OVO/dst |
| A7 | **Bikin workspace baru gagal sejak migration_07** | ✅ ditemukan test RLS F3-c (2026-09-25), fixed `migration_12`: policy `join own org` subquery `organizations` kena RLS "member read org" → 42501 chicken-and-egg; fix helper `is_org_creator` SECURITY DEFINER. Gejala user: "Gagal membuat workspace. Periksa nama dan koneksi." |
| A8 | **Re-join invite selalu INVITE_EXHAUSTED** | ✅ fixed `migration_12`: cek "sudah member" (idempoten) dipindah sebelum cek EXHAUSTED di `join_org_by_invite`; non-member tetap tak lolos tanpa slot |

### Sprint B — Kualitas auto-track

| # | Item | Detail |
|---|------|--------|
| B1 | **Tanggal dari isi notif** | Regex `dd/MM/yyyy` / `yyyyMMdd` di title-content → `date` lebih akurat untuk scan ulang |
| B2 | **Ganti / fork plugin notif** | Plugin sekarang tanpa timestamp; eval `flutter_notification_listener` (ada `timestamp`) atau native |
| B3 | **Foreground service / boot receiver** | ✅ done `2.3.6+19` (`flutter_foreground_task` specialUse, start/stop dari `track_master`) |
| B4 | **Parser nominal lebih cerdas** | Ambil kandidat `Rp` **terakhir** / kandidat terbesar; handle `IDR`; tolak promo “Rp0” |
| B5 | **Classifier dua-arah** | Bila in+out → coba urutkan frasa / minta user pilih di recent (sudah ada Simpan manual) |
| B6 | **Persist recent notif** | Table lokal / prefs agar history tidak hilang restart |
| B7 | **Test integration gate** | Fake event stream → assert insert / skip per gate (mock Supabase) |

### Sprint C — Produk & design

| # | Item | Detail |
|---|------|--------|
| C1 | Transfer antar dompet **leg atomik** di cloud | Saat ini transfer = 1 row type=transfer; perlu 2-leg atau view saldo konsisten |
| C2 | Hapus / edit budget historis bulan lalu | |
| C3 | Grafik dashboard (fl_chart sudah di pubspec, dipakai?) | Pastikan pie/garik sesuai spec lama |
| C4 | Onboarding PIN vs Supabase auth flow | Clarify: PIN lokal masih dipakai parallel? Dokumentasikan |
| C5 | Dark mode / toggle | DESIGN.md mon-light; hanya ship bila diminta + R-34 |
| C6 | Sync offline-first (kembali sqflite + Supabase sync) | Hanya bila user mau offline; berat |
| C7 | **Scan struk DIPARKIR (putusan user 2026-09-29, BELUM eksekusi)** | Wizard catat 2 langkah TETAP; yang dihapus update berikut: `_ScanRow` + dialog sumber + `_pickScanSource` di `tx_input_sheet.dart`, 14 kunci `rcp_*` (kecuali dipakai), dep `google_mlkit_text_recognition` + `image_picker` + `image` (cek `permission_handler` tak ikut). DISIMPAN: `receipt_parse.dart` + `test/receipt_parse_test.dart` (murni, lolos) + spec/plan 2026-09-29. BUKTI: `fromFilePath` NPE native (hanya catch IOException) → bitmap RGBA (gagal decode, stride terbukti BUKAN sebab: guard lolos) → NV21 `fromBytes` TETAP `InputImageConverterError`+NPE `getClass() on null` di 2.8.0+55. Kesimpulan: NPE bukan di konversi gambar, tersangka = load model bundled/minify R8 di device. Investigasi lanjut (bila dibuka lagi): build tanpa minify A/B, atau Cloud Vision via Edge Function proxy (bayar $1.50/1000, butuh backend+kuota). TANPA commit/push untuk ini — digabung update berikut |

### Sprint D — Infra

| # | Item | Detail |
|---|------|--------|
| D1 | CI: `flutter analyze` step | ✅ done 2026-09-25: langkah `flutter analyze` blocking sebelum test (`739fbb4`); 26 temuan lama (5 warning `unawaited_return_in_try_block`, 21 info: deprecation `withOpacity`/`DropdownButtonFormField.value`/`anonKey`, curly braces, unnecessary import, const) dibersihkan di `e7e88e8`; CI run `36090886163` hijau |
| D2 | Setup-java v5 + checkout v5 | ✅ done 2026-09-25 (sekalian D4): `checkout` **v7.0.1**, `setup-java` **v6.0.1** (lewat v5 — versi terbaru 2026), di-pin SHA |
| D3 | Pubspec description masih “offline multi-dompet” | ✅ done 2.3.9+22: description = tagline + realita SaaS (workspace + auto-track), kata "offline" dibuang |
| D4 | Dependabot / pin actions by SHA | ✅ done 2026-09-25: `.github/dependabot.yml` (github-actions, weekly, digroup 1 PR) + 4 action di `apk.yml` di-pin commit SHA + komentar versi (`checkout` v7.0.1, `setup-java` v6.0.1, `flutter-action` v2.23.0, `upload-artifact` v7.0.1) |
| D5 | Backup export DB | ✅ **manual** multi-CSV (dompet/transaksi/budget) dari Lainnya → Cadangkan data (`backup_export.dart`); **otomatis ✅ 2026-09-25**: `backup-db.yml` pg_dump mingguan (cron Senin 02:00 UTC) → artifact 30 hari, butuh secret `SUPABASE_DB_URL` |
| D6 | Retention `client_errors` + `audit_logs` | ✅ done 2026-09-25: `migration_13_retention.sql` (pg_cron harian: `client_errors` 30 hari, `audit_logs` 180 hari, `cron.job_run_details` 14 hari; idempotent). UI baca `audit_logs` opsional tetap backlog |
| D7 | Error monitoring lanjutan | ⬜ Baru: eksplorasi alert/DSN Sentry bila volume error in-house mulai besar |
| D8 | Anti-pause heartbeat free plan | ⬜ Baru: workflow GitHub Actions cron (mis. 2×/minggu) hit query ringan ke project → cegah pause 7 hari (lihat §4 Fase 3). Alternatif: email warning dibaca, atau naik Pro |

### Fase 3 — Cek limit plan Supabase (spike, 2026-09-25)

Sumber: `supabase.com/pricing` + docs *Project Pausing* (nilai 2026; bisa berubah — cek ulang sebelum Fase 4).

| Kuota | Free | Pro ($25/bln) | Pemakaian kita (free, user sedikit) |
|-------|------|---------------|-------------------------------------|
| DB size | 500 MB | 8 GB (+$0,125/GB) | Baris kecil: transaksi/audit/error ~ratusan baris/org → **jauh di bawah** |
| Egress | 5 GB | 250 GB | Fetch list per sesi (KB-an) → cukup untuk ribuan sesi/bln |
| MAU auth | 50.000 | 100.000 | Puluhan–ratusan |
| Edge fn | 500k invocations | 2 jt | `create-snap` hanya saat checkout (Fase 4) |
| Realtime | 200 koneksi, 2 jt msg | 500 / 5 jt | **Tidak dipakai** (app reload per pindah tab) |
| File storage | 1 GB | 100 GB | Tidak dipakai |
| Project | maks 2 aktif | bayar per project | 1 project |
| **Pause inaktif** | **ya, 7 hari** (diperketat 2026-02-01) | tidak pernah | **RISIKO UTAMA** |
| Backup otomatis | tidak ada | harian, simpan 7 hari | Manual CSV (D5) saja — lemah untuk data finansial |
| Log retention | 1 hari | 7 hari | `client_errors`/`audit_logs` = tabel kita (aman), tapi log platform cuma 1 hari |
| pg_cron | ✅ tersedia | ✅ | Untuk F3-d retention |

**Kesimpulan:**
1. **Free cukup untuk skala sekarang → Fase 4 aman dimulai di free.** Kuota utama semua >10× kebutuhan.
2. **Risiko #1 = pause 7 hari inaktif**: tanpa user buka app / API dipanggil selama seminggu, project berhenti → semua user error. Supabase kirim email peringatan ~1 minggu sebelumnya; pulihkan = 1 klik (backup disimpan max 1 tahun). Mitigasi: **D8 heartbeat cron**, baca email warning, atau Pro.
3. **Trigger naik Pro ($25/bln):** (a) DB > ~400 MB, (b) mulai ada revenue Midtrans → backup harian otomatis wajib untuk data finansial, (c) pause jadi berulang/panic, (d) butuh log platform >1 hari untuk debugging. **Disarankan: naik Pro bersamaan dengan launch Fase 4 publik**, bukan sebelumnya. Catatan: **Supabase TIDAK punya trial Pro** (docs billing 2026) — upgrade langsung kena tagihan, batal = prorated credit.

### Fase 3 — Test RLS server-side di CI (F3-c, 2026-09-25)

- **Harness:** `supabase/test/setup.sql` mereproduksi lingkungan Supabase di Postgres polos (role `anon`/`authenticated`/`service_role`, schema `auth` + `auth.uid()` dari GUC `test.user_id`, default privileges grant-all ke client roles).
- **Runner:** `supabase/test/run.sh` = reset skema → setup → `schema.sql` → `migration_02..12` (ON_ERROR_STOP) → `rls_test.sql`. `migration_13` dilewati (butuh pg_cron).
- **Workflow:** `.github/workflows/rls-test.yml` — push `supabase/**` + PR + manual; service `postgres:16`.
- **Cakupan assert (T01–T11):** regresi recursion migration_08; isolasi baca & tulis lintas org (wallets/tx/budgets/subscriptions/audit_logs/orgs/org_members); auto-join org korban ditolak; `mint_tx_code` non-member error; rate limit 10/60s + manual bebas; audit trigger `tx_auto_insert`/`org_join` + client write audit ditolak; `client_errors` per-user; invite (hash-only, admin-only read/create, join sukses, exhausted+rollback, idempoten, anon denied); `tx_sequences` tersembunyi; `wallet_balance` security_invoker.
- **Temuan → `migration_12_join_fixes.sql` (wajib jalankan):** [P0] A7 + [minor] A8 (lihat Sprint A).

### Fase E — Refactor struktur lanjutan: bedah `build()` sisa (**SELESAI**, 2026-09-25)

Lanjutan Fase A–D (struktur saja — **pixel identik, nominal lewat `amt()`, nol ubah business logic**).
Disetujui user di sesi sebelumnya ("lanjutin di sesi baru"); daftar target diverifikasi ulang dari kode terkini.

| # | Layar | Blok `build()` >50 baris (sebelum) | Status |
|---|-------|-------------------------------------|--------|
| 1 | `transaksi/transactions_screen` | `build@282=75` (state + ListView), `build@420=109` (`_TxFormCard`) | ✅ `6673fd6` — `_TxStateScaffold`/`_TxListBody`/`_TxFormCard` |
| 2 | `lainnya/notif_settings_screen` | `build@244=87`, `build@447=59`, `build@547=54` | ✅ `669b540` — `_StatusLines`/`_ServiceLine`/`_RecentList`/`_RecentChips` |
| 3 | `lainnya/billing_screen` | `build@77=83` | ✅ `0508afc` (+ fix analyze: ctor scaffold positional + `const loading`) |
| 4 | `laporan/reports_screen` | `build@127=74` | ✅ `1ad05f3` — `_ReportsScaffold`/`_TxListCard` |
| 5 | `auth/auth_screen` `build@197=65` · `dompet/wallets_screen` `build@159=64` | | ✅ `836d9ac` — `_AuthHeader`/`_AuthFields`/`_AuthMessages`/`_AuthActions` + `_WalletsScaffold`/`_WalletOverview` |
| 6 | `workspace/org_switcher` `build@149=61` · `auth/splash` `build@84=56` · `shell/main_shell` `build@102=53` · `auth/onboarding` `build@103=52` | | ✅ `066ef76`/`4685a66`/`e891590`/`21a46f1` — `_OrgSwitcherScaffold`/`_OrgPickerBody`/`_OrgListCard`, `_SplashLoading`/`_SplashError`, `_MainBottomBar._destinations`, `_OnboardingBody` (+ `_stepDots` pindah body) |

**Hasil:** semua `build()` layar <50 baris (yang tersisa >50 hanya 3 widget lama yang memang di-scope out).
CI batch akhir `36133546126` hijau (sha `21a46f1`) → APK `SSR-SPACE-2.3.9-22-fasee-bedah-build.apk`.
Catatan: run `36131718083` (notif_settings) sempat **merah** karena 2 temuan analyze → fixed `0508afc`.

**Cara kerja:**
- Ekstraksi jadi widget `StatelessWidget` named; section khusus layar → private class in-file; lintas layar → `lib/widgets/`.
- Nilai styling disalin **persis** (padding/color/font/radius tak boleh beda satu pun); nominal tetap lewat `amt()`.
- Verifikasi per langkah: `dart format` parse check lokal → commit per layar → push → CI hijau (batch 2–4 layar per push) sebelum lanjut.
- **Widget lama dilewati** (`pin_field` 72, `tx_row` 69, `bank_track_row` 54): widget kohesif hasil redesign `a0cf623`, panjang build wajar.
- File yang diubah: hanya file layar; tak ada SQL/test/service.

### Polish visual "Fintech Ledger" (2026-09-25, staged — belum commit)

Pass visual-only 8 layar, keputusan user: Fraunces dibundel (tanpa `google_fonts`), ilustrasi unDraw mirror + recolor zamrud, chart = donut, stage saja (CI setelah "commit").

- **P0 fondasi:** `phosphor_flutter ^2.1.0`, `flutter_svg ^2.3.0`, `lottie ^3.6.1`, `skeletonizer ^3.0.0`, `fl_chart` 0.66→`^1.2.0` (belum dipakai → bebas), sdk `>=3.11.0`; Fraunces variable TTF → `assets/fonts/` + family di pubspec; `assets/illustrations/` (6 SVG) + `assets/lottie/check_pop.json`. Sumber aset dikelompokkan di `/sdcard/Assets/SSR-SPACE-polish/`. Baru: `lib/theme/app_typography.dart` (`SsrType`: heroMoney/moneyLarge/moneyMedium Fraunces — hanya nominal tunggal besar; Fraunces tak punya `tnum`, daftar kolom tetap PJS), `lib/theme/app_icons.dart` (semantik → Phosphor duotone; render wajib `PhosphorIcon` agar lapis sekunder 20% tampil).
- **P1 ikon:** nav 5 + FAB, `category_icons.dart` (11 peta), `tx_row` (kategori + badge bolt→lightning + glif arah kecil Masuk/Keluar/Transfer), `wallet_row` per-tipe (cash→money, ewallet→deviceMobile, bank→bank), `NavTile`/bulan/mata/state/pelacakan/invite. Nol `Icons.` tersisa di scope (kecuali fallback error Lottie → diganti `AppIcons.success`).
- **P2 empty+sukses:** `EmptyView.illustration` (SVG 120px, copy UD identik) di 6 layar; invite-list teks polos → SectionCard + SVG; `success_lottie.dart` (`showSuccessFlash` overlay ~950ms, `errorBuilder` fallback) dipicu Simpan transaksi (tambah+ubah) & Simpan budget.
- **P3 chart:** Laporan `_MonthFlowChart`/`_DonutDial`/`_FlowLegend` (donut Masuk zamrud/Keluar bata, `%masuk` tengah, legenda `amt()` → mask-aware; touch mati; hanya bila arus >0) + Selisih → `SsrType.moneyLarge`; Budget `_BudgetGauge` (cincin fl_chart ganti `LinearProgressIndicator`, animasi via `duration`/`curve` — `swapAnimation*` deprecated di 1.2.0) + angka → `SsrType.moneyMedium`.
- **P4 permukaan+skeleton:** hero SURPLUS: shadow ink 18%/blur 24 + border putih 8% + orb sheen + angka → `SsrType.heroMoney` (logika badge tak berubah); radius: `state_views` 16→`SsrRadius.card` (bar 4px dibiarkan, pill track); `skeletons.dart` (7 rangka `Skeletonizer.zone`+`Bone`) ganti 7 `LoadingView` scope (splash/org_switcher/billing tetap spinner — out of scope).
- **Verifikasi lokal:** `dart format` bersih di 10 file sentuh; semua `build()` <50 (donut awal 75 → pecah `_DonutDial`); tiap nama ikon di-grep ke sumber paket; API `PieChartData`/`Skeletonizer.zone`/`Bone.uniRadius`/`Lottie.errorBuilder` dicek dari tarball pub.dev. `flutter analyze/test` hanya bisa di CI (tak ada Flutter arm64).
- **Pelajaran CI (4 run merah sebelum hijau):** `phosphor_flutter` 2.1.0 mati di stable baru → jangan andalkan paket ikon yang extend `IconData`; vendor TTF + tulis `DuoIcon`/`subOf` sendiri (codepoint stabil,/tests tetap jalan). Analyzer baru galak soal const (`non_const_argument_for_const_parameter` menolak variabel ke `IconData()`, `prefer/unnecessary_const`): pola aman = field `static const` + `const` hanya di call-site yang argumennya const semua.

---

## 5. Checklist verifikasi manual (device)

Setelah install APK v2.3.3+ & migration 07+08:

- [ ] Daftar / login → buat workspace → **Dompet load** (bukan “Gagal memuat dompet”)
- [ ] Tambah dompet “DANA” + “Bank”
- [ ] Lainnya → Pelacakan otomatis → izin listener → master ON
- [ ] Map DANA → dompet DANA, kategori kosong
- [ ] Trigger notif uji (atau notif bank asli) → recent “Tersimpan”
- [ ] Beranda: baris “Otomatis”, tanggal hari ini, nominal benar
- [ ] Notif identik hari berikutnya → bisa dicatat lagi (hash beda hari)
- [ ] Force save notif ambigu → masuk
- [ ] User kedua **tidak** bisa insert membership org pertama (cek via SQL / API)
- [ ] `mint_tx_code` org lain → error “not a member”
- [ ] Budget kategori belanja terisi bila set `track_cat_*`
- [ ] Jalankan `migration_09_wallet_balance.sql` di Supabase Dashboard
- [ ] Install APK `2.3.4+16` → Dompet: saldo tampil per baris; wallet baru = `Rp0`
- [ ] Tambah transaksi in 100.000 ke DANA → saldo DANA `Rp100.000`
- [ ] Tap baris → ubah wallet ke Bank → simpan → kode TX sama, saldo DANA/Bank berubah
- [ ] Transfer DANA→Bank 30.000 → DANA −30.000, Bank +30.000
- [ ] Hapus transaksi dengan konfirmasi → hilang dari list, saldo balik
- [ ] Form transaksi: dropdown menampilkan `nama · Rp…`
- [ ] Auto-track “dompet belum cocok” → tap → pilih dompet → simpan → baris “Otomatis” tetap, saldo benar
- [ ] User kedua: query `select * from wallet_balance` → hanya row org sendiri (atau kosong)
- [ ] Balances gagal load: Dompet tetap tampil nama, nominal “Belum termuat”, bukan 0
- [ ] Empty list Transaksi: teks ajakan catat, bukan layar kosong tanpa keterangan
- [ ] Tombol Hapus / Simpan / Batalkan edit: mudah ditekan satu tangan, tanpa overflow horizontal di layar kecil
- [ ] Tidak ada `—` (em dash) di copy UI hasil build
- [ ] Install APK `2.3.5+18` → splash → login → semua tab terbuka, FAB “Catat” muncul, nav bawah 5 tab warna zamrud saat aktif
- [ ] Onboarding PIN: dua field tak rebutan fokus (field kedua fokus saat diketuk)
- [ ] Catat transaksi manual (in/out/transfer) dari FAB → tersimpan, saldo berubah
- [ ] Reproduksi **bug sisa** yang dilaporkan user → catat gejala + screenshot di sesi baru (A0)
- [ ] Jalankan migration_10_org_invites.sql di Supabase Dashboard
- [ ] Lainnya → Undang anggota → Buat undangan → salin kode → org switcher (device/user kedua) → Gabung → masuk workspace
- [ ] Kode invite kedaluwarsa/dipakai → pesan spesifik, bukan error generik
- [ ] Master ON → notif persist "SSR SPACE aktif" muncul; swipe app dari recents → buka lagi → transaksi notif tercatat
- [ ] Master OFF / logout → notif persist hilang
- [ ] Jalankan `migration_11_hardening.sql` di Supabase Dashboard (setelah migration_10)
- [ ] Auto-track normal (1–2 notif) → "Tersimpan" + baris `tx_auto_insert` muncul di `audit_logs`
- [ ] User join workspace (manual & via invite) → row `org_join` di `audit_logs`
- [ ] `insert into audit_logs` dari client biasa → ditolak RLS; `select` hanya row org sendiri
- [ ] Flood ≥11 notif cepat → status "Dibatasi, terlalu banyak. Coba lagi."; setelah >60 detik auto-track bisa lagi
- [ ] `client_errors` terisi setelah error uji → cek di Dashboard: ada `app_version`, **tidak ada** nominal/note/isi notif di kolom mana pun
- [ ] Install APK `2.3.7+20` → Lainnya → Cadangkan data → share sheet berisi 3 CSV; buka di Sheets → kolom lengkap, angka benar
- [x] Push Fase 3 → CI hijau walau semua action di-pin SHA; Dependabot sudah aktif (2 PR update github-actions sukses)
- [x] Push F3-c → run `rls-test` hijau (`36107004906`, suite T01–T11 lulus di postgres:16 CI); `build-apk` `36107004899` hijau
- [x] Jalankan `migration_12_join_fixes.sql` di Supabase Dashboard (setelah migration_11) — ✅ user 2026-09-25
- [ ] **Buat workspace BARU** → berhasil (bukan "Gagal membuat workspace") — regresi P0 A7
- [ ] Join via invite → keluar → tempel kode sama lagi → sukses/idempoten (bukan error "sudah dipakai")
- [x] Jalankan `migration_13_retention.sql` → ✅ user 2026-09-25 (cek `select * from cron.job where jobname like 'ssr_%'` → 3 job ada)
- [x] Secret `SUPABASE_DB_URL` diset (session pooler URI) → `backup-db` run `36110689118` hijau, artifact `ssr-space-backup` 63 KB `.dump`
- [x] Tanpa secret: `backup-db` skip dengan warning, tidak merah (run `36108091344`)
- [ ] Notif **SeaBank** asli → status recent "…dari SeaBank", pref `track_wallet_SeaBank` (bukan KEB Hana)
- [ ] Notif **MyHana/KEB Hana** → label "KEB Hana" (bila app terpasang)
- [ ] Toggle samarkan nominal (mata di Beranda / tile Lainnya) → beranda, transaksi, dompet, budget, laporan, recent jadi `Rp ••••••`; mati lagi → normal; **restart app → state tetap**; harga plan Billing tidak ikut disembunyikan
- [ ] Install APK `2.3.9+22` → splash menampilkan tagline baru (2 baris, center)
- [ ] User lama buka app → carousel intro muncul 4 halaman, swipe/`Lanjut` jalan, dots sinkron
- [ ] Halaman 4: tombol "Setuju & mulai" **mati** sebelum dicentang; centang → aktif → setuju → lanjut ke workspace/PIN
- [ ] Force-kill app sebelum setuju → buka lagi → carousel muncul lagi (flag belum tersimpan)
- [ ] Setuju sekali → restart app → carousel **tidak** muncul lagi
- [ ] Visual font: seluruh layar pakai Plus Jakarta Sans; wordmark "SSR SPACE" (splash/auth) pakai Anton; **angka rupiah tetap sejajar (tabular)** dan tak ada overflow/terpotong di layar kecil
- [ ] Carousel intro: ikon Phosphor Fill tampil (bukan kotak/huruf aneh); tombol/checkbox mudah ditekan
- [ ] Install APK `2.3.9-22-fasee` → buka layar Transaksi, Pelacakan otomatis, Billing, Laporan, Masuk, Dompet, Pilih workspace, Splash, Beranda (nav bawah + FAB), Onboarding PIN → **tampilan identik** dengan APK `2.3.9-22-refactor` (Fase E struktur-saja)
- [ ] Install APK polish → Beranda: angka SURPLUS pakai serif Fraunces, kartu gelap ber-shadow; nav bawah + ikon kategori/dompet = Phosphor duotone
- [ ] Simpan transaksi & Simpan budget → kilatan centang ~1 detik, lalu snackbar seperti biasa
- [ ] Laporan: donut Masuk/Keluar + `%masuk` tengah + legenda; mask ON → angka legenda jadi `Rp ••••••`, persen tetap
- [ ] Budget: tiap kartu ada cincin gauge (bata bila lebih batas); angka `spent dari limit` serif
- [ ] Matikan internet lalu buka tiap layar → skeleton meniru bentuk konten (bukan spinner); font Fraunces tetap tampil (offline)
- [ ] Layar kosong (bulan tanpa transaksi/budget/dompet/undangan) → ilustrasi zamrud + copy lama + CTA jalan
- [ ] Install APK iris4 → Profil: 9 seksi tampil, tiap baris dibuka (layar nyata atau dialog P2), nol dead tap
- [ ] Pengaturan: ganti bahasa ID/EN → seluruh copy ikut; ganti kurs → angka ikut; font 0.85 dan 1.3 → tidak overflow
- [ ] Cari pengaturan: ketik "dompet"/"wallet" → hasil tepat; kata asing → pesan "Tidak ada pengaturan yang cocok. Coba kata lain."
- [ ] Impor CSV: tempel teks → pratinjau mapping benar → impor → transaksi masuk dompet yang dipilih
- [ ] Pengingat harian: set jam → notifikasi muncul esok hari di jam itu; reboot HP → jadwal tetap jalan
- [ ] Auto-track + overlay koreksi tetap jalan seperti sebelumnya (regresi iris3/iris4)
- [ ] Tentang → versi `2.3.9+22`; Catatan perubahan → isi changelog tampil
- [ ] Loop audit impeccable 2.8.0+56 s/d +58 (device, APK yang bisa diunduh): font app 1.3 + font HP Besar → Transaksi/Laporan/Dompet/Budget/Beranda/sheet input tanpa overflow atau terpotong
- [ ] Mode gelap HP → semua layar terbaca; teks di atas rust hanya di surface terang
- [ ] Putar landscape tiap layar utama → scroll jalan, nol clip; PIN + sheet catat tetap bisa dipakai
- [ ] Split-screen (bila HP dukung) → setengah layar tanpa overflow horizontal
- [ ] TalkBack ON → tombol ikon bernama (Hapus/Tutup/Kembali), tombol hapus numpad terbaca "Hapus", baris Tx terbaca jenis + nominal
- [ ] Bulan dengan >50 transaksi → scroll mulus, header hari + divider tampil benar (slivers 2.8.0+57)
- [ ] Badge kategori tampil Coolicons seragam; olahraga/hewan/darurat tetap ledger (distill 2.8.0+58)

---

## 6. Test yang menutup temuan

| File | Menutup |
|------|---------|
| `test/notif_parse_test.dart` | nominal, classify, **hash beda hari**, **allowlist exact**, ymd |
| `test/notif_track_test.dart` | dayLabel, txTime, CapturedNotif, pref key clash |
| `test/session_service_test.dart` | PIN, lockout, first-run |
| `test/dashboard_calc_test.dart` | total in/out |
| `test/budget_progress_test.dart` | progress cap |
| `test/month_category_test.dart` | helper bulan + icon fallback |
| `test/org_select_test.dart` | persist org |
| `test/wallet_model_test.dart` | fromMap |
| `test/tx_payload_test.dart` | `date` null → default hari ini (bukan null), `now` injectable |
| `test/tx_validation_test.dart` | `validateTxInput` |
| `test/wallet_balance_test.dart` | kalkulasi saldo `wallet_balance` |
| `test/error_reporter_test.dart` | dedupe 60 menit, cap 20/jam + reset, payload persis 4 kunci + clip 500/4000 (tanpa PII) |
| `test/backup_export_test.dart` | header + escaping CSV 3 tabel, nama file, baris kosong |
| `test/notif_track_test.dart` (tambahan) | `saveErrorStatus`: RATE_LIMITED → "Dibatasi…", 23505 → "Sudah pernah dicatat", lainnya → "Gagal simpan: code" |
| `supabase/test/rls_test.sql` (CI, bukan Flutter) | **40+ assert RLS**: regresi recursion, isolasi lintas org, join korban, mint_tx_code, rate limit, audit log, client_errors, invite hash/idempoten/exhausted/anon, tx_sequences, wallet_balance |
| `test/mask_test.dart` | `amt()` asli/menyamar, default OFF saat prefs kosong, persist `mask_amounts` |

**Belum ada test:** pipeline `_onEvent` penuh (mock Supabase).

---

## 7. Changelog audit → release

| Commit | Isi |
|--------|-----|
| `9634116` | P0 RLS+mint + P1 auto-track (wallet/date/allowlist/hash/insert-order) + tests + v2.3.3+15 |
| `1c401ef` | Fix prefix KEB Hana `id.co.bankbkemobile` (CI test merah) |
| `d4aec58` | **migration_08** fix RLS recursion “Gagal memuat dompet” |
| `bfc2017`…`d8d5953` | wallet_balance + edit/delete tx + validateTxInput + v2.3.4+16 |
| `30787f2`…`776b764` | auto-track: parser IDR, classifier fleksibel, deteksi service disconnect, postTime |
| `385489a` | **Fix input manual gagal**: `txInsertPayload` + test + error transparan + v2.3.4+17 |
| `a0cf623` | **Redesign UI/UX** anti-slop ENERGY 2 / RHYTHM 2 / MOTION 2, 16 layar + 5 widget, hapus dashboard + v2.3.5+18 |
| `4693c88` | Fix build APK: `FloatingActionButton.extended` + `NavigationBarTheme.iconTheme` |
| `2e849c6`…`0c8132b` | **Fase 1 scale**: invite workspace (migration_10, token hash, RPC `join_org_by_invite`, layar Undang anggota) + foreground service `specialUse` (`ForegroundTrack`, wiring lifecycle, CI inject Manifest) + v2.3.6+19 |
| `83f10b4` | migration_10 hardening: gerbang `used_count` atomik (`INVITE_EXHAUSTED` + rollback), hash invite di-`upper()` sinkron dgn client, revoke execute dari `public`/`anon` |
| `4642d52` | Invite UI: guard tombol utk non-admin, map RLS `42501` ke pesan jelas (bukan error generik) |
| `b2703ad` | Foreground: telan error stop service saat logout; fix fakta di AGENTS/AUDIT. CI run `36086384993` hijau |
| `3658b2c` | Docs: changelog 3 commit hardening + aturan wajib catat hasil kerja di AGENTS/AUDIT |
| `739fbb4` | **Fase 2 D1**: langkah `flutter analyze` blocking di CI sebelum test |
| `e7e88e8` | Bersihkan **26 temuan analyze**: await di splash `_boot`, curly braces, `withValues`, `initialValue` dropdown, `publishableKey`, hapus import sisa, `const pw.TextStyle`. Run `36090886163` hijau (analyze+test+APK) |
| `74d85c5` | **migration_11**: trigger rate limit auto-insert (10/60s/org) + `audit_logs` (trigger `tx_auto_insert`/`org_join`, RLS deny client write) + `client_errors` |
| `dbc7794` | **ErrorReporter** in-house: dedupe/cap murni Dart + payload tanpa PII + `AppInfo.version` + test |
| `391d747` | Mapping `RATE_LIMITED` → status "Dibatasi, terlalu banyak. Coba lagi." (`saveErrorStatus`); wiring `ErrorReporter` ke `main` (init + `runZonedGuarded`) & catch pipeline notif + test |
| `105beaf` | **D5 backup**: `backup_export.dart` (3 CSV builder) + tile Lainnya → Cadangkan data + test |
| `0ba570b` | Fix temuan analyze pertama: `LineSplitter` static, hapus `dart:ui`, `const` test. Run `36098447278` hijau penuh → APK `2.3.7+20` |
| `12d1a26` | Spec + implementation plan Fase 2 hardening |
| (Fase 3) | **D4 supply chain**: `.github/dependabot.yml` + pin 4 action ke commit SHA di `apk.yml`; D2 sekalian (checkout v7.0.1, setup-java v6.0.1, flutter-action v2.23.0, upload-artifact v7.0.1). Spike limit plan Supabase → §4 |
| (Fase 3 F3-c/d) | **Test RLS CI**: `rls-test.yml` + `supabase/test/{setup,run,rls_test}` (40+ assert) → temukan **[P0] bikin workspace gagal sejak 07** + [minor] re-join invite EXHAUSTED → `migration_12_join_fixes.sql`; **retention**: `migration_13_retention.sql` (pg_cron 3 job) + `backup-db.yml` pg_dump mingguan |
| (A0) | **Fix allowlist SeaBank/KEB Hana** + **fitur privacy mode "Samarkan nominal"**: `notif_parse.dart` (SeaBank ← prefix BKE, KEB Hana ← `co.id.myhana.app`), `mask.dart`/`amt()`/`MaskToggle`, `MainShell` rebuild global, 7 layar + `tx_row`, tile Lainnya, `test/mask_test.dart`, docs |
| (tagline+consent) | **Tagline resmi "Simple. Secure. Reliable. Your Finance Space."** + **IntroConsentScreen** carousel 4 halaman (brand → nilai → kesadaran finansial → syarat + checkbox, prefs `consent_v1`, gate splash) + **font global** PJS/Anton/Phosphor-Fill (`assets/fonts/`, `SsrFonts`) + pubspec D3 ditutup + v2.3.9+22 |
| `112c64d` | **Refactor Fase A (struktur only)**: `lib/core/{saas,session,format,theme}` → `lib/{services,utils,theme}` + `lib/screens/<fitur>/` (auth, shell, beranda, transaksi, dompet, budget, laporan, lainnya, workspace); import saja, nol ubah kode. CI run `36123125093` hijau |
| `19e979d` | **Refactor Fase B**: widget baru `NavTile`, `WalletRow`, `BankTrackRow`, `LabeledSectionCard`, `TxTypeSelector` (re-use 5 widget lama), dekomposisi `build()` besar per layar, dedup `_orgId`→`lib/utils/org_prefs.dart`. CI run `36125021068` **merah** (2 error analyze) → fix menyusul |
| (fix Fase B + docs) | Fix 2 error analyze: `nav_tile` `Text(String?)` → promosi lokal; `RecentNotifTile._saveButton/_pickTypeAndSave` bawa `BuildContext` eksplisit (StatelessWidget tak punya `context` di luar `build`). **Fase D docs pass**: path basi `lib/core/…` di AGENTS/AUDIT diganti struktur baru + tree §5 ditulis ulang + catatan spec historis pakai path lama. CI run `36126303610` hijau penuh → APK `SSR-SPACE-2.3.9-22-refactor.apk` |
| `2322201`…`10ff697` | **Fase E sesi 1**: rencana ditulis ke AUDIT + bedah `transactions` (`6673fd6`), `notif_settings` (`669b540`), `billing` (`0508afc` fix 2 temuan analyze: ctor scaffold positional + `const loading`), `10ff697` buang HANDOFF.md dari repo. Run `36131718083` merah → fix → `36132306668`+`36132388087` hijau |
| `1ad05f3`…`21a46f1` | **Fase E sesi 2 — SELESAI**: `reports` (`1ad05f3`), `auth`+`wallets` (`836d9ac`), `org_switcher` (`066ef76`), `splash` (`4685a66`), `main_shell` (`e891590`), `onboarding` (`21a46f1`). Semua `build()` layar <50 baris (sisa 3 widget lama di-scope out). CI `36133546126` hijau → APK `SSR-SPACE-2.3.9-22-fasee-bedah-build.apk` |
| (staged 2026-09-25) | **Polish "Fintech Ledger" P0–P4** (visual-only, belum commit): deps + Fraunces + `app_typography`/`app_icons`; re-skin Phosphor duotone; EmptyView ilustrasi + `success_lottie`; donut Laporan + gauge Budget; hero texture + `skeletons` (7 loading). Detail: §4 "Polish visual". CI (analyze/test/APK) jalan setelah user bilang "commit" |
| `b89d797`…`80fce1f` | **Polish hijau** (run `36148631602`): analyze 0 issue, **60 test lulus**, APK `SSR-SPACE-2.3.9-22-polish-ledger.apk`. Perjalanan: `prefer_const_constructors` (`341314b`) → **`phosphor_flutter 2.1.0` pecah di stable kini** (`IconData` final, `month_category_test` gagal load) → **vendor `Phosphor-Duotone.ttf`** + `DuoIcon`/`subOf` sendiri, lepas dep (`2f576de`); lalu 3 run merah karena aturan const baru (`non_const_argument_for_const_parameter` menolak argumen variabel ke `IconData()`, `prefer/unnecessary_const`): `subOf` → switch literal (`e2dfcc9`+`5ab591e`), field `static const` + `const DuoIcon` di call-site const (`ee74654`+`46ee097`); test `month_category_test` → harapkan `AppIcons` (`80fce1f`) |
| `f14bd10`…`ecb5850` | **Template PDF premium + kuota plan** (run `36153839333` hijau, **62 test**): `report_pdf.dart` (kop aksen + ringkasan 3 kotak + tabel zebra + rekap 8 kategori top + footer halaman, font PJS dibundel, fallback Helvetica) + `test/report_pdf_test.dart` (2 assert `%PDF`); `plan_limits.dart` (Gratis: workspace 2, anggota 3, auto 150/bln, CSV saja — diputuskan user 2026-09-25); `activeOrgName()`; `_exportPdf` lama (teks polos) dibuang. 3 run merah: `unnecessary_import` typed_data + `prefer_const` pw (fix) → `invalid_constant`/`const_with_non_const` (const hanya argumen literal) → `TableBorder.all` kontradiksi (prefer vs bukan const ctor → `// ignore` 1 baris). APK `SSR-SPACE-2.3.9-22-pdf-premium.apk` |
| `89080a1` | **Tegak kuota di 4 titik** (run `36155923567` hijau, **67 test**): buat workspace (`org_switcher`, hitung `orgs.length` + plan aktif), undang anggota (`invite`, `memberCount` + plan org), export PDF (`reports` `_guardPdf`), auto-track (`notif_track_service` gate: plan + `autoUsedThisMonth`, fail-open bila query gagal; `forceSave` manual dikecualikan). Blokir → `requirePro` (snackbar + ke Billing). `test/plan_limits_test.dart` (5 assert batas). APK `SSR-SPACE-2.3.9-22-kuota-gratis.apk` |
| `61c2f55` | **Fix ISAKU + PIN dari SS user** (run `36181290216` hijau, **69 test**): (1) nominal null — regex greedy menelan titik akhir kalimat (`Rp. 17.000. Ref` → grup `17.000.` → tryParse gagal) → grup wajib berakhir digit; (2) jenis null — `cash in`/`isi ulang` tak dikenal → tambah ke `_inKeys` (aturan dua-arah tetap jaga); (3) PIN tak mengisi saat ketik — listener controller tanpa `setState` → rebuild tiap ketik + highlight fokus, kotak `Expanded` anti-overflow + `HitTestBehavior.opaque`. APK `SSR-SPACE-2.3.9-22-fix-isaku-pin.apk` |
| `3e089b6` | **F1 riwayat per dompet** (run `36186962893` hijau, 69 test): `WalletDetailScreen` (kop saldo + hitung transaksi + list `TxRow`, empty ilustrasi) dibuka dari ketuk `WalletRow` (InkWell bila `onTap` ada); query baru `TransactionService.listByWallet` (`wallet_id`/`to_wallet_id`, limit 200). APK `SSR-SPACE-2.3.9-22-riwayat-dompet.apk` |
| `43feacc` | **F2 kelompok laporan + F3 PIN budget + F4 settings ID/EN** (i18n penuh `strings.dart`/`tr()`, kurs, font, OTP): run `36194242303` **merah** — `tr()` di dalam `const` + import `fl_chart` terbuang + `_historyTitle` tak terlihat dari StatelessWidget |
| `207f512`+`8127fcf` | **Follow-up i18n** (run `36203932158` merah → `36204433528` merah → hijau di bawah): drop `const` induk di 8 file (`const` tetap di argumen murni), kembalikan `fl_chart`, buang `unused_import` foundation, `_historyTitle` → top-level `txHistoryTitle()`. Pelajaran: analyze fatal bahkan untuk info (`prefer_const_constructors` 1 baris). `HANDOFF.md` sempat ke-commit (`207f512`) lalu dibuang dari repo |
| `833cc49` | **Fix `transfer_detect`** (run `36204732391` hijau, **79 test**): greedy out-terawal klaim `in` bersama (T3 gagal `o1` vs `o2`) → kandidat global dipasangkan dari gap terkecil (`_Candidate`, `usedOut`+`usedIn`); diverifikasi lokal `dart` murni 4/4 PASS. APK `SSR-SPACE-2.3.9-22-i18n-fix.apk` |
| `84bee1b`+`553e9fd` | **Waktu detail di TxRow** (run `36210627031` hijau, **83 test**): `txWhenLabel()` (`datetime.dart`, "26 Sep 2026 • 12:04" / tanggal saja / sembunyi) + baris `bodySmall` secondary tabular di bawah chips → berlaku di Transaksi, Laporan, Riwayat Dompet sekaligus. `test/datetime_test.dart` (4 assert, TZ-aman). Verifikasi lokal `dart`+stub `tr()` 7/7 PASS. APK `SSR-SPACE-2.3.9-22-txrow-waktu.apk` |
| `0506288` | **Kategori global (batch 1/3 koreksi instan)** (run `36215350735` hijau, **87 test**): `app_categories.dart` (10 default disepakati user, sanitize murni, prefs + notifier, load di main) + `CategoriesScreen` (tambah/hapus/simpan/reset, cegah duplikat & <1) di kartu Data; `test/app_categories_test.dart` (4 assert, diverifikasi lokal `dart`+stub 5/5) |
| `0766aac` | **Chip saran kategori (batch 2/3)** (run `36215967833` hijau): `CategoryChips` baru dipakai ulang di form transaksi + budget (ketuk → isi field, ketik bebas tetap bisa) |
| `766c063`+`5f0c9a8` | **Koreksi instan (batch 3/3)** (run `36217156334` hijau, **90 test**): overlay 30 dtk (`flutter_overlay_window` 0.5.0, `overlayMain`, shareData JSON, auto-tutup; izin+service diinject CI) + sematan teks notif foreground 3 mnt + sheet koreksi (chip+catatan, Simpan/Lewati → `update()`, pending prefs, buka saat resume) + toggle/izin di notif_settings + `getById` + `test/instant_correct_test.dart` (3 assert). Sengaja tanpa `flutter_local_notifications` (hindari desugar/AGP). APK `SSR-SPACE-2.3.9-22-koreksi-instan.apk` |
| `ff8d84d` | **Audit allowlist vs package resmi** (run `36223671362` hijau, 90 test): dari SS user — `com.shopeepay.id` tak cocok prefix `com.shopee` → auto gagal + save manual yatim tanpa dompet (saldo diam, saldo ISAKU wajar kosong karena ISAKU tak kirim notif). Cek `pm list packages` di HP + Play Store → tambah `com.shopeepay`, `ovo.id`, `com.gojek.gopay`, `com.bca`, `src.com.bni`, `com.jago.digitalBanking`, `com.bcadigital.blu`, `id.co.cimbniaga`; `matches()` jadi case-insensitive (gagal tangkap `com.jago.digitalBanking`). Jenius/Livin/BTN/BRI terbukti sudah cocok. Diverifikasi lokal `dart` 19/19 PASS. Perbaikan data TX-000025 (isi dompet SHOPEE PAY) + OUT ISAKU manual bisa user lakukan di app (transfer_detect pasangkan badge) |
| `852aa22` | **Peringatan tanpa-dompet (opsi C, lanjutan ff8d84d)** (run `36226716859` hijau, **95 test**): akar selisih Home vs Dompet = metrik beda + transaksi null-wallet (masuk Home, tak masuk `wallet_balance`): `tx_wallet_check.dart` (`hasNoWallet`/`noWalletTotal`, in/out vs transfer dua-sisi) + `test/tx_wallet_check_test.dart` (5 assert, lokal `dart` 10/10 PASS); chip danger `tx_nowallet` di `TxRow` (semua layar); banner dangerSoft di riwayat Transaksi (`{n} tanpa dompet · {a} tak masuk total aset` + filter Hanya tanpa dompet/Tampilkan semua, reset saat ganti bulan); guard `_onEvent`: wallet null → tahan insert, status `st_need_wallet` (petakan di Pelacakan otomatis → Simpan manual; `forceSave` tetap boleh sadar-tanpa-dompet). Form manual memang sudah wajib dompet (`tx_validation.dart:10`) — tak diubah |
| `cbedeeb` | **SeaBank `melakukan transfer` + Tes overlay** (run `36228406358` hijau, **96 test**): allowlist SeaBank BENAR (label cocok — bukan pengulangan A0); akar = classifier tak kenal wording SeaBank "Kamu baru melakukan transfer real-time senilai Rp17.000…" (amount lolos, type null → `st_unread`; scan 14:34 lihat konten kosong = notif SeaBank terbit bertahap). Fix: out-key `melakukan transfer` + test teks asli (`notif_parse_test.dart`, lokal `dart` 3/3 + regresi 7/7: menerima-transfer tetap in, ambigu tetap null). Overlay: toggle ON + izin aktif + service hidup (SS 14:49) → tersangka = insert via Simpan manual (`forceSave` tak panggil `offer()`) ATAU MIUI blokir background-overlay diam-diam; alat diagnosis = tombol **Tes overlay** di kartu Koreksi instan (`InstantCorrect.testOverlay()`, tanpa DB/pending, auto-tutup 30 dtk, ketuk Lengkapi aman karena pending null) |
| `b87f0a4` | **BigText fallback (akar SeaBank unreadable)** (run `36231549517` hijau, **96 test**, patch CI terkonfirmasi di log): live `handleNotification` + scan `getActiveNotificationData` hanya baca `EXTRA_TITLE`/`EXTRA_TEXT`, tak pernah `EXTRA_BIG_TEXT`; SeaBank taruh detail di BigText saja → content null): `pubspec` pin exact `1.0.0` + step python di `apk.yml` (fallback di 2 titik, assert keras: drift = CI merah). Tanpa ubah Dart; parser `melakukan transfer` dari commit sebelumnya langsung pakai. Verifikasi akhir di device user (pindai ulang → isi + Simpan) |
| `a7b7c76` | **Optimasi CI** (run `36234211595` hijau; run populate-cache ini ~14 mnt — hemat terasa dari run berikut): bedah: build apk 10m21s/85% + setup Flutter 1m, tanpa cache apa pun): `cache: true` di flutter-action + `actions/cache` pub (`pubspec.yaml` hash, tanpa lock di repo) + `gradle/actions/setup-gradle` (semua pin SHA, ikut D4) + `paths-ignore` `**.md`/`docs/**` (commit murni-docs skip CI). Run pertama populate cache, hemat terasa dari run kedua |
| `ed3ffc3`+`eb42243` | **Auto-gabung transfer** (minta user, scope auto+auto ke depan; histori tak diubah): pasangan out+in nominal sama dompet beda ≤10 mnt yang keduanya Otomatis langsung jadi 1 baris `transfer` — `pickAutoMerge()` murni di `transfer_detect.dart` + test (2 assert baru, lokal `dart` 6/6) + hook `_tryAutoMerge()` di `_onEvent` (fail-open: ragu/gagal → dua baris + badge; `listSince()` 30 mnt di `transaction_service.dart`; kode TX milik OUT, kode IN hangus; note + `nt_automerge`); offer koreksi jalan di baris surviving (`summary()` kenal `transfer` + test). Efek: Income & Expense Home turun masing-masing nominalnya (net tetap), saldo dompet net tetap. CI: run `36235373116` merah → root cause = script patch BigText lama tak idempoten + pub-cache menyimpan hasil patch (run `36234211595` simpan cache SUDAH-patch; run berikutnya `b_old` count 0). Fix `eb42243`: patch diagnostik + regex toleran + skip bila sudah-patch; run `36236111761` hijau (**98 test**) |
| `aad786f`+2 fix | **Ganti PIN via magic-link deep-link** (run `36239560846` hijau, **102 test**; sempat merah 2x: YAML `'''` kolom-0 + `unused_field _sub`): `_PinCard` kirim `signInWithOtp(emailRedirectTo pinLinkCallback, shouldCreateUser false)` → ketuk link → `app_links` (`uriLinkStream`, init di `main`) → `pin_link_verify.dart` parse `token_hash` (murni `auth_link_parse.dart` + test, lokal `dart` 4/4 RED→GREEN) → `verifyOTP(tokenHash, magiclink)` → form PIN baru. Fail-closed (hanya type magiclink). Dep baru `app_links ^7.2.1`; intent-filter CI; user tambah redirect URL di Dashboard (tanpa SQL) |
| `9bd4411`..`f170df3` | **Workspace premium** (spec+plan SDD, subagent-per-task + review): `migration_14` RPC list/kick/delete (SECURITY DEFINER, anti-rekursi) + assert T12-T15 (suite lokal SUKSES 41 assert; CI rls-test hijau); `workspace_service`, `pin_dialog` bersama, `WorkspaceDetailScreen` (hero gelap, ledger anggota, danger ketik-nama+PIN); review temukan 2: T15-spasi (refutasi byte-persis, suite memang hijau) + invite-workspace-salah (fix: gate ke active view). Run apk hijau 102 test. User wajib jalankan `migration_14` manual |
| `686316b`+`cfb0d54` | **Input transaksi premium** (run `36251716559` hijau, **123 test**): riwayat saja + `TxInputSheet` (tombol + tengah `centerFloat`, numpad custom, tanggal wajib + jam opsional → `date`+`created_at`, tanpa migration) + `tx_input_logic.dart` murni (lokal 30/30) + `test/tx_input_test.dart` (21 case). 3 subagents paralel; CI merah 1x (`)` numpad + doc-comment info) → fix. APK `SSR-SPACE-2.3.9-22-tx-premium.apk` |
| `5af4d82`+`2b2e920` | **Tabungan premium** (run `36254042802` hijau, **127 test**): konvensi kategori tanpa migration (`saving.dart` murni 14/14 lokal + `test/saving_test.dart`); kartu target emas + `savings.svg`; banner limit>pemasukan; hapus budget + PIN; donut 3 iris; strip rincian dompet + filter. 2 subagents layar + review (clamp→num, const, dead API); merah 1x (`const_with_non_const` BorderRadius) → revert. APK `SSR-SPACE-2.3.9-22-tabungan-premium.apk` |
| `d2c75d6` | **Fix blank hitam (hapus budget) + abu (ganti workspace)** (run `36273729676` hijau, 127 test): vonis dari `client_errors` — No element (`pop→pop→_submitPin`) = `onCompleted` PIN multi-fire → guard `_fired` di `pin_field.dart`; Stream already listened = `overlayListener` double-listen saat `pushReplacement` → `overlay_bus.dart` + migrasi `main_shell`; `AppInfo.version` → 2.3.9+22. APK `SSR-SPACE-2.3.9-22-fix-blank-hitam-abu.apk` |
| (iris1-iris4) | **Profil + settings ramping + diet APK** (SDD 10 task): iris1 prefs/strings/hub/settings (run `36277436482` hijau, APK 65M = baseline); iris2 impor CSV (run `36278791306` hijau, 65M); iris3 reminder+search (run `36281671805` hijau, 67M, +2M dep notif); iris4 split per-ABI + size-report + minify (run `36282567001` hijau: universal 67M file, arm64 24.4M, armeabi 22.6M, x86_64 25.9M; native libflutter 11.7M + libapp 10.8M, dex 8.6M kena backport desugar) |
| (iris5) | **Diet audit + penutup settings** (digabung push penutup): lepas `sqflite` + `path` dari pubspec (grep bukti nol import di lib/ dan test/; `path_provider` dipakai 2 layar jadi tetap); seluruh SVG/lottie/font/changelog terbukti dipakai (nol hapus file); filter `grep -E` size-report; tooltip jam pengingat; guard `_ListStyleCard`; koma ganti en-dash komentar; `close()` delegate search + kunci `search_no_result`; try/catch `_load` changelog; 7 one-pager P2 `docs/superpowers/specs/2026-09-26-p2-*.md` (semua tanpa migration) |
| (fix wave) | **Review final honesty + dedup** (digabung push penutup): subtitle `msg_p2` di 5 kartu settings; `imp_pick` Tempel/Paste CSV; About nyata (share app + feedback via share sheet, dialog help/privacy/about, 2 kunci baru `ab_help_body`/`ab_privacy_body`); `parseHeaderNames` + `resolveToWalletId` murni (layar + tile satu helper, 4 expects baru); `InstantCorrect.clearMemory()` di settings + hub; main pakai notifier reminder; validasi setter + fallback load; `_load` langsung; o_mask tetap hub-close (catat alasan di laporan task-10) |
| (batch P2, run `36289760838` hijau) | **7 P2 tanpa migration** (logika murni diverifikasi lokal via mirror: P2-1 7/7, P2-2 6/6, P2-3 6/6, P2-4 7/7, P2-5 4/4, P2-7 5/5; YAML CI valid + py inject compile OK; flutter analyze/test = CI): reminder-copy (body dinamis per tanggal, 6 test) + calm-streak (8 dot, 5 test) + reports-topn (Top-8+Others, reorder persist, 5 test) + recurring-bills (prefs JSON cap-30, saran Beranda, prefill sheet, 6 test) + subcategory (`A > B`, meta warna/ikon, 4 test) + wallet-svg (3 redrawn + `WalletArt`, 2 test) + widget-QS (snapshot prefs + provider/tile inject `apk.yml`, 4 test). 7 file test baru (±36 expects). CI sempat merah 1x (error: field `billsDue` menutupi fungsi `dueBills()` + 3 info: `initialValue` dropdown, `const` TextStyle, `onReorderItem`) → fix `8a5b8bf`, hijau penuh. Batas sadar: widget ikut `onUpdate` sistem; fallback native ID; koreksi instan tak kenal sub |
| (paket R, belum push) | **4 fitur referensi Ollo tanpa migration** (SDD 8 task: 4 logika + 4 UI, tiap task review CLEAN; logika diverifikasi lokal via `dart`, analyze/test penuh via CI): R1 grup per-hari (`tx_day_group.dart` 5 test + `DayHeader` di 3 layar); R2 filter per-dompet session-only di Laporan (4 test, export tetap sebulan penuh); R3 Most-used (prefs `wallet_use_count`, 5 test, hook manual/koreksi; stale diabaikan); R4 komposisi aset (5 test + strip Dompet + tipe `savings`/`investment` client-only). Fix round: sort-test ekspektasi ids + eviksi insertion-index (sort Dart tak stabil, asumsi stabil terbantah). Version `2.4.0+23` |
| (new design, belum push) | **Rombak visual Emerald Noir full-app** (SDD 11 task, tiap task review CLEAN; kontras AA terukur per task, analyze/test penuh via CI): token noir 9 warna + `SsrTheme.noir()` + DESIGN.md dial 2/2/1; Duotone penuh 22 situs; auth, beranda, transaksi, dompet, budget, laporan (legenda anti-potong), lainnya + settings + workspace (P2-noise jadi satu baris per seksi), sheet + nav + StatusChip; segmented mint-filled via `ssrSegmentedStyle()`. Visual-only tanpa migration/dep/logic berubah. Fix round: 4 segmented + token noirBg. Version `2.4.1+24` |
| Ledger Premium (run `36313239571` hijau, 212 test) | **Ganti noir → Ledger Premium** (SDD 8 task + fix waves, otoritas prompt + HTML user; noir SUPERSEDED): T1 token `AppColors` 14 hex exact + `AppTheme.light()/dark()` + wiring `main` system + kontras 9/9 AA+; T2 12 SVG kategori (`svgForCategory`, TxRow wadah goldSoft/rust-tint + subtitle `·` + prefix U+2212); T3 radius 24/12/999 + SectionCard/StatusChip/PrimaryButton/PinField; T4 hero emeraldDeep + tag SURPLUS gold; T5 ring budget (rust jebol / gold 1 urgent / emerald on-track) + donut emerald/rust/gold + rekap ala TxRow. T6 sapu: separator `·` (`datetime.dart` + test), `emeraldBright #45B79B` dark (emerald exact 1.91 gagal AA → bright 7.69 dua arah; onPrimary dark = bgDark; thumb switch bgDark), chip neutral sadar-tema (dark lineDark/inkSoftDark 5.74), ukur bgDark-on-gold 7.86 AAA + rust-putih 5.94 AA, rekap out-only terkonfirmasi (`reports_screen.dart:154,163`), TextButton dark → bright (7.69). Ruling rust: teks AA hanya di surface terang; di surfaceDark (2.93) untuk fill/grafik saja. T7/T8: migrasi 30 file sisa hingga grep noir/teal NOL (noir resmi dihapus). CI hijau `36313239571` (analyze 0, 212 test; fix: param soft tak terpakai). Bump `2.4.2+25` (pubspec + AppInfo identik). |
| `932c420`+`94c1201` (run `36359719439` hijau, 218 test) | **Fix 5 bug user + 2.4.4+27** (investigasi 3 subagent read-only, eksekusi sekuensial + self-review; review menemukan delegate search kembalikan `route` bukan titleKey → 6 entri hub pakai route distinktif; CI merah 1x: `parseAmountValue('15000.0')` → 150000 karena fix setengah — buang titik tanpa nolnya; pelajaran: `dart` lokal wajib `--enable-asserts` else PASS palsu): (1) `setThemeChoice` terima `otomatis`+`noir` (invalid tetap no-op, test diperketat round-trip); (2) CSV round-trip: `.0`/`.00` buang titik+pecahan, `.000` ribuan, `10.5` desimal, alias `dompet_id`/`ke_dompet_id`, match id UUID, mapping tampil saat 0 baris, `imp_need_wallet`, ekspor laporan kolom dompet + nominal bulat; (3) `categoryMeta` notifier + `svgForMetaIcon`/`metaSlotColor` di TxRow + rekap (fallback = ledger lama); (4) kartu Lang/Currency/Font reaktif, `SettingsScreen(focus)` + auto-scroll dari 4 pintu hub, search hub beraksi nyata; (5) `_PinCard` `checkOld` (verifyPin + lockout `lk_lockout`, tanpa-PIN langsung baru) + email jadi "Lupa PIN?". APK `SSR-SPACE-2.4.4-27-fix-5bug-arm64.apk` |
| `6a3f01f` (run `36361554023` hijau, 220 test) | **Ikon WYSIWYG + Bantuan + avatar Profil + changelog jujur (2.4.5+28):** (A) `_CatRow` ikon outline → `SvgPicture` resolusi TxRow (SS user: layers-outline vs kartu-wallet); (B) `changelog_id.md` basi 2.3.9+22 → ditulis ulang + aturan §7 AGENTS (bump = entri changelog); (C) `HelpScreen` tutorial 6 + FAQ 6 (`hp_*`, `help_test.dart` 2 test ID/EN non-fallback), hub + search; (D) leading avatar inisial → `_select(4)`. APK `SSR-SPACE-2.4.5-28-bantuan-profil-arm64.apk` |
| `1bb6720`+`1e7f0ec` (run `36365717961` hijau, 222 test) | **Notif tiap tersimpan (2.4.6+29):** `offer()` overlay-dulu-gagal→head-up + `forceSave` ikut offer; `AutoSavedNotify` + `auto_saved_notify_test.dart`; CI merah 1x (named args v22). APK `SSR-SPACE-2.4.6-29-notif-tersimpan-arm64.apk` |
| `d1340a0` (run `36367696687` hijau) | **Head-up selalu tampil (2.4.6+30):** blokir overlay silent tak terdeteksi → fallback bersyarat mati; kini head-up unconditional tiap offer. APK `SSR-SPACE-2.4.6-30-notif-headup-arm64.apk` |
| **T7/T8** | **Migrasi token tema → AppColors/AppTheme seragam**: hapus `SsrColors` + `SsrTheme` (30+ file), `SsrTheme.money`/`moneyLarge`/`moneyOnDark` → `AppTheme.money`/`moneyLarge`, `main.dart` pakai `AppTheme.light()`/`AppTheme.dark()` langsung (noir → `themeMode: ThemeMode.dark`). `SsrTheme.noir()` resmi dihapus. Bump `2.4.8+35`. |
| `01dd525` | **Fase 0 (2026-09-28):** (1) `session_service._set` tambah handler `double` + `List<String>` — font scale & list prefs tidak persist silent; (2) `completeOnboarding` reset `lastActiveAt` — auto-lock jalan langsung setelah onboarding; (3) `main.dart` wrap `CurrencyService.refresh()` dalam try/catch — crash silent kalau network error; (4) bump `2.4.8+35` → `2.4.9+36`. CI hijau (run `36388775858`). |
| (PIN design, run CI berikut) | **Desain PIN lebih sederhana (2.4.9+37):** `PinField` — hapus `AnimatedContainer` → `Container` static, hapus highlight `isCurrent` (hanya `filled`/unfilled), box lebih kecil (34×40, radius 12), border tipis 1px, gap 6px, error fontsize 12, `cursorColor: Colors.transparent`, `enableInteractiveSelection: false`; `LockScreen` — hapus dekorasi container ikon kunci (DuoIcon langsung), spacing ramping; `OnboardingScreen` — hapus `_stepDots` (sederhanakan onboarding). APK `SSR-SPACE-2.4.9-37-pin-simple-arm64.apk`. |
| `TBD` | **Batch 2 Premium Fintech 2026 (2.61.0+165)**: Beranda redesign — hero GlassPanel + entrance animation (fade+scale), Transaksi Terakhir pakai PremiumSectionHeader + GlassCard, dashboard header → PremiumSectionHeader |
| `8e4397e`…`3608c2f` (Fase 3 gamifikasi, run `38991702839` hijau + RLS `38991705492` hijau) | **Gamifikasi server (2.75.0+253)**: `migration_21_gamification.sql` (+`run.sh`) — indeks `transactions(created_by,date)`, tabel RPC-only `user_achievements`, RPC `gamification_status`/`ack_achievements`; RLS T35+; `game_badges` server/lokal + `calm_streak` milestone 3/14; `gamification_service` + `achievement_notify`; wiring Arcade+Beranda server-dulu-fallback. Spec/plan `docs/superpowers/{specs,plans}/2026-10-17-ollo-fase3-gamification*` |
| (Fase 4) | **Fase 4**: migration_22 announcements/roadmap/read (RPC-only + RLS T36a–f) + parser murni + service/notify + layar Pengumuman/Roadmap + update-log per-versi + wiring hub/search + v2.76.0+255 |
| (Fix wave Fase 4 FIX1+FIX2, run CI berikut) | **Fix wave Fase 4 (2.76.0+256)**: `AnnouncementsResult.fromFallback` + caption `an_fallback_note` di layar Pengumuman (string mati jadi hidup) + union prefs `ann_read_ids` monoton di jalur RPC sukses (helper murni `unionReadIds`/`pendingReadIds`) + flush best-effort `ack_announcements` + guard batch existence di `migration_22` (id basi dilewati) + test toleran `parseRoadmap`/helper |
| (fix layar putih, run CI berikut) | **Fix layar putih saat boot (2.76.0+257)**: akar = `pubspec.lock` tak di-commit → `pub get` drift `shared_preferences_android` 2.4.28→2.5.0; R8 full-mode (minify release) men-strip method Pigeon `SharedPreferencesApiRegistrar.getAll` → `NoSuchMethodError` di `SupabaseConfig.init` → exception lolos `main()` sebelum `runApp` → layar putih. Fix: (1) keep-rule `io.flutter.plugins.sharedpreferences.** { *; }` di `proguard-rules.pro` (apk.yml); (2) pin `shared_preferences: 2.5.6` + `dependency_overrides: shared_preferences_android 2.4.28`; (3) guard `SupabaseConfig.init()`/`SharedPreferences.getInstance()` di `main.dart` → `_StartupErrorApp` jujur (`boot_fail_title`/`boot_fail_body`) alih-alih putih. Bukti device: `/sdcard/ssr_debug.log` |
| (`f9ecd9e`, run `39638442220` hijau, 926 test) | **Fix 2 test review draft AI (batch 286)**: akar = tombol "Pakai draft"/"Simpan draft" ada di BAWAH form panjang; `ListView` di `AiDraftScreen` membangun anak lazy → di permukaan test 800x600 tombol belum pernah dibangun → finder 0 widget (bukan tombol hilang; DIAG CI: `ElevatedButton`/`OutlinedButton` = 0). Fix di test: helper `_scrollToActions` (jumpTo maxScrollExtent) + test "Simpan draft" dibuka sebagai route (push, sama seperti produksi `reviewScanDraft`; `home:` → pop mengosongkan history → `assert(_history.isNotEmpty)`) + test "tanpa callback" digulung dulu (jadi tak void). Implementasi produk TAK disentuh. Hapus 5 file diagnostik `test/zz_diag*_test.dart` (satu bikin `flutter analyze` merah). Pelajaran: widget test pada form panjang wajib digulung dulu — `find` tak pernah melihat anak ListView yang belum dibangun. |

| `TBD` (lokal, belum commit) | **P2 RLS batch 1 (2.83.0+294)**: `migration_32_security_policies_p2.sql` — `budgets` pecah SELECT member + tulis via `can_write_space` (kunci bendahara), `subscriptions` read-only anggota, 3 tabel belajar AI wajib `is_org_member(org_id)`; helper baru `is_org_member`; `run.sh` ikut apply mig 28/30/32 + assert T38–T40 lulus lokal (Postgres Termux). **User wajib jalankan migration_32 manual.** Webhook QRIS: `webhook_auth.ts` (HMAC-SHA256 `<ts>.<rawBody>`, ±300 dtk, constant-time) + `index.ts` raw-body verify + legacy gate `QRIS_ALLOW_LEGACY_SECRET=1` + `watcher.py` kirim timestamp/signature; vector HMAC Python↔TS identik, 9 assert Node harness. **Deploy 2026-11-25** (CLI 3.4.0 `--use-api`): live valid 200, salah/stale/tampered 401, legacy dimatikan (`QRIS_ALLOW_LEGACY_SECRET=0`) → 401; selftest watcher LOLOS. |
| `TBD` (lokal, belum commit) | **P2 client batch A (2.83.0+295)**: `allowBackup=false` dipaksa CI + `FlutterSharedPreferences.xml` dikecualikan (cloud backup & device-transfer); manifest block dipindah keluar loop dep (bug skip diam). `lockout_logic.dart` murni: high-water jam (mundur tidak memperpendek), backoff 60s→2x cap 24h, reset hanya saat PIN benar + wiring `session_service`; `lockout_logic_test.dart` 6 skenario, verifikasi lokal `dart --enable-asserts`. |
| `fa0b4c6` (`3f29f8c` fitur + `fa0b4c6` guard mounted; CI `45624561662` hijau, analyze bersih, 945 test) | **AI 9router lokal (2.83.0+296)**: provider default `nine` — `ai_nine_client.dart` (OpenAI-compatible `POST {base}/v1/chat/completions`, Bearer key, `stream:false`; vision via `image_url` data-URI; timeout 60s/120s) + `nine_prompts.dart` murni (port EF: `receiptCategoriesFor` gabung default+app maks 20, `receiptSystemPrompt` format baris, `normalizeReceiptContract` JSON-ketat dgn peta kategori, `normalizeChatContract`). Scan struk tidak lagi `forceLocal`; `aiChatViaCli` meneruskan `categories`. Gate kuota: `aiQuotaAllows`/`aiShouldRecordUsage` (lokal = bebas, tanpa RPC) di chat/vision/settings/reports + badge kuota disembunyikan. Key di Keystore (`ssr_nine_api_key`), base/model di prefs (`ai_nine_base`/`ai_nine_model`), sheet provider 3 opsi + field key/base/model. Verifikasi: `nine_prompts_test.dart` 11 test; lokal `dart --enable-asserts` 21 assert; live 9router 200 untuk receipt teks (total 26.862), vision gambar (total 135.420), dan chat JSON kontrak — normalizer lokal lolos `parseReceiptScanJson`. |
| `TBD` (lokal, belum commit) | **SECURITY P2/P3 batch (2.83.0+297)**: tindak lanjut audit 2026-11-25 item P2/P3. **[P2-4]** `migration_33_security_policies_p3.sql` — `join_org_by_invite_v2(text) returns jsonb` kode hasil `{code,org_id}` (`ok/invalid/expired/exhausted/already_member/rate_limited`, tak raise) + tabel RPC-only `join_attempts` (10 percobaan/10 mnt/user; attempt ikut commit karena tak raise) + **revoke** `enforce_member_quota`/`enforce_auto_quota` dari public/anon/authenticated (P2-8); RPC lama dipertahankan; `run.sh` apply mig 33; assert T41/T42 lulus lokal Postgres. Client: `InviteService.joinOrgV2` (+ fallback RPC lama bila `PGRST202`) + `inviteCodeMessage` murni; `org_switcher_screen` pakai v2; kunci `iv_ratelimited`/`iv_already_member`. **migration_33 SUDAH dijalankan live 2026-11-25** via Supabase Management API (`database/query`) + verifikasi: `join_org_by_invite_v2` ada, `join_attempts` RLS on, `authenticated` boleh v2 / `anon` tidak, `enforce_member_quota`/`enforce_auto_quota` ter-revoke. **3 EF SUDAH deploy live**: `mang-ai-chat` v10, `create-qris-order` v5, `confirm-qris-order` v5. **[P2-10/11]** artefak AI (memori/ringkasan/koreksi/alias + arsip chat) dienkripsi AES-256-GCM at-rest (`ai_prefs_crypto.dart`, kunci device di secure storage, marker `SSR-AI1:`, migrasi plaintext transparan, fail-safe) + `normalizeMerchantKey` strip digit panjang/mask PII. **[P2-12]** consent + opsi "teks saja" scan struk (`rcp_consent`/`rcp_ocr_only`). **[P2-13]** stored prompt injection: `ingat`/`ringkas` tak lagi auto-disimpan (kartu konfirmasi) + `isInstructionLikeMemory`/`filterMemoryItems` murni. **[P3-3/4]** `add_wallet` lewat dialog konfirmasi + saldo awal diketik; aksi AI `walletId:null` fail-closed (`ai_need_wallet`). **[P3-5]** over-mask `_maskLongNumbers` → `maskPii` (nominal utuh) di 3 klien + `capPromptLength` 24k di jalur server. **[P3-1]** `diag_log` gate `kReleaseMode`. **[P3-2]** password >=8 + blocklist (`weak`). **[P3-6/7/8]** EF: `mang-ai-chat` quota fail-closed 503; `create-qris-order` cap 5 order aktif/user + expire stale; `confirm-qris-order` wajib owner order atau owner/admin org. **[P3-9]** `ai_zen_client` jalur Zen-direct mati dibuang + `ai_key_store` tolak `http://` non-loopback. **[P3-10]** `kCategoryOpeningBalance` const. **[3b]** step CI `Gate catch senyap` (`tool/check_silent_catch.sh`, gate 168/169). **[P1-5]** bersih 1 catch senyap. Verifikasi: RLS harness 156 assert hijau (T41/T42), gate catch OK, `dart analyze` file murni bersih, crypto round-trip + filter + password test via `dart --enable-asserts` lulus, 3 EF `node --experimental-strip-types --check` OK. Bump `2.83.0+297`. CI rls-test hijau; build-apk merah 1x (info `unnecessary_import` `dart:typed_data` di `vision_scan_service.dart`, karena `flutter/foundation.dart` sudah menyediakannya) → buang import + bump `2.83.0+298` (lint-only, tanpa ubah perilaku). Lalu 1 test lama (`test/password_reset_test.dart` harap 6 char sah) disesuaikan ke policy ≥8 (6 char=`short`, 8 char sah). |
| `TBD` (lokal, belum commit) | **Batch perbaikan audit 1 Des 2026 (2.83.1+299)**: **[Parser notif]** rescan shade pindah ke MainShell init/resume (throttle 60 dtk, status jujur bila rate-limit), watchdog 2 mnt + retry `onError` maks 3x, `autoRunOnBoot: true` + `onRepeatEvent` → `sendDataToMain('notif_rescan')` → rescan main isolate, `wallet_match.dart` satu sumber kebenaran (dipakai live + settings + wizard), antrean held persisten `notif_held_queue` (cap 20). **[Blu vs BCA]** prefix `com.bca` exact-only + longest-prefix-first, nama dompet persis > contains, alias `mybca→bca` + `'bca digital'` dihapus dari alias Blu, cocok 2+ label → tahan insert + peringatan UI, `source_package` tampil di Terakhir terlihat. **[Dark mode Profil]** helper `inkOf`/`secondaryOf`/`borderOf`/`primaryOf` di `dribbble_tokens.dart`; `nav_tile`/`other_screen`/`GlassLabeledCard`/`status_chip`/`settings_screen`/`wallet_row` (judul 1.03:1 → 15.89:1). **[Beranda]** hero gradient ikut `cardTheme` (opsi B), `homeMenuOrder` dihapus, sheet hero query sendiri limit 500, try-catch per fitur + kartu "gagal memuat, ketuk coba lagi", Susun 14 kartu, chip "vs kemarin" hanya bila tanggal tersimpan = kemarin. **[Performa F1–F6]** `_load` satu `Future.wait` (~11–13 → ~3–4 round-trip efektif) + dedup `listMonth`/`fetchBudgetLimits`, cache-first + SWR (`readTxCache`/`readMixCache`/`WalletCache`), konten lama dipertahankan (tanpa skeleton bila data ada), reload tab bersyarat + generation counter, select kolom eksplisit + parse tanggal sekali per baris, `migration_34` indeks `(org_id, date DESC, created_at DESC)` — EXPLAIN live belum terverifikasi. **[Migrasi data Blu/BCA]** `migration_35_blu_bca_wallet_fix.sql` — keputusan Sendy 1 Des 2026 21:33 WIB: dompet "Blue Bca" = rekening **Blu**; tx sumber BCA Mobile/myBCA pindah ke dompet BCA (dibuat bila belum ada), tx Blu + transfer + manual tak disentuh, idempotent — **user wajib jalankan manual di SQL Editor sesudah SELECT verifikasi Langkah 0**. Verifikasi lokal: notif 46/46 asserts `dart --enable-asserts`, dark-mode 13/13 WCAG, dashboard 39/39 asserts, gate catch senyap 167 ≤ baseline 169, `dart format` parse bersih. CI-only: `flutter analyze` + `flutter test` + EXPLAIN indeks + verifikasi visual HP. **Pill periode TIDAK disentuh** (batch terpisah, keputusan Sendy 21:27). |

| `TBD` (lokal, belum commit) | **Fix CI build-apk #676 (2.83.1+300)**: `flutter analyze` gagal di commit batch 2.83.1+299 (18 issue, 0 APK, run `46671335572`) — akar: `_LoadFailedCard` di `beranda_screen.dart:1184` tertulis DI DALAM `BerandaScreenState` (class-in-class → 13 error: `undefined_method` di 1056/1064/1091, `class_in_class`, `expected_token`, `undefined_getter`, `read_potentially_unassigned_final` + warning `invalid_annotation_target`/`unused_element` + info deprecated `required`) → kelas dipindah ke top-level (ujung file, perilaku identik); 2× `static void invalidate()` mati di `_BudgetCache`/`_GamificationCache` (tak pernah dipanggil) dihapus; 3× `Color.value` deprecated di `test/dark_mode_contrast_test.dart` → `toARGB32()` (nilai identik). `flutter test` awal: 978 lulus + 3 gagal di `dark_mode_contrast_test.dart` — sudah gagal di commit batch murni (terverifikasi via stash): assertion debug Flutter "ListTile background color or ink splashes may be invisible" karena `NavTile` (ListTile) di dalam `DribCard` (DecoratedBox berwarna) tanpa Material — kombinasi yang sama ada di 9 seksi `other_screen.dart` → `NavTile` kini bungkus `ListTile` dengan `Material(type: MaterialType.transparency)` (visual rilis tak berubah). Verifikasi lokal (Flutter 3.47.8, pin CI): `flutter analyze` 0 issue, `flutter test` 981/981 lulus, gate catch senyap 167 ≤ baseline 169. **Pill periode TIDAK disentuh.** |

| `TBD` (lokal, belum commit) | **Fix CI build-apk #677 (2.83.1+301)**: `flutter analyze` gagal di commit fix 2.83.1+300 (4 info, 0 APK, run `46678469329`, job `142752855711`) — BUKAN crash/transient: 4 info-level lint, `flutter analyze` fatal untuk info: `prefer_const_constructors` di `beranda_screen.dart:1663:26` (`TextStyle` → `const TextStyle`, `onGrad` const sehingga sah) + `wallet_row.dart:96:25` (`FontFeature.tabularFigures()` di dalam list `fontFeatures`); `prefer_const_literals_to_create_immutables` di `wallet_row.dart:95:37` (list `fontFeatures` → `const [...]`, sekaligus menutup issue 96:25); `prefer_interpolation_to_compose_strings` di `notif_track_service.dart:364:30` (`tr('st_saved') + ': $saved'` → `'${tr('st_saved')}: $saved'`). Log exact dibaca via browser sesudah user menyelesaikan 2FA sendiri (takeover). Catatan: `flutter analyze` + `dart analyze` lokal (Flutter 3.47.8, tree identik terverifikasi) tetap lapor 0 issue — analyzer lokal BUTA terhadap 4 info ini, penyebab selisih belum teridentifikasi; verifikasi akhir = CI. Verifikasi lokal: `flutter analyze` 0 issue, `flutter test` 981/981 lulus, gate catch senyap 167 ≤ baseline 169. **Pill periode TIDAK disentuh.** |

| `TBD` (lokal, belum commit) | **Fix CI build-apk #678 (2.83.1+302)**: `flutter analyze` gagal di commit fix 2.83.1+301 (1 info, 0 APK, run `46712096447`, job `142874055304`) — `unnecessary_const` di `beranda_screen.dart:1670:35` (`fontFeatures: const [...]` di dalam `const TextStyle` — `const` dalam jadi mubazir; efek samping fix #677 yang membuat `TextStyle` const) → buang `const` dalam (`fontFeatures: [...]`). **AKAR SELISIH LOKAL vs CI — TERBUKTI**: repo TIDAK punya `analysis_options.yaml`; CI menjalankan `flutter create .` (`apk.yml:160`, karena `android/` tak di-commit) yang meng-generate `analysis_options.yaml` (`include: package:flutter_lints/flutter.yaml`) → analyzer CI memakai lint flutter_lints (info fatal), analyzer lokal tanpa file itu buta total (0 issue di tree yang sama persis, terverifikasi 3x). Bukti: sesudah `analysis_options.yaml` (template `flutter create` 3.47.8) ditaruh lokal, `flutter analyze` mereproduksi issue #678 persis (`1670:35 unnecessary_const`, 1 issue) dan 0 issue sesudah fix. **Perbaikan permanen**: `analysis_options.yaml` kini di-commit ke repo → lokal dan CI memakai lint set yang sama (`flutter create` di CI tidak menimpa file yang sudah ada). Verifikasi lokal (Flutter 3.47.8, DENGAN `analysis_options.yaml`): `flutter analyze` 0 issue, `flutter test` 981/981 lulus, gate catch senyap 167 ≤ baseline 169. **Pill periode TIDAK disentuh.** |
| `TBD` (lokal, belum commit) | **Wire penuh pill periode Beranda (2.83.1+303)** — keputusan Sendy 1 Des 21:27 WIB, batch sendiri (rencana `PILL-BATCH-PLAN.md`, kini SELESAI). Model baru `lib/services/home_period.dart` (pure Dart + `test/home_period_test.dart`, 30 test): `HomePeriod` day/week/month/year/custom + `resolveHomePeriod` + `previous` + label + `periodBars` + `monthlyLimitFactor`. `_load` Beranda diparameterisasi periode (satu sumber: hero, pace, skor, insight, transaksi me-refresh bersamaan): pill Month jalurnya IDENTIK dengan 2.83.1+302 (RPC `month_mix` + `listMonthPage` + cache bulan); pill lain pakai `listRangePage` (items, 100) + `listRange` (fig + bar, maks 500 — mentok = angka batas bawah, label jujur "500+") + `_rangeFigures` untuk prev/pre-prev. Pace: `budgetPaceForPeriod` (limit bulanan dibagi rata: hari 1/dim, minggu 7/dim, tahun ×12, kustom hari/dim; `budgetPace` lama tak berubah, test lamanya tetap hijau). Skor: `computeHealth` dari fig periode + limit diskalakan; delta kini live vs periode sebelumnya yang setara (prevFig + prePrevFig sebagai pembanding tren) — mekanisme skor-tersimpan-kemarin (`health_prev_*`) dihapus; chip pakai kunci baru `health_vs_period` + `per_prev_*`. Insight teks: jangkar di hari terakhir periode yang sudah terjadi (periode berjalan = hari ini, paritas lama; periode lampau = hari terakhirnya). Kartu baru `_periodBarsCard` (tetap tampil, kosong = teks jujur): per jam (Hari), per hari (Minggu), per minggu (Bulan), per bulan (Tahun), otomatis (Kalender). Kalender: `showDateRangePicker` + prefs `home_period_custom_start/end` + `homePeriodCustom` notifier; pill aktif tampilkan label rentang singkat ("1–7 Des"); ketuk ulang = buka lagi picker. Navigator ganti `MonthPicker` (prev/next per satuan pill; next mati bila periode memuat hari ini); gate kartu budget/jatah/networth + `_pushTodaySnapshot` kini `_period().containsToday()` (bukan `month == currentMonth()` — periode lampau tak lagi dorong angka 0 ke widget). `homePeriod` listener di `BerandaScreenState` (ganti pill = jangkar reset ke hari ini + `_load` sekali; `dispose` lepas listener). String baru: `per_this_week/month/year`, `per_prev_*`, `per_no_data`, `beranda_period_in/out`, `health_vs_period` (ID+EN). Asumsi yang diputuskan sendiri (bukan ditanya): minggu mulai Senin (ikut pengaturan Awal minggu), pace dibagi rata, bucket kustom otomatis, label chip per periode — semua tercatat di `home_period.dart` + plan §7. Batas sadar: widget test tap-pill TIDAK dibuat (BerandaScreen tanpa seam mock Supabase — verifikasi tap di HP); angka hero rentang >500 transaksi = batas bawah; clean30/XP/darurat/goal tetap berbasis bulan (bukan periode). Verifikasi lokal (Flutter 3.47.8): `flutter analyze` 0 issue (2 `dangling_library_doc_comments` awal di file baru — import dipindah ke atas komentar, lalu 0), `flutter test` 1005/1005 lulus (981 lama + 24 baru), gate catch senyap 167 ≤ baseline 169. |
| `TBD` (lokal, belum commit) | **Restyle layar kunci PIN — kontras dark mode (2.83.1+304)**: temuan tes HP Sendy 2 Des 15:19 WIB — judul "Terkunci" + subtitle "Masukkan PIN untuk buka sesi" redup di dark mode (judul `DribTokens.navy` 1,11:1, subtitle `textSecondary` 2,76:1, tombol biometrik `primaryStrong` 1,57:1, dot PIN default navy ~1,11:1). Fix warna saja di `lib/screens/auth/lock_screen.dart`: judul → `DribTokens.inkOf(context)` (17,19:1), subtitle → `secondaryOf(context)` (8,36:1), `PinField` oper `digitColor: DribTokens.inkOf(context)` (17,19:1), ikon + teks biometrik → `primaryOf(context)` (9,88:1); `const` di `Icon`/`TextStyle` biometrik dilepas (warna runtime bukan const). Token `inkOf`/`secondaryOf`/`primaryOf` sudah ada di `dribbble_tokens.dart` dan di light mode mengembalikan nilai lama persis — light mode tak berubah satu piksel pun. `PinPad`/`NumpadKey` sudah sadar-tema, tak disentuh; perilaku PIN, lockout, biometrik, navigasi identik. Verifikasi = CI (`flutter` tak ada di VM). |
| `TBD` (lokal, belum commit) | **Sweep warna font — saldo dompet, bubble chat (2.83.1+305)**: temuan tes HP Sendy 2 Des 15:05 WIB — (1) angka saldo besar "Rp 59.458" di detail dompet nyaru (`DribTokens.bigNumber` default `color: navy` 1,03:1 di atas `cardOf` gelap 0xFF161713); (2) bubble user chat Mang AI teks hitam di atas teal gelap (bg `primaryStrong` 0xFF0A3B35 tetap gelap di kedua mode, fg `scheme.onPrimary` = `scaffoldD` 0xFF0C0D0B di dark mode, 1,57:1 — bukti piksel 0,0% terang). Fix warna saja: (1) `lib/screens/dompet/wallet_detail_screen.dart:492` oper `color: DribTokens.inkOf(context)` ke `bigNumber` (15,89:1; light mode = navy lama, tak berubah); (2) `lib/screens/lainnya/ai_chat_screen.dart` `_Bubble` fg user → `DribTokens.onNavy` (11,28:1; token kanonik "teks di atas navy", dipakai call-site `bigNumber` lain). (3) `GlassLabeledCard` (`lib/widgets/labeled_section_card.dart`) TIDAK terkonfirmasi — kode sudah sadar-tema penuh (`cardOf`/`inkOf`/`secondaryOf`/`primaryOf`), `settings_screen.dart` nol kemunculan `textSecondary`, `SectionCard` default `scheme.surface`; catatan audit §3 soal kartu ini basi, tidak diubah. Sisa di luar scope: label tipe dompet `textSecondary` di detail dompet (2,56:1 di dark mode) — dicatat untuk batch berikut. Verifikasi = CI (`flutter` tak ada di VM). |
| `TBD` (lokal, belum commit) | **Default Mang AI pindah ke router publik (2.83.1+306)**: permintaan Sendy 2 Des 18:02 WIB — base URL + API key terbaru jadi default pengguna publik. `defaultNineBaseUrl` `http://127.0.0.1:20128` → `https://router.pos-ssr.site/v1`; model default tetap `tokenharbor/deepseek-v4.1-flash:free` (terverifikasi ada di `GET /v1/models` router lokal via bridge POCO — server yang sama dengan yang diekspos tunnel; dashboard DeepSeek juga menampilkan `ds/deepseek-v4.1-flash`). Key default publik dari GitHub Secret baru `SSR_NINE_DEFAULT_KEY` (dibuat via browser 2 Des 18:10 WIB, nilai = key "Harnees" 26 Nov — key TIDAK PERNAH masuk chat/file/memori/repo, sesuai AGENTS.md §7.4) → `--dart-define` di kedua perintah build `apk.yml` → `const defaultNineApiKey = String.fromEnvironment(...)`. Kunci tersimpan kini diikat ke base URL (`ai_nine_key_base`, ditulis `writeNineKey` sesudah base disimpan — urutan save di `_openProvider` dibalik: base+model dulu, baru key) — `resolveNineKey`/`resolveEffectiveNineKey`/`resolveNineBaseUrl` (murni, `test/ai_nine_default_test.dart` 18 test): kunci legacy tanpa ikatan dianggap milik default lokal lama; base tersimpan = default lokal lama dianggap belum diubah → migrasi ke default publik. Klien (`ai_nine_client.dart`) + `aiHasKey` kini pakai `effectiveNineKey()` (tersimpan-yang-berlaku, atau default publik); gate "isi key dulu" di sheet Provider AI lolos bila ada default; hint key baru `ai_nine_key_default_hint`; `nineProviderName` `9router-lokal` → `9router`; string `ai_nine_hint` ditulis ulang (ID+EN). Batas sadar: key default bisa dicabut dari dashboard router (revoke = Mang AI publik mati sampai secret dirotasi + rebuild); pengguna dengan base custom tetap di base-nya + kuncinya sendiri. Verifikasi lokal (Flutter 3.47.8): `flutter analyze` 0 issue, `flutter test` 1023/1023 lulus (1005 lama + 18 baru), gate catch senyap 167 ≤ baseline 169. |
| `TBD` (lokal, belum commit) | **Model default Mang AI → `fastest` (2.83.1+307)**: permintaan Sendy 2 Des 18:28 WIB (tap opsi "Ganti default ke fastest") — sesudah daftar 173 model router (`/sdcard/models306.json`) dibaca: ada alias `fastest` (`owned_by: combo`, context 200k, vision+tools+reasoning) yang otomatis memilih backend tercepat. `defaultNineModel` `tokenharbor/deepseek-v4.1-flash:free` → `fastest` (`lib/services/ai_key_store.dart:233`); migrasi seperti pola base +306: `resolveNineModel` murni — model tersimpan = default lama dianggap belum diubah → ikut `fastest`, model pilihan sendiri dipertahankan; `nineModel()` kini pakai resolver itu. Test `test/ai_nine_default_test.dart` diperbarui (expect `fastest` + grup `resolveNineModel` 3 test). Batas sadar: kecepatan `fastest` belum dibuktikan pakai stopwatch — endpoint chat router minta API key (tanpa key semua model 401, termasuk default lama), jadi klaim "tercepat" bersandar pada nama + metadata alias router, bukan benchmark latensi; `fastest` juga bukan model vendor tertentu (backend di baliknya bisa berganti). Pengiriman APK +306 DIBATALKAN di tengah jalan (subagent delivery dimatikan 18:29 WIB sesudah push ADB ke POVA terpotong SIGTERM — APK +306 tak pernah terverifikasi di HP; +307 yang dikirim sebagai gantinya). |
| `TBD` (lokal, belum commit) | **Fix parser promo + Rp1 (2.83.1+308, reapply di atas d1ef4f6)**: vonis user + repro lokal — notif penawaran ("bonus penawaran senilai Rp20.000 telah diterima", "menerima bonus penawaran…") TERCATAT `in` karena `classifyNotif` murni keyword tanpa kosakata promo; notif Rp1 GoPay TERCATAT karena gate pipeline hanya menolak `amount <= 0`. Fix di `notif_parse.dart`: `isPromoNotif` murni (frasa ketat `penawaran/klaim/voucher/promo`; `bonus` polos, `cashback`, `senilai` polos TIDAK kena) + `kMinAutoAmount = 100` + `amountTooSmall`. Gate di `_onEvent` sejajar pending-settle (sebelum kuota/insert): status baru `st_promo_offer`/`st_too_small` (ID+EN), tetap bisa Simpan manual. Kontrol wajib-lolos: cashback, refund, bonus gaji, transfer SeaBank "senilai Rp17.000", `Dana masuk Rp100`. Test: 2 blok baru di `notif_parse_test.dart`; verifikasi lokal `dart --enable-asserts` pada kode repo yang diekstrak mekanis 10/10 PASS. Catatan: dedup `ymd` P2-18 dari sesi sebelumnya TIDAK ikut (remote masih `ymd` di notif_parse). Tanpa migration/dep baru; verifikasi akhir = CI. |
| `TBD` (lokal, belum commit) | **Fix prompt Mang AI (2.83.1+309)**: vonis SS user 2026-12-09 — balasan-1 prosa transkrip ("Mang AI: Hai sen!..."), balasan-2 kosong total. Akar: riwayat dikirim sebagai blok transkrip `User:/AI:` di satu user message (`chatHistoryBlock` di nine/server/zen) + soul Mode Catat ikut di prompt Asisten → model `fastest` publik meniru format transkrip terakhir, bukan kontrak JSON; permukaan gagalnya senyap (`parseChatReply` kembalikan teks mentah / bubble kosong tanpa kartu retry). Fix: `buildChatMessages` murni di `ai_soul.dart` (messages API asli: system + history role + dataContext sebagai pasangan user/assistant sintetis + prompt) dipakai nine (`ai_nine_client`) & server (`ai_server_client`, EF sudah terima array messages); zen tetap flatten (native satu string — didokumentasikan). `sanitizeProseReply` (buang fence/awalan speaker Mang AI:/AI:/User:/Asisten + `**`) dipakai fallback `parse_gagal` di `ai_chat_parse`. `replyIsUsable` + gate di `ai_chat_screen`: reply kosong/kontrak rusak → `_ChatMsg isError + stateKind server_tidak_tersedia` → kartu `_AssistantStateCard` dengan retry `_lastUserText` (bukan bubble kosong). Test: 2 grup baru di `ai_soul_test.dart`; verifikasi lokal ekstraksi kode repo `dart --enable-asserts` 7/7 PASS. Tanpa migration/dep; verifikasi akhir = CI. |
| `TBD` (lokal, belum commit) | **Pendekkan jawaban Asisten (2.83.1+310)**: vonis SS user 2026-12-09 pasca messages API — balasan kini panjang penuh (±600 kata: saldo per dompet + arus 2 bulan + kategori + 7 hari) karena konteks terkirim rapi dan `aiAssistantSoul` tanpa batas keras (hanya "ringkas") + tanpa `max_tokens`. Bukan typewriter (dibatasi 2,8 dtk, `typewriter_text.dart:18`) — itu waktu generate model. Fix: `aiAssistantSoul` batas eksplisit "MAKS 3 kalimat (sekitar 600 karakter)" + larangan memuntahkan semua angka (rincian lewat viz); konstanta bersama `aiAssistantMaxSentences=3`/`aiAssistantMaxTokens=400`; `max_tokens` dikirim nine (`!isReceipt`) & server (`kind != receipt` — EF sudah meneruskan `body.max_tokens`, `index.ts:479`); zen tetap flatten tanpa rem (native satu string). Test: 1 blok baru `ai_soul_test.dart`. Tanpa migration/dep/EF baru; verifikasi akhir = CI. |
| `TBD` (lokal, belum commit) | **Fix no-respons Mang AI (2.83.1+311)**: vonis SS user 2026-12-09 23:31 — semua pertanyaan Asisten mentok kartu "Server AI tidak tersedia + Coba lagi" (fix retry 309 bekerja, upstream gagal). Sesi 6 SS 22:45 (build 309) masih bisa jawab; build 310 (+`max_tokens:400`) gagal total. Akar terkuat: `defaultNineBaseUrl` sejak +306 = `https://router.pos-ssr.site/v1` sedangkan `ai_nine_client` selalu menambah `/v1/chat/completions` → request ke `/v1/v1/chat/completions` (probe live tanpa key: gateway `/v1/*` membalas 401 untuk kedua bentuk — tanpa key resmi tak bisa dibedakan dari Termux, jadi dinormalkan di kedua sisi). `max_tokens:400` (+310) juga bisa memotong reply kontrak JSON jadi tak usable. Probe live: UA Dart lolos Cloudflare (401 JSON), UA kosong kena `403 error code: 1010` — bukan penyebab (app kirim UA Dart). CI 310 hijau, secret `SSR_NINE_DEFAULT_KEY` ada. Fix: `normalizeNineBase` murni (buang akhiran `/v1` berulang) di `resolveNineBaseUrl` + ikatan kunci (`resolveNineKeyBase`/`resolveNineKey` dinormalkan juga — kunci lama terikat `.../v1` tetap berlaku); `defaultNineBaseUrl` → tanpa `/v1`; `aiAssistantMaxTokens` 400 → 1200 (prompt "MAKS 3 kalimat" tetap rem utama); kartu retry kini menampilkan detail teknis asli (`_ChatMsg.errorDetail` diarsipkan `errDetail`) + `AiFailure` chat dicatat ke `client_errors` via `ErrorReporter.capture` (kode+detail saja, tanpa isi pesan — jalur ini sebelumnya tak pernah mencatat). Test: grup `normalizeNineBase` baru di `ai_nine_default_test.dart` + expect token 1200. Tanpa migration/dep; verifikasi akhir = CI + tes device user. |
| `3171d81` | **Fix Mang AI kosong/timeout (2.83.1+312, run `48368461421` hijau)**: vonis SS 2026-12-10 00:52 + `usageHistory` `17:52:17Z` completion 1200 persis cap, content kosong — reasoning combo `fastest` habiskan `max_tokens`; probe persis app sehat (lokal 4,6 dtk, publik 5,3 dtk). Fix: retry 1x kosong/timeout/network + `chatReplyText` fallback `reasoning_content` + token 2400. Test lokal 8/8. Tanpa migration/dep. |
| `TBD (branch feat/nfc-external-scan)` | **NFC tap dari luar app + auto-record (2.84.0+313, belum push/CI)**: tempel kartu e-money saat app tertutup → `NfcTapActivity` (tech-filter, inject CI) dispatch deep-link `nfc-scan` + antrean pending 30 mnt (`nfc_scan_link` murni); `ShareIntake` konsumsi + re-consume sesudah unlock (MainShell); menu NFC auto-scan saat dibuka dari luar dan saldo langsung tercatat bila toggle auto-record aktif (`recordNfcAdjustment` bersama); tombol Cek NFC di widget. Test `nfc_scan_link_test`. Tanpa migration/dep baru. Spike device (spec §7) menyusul — verifikasi akhir = CI + spike device. |
| `48931161269` | **NFC tap luar app pasca-CI (2.84.0+313)**: run pertama `48930963014` merah 1 lint `use_build_context_synchronously` (`nfc_cards_screen.dart:238`) → fix `e756935` guard mounted → run hijau penuh (analyze + test + build + upload). Semua step inject native (trampoline/tech-filter/VIEW/wg_btn_nfc + asserts) lolos. APK `SSR-SPACE-2.84.0-313-arm64.apk` zip utuh. Sisa: spike device spec §7 (dispatch OEM, cold-start, terkunci→unlock, widget 140dp, auto-record e2e, toggle OFF, kartu belum tertaut, false-wake). |
| `TBD` (lokal, belum push/CI) | **Rombakan iOS Hibrida SSR — DESIGN.md, versi, changelog (2.85.0+315, Task 13)**: `DESIGN.md` ditulis ulang sebagai satu arah aktif iOS Hibrida SSR 2026-12-15 (rujuk spec `2026-12-15-ios-hybrid-design.md` §5-§9 + §13; plan ikut commit) — palet kedua tema persis Global Constraints plan (terang grouped `#F2F2F7`/surface `#FFFFFF`/label `#1C1C1E`/secondary `#636366`/separator `#C6C6C8`/primary `#0E4B44`; gelap grouped `#000000`/surface `#1C1C1E`/label `#F2F2F7`/secondary `#98989D`/separator `#38383A`/primary `#5FCBB0`), tipografi Plus Jakarta Sans Large Title–Caption, Coolicons, motif grup iOS hairline, MOTION 1, navigasi 4 tab + Profil route + tombol + sheet; batas sadar (tanpa blur asli/SF Pro, ripple Material dipertahankan, Large Title non-sticky, hero saldo gradient pengecualian, PIN dots dipertahankan). Arah lama (Paper Ledger/Industrial/Ledger Premium) dipadatkan jadi riwayat 3-5 baris tanpa nilai palet. Bump `2.85.0+315` (pubspec + `AppInfo.version` identik) + entri teratas `assets/changelog_id.md` visual-only (ID+EN). Tanpa migration/dep/perubahan kode produk di task ini; test `changelog_parse_test` + `strings_parity_test` ditunda ke gate CI Task 14 (flutter tak ada di Termux). |
| `49466327480` | **Rombakan iOS Hibrida SSR rilis (2.85.0+315, CI hijau)**: push main e25ece0 → run `49465370013` merah 7 analyze (1 unused + 6 prefer_const) → fix `7dd2c17` → run `49465727241` test 1066 pass/2 fail (test dua-tema membaca nilai terang karena AnimatedTheme belum settle) → fix `f4e7c99` (pumpAndSettle) → run hijau penuh analyze + test + build split-per-abi + upload rilis rolling `ci-apk`. APK `SSR-SPACE-2.85.0-315-arm64.apk` 43.451.564 B zip utuh (616 entries) di `/sdcard/Download/SSR-SPACE/`. Sisa: QA screenshot device terang/gelap (spec §14) dan minor tertunda final review (semantik pill calendar, dll). |
| `TBD` (lokal, belum push/CI) | **Glass Premium di atas iOS Hibrida — mesh, kaca terukur, pill tab, segmented (2.86.0+316)**: lapisan material kaca di atas fondasi iOS hibrida 2.85 (spec `2026-12-15-glass-premium-design.md` §5–§7 + plan ikut branch) — token mesh/glass baru di `Ind` (terang mint/peach/sky alpha 0.30/0.26/0.22 di atas grouped; gelap emerald/teal/gold alpha 0.40/0.45/0.12 di atas hitam; `glassFill`/`glassFillSoft`/`glassBorder`/`glassBar` kedua tema, nilai token lama tak berubah), `MeshBackground` statis satu-satunya di shell (tanpa animasi/aset), permukaan kaca HANYA daftar tertutup spec §6.2 (AppBar tema `glassBar` dinormalisasi hanya 4 tab akar; pill tab bar slot `bottomNavigationBar` margin 16/12+safe tinggi 60 dengan tombol + 48 menyatu; hero border specular di atas gradient Tema Kartu existing; kartu registry Beranda + 4 tile kecuali kartu grafik periode solid; kartu tabungan Budget; kartu ringkasan Laporan; kartu total Dompet; kartu ringkasan detail dompet; kontainer segmented token `fill`), `SsrSegmented<T>` thumb melayang 150ms di semua call site dengan jalur calendar Beranda dipertahankan (`TxTypeSelector` API utuh), tanpa `BackdropFilter` v1 (GPU HP bawah; override antislop R-10/R-13 tercatat). Bump `2.86.0+316` (pubspec + `AppInfo.version` identik) + entri teratas `changelog_id.md` visual-only ID+EN. Tanpa migration/dep/copy/perubahan perilaku; verifikasi akhir = CI (analyze+test+build) + screenshot device terang/gelap spec §10. |
| `49495410561` | **Glass Premium rilis (2.86.0+316, CI hijau percobaan pertama)**: push main c6c01d4 → run hijau penuh analyze + test + build split-per-abi + upload rilis rolling `ci-apk` (watch putus koneksi sekali di tengah build, disambung ke run yang sama). APK `SSR-SPACE-2.86.0-316-arm64.apk` 43.451.784 B zip utuh (616 entries) di `/sdcard/Download/SSR-SPACE/`. Sisa: QA screenshot device terang/gelap + EN/scale 1.3, minor tertunda final review (semantik pill calendar, dll). |
| `TBD` (lokal, belum push/CI) | **Fix Anggaran hitam + dompet default Ollo (2.86.1+317)**: vonis 2 SS device user — (1) Budget push route berlatar hitam tak terbaca karena scaffold transparan Task 3 hanya aman di dalam shell bermesh, padahal Budget/Transaksi/Laporan layar ganda (tab + push dari Beranda/Profil/AI chat); fix `embeddedInShell` (default false solid grouped, MainShell true). (2) Sheet Ollo dari tombol + selalu memakai dompet pertama (`wallets.first`) tanpa membaca `defaultWalletId`, sehingga setting dompet default diabaikan di jalur utama; fix resolver bersama `resolveDefaultWalletId` (`wallet_usage.dart`) dipakai Ollo (fallback pertama, mata uang ikut terpilih) dan TxInputSheet tanpa ubah perilaku. Test widget regresi di `ios_chrome_test.dart` (latar scaffold kedua mode + resolver). Bump `2.86.1+317` + changelog. Verifikasi akhir = CI + SS device (Anggaran via push, form catat dari +). |
| `49532908320` | **Fix Anggaran hitam + dompet default Ollo pasca-CI (2.86.1+317)**: push main 848794c → run hijau penuh percobaan pertama (analyze + test termasuk regresi scaffold `embeddedInShell` dan `resolveDefaultWalletId` di `ios_chrome_test.dart` + build + upload). APK `SSR-SPACE-2.86.1-317-arm64.apk` 43.451.932 B zip utuh di `/sdcard/Download/SSR-SPACE/`. Sisa: verifikasi SS device (Anggaran via push Beranda/Profil, form catat dari tombol +). |
| `TBD` (lokal, belum push/CI) | **Premium Input & Voice — ikon garapan, input melayang, pilihan font, suara live (2.87.0+318)**: paket satu rilis di atas fondasi iOS hibrida + kaca terukur (spec `2026-12-15-premium-input-voice-design.md` + plan ikut commit ini) — (1) dispatcher `SsrIcon` (`app_icons.dart`, delegasi `DuoIcon` untuk keluarga PhosphorDuotone) di semua call site generik `IconData`; pemanggilan langsung `DuoIcon(AppIcons...)` tetap sah pada jalur SVG yang sama + pemetaan `premiumPathForCodePoint` mendahului `pathForCodePoint` Coolicons untuk daftar ikon utama tertutup spec §5 (`assets/icons/premium/*.svg` grid 24 stroke 1.8 round, `currentColor` semantik; gear settings digambar ulang); konstanta baru `chat`/`docOcr`/`camera`; (2) dekorasi melayang bersama hanya `TxInputSheet` + `ollo_entry_sheet` (tanpa isian, hairline separator diam / primer 1.5 fokus / destruktif error, label kecil hanya field berlabel pendek existing memakai kunci hint yang sama, sentuh ≥44) + tile Aksi Cepat `_QaSheet` tanpa latar kotak (ripplle dipertahankan); form Pengaturan/auth lain tak disentuh; (3) pilihan font `appFontFamily` (prefs `app_font_family`, nilai `system|pjs|fraunces|anton`, default + fail-safe `pjs`) di `app_settings.dart`, resolusi tema di `AppTheme.light()/dark()` untuk semua slot termasuk numerik/display, `main.dart` dengar notifier (ganti tanpa restart), 33 situs `fontFamily: SsrFonts.body` keras dibersihkan ke pewarisan tema, kartu Pengaturan berpratinjau per opsi (kunci strings `st_font_family`/`st_font_system`; fix wave final menambahkan `st_font_anton_warn` ID+EN dan subteks peringatan Anton spec §4.3/§7.4/§11.2 di baris Anton — sebelumnya tidak terwujud di kartu hasil Task 4, kini terkoreksi di sini); (4) suara: `VoiceCaptionState` + `waitForVoiceFinal` grace 1200ms (`voiceStopGrace`) di `quick_input_parse.dart`, caption interim (secondary miring) / final (w600) + pratinjau `parseQuickInput` + diagnostik kode di `voice_listening_sheet.dart`, gate offline pasif dihapus di sheet suara dan mikrofon `TxInputSheet` (flag `netOnline` kini hanya membedakan pesan kemungkinan penyebab: `vc_offline` sebagai keterangan pendukung, bukan gate), native injeksi CI `stop` hanya `stopListening()` (destroy di akhir sesi). Tanpa migration/dep baru; jalur Chat AI teks, parser ketik-cepat, locale attempts, dan pemetaan dompet default tak berubah. Bump `2.87.0+318` (pubspec + `AppInfo.version` identik) + entri teratas `changelog_id.md` ID+EN + `DESIGN.md` (ikon/font/input/suara). Verifikasi akhir = CI (analyze + `changelog_parse_test` + `strings_parity_test` + `ios_chrome_test`) + QA screenshot device terang/gelap; flutter tak ada di Termux sehingga test itu ditunda ke CI secara jujur. |
| `49612188662` | **Premium Input & Voice rilis (2.87.0+318, CI hijau)**: push main 903f258 → run `49611022510` merah 6 analyze test-only (`ThemeData.fontFamily` tak ada + nullable) → fix `103a517` → run `49611462610` test 1093 pass/1 fail (font sistem: slot aktual `Roboto` dari tipografi default, bukan null) → fix `8e70278` → run hijau penuh analyze + test + build + upload. APK `SSR-SPACE-2.87.0-318-arm64.apk` 43.462.096 B zip utuh (641 entries) di `/sdcard/Download/SSR-SPACE/`. Sisa: QA screenshot device terang/gelap untuk ikon garapan, input melayang, kartu font, sheet suara live. |
| `TBD` (lokal, belum push/CI) | **Beranda ala poster Threads (2.88.0+320)**: adaptasi opsi C dari poster @nazrielnr (spec `2026-12-16-beranda-poster-design.md` + plan `2026-12-16-beranda-poster.md`, antislop during, owner memilih via question tool) — hero Beranda nominal tengah di gradient `cardTheme` existing + kartu Masuk/Keluar sejajar `_heroFlowCard` (tile tint, tap `_showHeroTxSheet` + tap nominal ke Laporan utuh, bar share + pctOut dipertahankan), `TxRow` varian poster opt-in (`poster`, `walletName`, seam `currentUserId`) hanya daftar Beranda (tile meta kustom `categoryMeta` menang else pastel `catPastelFor`, badge `WalletArt` gated `brandForWallet` dari `walletId` termasuk transfer, nominal `amt()` bertanda + `txTime`, chip Otomatis+pencatat, swipe latar ClipRRect radius kartu), `DayHeader` net opsional + `dayNet` murni di `tx_day_group.dart`, field state `walletNameById` dari `_walletSnapshot` existing (tanpa query baru). Nav shell/seksi Beranda lain/data/string nol berubah; tanpa migration/dep baru. Test baru `dayNet` unit + `day_header_test` + `tx_row_poster_test` (CI-only, flutter absen lokal). Bump `2.88.0+320` + changelog ID/EN + DESIGN.md sub-bagian Beranda poster. Verifikasi akhir = CI hijau + QA screenshot device. |
APK artefak: run Actions hijau terakhir → artifact `ssr-space-apk`.

---

## 8. Cara baca doc ini

- **AGENTS.md** → cara kerja, workflow, aturan jangan-dilanggar.  
- **AUDIT.md** (ini) → kenapa kode begini, apa yang sudah / belum, urutan lanjutan.  
- Spec historis → `docs/superpowers/specs/2026-09-23-ssr-space-design.md` (baca bagian update).
| (theme chooser, run CI berikut) | **Pilihan tema Otomatis+Noir** (SDD 7 task, tiap task review CLEAN; spec `2026-09-27-theme-chooser-design.md`): T1 prefs `app_theme_choice` + notifier `themeChoice` (default `otomatis`, fail-safe) + restore `SsrTheme.noir()` + 6 token noir dari commit `0bdeb7b` (radius pakai SsrRadius sekarang) + wiring `main` (ValueListenableBuilder terluar; noir → theme+darkTheme kembar, themeMode tetap system) + strings `st_theme`/`th_auto`/`th_noir`/`th_theme_desc` + test prefs + bump `2.4.3+26`; T2-4 konversi 127 `AppColors.` mati di 14 file → colorScheme per aturan mapping spec §3 (emerald→primary, ink→onSurface, line→outline, rust→error, cream→onPrimary/surface, bgDark→surfaceContainerLowest; emeraldDeep/gold/chip TETAP; hero text brightness check lokal; correct_overlay TETAP — standalone gelap by design); T5 `_ThemeCard` SegmentedButton di settings (pola `_LangCard`, ganti langsung via notifier); T6 `ThemeStepScreen` setelah consent sebelum auth (user lama tak melihat). Ruling: overlay tak dikonversi; radius noir pakai SsrRadius sekarang; `st_theme` ditambah. |
| (PIN pad, run `36405433332` hijau) | **Desain PIN + pad on-screen (2.4.10+38):** vonis SS user "design pin jelek banget": akar = regresi `3f43bbb`: TextField `PinField` tak lagi `Opacity(0)` → kena `focusedBorder` tema (`app_theme.dart:183`) → pil emerald full-width nempel di belakang 6 kotak; empty border `outline 0.4` (delta ~6/255) nyaris invisible. Fix: `PinField` display-only (nol TextField → bug+IME hilang di akar; kotak 40×48 gap 8, empty outline penuh / filled primer 8% / selected primer / error); `PinPad` (4×3, `NumpadKey` ekstrak dari `TxNumpad` → `numpad_key.dart`, menulis via `pinKeyInput` murni: nol di depan sah, lokal `dart --enable-asserts` 12/12 termasuk regresi `numpadAppend`); `LockScreen` badge lingkaran lock 56px + headlineSmall + **auto-verify 6 digit** (tombol Buka dihapus, salah → `pinC.clear()` + guard `_verifying` anti double-nav); onboarding + `_NewPinForm` → StatefulWidget (`_activePin`: auto-advance saat 6 digit, ketuk kotak pindah kolom); pad di `pin_dialog` + konfirmasi hapus budget (content `SingleChildScrollView`, aman landscape) + settings `checkOld`. Test: 3 case `pinKeyInput` di `tx_input_test.dart` + `test/pin_field_test.dart` (3 widget test: dot/onCompleted sekali+guard, error, pad maxLen). Tanpa dep/migration baru; copy tak berubah selain tombol Buka; changelog 2.4.10 ✓; bump `2.4.10+38` (pubspec+AppInfo identik). CI merah 1x (`d937794`): `test/pin_field_test` gagal bangun `NumpadKey` karena `Material` terima `borderRadius`+`shape` sekaligus (assertion `material.dart:209`, warisan kode `TxNumpad` lama, latent: tak pernah dibuild test & assert mati di APK release) → fix `8340ca8` hapus `borderRadius` dari `Material` (render identik, `shape` sudah bawa radius sama). Run `36405433332` hijau penuh (analyze + test + build, 11m12s). |
| (nfc, run `36420797043` hijau) | **E-Money NFC 2.4.11+45** (spike A LULUS device Mandiri: saldo = balance histori terakhir, tipe 1=kredit/2001=debit, histori sort counter desc, init=false bukan gate; dep pin `prepaid_lib_flutter_null_safety: ^1.0.1` + 4 patch CI: jcenter→mavenCentral, namespace, jvmTarget 1.8, compileSdk 35; minSdk app 24→26; izin NFC required=false): `nfc_emoney_logic.dart` murni (8 test incl. toleran angka-string — NEEDS_CONTEXT implementer terbukti benar) + `nfc_emoney.dart` (initOnce/read/prefs `nfc_cards` cap-20 + `nfc_history_checks` cap-50, read-only tanpa top-up) + `nfc_cards_screen.dart` (daftar + sheet hasil + taut dompet + hapus; tile hub Data; spike dihapus) + 20 kunci `nfc_*`. Tanpa migration. Batas sadar: Flazz/TapCash/JakCard belum terbukti device (fail-soft); vendor unverified (fallback C = UID-link); 4 patch = utang tiap bump toolchain. APK `SSR-SPACE-2.4.11-45-nfc-arm64.apk`. |
| (optimalisasi, run `36447227862` hijau, 260 test) | **Optimalisasi 2.5.0+47** (spec + plan 2026-09-28, brainstorm penuh + 7 skill): P1 `WalletCache` (TTL 60 dtk, `test/wallet_cache_test.dart` 4 case) + `Future.wait` dingin + debounce 300 ms; P2 nav 4 tab + Profil via avatar (hapus `nav_lainnya`); P3 hapus koreksi instan total (5 file, dep overlay, inject CI, `pinNotice`, 20+ kunci `ic_*`/`fg_correct`/`st_reset_correct`, grep NOL) → `showSaved` + `savedBody` (`test/auto_saved_notify_test.dart` 5 case, format `amt` sama dgn summary lama) + `tx_detail_sheet.dart` via `last_detail_tx`; P4 `nextWeekly` (lokal `dart --enable-asserts` 6/6) + id 7002 `dayOfWeekAndTime` + `wd_1..7`. CI merah 1x (`initialize` v22 named-only + unused import) → fix `15849e3`. Tanpa migration/dep baru; bump `2.5.0+47` + changelog. APK `SSR-SPACE-2.5.0-47-optimalisasi-arm64.apk`. |
| (nfc-dompet, run `36435488420` hijau) | **Gate NFC + kartu→dompet + kelola dompet (2.4.12+46):** A: dep langsung + banner 3-state; B: `linkCardAsWallet` (create→taut→opening, rollback) + `nfcAdjustmentFor` murni TDD + sheet Catat/Lewati; C: `WalletService` return-id/rename/type/hasTransactions/delete + edit dialog + hapus PIN + saldo-awal form. Tanpa migration. Batas sadar: Flazz dkk best-effort; opening menaikkan pemasukan (by design). APK `SSR-SPACE-2.4.12-46-nfc-dompet-arm64.apk`. |
| (2.7.0+49, run `36510352640` hijau, 277 test) | **Ekspor ikut filter + simpan Documents + notif Bagikan + full Coolicons** (`5539914` + fix `5d219f6`; CI merah 1x: `permission_handler ^13` menarik android 14 butuh compileSdk 37 vs app 36 → pin exact `12.0.3`/android 13.0.1/SDK 35, bukti tarball): (A) `report_export.dart` murni (`applyReportFilters` dompet+jenis dipakai list+ekspor, `exportBaseName` sanitasi; lokal `dart --enable-asserts` 20/20 + `test/report_export_test.dart` 12 expects) — CSV ikut filter (round-trip penuh dihapus per putusan user); `report_pdf.dart` premium (baris filter kop, kolom Dompet transfer `A → B`, kepala emeraldDeep, selisih surplus goldSoft, rekap + bar progres, flex anti-nol); (B) `export_files.dart` (`Documents/ssr-space/`, MANAGE≤30+/WRITE klasik, non-Android ke dokumen app; ditolak → `ExportNoPermission` → fallback temp+share+pesan jujur) + `export_saved_notify.dart` (channel `ssr_export_saved` HIGH + aksi Bagikan via payload path; tap badan buka app saja) + izin diinject `apk.yml` (WRITE maxSdk29 + MANAGE + legacy flag); gate kuota PDF tetap; (C) `DuoIcon` render Coolicons via `CoolSvg.pathForCodePoint` (58 primer, tabrakan hanya entri mati, fallback legacy Phosphor; 49 situs nav otomatis ikut, nol konversi call-site) + subset repo 60 SVG (248K) + 6 ledger `cat_invest/donate/family/sport/pet/sos` disambung di `svgForCategory` (cabang lama nol berubah) + kredit CC BY di Tentang. Dep baru `permission_handler ^13.0.2` satu saja. Tanpa migration. Batas sadar: share dari notif butuh ketuk buka app dulu (Android tak izinkan sheet tanpa foreground). |
| (we-space, run `36462622027` hijau, 265 test) | **We Space 2.6.0+48** (spec + plan 2026-09-28, brainstorm + writing-plans + executing-plans, eksekusi inline 7 task): `migration_15` (kolom `space_mode`, helper `can_write_space`, pecah policy tulis wallets/tx, RPC `set_space_mode`, trigger `tx_manual_insert`, audit kick; T16–T20 **lulus lokal** via Postgres Termux) + `space_logic` murni (15/15 lokal) + `SpaceService` + 13 kunci `sp_*` + badge pencatat `TxRow` (`createdBy`) + switch mode PIN-gate + Aktivitas Space (hub + badge + search) + gate tulis jujur (`SpaceException`, `_txError`, `saveErrorStatus`). Tanpa dep/FCM. Deviasi jujur: `delete_workspace` tanpa audit (cascade menghapusnya). APK `SSR-SPACE-2.6.0-48-we-space-arm64.apk`. |
| (wizard-scan, run `36524609353` hijau) | **Wizard catat 2 langkah + scan struk 2.8.0+50** (spec+plan 2026-09-29, ML Kit on-device — Cloud Vision ditolak: bayar $1.50/1000 + butuh backend key + upload foto): `receipt_parse.dart` murni (TOTAL BELANJA prioritas, tolak KEMBALI/DPP/PPN/HARGA JUAL/PURCHASE, tanggal match-terakhir, merchant INDOMARCO→INDOMARET, item maks 8, voucher terpisah; lokal `dart --enable-asserts` 10/10 + `test/receipt_parse_test.dart`) + `receipt_scan_service.dart` (image_picker intent → tanpa izin CAMERA/apk.yml, foto dihapus) + `tx_input_sheet` wizard (`_step`, grid kategori 2 kolom ikon ledger, scan di langkah 1 → prefill langkah 2 = preview, edit langsung langkah 2, keyakinan rendah → `rcp_partial` fail-open) + 14 kunci `wiz_*`/`rcp_*`. Dep: `image_picker ^1.1.2`, `google_mlkit_text_recognition ^0.15.0`. CI merah 1x: `RecognisedScript` tak ada (API = `TextRecognitionScript`) + kurung `children` kurang satu → fix `c4476d3`. Tanpa migration. Batas sadar: APK arm64 36.4MB (+12M model Latin); nama barang singkatan kasir apa adanya; tanggal terpotong dibaca apa adanya (user koreksi di preview); dompet tetap Most-used. APK `SSR-SPACE-2.8.0-50-wizard-scan-arm64.apk`. |
| (a11y-polish, lokal belum push/CI) | **Polish a11y impeccable 2.8.0+56** (audit native 10/20): 5 IconButton ikon-saja → `tooltip` (`categories`/`recurring`/`nfc` = `tx_delete`, search clear = kunci baru `clear`, search back = `back`) + label `Semantics(tx_delete)` di tombol hapus `TxNumpad`/`PinPad` (impor `strings.dart`) + hardcode `Color(0xFF7A5E14)` di `tx_row.dart:178` → `AppColors.chipSurplusText`. Visual/behavior nol berubah. Diverifikasi: TxRow InkWell sudah ekspos role button; chart fl_chart tanpa teks = dilewati TalkBack, datanya ada di legenda/rekap teks sekitar. Tanpa migration/dep baru; bump +56 + changelog. |
| (optimize-list, lokal belum push/CI) | **Virtualisasi riwayat 2.8.0+57** (temuan P1 audit): helper baru `tx_day_slivers.dart` (flatten day-bucket → 1 `SliverList.builder`, divider pixel-identik per layar) + `sectionCardDecoration()` di `section_card.dart` (kartu digambar via `DecoratedSliver` di dompet/laporan) + `CustomScrollView` di transaksi/dompet/laporan mode baca. Path susun-ulang laporan tetap eager (UI transien). Pixel/behavior nol berubah; `groupDayBuckets` tak tersentuh. Tanpa migration/dep baru; bump +57 + changelog. |
| (distill-ikon, lokal belum push/CI) | **Distill ikon 2.8.0+58** (temuan P1 audit, revisi jujur: full 100% tak feasible — Coolicons set UI tanpa sport/pet/sos): 15 badge kategori ledger → Coolicons subset + invest/donasi/keluarga → Trending_Up/Gift/House_01; sport/pet/sos tetap ledger; Material murni terakhir (`delete_outline` NFC) → `DuoIcon(trash)`; font Phosphor-Duotone 568KB dihapus (fallback mati: 55/55 ikon terpakai resolve ke Coolicons, verifikasi script); `category_meta_test` disesuaikan. Tanpa migration/dep baru; bump +58 + changelog. |
| (ci-infra, 2.8.0+59) | **APK via rilis rolling `ci-apk`**: kuota artifact GitHub mentok (4.5GB, refresh 6–12 jam) → 4 step `upload-artifact` di `apk.yml` diganti `gh release upload ci-apk --clobber` (nama `SSR-SPACE-<ver>-<abi>.apk`) + `permissions: contents: write`; tanpa action baru (supply chain utuh). Unduh: `gh release download ci-apk -D /sdcard/Download/SSR-SPACE/`. Trade-off: arsip per-run hilang, tersisa 1 set terakhir. Tanpa migration/dep baru; bump +59 + changelog. |
| (budget-alerts, 2.8.0+60, branch `feat/budget-alerts`) | **Peringatan budget real-time** (SDD 4 task: trigger + RLS `migration_16` + banner/badge + `warn_pct` custom + review/fix; assert RLS T21–T25; tanpa dep/backfill baru). **User wajib jalankan `migration_16` manual** (setelah migration_15), kalau tidak banner tak muncul. |
| (fix-scan, 2.8.0+61, lokal belum push/CI) | **Fix scan struk Opsi A** (vonis systematic-debugging: 7 fix konversi gambar `743947a`→`3185790` gagal identik → layer salah; tersangka = R8 strip class ML Kit, bukti issues #528/#744): step `apk.yml` tulis `proguard-rules.pro` + wiring release (KTS/Groovy, idempoten, assert keras); service kembali `fromFilePath` resmi; dep `image` dilepas; `receipt_nv21_test.dart` dihapus; parser/strings/sheet nol ubah. Foto tetap dihapus `finally`, tanpa upload, `detail` truncate 220 char tanpa teks OCR. Batas sadar: ROM tanpa Play Services update bisa tetap gagal init model. |
| (fix-parser, 2.8.0+62) | **Fix parser total Indomaret, TDD** (device 2.8.0+61: OCR jalan, total null → Rp0 + `rcp_partial`; teks bersih user lolos parser lama → OCR device pasti cacat): `_isTotalLine` toleran (spasi + 0/O), prefix pra-tunai/kembali di baris gabung, intip baris-berikut murni-angka. RED lokal 4-merah (H1a/H1b/H2/H3) → GREEN 10/10 (`dart --enable-asserts`); 6 test baru + struk nyata `_t3` (25.000, jebakan postcode/NON TUNAI/DPP/PJK/HARGA JUAL); 10 test lama wajib hijau di CI. Tanpa upload/foto-dihapus tak tersentuh. |
| (ocr-debug, 2.8.0+63) | **Dialog teks OCR mentah** (device 2.8.0+62 tetap Rp0 + `txv_amount` → parser benar, teks device cacat; butuh bukti asli bukan tebakan): `lastRawOcrText` (reset tiap scan, memori saja) + dialog `SelectableText` tiap scan selesai + 3 kunci `rcp_raw_*`. Aman: tanpa upload, foto tetap dihapus, teks mentah tak masuk error report/DB/transaksi. |
| (parser-acak, 2.8.0+64) | **Parser tahan OCR-acak, TDD** (bukti mentah: TOTAL tanpa angka + 25rb nyasar ×3): prioritas TOTAL → `PURCHASE:` → modus standalone (≥2 suara, seri = null); peek H2 dipersempit (1 angka nyasar saja — temuan RED: comot TUNAI 50rb). RED 5-merah → GREEN 5/5 lokal; 5 test baru (`_t4` + purchase/modus/seri). |
| (grand-cacah, 2.8.0+66) | **Grand + anti-cacah + tanggal, TDD** (BANGOR 73.636 vs 81.000; KOPI Rp1 + 2029): grand override; grand cacat → tender e-money, tunai hanya tanpa KEMBALI; `_okAmount` ≥100 + baris cacah dilewati; tahun ≤ now+1. RED 4-merah → GREEN 8/8 + regresi lama 7/7 lokal; 8 test baru (`_t5/_t6` + grand/tunai/cacah/threshold/tanggal). |
| (aritmetika, 2.8.0+68) | **Relasi aritmetika, TDD** (Kopi 2.8.0+67 Rp0: label tanpa angka + 6 angka @1x): triple tunai-kembali → nilai tengah (1 set + label; debug: 1 triple = 2 bacaan) + jumlah-item subset (guard kode/tanggal/voucher, cap 12). RED 4-merah → GREEN 5/5 + regresi 15/15 lokal; 5 test baru. |
| (item-produk, 2.8.0+69) | **Item hanya produk, TDD** (note device sampah persis reproduksi RED): nama ≥3 huruf + harga ≥100 + `_fragKey` + `_isTotalLine` di loop item. RED 2-merah → GREEN 5/5 lokal; 3 test baru (`_t8` + note + NPWP). |
| (anti-kontak, 2.8.0+70) | **Anti-sampah kontak, TDD** (`19,900 · ihatsApp + 7818`): merchant butuh huruf + `_phoneLine` + fragKey kontak + merge fragmen + tolak caps-tengah. RED 6-merah → GREEN 8/8 lokal; 5 test baru. |
| (form-jelas, 2.8.0+65) | **Form catat jelas (audit F1–F9) + OCR semua kategori** (claim visual: CI analyze+test hijau; verifikasi device ikut user): B1 D1–D9 — label Nominal, error per-field, chips aksen, caption ketik-cepat, Langkah 1/2 + Kembali, hint tanggal, helper transfer, banner asal-struk, sub lipat; 9 kunci strings; `validateTxField` + test, `category_chips_test` widget. B2 `receipt_kind.dart` (registry pola + suggest guard-daftar, 8 test lokal 8/8) dipakai sheet saat scan. Tanpa migration/dep/upload; foto tetap dihapus. |
| (polish-fix8, 2.12.1+75, run `37899152461` hijau) | **Polish + 8 temuan, antislop-ui/layoutmobile** (tanpa bahasa visual baru): gear settings AppBar Beranda → `SettingsScreen` langsung (DuoIcon settings existing); search bawa focus (`focus` per entri + 7 GlobalKey baru, fallback key terdekat); chevron outline → onSurfaceVariant. Fix: try `_guardPdf` + snackbar jujur; `_parts` toleran (rusak → bulan berjalan); `length<10` di 3 parse tanggal; `mounted` di 6 `_load`; hapus `kSearchP2/kSearchHub` + cek mati; komen 4 tab. Test CI: guard bulan + tanggal kompak. Langsung hijau, tanpa merah. APK `SSR-SPACE-2.12.1-75-arm64.apk` (pola `-p` spesifik). Sisa audit: invite `DateTime.parse` (kolom NOT NULL) + `dashboard_service` yatim → backlog. |
| (game, 2.12.0+74, run `37893446103` hijau) | **LOOP 4 Gamifikasi, TDD** (tanpa migration/dep baru; XP deterministik dari state, bukan event log): `game_badges.dart` (8 badge, seen prefs, chip Baru sekali) + `game_challenge.dart` (3 template opt-in, evaluasi live minggu berjalan) + `game_level.dart` (XP = tx capped 200 + streak + tantangan + goal; 7 level) + `game_store.dart` + `ArcadeScreen` hub Data (level + grid badge + tantangan) + `_LevelRow` Beranda (pakai hist 12-bln existing, nol query baru). RED lokal: ekspektasi nospend salah (5 bersih = selesai) → GREEN 24/24 `dart --enable-asserts`; 3 file test CI (11 case). CI merah 1x (`int?` lolos cek `!=`, pelajaran: null-check eksplisit sebelum konstruktor). APK `SSR-SPACE-2.12.0-74-arm64.apk` (pola `-p` spesifik). |
| (goals, 2.11.0+73, run `37891373844` hijau) | **LOOP 3 Goals, TDD** (tanpa migration/dep baru; setor manual = progres prefs, bukan transaksi): `savings_goal.dart` murni (mode auto/manual, `since` akrual jujur, parse toleran, cap 20) + `goal_store.dart` (prefs JSON) + `goal_forecast.dart` murni (avg/bln → proyeksi bulan, need+extra vs deadline, overdue; avg nol = null) + `emergency_fund` (3 level dari 3x/6x belanja) + `GoalsScreen` hub Data (tambah/setor/hapus, forecast per kartu) + `_DreamCard` Beranda (status darurat + goal terdekat, 1 query 12-bln dipakai bareng insight). RED lokal: ekspektasi darurat salah (5jt < 6jt) → GREEN 26/26 `dart --enable-asserts`; 2 file test CI (9 case). CI merah 3x: import hilang + `DecoratedBox(color:)` + focus di widget salah + unused import (pelajaran: tulis layar baru jangan sekaligus, cek pola SectionCard/TextField dulu). APK `SSR-SPACE-2.11.0-73-arm64.apk` (pola `-p` spesifik). |
| (smart-nudge, 2.10.0+72, run `37878590894` hijau) | **LOOP 2 Smart Nudges, TDD** (tanpa migration/dep baru, offline-first): nudge pace maks 2 per kategori warn/danger (`paceNotes`, sort bahaya + tanggal terdekat, copy `nudge_*` casual); `weekly_insight.dart` murni (total minggu lalu vs rata-rata 4 minggu, top naik + %, saran potong 20% dibulatkan ribuan; dismiss `insight_seen_<W>_<org>`; tampil saat dibuka, bukan push) + `listRange` + `_NudgeCard`/`_InsightCard` di Beranda; `month_compare.dart` murni (delta + % per kategori, urut |delta|) + `_CompareCard` di `_summarySection` Laporan (ikut filter dompet, panah + % berdampingan, 3 teratas tebal). RED lokal: off-by-one minggu (diff 7 hari = 1 minggu, bukan 2) + ekspektasi weekKey ISO salah + float last-bit → GREEN 23/23 `dart --enable-asserts`; 2 file test CI (6 case). CI merah 2x: `_ymd` ganda + `!` tak perlu (info = fatal). 12 kunci strings + changelog. APK `SSR-SPACE-2.10.0-72-arm64.apk` (pola `-p` spesifik). |
| (daily-touch, 2.9.0+71, run `37874816407` hijau) | **LOOP 1 Daily Touch, TDD** (tanpa migration/dep baru, offline-first hitung lokal): (1) streak harian di `calm_streak.dart` (`dailyStreak` + `nextMilestone`/`isMilestone` 7/30/100, grace 1 hari: hari ini kosong + kemarin ada = streak aman; bolong tengah tetap putus); (2) `health_score.dart` murni (budget 40 / nabung target 20% = 30 / tren vs bulan lalu 20 / streak 10; tanpa budget = 70 netral; tabungan dikecualikan dari belanja); (3) `budget_pace.dart` murni (aman / waspada habis < akhir bulan + tanggal proyeksi / bahaya jebol-atau-≤7 hari; tabungan dikecualikan). Beranda: `_StreakCard` + `_HealthCard` (delta vs kemarin via prefs + dialog rincian 4 komponen) + `_PaceBanner` (ketuk buka Budget); health/pace hanya bulan berjalan, fail-open sembunyi. Budget: `_PaceLine` titik warna + kalimat per kartu. Helper: `listDates` ringan + `fetchBudgetLimits`. RED lokal 1-merah (ekspektasi waspada salah: 600rb/9 hari = 6 hari lagi = bahaya, benar) → GREEN 25/25 `dart --enable-asserts`; 3 file test CI (18 case). 17 kunci strings casual ID/EN + `close`. APK `SSR-SPACE-2.9.0-71-arm64.apk`. |
| (fix-fc2131, 2.13.7+84) | **Fix FC 2.13.1 aman** (systematic-debugging; tanpa bypass, PIN tetap jalan): (H1) MethodChannel `ssr_space/widget` + broadcast native tiap Beranda = DISABLE sementara (`today_widget.dart` prefs-only + komen alasan; `_pushTodaySnapshot` try-catch + `catchError`; `apk.yml` tanpa inject channel); (H2) izin notif startup = silent (`scheduleDaily/Weekly` param `interactive=false` default, `main.dart` tanpa dialog; `notificationsAllowed()` + guard `st_notif_denied` hanya di toggle settings `interactive:true`); heads-up `Importance.max`+`Priority.high` dikembalikan (bukan penyebab FC). Tanpa migration/dep baru; bump +84 + changelog. |
| (sprint-b1, 2.14.0+85) | **Sprint Batch 1** (bounded, approved): (1) lupa password — reset email via deep-link PIN yang sama + `consume()` terima `recovery` (flag `passwordRecovery`, reset bareng) + `SetPasswordScreen` + routing Splash/AuthScreen/MainShell; `newPasswordError` murni + `test/password_reset_test.dart` (5 case) + case recovery di `auth_link_parse_test`; (2) invite `tryParseInviteDate` + guard fail-closed + test. Tanpa migration/dep/config baru. Roadmap `docs/SPRINT_ROADMAP.md`, audit `docs/SPRINT_AUDIT.md`. |
| (sprint-b2, 2.15.0+86) | **Sprint Batch 2** (bounded, approved): (1) wizard auto-track 3 langkah (`track_wizard_screen.dart`: izin + master + mapping via `BankTrackRow`, PageView terkunci, Lewati selalu ada; entry tombol + banner dismissable di notif_settings, flag `track_wizard_done`); (2) pagination Transaksi (`listMonthPage` range + `txPageHasMore` + `test/tx_pagination_test.dart`, scroll-controller infinite scroll + footer + caption `tx_partial`/`tx_all_shown`); `listMonth` lama utuh (beranda/laporan Batch 3). 21 kunci `wz_*`/`tx_*` ID+EN. Tanpa migration/dep. |
| (sprint-b3, 2.16.0+87) | **Sprint Batch 3** (keputusan Hibrida, approved): kuota server-side — `migration_17_quotas.sql` (`org_plan` + RPC `check_quota` auto/members/workspaces + 3 trigger BEFORE INSERT → `QUOTA_EXCEEDED`; kompatibel fixture lama) + assert RLS T28 (150 auto + RPC jujur) / T29 (anggota ke-4 + NOT_MEMBER/kind + pro bebas) / T30 (workspace ke-3) — **lulus lokal** via Postgres Termux (`SUKSES`) sebelum push; klien server-dulu-lokal-fallback + `saveErrorStatus`/`iv_quota` + Billing jujur (`bl_soon`, tombol palsu + state upgrade dicabut). Pelajaran: count SELECT kena RLS baca-sendiri → assert pakai RPC `list_org_members`; var `v_plan` jangan dipakai ganda (text vs int). Tanpa dep baru. |
| (sprint-b4, 2.17.0+88) | **Sprint Batch 4** (bounded, approved): (1) Google — `google_sign_in ^6.3.0` (hindari breaking 7.x), `signInWithGoogle()` native-dulu-browser-fallback + tombol auth + listener sesi guard `_navigated`; (2) biometrik — `BiometricAuth` fail-closed + `biometricEnabled` (OFF default, test ext) + kartu settings + LockScreen auto/manual + `markUnlocked()` (+ test session); `secure_storage` ditunda jujur. CI: `USE_BIOMETRIC` + `google-services.json` kondisional. Verifikasi akhir = device (native perlu SHA-1 + provider ON). Tanpa migration. |
| (sprint-b5, 2.18.0+89) | **Sprint Batch 5** (bounded, approved): (1) angka eksak — `month_mix` RPC + `foldMonthMix` murni (+`mixRowsFromTx` fallback, `test/month_figures_test.dart` 5 case) + `monthMix()`; Beranda hero/health/pace dari fold, display halaman-1, count `figN`; Laporan rekap/banding dari fold, display infinite scroll + footer, ekspor full-load cap-2000; (2) heartbeat 3 lapis (tabel + RPC + cron guarded + `heartbeat.yml`/3 hari + touch harian main, max 1/hari). RLS T31/T32 **lulus lokal** (`SUKSES`); pelajaran: outer SELECT tanpa FROM + var ganda + RLS deny-all menutupi assert (cek superuser). Tanpa dep baru. |
| (sprint-b7, 2.19.0+93) | **Sprint Batch 7** (bounded, approved): squash 16 file 02..19 → `migration_squashed.sql` (verbatim + guard pg_cron; dump schema-only vs rantai lama **identik kecuali token sesi acak**; suite 78 asserts hijau via baseline baru; `run.sh` tanpa skip) + hapus `dashboard_service`(+test)/`requestUpgrade`/`flutter_secure_storage` (grep nol referensi). Pelajaran: `pg_dump` token `\restrict` acak tiap run — bukan perbedaan skema. Tanpa migration manual. |
| (fix-google-native, 2.18.0+90) | **Fix native Google login**: `serverClientId` (Web client ID user via secret `GOOGLE_WEB_CLIENT_ID` → dart-define, bukan hardcode) dikirim ke `GoogleSignIn` + log alasan gagal native; wiring 2 build command. |
| (sprint-b11, 2.23.0+97, run `38116277422` hijau) | **Sprint Batch 11 Smart Subscription Tracker** (bounded, approved: semua-pengeluaran + Jadikan/Abaikan): `subscription_detect.dart` murni (grup label+nominal, jeda 21–40 hari, 3x=Pasti/2x=Mungkin, transfer/masuk/rusak/nol/kosong dibuang; TDD RED gagal-file-hilang → GREEN 14/14 lokal `dart --enable-asserts` + batas 21/20 lolos/tolak, `test/subscription_detect_test.dart` 10 test) + `SubscriptionsScreen` hub Data (pindai 4 bulan via `listMonth` fail-open per bulan, total/bulan + count, chip Pasti/Mungkin/Baru(ink)/Otomatis, Jadikan tagihan prefill `RecurringBill` monthly + guard dompet/cap-30, Abaikan prefs `subscription_ignored` cap-100 + tampil/sembunyi) + 18 kunci `sub_*` + tile hub ikon calendar (tanpa search-entry, konsisten bills/goals). CI merah 1x (`dangling_library_doc_comments` kepala `///` → `//`). Tanpa migration/dep. APK `SSR-SPACE-2.23.0-97-arm64.apk`. |
| (sprint-b12, 2.24.0+98, run `38117944361` hijau) | **Sprint Batch 12 Bill Splitter** (bounded, approved: prefs-lokal + lunas=status): `bill_split.dart` murni (`equalShares` sisa-ke-pertama, `validateCustomShares` empty/nonPositive/mismatch, `debtsOf` lewati payer+lunas, `settledCount`/`isFullySettled`, `shortMemberLabel` + `meSuffix` i18n; TDD RED gagal-file-hilang → GREEN 24/24 lokal, `test/bill_split_test.dart` 11 test) + `BillSplitsScreen` hub Data (tile ikon transfer; wizard 3 langkah: tx `out` via `list()` + judul fallback, peserta centang + payer dropdown default Saya, Rata/Custom + pratinjau; detail "{a} berutang {m} ke {b}" + lunas/batalkan + hapus PIN-tanpa; store prefs cap-30, judul-kosong pre-save review) + 24 kunci `bs_*`. CI merah 1x (`ssrSegmentedStyle` di `tx_type_selector` bukan `app_theme`). Tanpa migration/dep. APK `SSR-SPACE-2.24.0-98-arm64.apk`. |
| (sprint-b13r, 2.25.0+99, run `38124510760` hijau) | **Sprint Batch 13 Revisi Utang-Piutang** (target-nabung STOP user — sudah ada di GoalsScreen, revert bersih; bounded, approved prefs-lokal): `debt_track.dart` murni (`DebtRecord` kind utang/piutang + `DebtPayment` riwayat, `remaining`/`isSettled`, `applyPayment` cap, `validatePayment` nonPositive/over, `debtTotals`; TDD RED gagal-file-hilang → GREEN 22/22 lokal, `test/debt_track_test.dart` 10 test) + `DebtsScreen` hub Data (total sisa dua jenis, form + date-picker, detail + Bayar default-sisa + riwayat + hapus; prefs `debts` cap-50) + 25 kunci `db_*` (pelajaran: cek tulisan aneh sebelum commit — `db_pay_hint` sempat `Nominal训练≤`). CI: analyze+test hijau, split-APK exit-143 (SIGTERM runner, bukan kode) → rerun hijau. Tanpa migration/dep. APK `SSR-SPACE-2.25.0-99-arm64.apk`. |
| (sprint-b14, 2.26.0+100, run `38126792655` hijau) | **Sprint Batch 14 Export Excel** (bounded, approved 1-sheet+filter): dep `excel_plus ^2.23.0` (MIT pure-Dart, review docs: autoFilter+freeze+rename/`[]`/save/rowsAsMaps terkonfirmasi, tanpa tebak API) + `report_xlsx.dart` (sheet Transaksi, header = CSV, nominal angka Int/Double, autoFilter A1:Gn, freeze 1 baris) + `_exportXlsx` + tombol XLSX `_MonthlySummary` (reuse `_saveAndNotify`, gratis spt CSV) + `r_share_xlsx` + `test/report_xlsx_test.dart` (4 test). TDD RED gagal-file-hilang (probe mentok resolusi dep lokal — wajar, tanpa pub get); GREEN via CI langsung tanpa merah. Tanpa migration. APK `SSR-SPACE-2.26.0-100-arm64.apk` (40M). |
| (sprint-b15, 2.27.0+101, run `38128457828` hijau) | **Sprint Batch 15 Widget Home** (bounded, approved instan-via-channel): snapshot +text2 (kompatibel), `refreshBudgetWidgetSnapshot` query-sendiri + channel refresh hanya-jalur-simpan (timeout 2 dtk, fail-silent; FC 2.13.1 tak terisolasi — dual-disable — jadi eksposur dipangkas dari tiap-load ke tiap-simpan) + Beranda inline `_snapBudgetLeft` + inject (line2+GONE, periodik 30 mnt, channel 2-template + assert). Test: text2 round-trip + `widgetBudgetLeft` + CI (YAML + 16 blok python dicek lokal). Tanpa dep/migration. APK `SSR-SPACE-2.27.0-101-arm64.apk`. Sisa: verifikasi gambar + pantau `client_errors` di device. |
| (sprint-b16, 2.28.0+102, run `38130492750` hijau) | **Sprint Batch 16 Dashboard** (architectural: tanya→pendekatan A→4 seksi→spec→plan→native; putusan: 4 tab tetap): `dashboard_cards.dart` murni + `test/dashboard_cards_test.dart` (TDD RED file-hilang → GREEN 18/18; ruling serialize→stringList) + seksi bawah hero (hero fixed, header Susun/Selesai, dispatcher + panah/mata) + budget traffic-light Top-3 (warnPct, bar, CTA, sembunyi bulan-lampau) + grid 8 deep-link + utang ringkas prefs + 9 kunci `dash_*`. CI langsung hijau. Tanpa migration/dep. APK `SSR-SPACE-2.28.0-102-arm64.apk`. Minor deferred: tooltip panah generik. |
| (sprint-b17, 2.29.0+103, run `38131845528` hijau) | **Sprint Batch 17 Cash-Flow Forecast** (bounded, approved seksi Laporan): `cashflow_forecast.dart` murni (run-rate 30d + tagihan di tanggal nextDue + skenario waspada jujur; TDD RED gagal-file → GREEN 10/10 lokal, 6 test) + `_ForecastCard` (LineChart + titik merah + garis nol + akhir-bulan + banner minus, mask/scheme-aware) + load fail-open 3 sumber + 4 kunci `cf_*`. Langsung hijau. Tanpa migration/dep. APK `SSR-SPACE-2.29.0-103-arm64.apk` (40M). |
| (fix-xlsx, 2.29.0+104, run `38133668958` hijau) | **Fix Excel rapih** (SS Excel bukti 5 cacat; vonis per item, bukan tebak): lebar isi (`xlsxFitWidth` murni, TDD 5/5 lokal) + tanggal sel-date full + nominal `#,#` + header bold/teal/putih + indent + judul 22px. CI merah 2x (named-only + sintaks test) → hijau. APK `SSR-SPACE-2.29.0-104-arm64.apk`. Verifikasi kerapian akhir = SS device user. Batch 18 (voice) ditunda user, file-nya tetap uncommitted di tree. |
| (sprint-b18, 2.30.0+105, run `38135041795` hijau) | **Sprint Batch 18 Voice Input** (bounded, approved; unimpaired oleh jeda fix-xlsx — file tak tersentuh): mic ketik-cepat → STT id-ID → `normalizeSpoken` → prefill existing → simpan manual. TDD normalizer 5/5 lokal. CI merah 2x (API 7.5: deprecated params → `SpeechListenOptions` + `listenOptions`, vonis docs). Tanpa migration. APK `SSR-SPACE-2.30.0-105-arm64.apk` (40M). Verifikasi mic + hasil di device (butuh internet). |
| (fix-voice-silent, 2.30.0+106, run `38136908634` hijau) | **Fix mic diam** (laporan: izin→mendengarkan→bicara→tap→nol respon; systematic-debugging tanpa logcat device): vonis lapis — (d) `listen()` abaikan bool + tanpa `onError` = error recognizer mati sunyi (hipotesis utama, jelaskan 100% gejala); (a) init OK via bukti alur; (b) manifest OK via bukti dialog + tambah assert; (c) locale fallback ada; verifikasi docs: return `listen()` mentah dynamic (jangan di-cast) + `isListening`/`hasPermission`/`errorMsg` stabil → fix: bool jujur + onError→`voiceErrorKey` murni (8/8 lokal) + status selesai-kosong jujur + silang-cek izin. Tanpa migration. APK `SSR-SPACE-2.30.0-106-arm64.apk` (40.200.415 utuh via curl-resume). Verifikasi suara final = device. |
| (fix-voice-107, 2.30.0+107, run `38140252206` hijau) | **Fix mic lanjut** (SS "Gagal mulai mic" = start gagal; riset user 5 poin): default-dulu-retry-id (`voiceLocaleAttempts`, TDD) + guard offline `vc_offline` + docs: `androidIntentLookup` next-step bila tetap gagal. Tanpa migration. APK `SSR-SPACE-2.30.0-107-arm64.apk` (40.200.463 utuh). |
| (sprint-b19, 2.31.0+108, run `38146109305` hijau + voice `38148266464` hijau) | **Sprint Batch 19 (5 fix)**: Fix1 provider anti-FC (guard+Throwable); Fix2 template Excel SSR SPACE (judul merge, TOTAL, border, zebra, Dari/Ke); Fix3 = investigasi (tak ada updater flow — butuh logcat); Fix4 notif ketuk buka file (open_filex + fallback share); Fix5 scan laser + layout struk (dot-leader, dashed, warning) + `splitReceiptItem`. Perjalanan CI: braket Stack (biseksi vs baseline hijau), const Offset, WrapText, spannedItems, dot-infinity, label TOTAL. Voice root-cause: init-sekali + debugLogging + diagnosa locale. APK `SSR-SPACE-2.31.0-108-arm64.apk` (40.332.343 utuh). |
| (fix-ocr-mic19, 2.31.0+108, run `38152083477` hijau) | **Fix OCR Kopi + mic fallback**: RED reproduksi SS persis (PT 19900 + DKI 25000 jadi item); GREEN: zona pra-total berangka + `^(pt|cv|ud)`; regresi t8/t9 sempat 3-merah (TOTAL telanjang ikut batas) → aturan disempurnakan (berangka atau TOTAL:+angka) → lokal 8/8 + CI hijau. Mic: fallback androidIntentLookup saat start gagal (hipotesis tertulis). Cookie hilang butuh teks OCR mentah (minta user). Pelajaran: banding vs baseline hijau dulu sebelum forensik manual (kasus braket Stack). APK final 40.332.383 utuh. |
| (sprint-b22, 2.32.0+109, run `38155384591` hijau) | **Sprint Batch 22 Daily Allowance** (bounded, approved): `allowance.dart` murni + kartu dashboard ke-4 (dot YNAB + Rp/hari + sisa hari; definisi sisa = pace; sembunyi tanpa budget/luar bulan) + registry append-missing (probe lokal tangkap ekspektasi salah sebelum CI). CI merah 1x (info interpolasi) → hijau. Tanpa migration/dep. APK `SSR-SPACE-2.32.0-109-arm64.apk` (40.332.467; unduh malam flaky — resume korup saat server abaikan Range + file sempat hilang misterius → pola loop temp-file + cocok byte). |
| (sprint-b23, 2.33.0+110, run `38167132985` hijau) | **Sprint Batch 23 Net Worth** (bounded, approved piutang=aset): `networth.dart` murni + kartu ke-5 + `NetWorthScreen` (breakdown + tren walk-back estimasi + footnote) + 9 kunci `nw_*`. CI merah 3x (loadDebts import, const chart, case ganda) → hijau. Tanpa migration/dep. APK `SSR-SPACE-2.33.0-110-arm64.apk` (40.332.551 utuh). |
| (sprint-b24, 2.34.0+111, run `38169914332` hijau) | **Sprint Batch 24 Ringkasan Anggota** (bounded, approved; overlap audit: sharing/invite/peran/saldo/chip SUDAH ada, tanpa duplikasi): `family_summary.dart` murni + `FamilyScreen` (total + baris anggota + kick + invite) + ikon members + search + 6 kunci `fam_*`. TDD 6/6 lokal, langsung hijau. Tanpa migration/dep. APK `SSR-SPACE-2.34.0-111-arm64.apk` (40.332.611). |
| (batch-25, 2.35.0+112, run `38176247150` hijau) | **Batch 25 FINAL**: mic diagnostik (`vc_error_detail` + TDD format) — catatan: run fallback 38151517844 merah (3 fail, nama test tak sempat diagnosis) lalu fix zona 2c12a06 (lokal 8/8 incl. t8/t9) hijau; pelajaran: pantau tiap run sebelum pivot; polish ellipsis 4 tile; audit crash bersih. Tanpa migration/dep. APK `SSR-SPACE-2.35.0-112-arm64.apk` (40.332.715). Device: kode mic + mentah OCR. |
| (sprint-b26, 2.36.0+113, run `38185407438` hijau) | **Sprint Batch 26 Smart Insights revisi** (audit dulu: insight/budget-alert/transfer/PDF sudah ada — bangun delta saja): anomali + hari boros + tips menempel `weekly_insight` (aturan 3x+50rb, cap 3; kartu + 4 kunci `ins_*`; caller nol berubah). TDD 7/7 lokal, langsung hijau. Tanpa migration/dep. APK `SSR-SPACE-2.36.0-113-arm64.apk` (40.332.775). Next terpisah: reminder utang (butuh `DebtRecord.deadline` + jadwal). |
| (sprint-b27, 2.37.0+114, run `38188573742` hijau) | **Sprint Batch 27 Pengingat Jatuh Tempo** (bounded, approved H-3/H-1 jam 09:00): `dueDate?` + `due_reminder` murni (TDD 11/11 lokal) + `due_notify` (channel, ID stabil, hook main+mutasi) + `debt_store` pindah IO + upcoming 2 layar + editor deadline + 12 kunci `due_*`. CI merah 2x (API v22 named-only, vonis log) → hijau. Tanpa migration/dep. APK `SSR-SPACE-2.37.0-114-arm64.apk` (40.332.879 utuh). Pelajaran: baca pesan error sampai nama param (bukan cuma baris). |
| (batch-28, 2.38.0+115, run `38194861502` hijau) | **BATCH 28 Pencarian & Filter Transaksi** (bounded, approved client-side + caption jujur): `tx_filter.dart` murni + favorit prefs cap-10 + search/sheet/caption/strip + 21 kunci `txf_*`. TDD 12/12 lokal, langsung hijau. Tanpa migration/dep. APK `SSR-SPACE-2.38.0-115-arm64.apk` (40.464.131). Pelajaran: docs AGENTS/AUDIT batch ini tertinggal (dicatat susulan di commit batch 29). |
| (sprint-b29, 2.39.0+116, run `38197036249` hijau) | **Sprint Batch 29 Tantangan 30 Hari** (bounded, approved target-harian + milestone hari-hemat): `save30.dart` murni + store + notify (channel sendiri, harian 20:00) + `Save30Screen` + tile hub + link Arcade + badge ke-9 + wins→XP + 22 kunci. TDD 14/14 lokal. Tanpa migration/dep. APK `SSR-SPACE-2.39.0-116-arm64.apk`. |
| (batch-30, 2.40.0+117, run `38198459897` hijau) | **BATCH 30 FINAL Polish Rilis** (bounded, approved tanpa ikon/splash): parity ID/EN permanen (`stringTable` + test) + baca-ulang save30 (param mati, copy empty riwayat) + changelog 2.40. Ikon/splash bawaan ditunda jujur (butuh aset + device). Tanpa migration/dep. APK `SSR-SPACE-2.40.0-117-arm64.apk`. |
| (batch-31, 2.41.0+118, run `38210380350` hijau) | **BATCH 31 Major** (spec+plan, approved A-D): logo brand monogram + struk super detail + voice native rebuild + konsistensi empty art. 4 commit hijau berurutan. Pelajaran: vonis regex $ keliru (asal benar, keyword kurang); queries manifest = vonis root-cause voice lama. Tanpa migration. |
| (firebase-ai, 2.48.0+126, run `38349661916` hijau) | **Firebase AI Parser** (spec+plan, approved): ganti Zen HTTP (kunci manual) → Firebase AI Logic (firebase_ai 4.0.0/auth 6.6.0/core 4.14.0, model `gemini-3.5-flash` — 2.0-flash mati 2026-06-01; -http/-secure_storage) + plugin gradle 4.5.0 via CI + link Google→Firebase fail-open + settings kartu status + 2 kunci `ai_*`. CI merah 1x (ambiguous_import User/OAuthProvider firebase vs gotrue → hide) → hijau. TDD lokal 10/10 + review subagent (0 Critical, 1 fix denied-message). Tanpa migration. APK `SSR-SPACE-2.48.0-126-arm64.apk` (41.453.625). Prasyarat owner: Firebase console + secret google-services.json. Follow-up: App Check enforcement 2026-11-02. |
| (redesign-1, 2.61.0+164, run `38557239440` hijau) | **REDESIGN Batch 1 Design System Foundation** (approved owner 2026-10-14): `lib/theme/glass.dart` (GlassCard/GlassPanel/GlassChip, BackdropFilter blur) + `lib/theme/tokens.dart` (GlassSpace/GlassRadius/GlassDuration/GlassElevation/GlassColors) + `lib/widgets/premium/` (premium_card, premium_button dgn scale anim, premium_section_header). Dark Noir (0xFF000000) cukup gelap utk efek kaca. Tanpa ubah logika bisnis. APK `SSR-SPACE-2.61.0-164-arm64.apk`. |
- **2.61.0+166** (2026-10-14, Batch 3 Transaksi Redesign): TxRow dibungkus GlassCard (margin + radius md), DayHeader premium (judul bold + GlassChip count badge), txDaySliverList pakai spacing antar-kartu (divider hanya untuk mode klasik), search bar glassmorphism (borderless input dalam GlassCard pill). Swipe hapus/edit tetap jalan.
- **2.61.0+167** (2026-10-14, Batch 4 Budget & Laporan Redesign): Budget — _BudgetCard & _SavingCard jadi GlassCard, progress bar LinearProgressIndicator diganti bar gradient kaca custom (track putih 8% + fill gradient status + glow). Laporan — _MonthFlowChart/_YearFlowCard/_NetCard/_statCard/_TransferHints/_CategoryRecap/_TxListCard jadi GlassCard, _InsightCard jadi GlassPanel (hero treatment), sliver daftar lazy pakai glassSliverDecoration() baru di glass.dart (tanpa blur). Import section_card dihapus dari kedua file. Tanpa ubah logika bisnis.
- **2.61.0+168** (2026-10-14, Batch 5 Pengaturan Redesign): Pengaturan — 20 kartu `LabeledSectionCard` → `GlassLabeledCard` baru (API 1:1, body di atas `GlassCard`), 5 caption grup iOS → `PremiumSectionHeader`, seksi Tentang jadi hero `GlassPanel` (tagline brand + versi). Notifikasi pelacakan — 4 `SectionCard` → `GlassCard`. Tanpa ubah logika bisnis.
- **2.61.0+169** (2026-10-14, Batch 6 FINAL Input Flows Redesign): `lib/widgets/premium/glass_sheet.dart` baru (GlassSheetScaffold: ClipRRect top-28 + BackdropFilter blur 24 + gradient kaca; showGlassDialog pengganti AlertDialog). Sheet input transaksi / pilih mode / detail / hasil struk jadi kaca (backgroundColor transparent). Dialog scan/vision/OCR mentah/PIN/catatan jadi GlassCard. PrimaryButton & FilledButton di input flows → PremiumButton (tambah param `loading` dgn spinner). `inputDecorationTheme` dark jadi kaca (fill putih 6% + border putih 12%, radius 16); `bottomSheetTheme` global (tint kaca + top-28) utk semua sheet lain. AppInfo.version disamakan 2.61.0+169 (sempat tertinggal di 2.59.0+162). Tanpa ubah logika bisnis/validasi.

- **2.61.0+170** (2026-10-14, Batch 7 Fix Performa + Layout Modern): hapus SEMUA `BackdropFilter` blur real-time (GlassCard di `theme/glass.dart`, GlassSheetScaffold di `glass_sheet.dart`, AppBar Beranda) — efek kaca kini gradient statis 3-stop tanpa cost GPU; import `dart:ui` dihapus dari glass.dart & glass_sheet.dart (di Beranda dipertahankan utk `FontFeature`). Beranda: seksi "Aksi Cepat" grid 2x2 (Catat / Scan Struk / Laporan / Budget, kartu kaca + ikon; tombol Catat+Budget+Laporan lama diganti) + Pemasukan & Pengeluaran jadi 2 kartu kaca sejajar di hero. Kunci i18n baru `qa_title`. Tanpa ubah logika bisnis.

- **2.62.0+176** (2026-10-15, Diagnostik FC): SsrApp Application kustom + UncaughtExceptionHandler -> /sdcard/ssr_crash.log. INSIDEN: SsrApp.java tidak masuk dex (manifest manggil class yang tidak ada) -> FC pas launch. Penyebab belum ketemu.
- **2.62.1+177** (2026-10-15, Hotfix): revert SsrApp dari manifest. User konfirmasi app bisa dibuka normal. PELAJARAN: tiap ada perubahan native, verifikasi class-nya beneran ada di dex APK sebelum rilis.
- **2.63.0+178** (2026-10-15, Opsi A - Bundle CLI): OpenCode Zen free tier diblokir (403 FreeTierError sejak Sep 2026). Solusi: bundle binary opencode 1.18.9 (171MB, NDK Android-native) sebagai native lib di APK. `ai_cli_client.dart` baru: `aiChatViaCli()` via `Process.run`, parse JSONL. CI merah 2x (duplikat android:name di manifest; unused import) -> hijau.
- **2.63.1+179** (2026-10-15): fix konflik MainActivity.kt (dua step nulis import & method duplikat). Ganti MethodChannel jadi baca `/proc/self/maps` (cari libflutter.so) untuk nemu native lib dir - tanpa ubah native code.
- **2.63.2+180** (2026-10-15): fix binary ke-corrupt jadi 12KB pas di-package (Gradle strip). Tambah `packagingOptions.doNotStrip` di build.gradle.
- **2.63.3+181** (2026-10-15): fix heredoc PYEOF tidak ketutup di workflow (bash syntax error). Ganti dengan `python3 -c`.
- **2.63.4+182** (2026-10-15): fix Python IndentationError (leading spaces di python3 -c multi-line). Jadi satu baris.
- **2.63.5+183** (2026-10-15): handle `build.gradle.kts` (Kotlin DSL, bukan Groovy). `flutter create` terbaru generate .kts.
- **2.63.6+184** (2026-10-15): regex match `buildTypes` (format indentasi beda di file generated).
- **2.63.7+185** (2026-10-15): rewrite step doNotStrip clean; fix Kotlin syntax `doNotStrip.add()` (bukan `+=`).
- **2.63.8+186** (2026-10-15, CI HIJAU): fix Kotlin wajib double-quote (single-quote = Char literal). APK 210MB dengan binary 170MB ter-bundle utuh (verifikasi via unzip -l). Siap test.
- **2.64.0+187** (2026-10-15): Settings > Tes AI diganti dari `zenChatRaw` (jalur lama) ke `aiChatViaCli`.
- **2.64.1+188** (2026-10-15): tambah debug error detail di Mang AI chat (`_friendly` tampilkan `[Debug: ...]`) untuk diagnosa kenapa CLI gagal.
- **2.64.2+189** (2026-10-15): sync AppInfo.version dengan pubspec (aturan §7 AGENTS.md).
- **2.65.0+190** (2026-10-15): fix native lib dir tidak ketemu - fallback berlapis (proc/maps + scan /data/app + path umum).
- **2.66.0+192** (2026-10-15): getNativeLibDir via MethodChannel ssr_space/widget (3 strategi Dart gagal - Android blokir akses path).

## Root Cause: SsrApp.java tidak masuk dex (2.62.0+176)

**Penyebab**: Workflow menulis SsrApp.java ke  (parent dir MainActivity).
MainActivity adalah Kotlin file (.kt) di .
SsrApp.java (Java) ikut ditulis ke folder .

**Masalah**: Gradle Kotlin plugin secara default HANYA compile:
- Kotlin files dari 
- Java files dari 

Java file di folder kotlin/ TIDAK di-compile -> class tidak masuk dex.
Manifest manggil  yang tidak ada -> FC pas launch.

**Fix yang benar** (jika SsrApp mau dipakai lagi):
- Tulis SsrApp.java ke  (bukan kotlin/), ATAU
- Tulis SsrApp.kt (Kotlin) bukan .java, ATAU  
- Konfigurasi sourceSets di build.gradle untuk include Java di kotlin dir.

**Status**: Sudah di-hotfix via 2.62.1+177 (revert dari manifest). Tidak dipakai lagi.
- **2.67.0+193** (2026-10-15): HAPUS native binary - ai_cli_client.dart pakai HTTP via MethodChannel ke Kotlin ZenProvider (key dari EncryptedSharedPreferences).
- **2.68.0+199** (2026-10-15): LocalOpenCodeProvider di Mang AI (Zen/lokal + baseUrl + password; sesi baru per request; parser text-only + token log; TDD kotlinc 56/56; run 38721435070 hijau).
- **2.68.0+211** (2026-10-15): Fix 3 bug laporan user.
  - Bug A: kartu konfirmasi chat tidak muncul. Root cause: wallet_tidak_cocok ("QRIS BCA" = metode bayar, bukan nama dompet) → action dibuang diam-diam. Fix: reason codes debug-only, system prompt diperkuat, kartu fallback dengan dropdown dompet/kategori.
  - Bug B: parser OCR - tanggal nama-bulan ID/EN (dd Mmm yyyy), baris non-item (subtotal/pajak/pembayaran) tidak jadi item, "Grand Total: 0" fallback ke baris pembayaran, pembulatan tidak pernah jadi total, flag inconsistent/suspicious. Struk 1: total 81000, tanggal 2026-06-21, item burger+nugget.
  - Bug C: sheet/dialog opak (glass_sheet solid surface), ikon Masuk/Keluar Icon→DuoIcon (font PhosphorDuotone hilang sejak 2.8.0+58), ikon kategori diperbaiki.
- **2.69.0+215** (2026-10-15): 4 item laporan user.
  - Memori AI: system prompt lokal tambah instruksi blok ingat → fakta user tersimpan & tampil di dialog Memori AI.
  - Chat: tombol Simpan di kartu konfirmasi + menu hapus/mulai session baru di AppBar.
  - Mode Catat: sheet Langkah 2 bisa scroll penuh sampai tombol Simpan (ConstrainedBox maxHeight 92%).
  - Vision: prompt minta SEMUA item produk lengkap (nama/qty/harga), hasil tampil replika struk. Bounding box tidak feasible (LLM teks, koordinat halusinasi).
- **2.70.0+217** (2026-10-16): 5 lampiran user.
  - Timeout vision 120 dtk khusus scan (struk 43 item > 30 dtk); chat tetap 30 dtk.
  - Tombol OCR vs AI Vision bersampingan; mode strict tanpa fallback diam-diam.
  - Memori.md dalam app: blok ringkas percakapan penting (FIFO 30).
  - Session chat persisten sampai user hapus via menu titik 3.
  - Edit memori via UI (ubah/hapus per item).
  - AI akses baca data penuh (dompet, budget, target, utang) untuk konteks.
  - Beranda: ikon robot AI, tombol Mang AI sejajar Catat, greeting random sesuai waktu.
- **2.71.0+220** (2026-10-16): Batch fix FC + insight — insight laporan pakai parseChatReply (cache lama kompatibel); rangkai ulang FlutterError/dispatcher/zone handler catat DIAG lalu teruskan ke ErrorReporter (upload tak berubah); marker DIAG beranda/notif/widget; onUpdate TodayWidgetProvider dibungkus try-catch Throwable penuh (inject apk.yml).
- **2.71.0+221** (2026-10-16): TAHAP 1 restyle — token `dribbble_tokens.dart` (bg #EAF0F8, biru #5B9BF5, navy 3 tingkat, oranye badge, gradient navy, radius 20/24, PlusJakartaSans tabular; ungu/indigo dilarang) + format Rupiah BI "Rp 1.250.000" via currency.format/rp/_rp (pemanggil nol ubah; 6 test ikut format baru). Tanpa ubah tampilan layar.
- **2.72.0+229** (2026-10-16): TAHAP 3 restyle — 8 komponen baru di `lib/widgets/restyle/` (BalanceCard, TransactionItem, DonutChart+legenda via fl_chart, BudgetProgressBar, MemberAvatarRow, RoleBadge oranye pending, WorkspaceSwitcher, SwipeToConfirmButton). Presentasional, belum di-wire ke layar (perilaku nol berubah); dialog hapus lama tetap.
- **2.72.0+230** (2026-10-16): TAHAP 4a — hero pakai komponen `BalanceCard` (footer: status+Masuk/Keluar+progres); wadah TxRow jadi `DribCard` putih. TxRow TIDAK diganti TransactionItem (TxRow kaya chips/catatan/handler; ganti = hilangkan behavior). Pelajaran: replace metode via skrip WAJIB sertakan kurung tutup class + cek balance sebelum commit.
- **2.72.0+231** (2026-10-16): TAHAP 4b — Budget pakai komponen baru (BudgetProgressBar ganti FractionallySizedBox; cincin tabungan via DonutChart compact + param compact baru; kartu GlassCard→DribCard; bg biru muda). StatusChip over-budget dipertahankan (semantik bahaya ≠ badge peran). fl_chart import layar dibuang (komponen yang pakai).
- **2.72.0+233** (2026-10-16): TAHAP 4c — form catat pakai token baru (_CatCell ikon kotak pastel; _AmountDisplay kartu gradient navy teks putih; simpan via gradient biru PremiumButton). Validasi/handler nol berubah. Nyaris hapus import app_theme (SsrSpace dipakai 40x) — batal tepat waktu.
- **2.72.0+234** (2026-10-16): TAHAP 4d — Anggota pakai MemberAvatarRow header + RoleBadge + DribCard (totals/kick utuh); Workspace pakai WorkspaceSwitcher (+slot onManage baru, centang workspace aktif via activeId) — _OrgRow/_OrgAvatar dihapus. Nyaris hapus import state_views (dipakai EmptyView) — batal tepat waktu.
- **2.72.0+235** (2026-10-16): TAHAP 4e — riwayat Transaksi pakai TransactionItem (+flag neutral navy utk transfer; ketuk=ubah); hapus pindah ke SwipeToConfirmButton di sheet ubah (_confirmDelete dialog dibuang); detail sheet kartu putih + tombol biru. TxRow widget tetap (laporan/dompet/beranda pakai).
- **2.72.0+236** (2026-10-16): TAHAP 4f — Laporan pakai DonutChart (iris biru/navy/oranye + legenda komponen; _DonutDial/_DonutCenter/_FlowLegend dihapus; import fl_chart layar dibuang) + insight/stat/net kartu putih + tombol unduh PremiumButton biru. Nilai nominal/legenda tetap via amt; TxRow list & seksi lain tak disentuh.
- **2.72.0+238** (2026-10-16): TAHAP 6 Dompet — kartu DribCard + bg + tombol simpan PremiumButton biru; komposisi via DonutChart compact (biru/navy/oranye); saldo WalletRow/detail navy tabular; TxRow dompet tak diganti (behavior penuh); strip tabungan emas dipertahankan.
- **2.72.0+240** (2026-10-16): TAHAP 7 Laporan full — 4 kartu sisa (hints/rekap/riwayat/grafik) jadi DribCard; batang masuk/keluar biru/navy; import glass dibuang. TxRow list laporan dipertahankan (konsisten beranda/dompet).
- **2.72.0+242** (2026-10-16): TAHAP 8 Profil — hero gradient navy (avatar oranye, chip plan putih; isPro dibuang) + bg + 9 seksi DribCard via helper _SectionLabel + ikon NavTile pastel biru (ikut sheet mode input). Nol dead tap (semua handler sama). Badge oranye tak dipakai (hub tak punya status pending).
- **2.72.0+244** (2026-10-16): TAHAP 9 Auth+intro — auth kartu putih + field gradient navy teks putih + tombol biru; FeatureIntroScreen 4 slide (donut/budget/chat/swipe demo, Lewati/Lanjut, flag intro_v1 sekali) di-wire splash sesudah consent sebelum cek workspace; 15 kunci fi_* ID+EN. Langkah "buat dompet" pakai jalur existing (layar Dompet), tanpa gate paksa baru.
- **2.72.0+247** (2026-10-16): TAHAP 5 Cleanup — audit kontras terukur (putih/biru 2.82 & putih/oranye 2.02 GAGAL AA): teks tombol biru + badge pending + avatar biru/oranye jadi navy (5.05–7.05 ✓); PremiumButton tambah param foreground (default putih, perilaku lama utuh). Glass/SectionCard lama TIDAK dihapus (masih dipakai 7+ layar di luar scope restyle — hapus = rusak).
- **2.72.0+249** (2026-10-16): TAHAP 10 Pengaturan navy — GlassLabeledCard (khusus layar ini) jadi navy + wrapper tema teks putih (14.22:1); 7 SwitchListTile activeColor biru; hero versi gradient navy; segmented/textfield/dropdown ikut tema putih.
- **2.73.0+251** (2026-10-16): Fase 1 Entitlement+VIP (SDD 9 task + T8/T9, branch `feat/entitlement-vip`, menunggu merge). Server: `migration_20` (user_entitlements/vip_codes/ai_usage + retention 90d, org_plan expiry+VIP-owner, RPC plan_status/redeem_vip_code/record_ai_usage, check_quota wallets/budgets/ai, trigger wallet-7/budget-7-UPSERT-safe; 2 query `o.plan` lama → org_plan) + RLS T34+ (redeem happy/normalisasi/invalid/exhausted/idempoten/expiry/VIP-owner/wallet/budget/AI-30/client-deny; 101 ok). Klien: limit 7/7/30/3/5/5, planStatus fallback-stale, Billing masa-Pro + redeem VIP, ai_quota 5 situs (chat/receipt/quick/insight/settings-tes; ML Kit bebas), QuotaExceededException + requirePro 5 call-site, restore quotaBlocked jujur. Fix: trigger-revoke tanpa-grant, unique guard idempoten, NULL-kind fail-closed, expired-renewal, 23505→existing, dead-stub gate dibuang. CI merah 1x (prefer_null_aware + mounted debts) → hijau penuh. **User wajib jalankan `supabase/migration_20_entitlement.sql` manual (idempotent, sekali).** Tanpa Midtrans (PAUSED).
- **2.74.0+252** (2026-10-17): Fase 2 Widget+Quick-Entry (SDD 5 task, branch `feat/widget-quickentry`). Klien saja: quick-link parse/antre/gate murni + test; snapshot budget (sisa+lampu) & saldo (total+meta) via service existing; deep-link dingin/hangat + antre-PIN + anti-ganda; share-intake (pertama saja + jujur multi + hangus-bila-hilang); native 2 provider + tombol + QS + shortcut + filter skema/share + assert keras; dep receive_sharing_intent 1.8.1 + patch CI JVM17 (1.9.0 butuh SDK 37). Fix waves: warm-lock, anti-drop, sheet-race, teardown, fan-out Beranda, mounted 12x. CI merah 4x → hijau penuh. Tanpa migration. iOS share-extension non-goal (manual owner).
- **2.75.0+254** (2026-10-17): Fix wave final review Fase 3 (branch `feat/gamification-server`). Klien saja, tanpa migration/dep: (1) `fallbackXp` bersama di `game_badges.dart` (semantik server `least(tx,200)*10+streak*5+badgeServer*50`; badge lokal berhenti menyumbang XP) dipakai Beranda+Arcade, server `xp`/`level` otoritatif saat ada, `calcXp` dibuang; (2) `AchievementSync` — notif hanya id belum-seen (prefs `game_seen_badges`) + ack SEMUA id, serial + set sesi (cegah ledakan first-run & dobel Beranda+Arcade); (3) paritas `clean30` klien via `topOf(b.category)`; (4) buang dead field `stale`/`streakBest`; (5) id notif stabil per badge (indeks `allBadges`); (6) tes parser `parseBadgeSet`/`parseNewBadgeList` + `AchievementSync` (test seam). Spec §3/§4/§5/§8 dikoreksi.
- **2.75.0+253** (2026-10-17): Fase 3 Gamifikasi Server (SDD 6 task, branch `feat/gamification-server`, commits `8e4397e` `ac18a89` `09c5bcc` `7871561` `7b33d34` `3608c2f`). Server: `migration_21` (indeks `transactions(created_by,date)` + tabel RPC-only `user_achievements` (unlocked_at/notified_at) + RPC `gamification_status` hitung read-time streak global (grace 1 hari, best run)/txCount/saved/clean30 org-scoped + catat-saat-unlock idempoten, `ack_achievements` dedupe notif; revoke public/anon, grant authenticated) + RLS T35+ (anon deny, non-member, streak, unlock idempoten, ack, isolasi antar-user, client-deny; lulus lokal+CI). Klien: `game_badges` pecah 8 server (`streak3/7/14/30/100`,`tx100`,`save1m`,`clean30`) + 3 lokal (`goal1/emsafe/save30`), `unlockServerBadges`/`localUnlockedBadges`; `calm_streak` milestone 3/7/14/30/100; `gamification_service` (server-dulu, return null → fallback lokal jujur, `syncAchievements` ack-segera cegah dobel) + `achievement_notify` (channel "Pencapaian") + wiring Arcade+Beranda. Tanpa dep baru. CI hijau (rls `38991705492` + build `38991702839`; APK `SSR-SPACE-2.75.0-253-arm64.apk` 41.234.475 B). **User wajib jalankan `supabase/migration_21_gamification.sql` manual (idempotent, sekali).**
- **2.76.0+259** (2026-10-17): Fase 5 branch feat/fase5: rm-update-log done, rm-i18n done (1205 keys), rm-multicurrency done (currency.dart baru 8 mata uang, Wallet.currency field, picker di form dompet, migration_23 idempotent). Tanpa konversi kurs otomatis.
- **P5 brand wallet (2026-10-17):** lib/services/wallet_brand.dart 21 -> 25 brand: linkaja (LA, 0xFFD42B1E), permata (PM, 0xFF00A19A), bsi (BSI, 0xFF009A44), danamon (DNM, 0xFF007A33). Regex word-boundary tak berubah; brandForWallet utuh.
- **2.77.0+260..262** (2026-10-17, Ollo design batch 1+2): period tabs Beranda (pill, prefs home_period), menu 4 ikon pastel (Anggaran/Berulang/Target/Tagihan), quick action bar melayang radius 24, settings grid 2 kolom, preview mini tema kartu saldo, prefs Tampilan Beranda + Format Saldo. i18n +19 keys ID+EN parity.
- **2.78.0+263** (2026-10-18): "Ollo entry sheet + theme overhaul + navbar rework" (koordinator + 4 worker paralel, integrasi via cherry-pick B->A->C->D ke main; insiden: shared working dir ~/SSRSPACE bikin commit C nyasar ke branch theme — dipetakan via reflog, resolve aman). (A) Entry sheet baru `lib/widgets/entry/ollo_entry_sheet.dart` (`showOlloEntrySheet`): tab Expense/Income/Transfer, kategori lingkaran pastel (palet batch-1), chip subkategori dari kategori existing, amount + dropdown 8 mata uang (default = currency dompet), Title/note + dropdown dompet wajib, tanggal/waktu, numpad + kalkulator ekspresi (parser `evalOlloExpr`, 13/13 test pure-dart), kamera -> `scanReceiptVision` existing (prefill saja), simpan via `_save()` existing `tx_input_sheet.dart` (validateTxInput + TransactionService.add). Title digabung ke depan catatan (tanpa migration). 8 keys `entry_*` ID+EN. (B) Theme overhaul: pilihan Terang/Gelap/Otomatis (migrasi prefs `noir`->`gelap` sekali jalan); Otomatis = auto-switch terjadwal (default terang 06:00-18:00, jam diubah di Pengaturan via time picker); Timer 1 menit hanya saat otomatis; `main.dart` baca `themeEffective`; theme_step auth disesuaikan; 4 keys `th_*` ID+EN; key `th_noir` dihapus; grep noir: 0 string UI. (C) Navbar rework: hapus FAB `mangai` + param `onMangAi` dari `_DockedNav` (`_openMangAi` dipertahankan, dipanggil dari sheet); FAB + -> bottom sheet Aksi Cepat (Tambah Transaksi -> entry sheet A, Scan Struk -> TxInputMode.scanVision, Asisten Suara -> TxInputMode.voice, Chat AI -> route Mang AI); hapus `_QuickBar` melayang di Beranda. 5 keys `qa_*` ID+EN. (D) Beranda: seksi "Aksi Cepat" diganti "Pengingat" — 5 tagihan rutin terdekat (`loadBills` + `daysUntilDue`, nol query baru), tap -> RecurringBillsScreen; 2 keys ID+EN. Verifikasi: brace balance 0 semua file, VLB 3-param, onChanged sync, parser changelog OK (EN block diabaikan). Tanpa Flutter SDK lokal — verifikasi penuh via CI.
- **2.79.0+264 (dark mode penuh, 2026-10-17, commits `d61848b`+`1352918`, run `39071131665` hijau):** TASK_A — 11 layar hardcode `DribTokens.bg` (Scaffold) + 5 file hardcode `DribTokens.card` (DribCard, BottomAppBar, WorkspaceSwitcher, avatar ring, pill) → helper sadar-tema `DribTokens.bgOf(context)` (dark `0xFF0D1526`) / `cardOf(context)` (dark `0xFF16203A`), konstanta lama tetap ada. Audit teks: bigNumber navy→onSurface (Dompet, detail dompet, sheet detail tx), avatar foreground & nav unselected & pill & label settings→onSurface/onSurfaceVariant/outline, dot intro→onSurfaceVariant, 6 dropdown settings `dropdownColor: Colors.white`→`scheme.surface` + teks `0xFF12285A`→onSurface. Grafik: bar arus kas 12 bulan outColor navy→`0xFF8FB4F7` dark + label bulan→onSurfaceVariant, donut Laporan slice Keluar navy→`0xFF8FB4F7` dark, DonutChart shared (empty ring→outline, legenda→onSurface, center→onSurface), gauge budget sisa→outline, komposisi dompet Investments navy→`0xFF8FB4F7` dark. Teks di atas gradient navy/tombol primer (foreground navy on primary) TETAP — identik kedua mode. Tanpa migration/dep/string baru. CI merah 1x (const_eval di `items: const [` + `context` di method `_preview` tanpa param context) → fix wave 2 hijau.
 - **2.80.0+265 (menu + Ollo + voice Ollo, 2026-10-18):** (B) Menu + gaya Ollo: `_showQuickActionsSheet` di `main_shell.dart` diganti dari GlassSheetScaffold+NavTile jadi bottom sheet 4 lingkaran pastel (Tambah/biru, Scan/hijau, Suara/oranye, Chat AI/teal — tanpa ungu/indigo; adaptasi lingkaran kategori `ollo_entry_sheet.dart`); Tambah -> `showOlloEntrySheet`, Scan -> `showOlloEntrySheet(autoScan: true)` (param baru, auto-picu dialog scan existing), Suara -> `openOlloVoiceFlow`, Chat AI -> `_openMangAi` tetap. Import yatim glass_sheet/nav_tile/tx_input_sheet/input_mode_sheet dibuang. (C) Voice mode gaya Ollo: `voice_listening_sheet.dart` baru (`showVoiceListeningSheet` -> `VoiceDraft?`; judul, lingkaran mic pastel 96dp + pulse ringan, hint, baris bahasa input, tombol gelap "Stop & Proses", X; pakai `VoiceNative` + `parseQuickInput`/`normalizeSpoken`/`voiceLocaleAttempts` existing TANPA ubah recognition/parsing; gagal -> pesan + "Coba Lagi") + `voice_draft_sheet.dart` baru (`VoiceDraft` adapter di atas `QuickInput`; `showVoiceDraftSheet` -> bool: ikon dompet -> kategori, baris Title/Amount/Date/Wallet/Category/Subcategory/Type/Note, Edit -> entry sheet prefilled via `initialDraft`, Simpan -> jalur tunggal `persistOlloTx`); `openOlloVoiceFlow` orkestrasi listening -> draft -> simpan. `showOlloEntrySheet` tambah param opsional `initialDraft` (prefill tipe/kategori/dompet/nominal/judul/catatan/tanggal di `_OlloEntrySheet.initState`) + `autoScan`. i18n +17 keys `voice_*` ID+EN parity. Tanpa migration/dep baru. CI merah 1x (unused imports + prefer_const) -> fix wave hijau.

## 2.82.0+267 (2026-10-18)
Revisi workstream A (komplain user) + B/C/D.
- A: Quick Actions 5 tools jadi rounded-square (BorderRadius 20, bukan lingkaran),
  background benar-benar transparan (alpha 0.11 + border 1px alpha 0.20),
  ikon OCR ganti ke text_snippet (distinct dari scan). Stagger dari tengah tetap.
- A: Scan OCR pakai layar kamera custom (package camera) dengan toggle flash
  on/off + bingkai panduan; settings sheet lebih prominent (preview 220px +
  deskripsi). Parse IDR Indonesia diperbaiki ("26.900" -> 26900).
- B: TransactionItem theme-aware (dark: tint dicerahkan 35%, subtitle
  onSurfaceVariant, amount shade300; light identik).
- C: showOlloTxDetailSheet baru (header amount + lingkaran panah pastel +
  "IDR - Expense", rows Title/Category/Wallet/Date/Time/Note, hapus pink-soft +
  Edit gelap). Dipakai di Beranda, Laporan, Transaksi.
- D: Greeting fungsional (ringkasan hari ini + tap ke daftar), kartu SURPLUS
  layered shadow 3 lapis + tappable (Masuk/Keluar ke bulan ini, angka ke Laporan),
  4 tombol pastel shadow 2 lapis + press scale 0.97/120ms.
- Fix: manifest merger camera_android_camerax (tools:replace maxSdkVersion).
- CI hijau run 39084205714. APK 42.173.488 B, sha256 47672c80...

## 2.82.1+268 (2026-10-18)
Hapus fitur desain mati (audit tema, permintaan user).
- Hapus _AnimsCard (uiAnims tak pernah dibaca), _DateStyleCard
  (uiDateStyle tak pernah dibaca), _HeroStyleCard (uiHeroStyle tak
  pernah dibaca, cuma 1 opsi) dari settings_screen.dart; Row 2 kolom
  jadi Container full-width (_FontCard, _ListStyleCard, _ThemeCard).
- Hapus ValueNotifier + const keys + setter + load logic ketiganya
  dari app_settings.dart.
- Hapus 3 SettingsSearchEntry (focus anims/date/hero) dari
  settings_search.dart.
- Hapus class GlassColors (tak dipakai) dari theme/tokens.dart.
- Hapus keys st_anims/st_date_style/st_hero_style (ID+EN) dari strings.dart.
- Update test app_settings_ext_test.dart.
- Yang dipertahankan: _ThemeCard, _CardThemeCard, _ListStyleCard,
  _FontCard, uiListStyle, cardTheme, themeChoice, GlassSpace/GlassRadius/
  GlassDuration/GlassElevation.
- CI hijau run 39110633513.

## 2.82.3+270 (2026-10-18)
Wave 1 fix data-correctness (audit 4-skill-dev 2026-10-18). Read-only audit,
4 commit kecil, tanpa perubahan logika bisnis selain fix.
- [KRITIS] lib/services/ai_chat_parse.dart: aksi AI chat type 'transfer'
  DITOLAK fail-closed (reason 'transfer_tanpa_tujuan') — kontrak JSON tak
  punya dompet tujuan, transfer via simpan-satu-ketuk pasti tersimpan tanpa
  to_wallet_id (baris korup). User tetap bisa catat manual via form (ada
  picker dompet tujuan). Test: 'type transfer ditolak' di
  test/ai_chat_parse_test.dart (c602909).
- [PENTING] lib/services/budget_service.dart: fetchBudgets pakai
  TransactionService().listMonth(orgId, month) — sebelumnya list(orgId)
  (100 terakhir lintas bulan) lalu filter di client -> undercount untuk
  user >100 transaksi lintas bulan (7f6800d).
- [PENTING] lib/services/transaction_service.dart: assert(amount > 0)
  (2x, di add() & update()) -> if (amount <= 0) throw ArgumentError —
  assert di-strip di build release (75668ef).
- [PENTING] lib/models/transaction.dart: SaasTransaction.tryFromMap()
  defensif (skip baris rusak + debugPrint) — 8 call site mapping list di
  transaction_service.dart pakai tryFromMap; get satuan tetap strict
  via fromMap (cc44647).
- CI hijau run 39135028558 (APK 2.82.3+270).

## 2.82.2+269 (2026-10-18)
Fix kontras teks Pengaturan di tema cerah (laporan user: teks samar).
- GlassLabeledCard (lib/widgets/labeled_section_card.dart): bungkus Column
  children dengan DefaultTextStyle(color: Colors.white) — Text() polos
  sebelumnya mewarisi DefaultTextStyle app (gelap di light theme) -> samar
  di atas navy. Label/icon eksplisit tak berubah.
- _CardThemeCard._preview (settings_screen.dart): label gradient
  onSurface (gelap) -> Colors.white70.
- ssrSegmentedStyle (lib/widgets/tx_type_selector.dart): unselected
  backgroundColor scheme.surface (putih) -> Colors.transparent — di kartu
  navy tampil navy + teks putih; di layar terang tampil bg terang + teks
  gelap. Selected state tetap (bg primary, fg onPrimary).
- CI hijau run 39111988845 (APK 2.82.2+269).

## 2.82.4+271 (2026-10-18)
Wave 2 audit 4-skill-dev: keamanan boundary (tanpa migration).
- [PENTING #3] lib/services/backup_crypto.dart (baru): opsi "Buat cadangan
  terenkripsi" — JSON -> zip AES-256 berpassword (package archive) -> base64
  bermarker SSR-ENC1: -> share sebagai .enc.txt. Password min 8 char +
  konfirmasi di dialog; file temp DIHAPUS setelah share (finally).
  backup_screen.dart: tombol + subtitle anjuran, deteksi marker saat
  tempel -> dialog password -> dekripsi -> parse JSON seperti biasa.
  Test backup_crypto_test.dart (roundtrip, password salah, marker salah,
  base64 rusak). strings: bx_enc_* (ID/EN).
- [PENTING #7] lib/services/session_service.dart: pin_hash/pin_salt pindah
  ke flutter_secure_storage (Keystore/Keychain). hasPin tetap sinkron via
  penanda non-rahasia pin_set di prefs + fallback hash lama. Migrasi
  satu-kali: PIN benar dengan hash lama -> tulis ke secure storage, hapus
  dari prefs. verifyPin fail-closed bila secure storage tak terbaca.
- [PENTING #8] lib/services/pin_link_verify.dart: consume() kini cek
  uri.host == pinLinkHost (sebelumnya hanya scheme) — tutup celah
  session-fixation deep-link.
- [PENTING #13] lib/services/csv_import_logic.dart: parseCsvPreview tolak
  teks > 5 MB + cap 10.000 baris pertama dengan pesan jujur. Test
  csv_import_test.dart (+2).
- assets/changelog_id.md: "Versi terpasang" 2.79.0+264 -> 2.82.4+271 +
  seksi ID/EN untuk 2.82.3+270 & 2.82.4+271 (manual; tooling otomatis
  menyusul di Wave 3 #14).
- Pelajaran CI: (1) ArchivePasswordException tak ada di archive 4.5.2 —
  password salah = ArchiveException('Wrong password...') dan BARU muncul
  saat lazy read content (bungkus baca dalam try yang sama); (2) analyzer
  fatal untuk warning (unnecessary_null_comparison, unused_element,
  prefer_interpolation_to_compose_strings). 4x push fix-forward sebelum hijau.
- CI hijau run 39137830748 (APK 2.82.4+271).

## 2.82.5+272 (2026-10-18)
Wave 3 audit 4-skill-dev: operasional (tanpa migration; migration_25 manual).
- [PENTING #14] tool/changelog_ensure.dart (baru): script Dart murni
  (jalan via `dart`, tanpa flutter) yang menyelaraskan
  assets/changelog_id.md dari pubspec.yaml — betulkan baris
  "Versi terpasang" + sisipkan stub seksi "Yang baru di <v>" (ID/EN)
  bila belum ada. WAJIB dijalankan tiap commit bump versi karena CI
  men-skip **.md (paths-ignore apk.yml). Terbukti dipakai di rilis ini.
  Pelajaran: regex awal [^.\n]+ salah untuk versi bertitik (2.82.4+271)
  -> ganti \S+.
- [PENTING #15] Kebijakan rilis: simpan 3 versi APK terakhir di release
  ci-apk (rollback cepat); sebelumnya "hanya terbaru". Dicatat di
  playbook ssr-space-dev SKILL.md langkah 5. Rilis ini: hanya ada 271 di
  release, jadi belum ada yang di-prune.
- [PENTING #16] Fondasi feature flag: supabase/migration_25_app_config.sql
  (tabel app_config key PK/value/updated_at, RLS, policy SELECT untuk
  authenticated saja; idempotent; CONTOH pakai di komentar) +
  lib/services/app_config_service.dart (cache 1 jam, refresh(), isEnabled
  fail-closed default false, getString, debugSeed/debugReset untuk test) +
  test/app_config_service_test.dart (3 test). Catatan: migration_25 WAJIB
  user jalankan manual sekali di SQL Editor (pola repo); service belum
  di-wire ke main (fondasi untuk fitur besar berikutnya).
- CI hijau run 39139111628 (APK 2.82.5+272).


## 2.82.6+273 (2026-10-18)
Wave 4 audit 4-skill-dev: 7 PENTING tersisa (tanpa ubah logika bisnis).
- [PENTING #18] space_service.dart activity(): DateTime.parse -> tryParse,
  baris malformed di-skip (defensif, bukan crash).
- [PENTING #11] ocr_scan_sheet.dart pickImage galeri: maxWidth 2048
  (anti OOM foto 12MP full-res; pola vision_scan_service.dart).
- [PENTING #10] Cap backup/restore disatukan: konstanta tunggal 2000
  (export CSV, backup, restore); peringatan eksplisit bx_backup_capped
  ke user sebelum export bila data melebihi cap.
- [PENTING #12] Kontrak kode trigger Postgres disentralkan ke
  lib/services/pg_trigger_codes.dart (10 file); andalkan e.code
  (23505/42501), bukan contains('...') pada pesan SQL.
- [PENTING #17] Konvensi error di AGENTS.md aturan 10: catch(_)
  swallow hanya untuk best-effort + wajib komentar alasan + debugPrint;
  2 swallow ceroboh dirapikan jadi log eksplisit.
- [PENTING #9] Keyset pagination listMonthPage(after:) ganti offset
  .range() (3 call site diupdate) — anti duplikat/terlewat saat scroll.
- [PENTING #6] Bulk restore: mint kode upfront + insert per 200 baris
  + fallback satuan (ganti N+1: INSERT+RPC+UPDATE per baris).
- CI merah 2x lalu hijau run 39141354472: (1) patch #6 tak sengaja
  hapus `return RestoreResult(` -> fix; (2) unused_local_variable msg
  sisa refactor #12 -> fix. APK 2.82.6-273-arm64 (42306200 byte).
- ANOMALI RILIS (catat, belum jelas sebab): release ci-apk hanya
  berisi 1 aset arm64 2.82.6-273; varian full/v7a/x64 tidak ter-upload
  dan aset 2.82.4-271 + 2.82.5-272 hilang. Upload step CI ✓ tapi log
  output-nya kosong. Butuh investigasi / re-run CI bila varian lain
  dibutuhkan. Prune "sisakan 3 terbaru": tidak ada yang dihapus
  (hanya 1 aset tersisa).

## 2.83.0+293 (2026-11-25)

Audit keamanan + kualitas (laporan `/sdcard/Download/SSR-SPACE-audit/audit-2026-11-25.md`); perbaikan P0 + P1. Belum commit/push (menunggu perintah user).

- **P0** — `migration_31_security_policies.sql` (WAJIB dijalankan user di SQL Editor): policy INSERT `organizations` mengunci `plan='free'` + `plan_expires_at is null` (klien tak bisa bikin workspace Pro sendiri → tutup bypass paywall/kuota); `org_members.role` diberi CHECK; cabang admin pada policy "join own org" dibatasi ke `member`/`admin` (admin tak bisa naik jadi owner).
- **P1 backup** — `backup_crypto.dart`: ZipCrypto → AES-256-GCM (PBKDF2-HMAC-SHA256 210k + salt 16 + nonce 12 + tag). Marker baru `SSR-ENC2:`; format lama `SSR-ENC1:` tetap bisa dibaca. `encryptBackup`/`decryptBackup` kini async; helper `isEncBackup`; `backup_screen` disesuaikan. Dep baru `cryptography`.
- **P1 PIN** — `session_service.dart`: KDF dari SHA-256 sekali putar → PBKDF2 100k (penanda `pin_kdf`); hash lama diverifikasi sekali lalu di-upgrade otomatis saat PIN benar.
- **P1 privasi** — `wallets_screen.dart`: saldo per-dompet lewat `amt()` (ikut mode "Samarkan nominal"; sebelumnya bocor via `formatMoney`).
- **P1 PII** — `ai_correction.dart`: `sourceText` event koreksi lewat `maskPii` sebelum simpan lokal + sinkron server.
- **P1 catch senyap** — `ai_key_store`/`ai_memory`/`arcade_screen` ditambah `// best-effort:` + `debugPrint`; gate CI `tool/check_silent_catch.sh` (baseline 169) agar tak nambah.
- Test: `test/backup_crypto_test.dart` diperbarui (async + beda-nonce + payload terpotong); assert RLS `T37a/c/d/e` (migration_31) lulus lokal via Postgres Termux.
- Bump `2.83.0+293` + changelog ID/EN. Belum: P2/P3 (RLS budgets/subscriptions, webhook HMAC + anti-replay, deep-link App Links, allowBackup) — daftar di laporan audit.

## 2.83.0+289 (2026-11-21)

Tahap 1 arah desain "Paper Ledger 2026" (mockup `/sdcard/Download/ssr-space-mockup-2026/`, dial ENERGY 1 / RHYTHM 2 / MOTION 1). Visual-only: perilaku, data, copy, routing, dan Supabase tidak berubah.

- `lib/theme/dribbble_tokens.dart`: palet pindah ke kertas `#F5F4EF` / dark `#0C0D0B`, kartu `#FFFFFF` / `#161713`, tinta `#191A16`, aksen emerald `#0E4B44`, border `#E2E0D8`; gradient saldo jadi tinta-emerald.
- `lib/theme/app_theme.dart`: token `Ind` diganti ke palet yang sama (light + dark), input/bottom sheet padat tanpa alpha, warna grafik `green/red/orange` diturunkan agar tidak neon. Kontras terukur: tinta 15.9, sekunder 6.4, emerald 9.0, rust 6.1, gold 5.6 di atas kertas; dark 5.3 sampai 17.2.
- `lib/screens/beranda/beranda_screen.dart`: hero SURPLUS/DEFISIT jadi satu permukaan putih radius 24 dengan garis 1px; label kecil, nominal 34px tabular, baris masuk/keluar dipisah hairline dengan warna makna, meter 4px. Animasi masuk + tiga lapis bayangan dihapus. Pill periode jadi emerald/outline tanpa bayangan. Menu pintasan jadi bidang netral (pastel + bayangan dihapus).
- `DESIGN.md`: arah Paper Ledger dicatat sebagai arah aktif, menggantikan chrome biru iOS; status migrasi jujur (tahap 1 = token + Beranda).
- Bump `2.83.0+289` + changelog ID/EN. Sisa layar (Transaksi, Budget, Laporan, Dompet, Profil, dll) masih memakai komponen lama; menyusul bertahap.

## 2.82.21+288 (2026-10-24)

Patch rilis grup 9 - sisa terakhir restyle Batch 287: dua layar Workspace terakhir di-restyle plek frame mockup. RESTYLE SAJA: logika bisnis, API, state, routing, dan kontrak data TIDAK berubah.

- Grup 9a - Daftar Workspace (org_switcher_screen.dart + strings.dart): kartu per-workspace ala frame - avatar inisial lingkaran (aktif = gradient #5B9BF5 ke #2E6BE6, lain = palet success/pink/accentOrangeText/purple), nama w800 navy 15, subjudul role (+ "· Pro" bila plan pro), chip "Aktif" pill #E3EEFD / chevron, tombol gear kelola dipertahankan, border 2px primary bila aktif; subtitle org_pick sekunder 13 w600; kartu info privasi baru _OrgPrivacyCard (bg #EAF3FE, ikon shield, kunci baru org_privacy ID/EN); judul form w800 navy; TextField border token r14; org_title menjadi "Workspace"; import workspace_switcher yang tak terpakai dihapus. Commit 675d391 (+fix ddbd725: 6 OutlineInputBorder jadi const, inner const redundan dicabut, TIDAK ada disable rule); CI 40067493548 FAILED (6x prefer_const_constructors) lalu CI 40067660154 SUCCESS.
- Grup 9b - Undang Anggota (invite_screen.dart + strings.dart): kunci baru iv_to ("Ke {n}"/"To {n}") sebagai subjudul di bawah header bila orgName tak kosong; dialog kode direstyle (rounded 20, tengah, kode 20px w800 letterSpacing 2.0 navy - ukuran disesuaikan karena token app 29 karakter, bukan KR-8F42); dropdown peran diganti _RoleSeg ala seg 6a (bg #D9E6FA/dark #1B2A4A, r14, pill aktif putih r11 + shadow, teks 11.5 w800) - opsi tetap member/admin, onRoleChanged tak berubah; judul kartu w800 navy; baris daftar undangan judul w800 navy, subjudul textSecondary. Commit a07b0bb; CI 40068507256 SUCCESS sekali jalan, tanpa fix.
- Flag yang dilewati (sesuai aturan, jangan mengarang): opsi "Penonton" di seg frame tidak ditambah - alur buat undangan app hanya mengenal member/admin, tambah peran = ubah kontrak backend; tombol bawah frame "Bagikan Tautan Undangan" tidak ditambah - share sudah ada di dialog pasca-buat, tombol baru = dead button; kunci o_invite tidak diubah nilainya - dipakai 5 file lain; jumlah anggota/dompet per kartu frame tidak dimunculkan - data app yang tersedia tanpa query baru hanya nama, role, plan.
- Rilis: bump 2.82.21+288 (pubspec + app_info) + AUDIT + changelog ID/EN di commit finalisasi ini; unduh APK + last_version + notif via jalur rilis Jhon (bukan bagian commit ini).

## 2.82.20+287 (2026-10-24)

Implementasi mockup desain baru plek ketiplek (brief 287, board 51 frame / 11 grup): seluruh tampilan aplikasi di-restyle ke bahasa desain baru — latar #EAF0F8, kartu putih flat radius 20–24, hero gradient #0B1B3F→#1F3C88, teks #10224E, biru #5B9BF5/#2E6BE6, font Plus Jakarta Sans, format Rupiah "Rp 1.250.000". RESTYLE SAJA: logika bisnis, API, state, routing, kontrak data, harga paket Pro, dan alur bayar QRIS TIDAK berubah.

- Tahap 0 — Fondasi token desain + font Plus Jakarta Sans + format Rupiah. Commit 11cc356/4464494/409dd6b (+fix e7b8693)/1a25f9d; CI hijau.
- Tahap 1 — Shell + Beranda ala mockup. Commit 5cb7642/aa6b94f/9c50d0a; CI hijau.
- Tahap 2 — Auth (masuk/daftar/lupa kata sandi) + sub-tugas 2d: PIN lock titik lingkaran 13px plek frame (kotak 40x48 diganti; logika PIN tidak berubah; test diselaraskan di akar). Commit 4f039d7 (+fix 4790e6f)/ddc11d4/7c11b06 (+fix 1b068a0)/3ca1007 (+fix f56efce, 7bc33c0); CI hijau. Keputusan Sendy: meter kekuatan password SKIP permanen (validasi tetap min 6 karakter); toggle mata password tidak ditambah.
- Tahap 3 — Transaksi, scan struk, draft & riwayat ala mockup. Commit e051f17 (+fix 5ebfc90)/16e4299/1d7e842/ea2a7de; CI hijau.
- Tahap 4 — Budget (bbc6c15), Laporan (3178526 +fix 47e23c9 cabut unused_import), Dompet (1da55d2); CI hijau.
- Tahap 5 — Workspace (89cc1a1, file non-WIP saja), Profil+Pengaturan (fde30fd +fix 7f1607e), Langganan Pro/QRIS (216dcab +fix 27beee4, 0227af6 — pelajaran const SDK Flutter terbaru: BorderRadius.circular non-const & Container tak lagi const). Harga Pro & logika bayar QRIS TIDAK disentuh. CI hijau.
- Tahap 6 — Mang AI: chat mode Catat (header avatar gradient navy + saklar seg ala mockup + bubble berekor + input pill), mode Asisten + kartu visualisasi + chip kuota pill, Pengaturan Asisten & Pengaturan AI Scan berkartu putih. Commit 56bb6ac/4de3826/7c1b258; CI 40059440774/40060248587/40061176758 SUCCESS. Kontrak Batch 284/285 UTUH: EF mang-ai-chat, kontrak {"reply","action"} + parser, kuota server-side, typewriter, feedback, state percakapan bernama — hanya tampilan berubah.
- Flag terbuka: 2 frame grup 9 — Daftar Workspace (org_switcher_screen.dart) & Undang Anggota (invite_screen.dart) — BELUM di-restyle karena kedua file menempel WIP quota_gate (9 item uncommitted, dilarang disentuh); menunggu keputusan Sendy soal quota_gate. Elemen frame lain yang butuh kunci string baru di strings.dart (WIP) dilewati + dicatat per tahap.
- Rilis: bump 2.82.20+287 (pubspec + app_info) + AUDIT + changelog ID/EN di commit finalisasi ini; unduh APK + last_version + notif via jalur rilis Jhon (bukan bagian commit ini).

## 2.82.19+286 (2026-10-22)

Perbaikan scan struk + rename aplikasi + draft scan persisten ala Ollo (brief 286): parser OCR lokal kini akurat (merchant, Grand Total pasca-diskon, jam transaksi, modifier Rp0 bukan item), label launcher "SSR SPACE", hasil scan OCR & AI bermuara ke layar review terstruktur dengan Simpan Draft persisten.

- Tahap A — Perbaiki parser heuristik OCR (kasus struk SANCHA, Tunjungan Plaza 3): merchant SANCHA (bukan label "Sales No"); Grand Total 16.000 pasca-diskon −16.000 dari item Da Hong Pao Milk Tea (M) 1x @32.000 (bukan Rp 0); tanggal+jam 08 Sep 2026 19:21 (bukan 00:00); modifier Rp0 (No Ice/Lite Sugar) bukan item terpisah; prefill dompet/kategori default. Teknis: parser OCR lokal didelegasikan ke parseReceipt utama + voucher "Discount" Inggris + fragKey @[a-z] + AiDraft membawa jam/diskon. Commit e7a89b2; CI 39618082586 SUCCESS.
- Tahap B — Label aplikasi ssr_space -> "SSR SPACE" (package com.ssr.space.ssr_space tetap) via patch manifest CI. Commit d0348cf.
- Tahap C — Scan (OCR lokal & AI) bermuara ke draft review terstruktur ala Ollo (pola AiDraftScreen existing) + draft persisten: tombol Simpan Draft + daftar draft di menu Scan Struk (buka -> lanjut review -> simpan/buang). Commit f36a416; CI 39620119647/39620529073 FAILURE analyze (Undefined name 'SsrSpace') -> fix 7ab9fa6 (impor dari app_theme); ScanDraftStore.list growable agar add/update/remove tak crash di storage kosong (fix 23bc195).
- Drama 2 test bandel (2026-10-21 22:41–2026-10-22 00:00): test ai_draft_screen_test "Simpan draft meneruskan isi form ke callback" + "Pakai draft: ReceiptData membawa jam + diskon" gagal 5x beruntun — finder tap() dapat 0 widget untuk teks tombol. 5 commit diagnostik koordinator lama (2fe41b0, c281bd2, 1768e3f, 518ad41, c312418) tidak menemukan akar masalah; koordinator diganti atas perintah Sendy. Akar masalah (bukti dari log CI run 39623225879 + DIAG run 39635109036, bukan tebakan): tombol berada di BAWAH form panjang di ListView yang membangun anak secara lazy — di permukaan test 800x600 tombol belum pernah dibangun (DIAG-OUTLINEDBUTTON-COUNT: 0), jadi finder dapat 0 widget; untuk user di HP tombolnya normal (tinggal scroll). Fix f9ecd9e (worker MiniMax M3.1 Flash Free): helper _scrollToActions (jumpTo maxScrollExtent) sebelum tap + layar dibuka sebagai route push seperti produksi; implementasi tak disentuh, fitur utuh; file diagnostik dibuang. CI 39638442220 SUCCESS (926 test passed, analyze 0 issue, APK build sukses).
- Rilis: bump 2.82.19+286 (pubspec + app_info) + AUDIT + changelog ID/EN di commit finalisasi ini; migration_30 masih PENDING apply — Sendy apply sendiri via SQL Editor (file sudah di /sdcard/Download/SSR-SPACE/migration_30_ai_feedback.sql); unduh APK + last_version + backup Telegram via jalur rilis (bukan bagian batch ini).

## 2.82.18+285 (2026-10-21)

Desain Asisten ala Ollo (brief 285): mode Asisten terasa hidup dan bisa dinilai — balasan mengetik progresif dengan gelembung mengetik, tombol nilai jempol, empat kartu visual baru (angka selalu dihitung lokal dari snapshot), status error bernama dengan aksi yang jelas, chip sisa kuota, dan layar Pengaturan Asisten. Kontrak EF mang-ai-chat tidak berubah.

- Tahap A — Typewriter + typing bubble: widget `TypewriterText` (`lib/widgets/typewriter_text.dart`, ungkap progresif 30ms/char dibatasi 400-2800ms, ketuk untuk tampil utuh, fungsi murni `typewriterShown`/`typewriterDurationMs` teruji) dipakai balasan segar mode Asisten saja (balasan arsip/riwayat tampil utuh); gelembung `_TypingBubble` selama menunggu balasan; blok string 285 (kunci tahap A-D) ditambahkan sekali di tahap ini. Commit b9994ab; CI 39603288784 FAILURE (kunci `ai_quota_left` duplikat dengan blok 284D) -> fix 4066772 (duplikat dihapus dari blok 285); CI 39603850745 SUCCESS.
- Tahap B — Feedback jempol + migration_30: `lib/services/ai_assistant_feedback.dart` (antrean lokal SharedPreferences cap 50, konteks ter-masking PII + potong 200 char, `syncAssistantFeedback()` best-effort insert, pola ai_correction) + baris nilai pada balasan Asisten (tersimpan di arsip sesi) + `supabase/migration_30_ai_feedback.sql` (tabel ai_assistant_feedback + RLS milik-sendiri) DISIAPKAN SAJA — BELUM ter-apply, jalur dashboard Jhon/Sendy. Commit 07cb777; CI 39605932475 FAILURE test (akar: `loadAssistantFeedback()` mengembalikan `const []` tak-bisa-diubah saat antrean kosong sehingga simpan gagal senyap) -> fix ed1e624 (list growable); CI 39607932882 SUCCESS.
- Tahap C — 4 kartu viz baru: tipe `banding_periode`, `tren_30`, `top_merchant`, `progres_target` di parser + hint soul; snapshot konteks diperluas (bulan lalu, deret harian 30 hari, agregasi merchant dari catatan transaksi); widget kartu diekstrak ke `lib/widgets/ai_viz_card.dart` (`AiVizCard` + `vizDeltaPct`) agar teruji widget; semua angka render lokal dari snapshot, tidak pernah dari teks model. Commit e05db72; CI 39606152240 FAILURE analyze (nama kelas `Transaction` -> `SaasTransaction`) -> fix 2497da1; fixture tes viz dilengkapi wallets di ed1e624; CI 39607932882 SUCCESS.
- Tahap D — State bernama + chip kuota + Pengaturan Asisten: `assistantErrorState()` memetakan kegagalan ke `kuota_habis`/`rate_limited`/`jaringan`/`server_tidak_tersedia` dengan kartu aksi (Lihat Plan untuk kuota habis, Coba Lagi untuk lainnya); chip sisa kuota AI di header mode Asisten; layar `lib/screens/lainnya/ai_assistant_settings_screen.dart` (persona, panggilan, instruksi khusus, izin data, kelola fakta/ringkasan memori — kunci prefs tidak berubah). Commit e55ab33; CI 39609829395 FAILURE analyze (pasangan patch 1-7 tidak tersimpan karena skrip patch menulis file hanya di akhir) -> fix b7c2e76 (impor/field/stateKind dilengkapi di atas versi file terkini, tahap A-C utuh); CI 39610334587 SUCCESS.
- Rilis: bump 2.82.18+285 (pubspec + app_info) + AUDIT + changelog ID/EN di commit finalisasi ini; migration_30 masih PENDING apply (jalur dashboard Jhon/Sendy); unduh APK + last_version + backup Telegram via jalur rilis (bukan bagian batch ini).

## 2.82.17+284 (2026-10-21)

Adaptasi Keunggulan & Desain AI Scan Ollo (brief 284): hasil scan lebih bisa dipercaya (validator kewajaran + konversi kurs), catatan hasil scan bisa diatur, scan gagal bisa dicoba lagi dari foto yang sama, dan pipeline receipt dipindah ke server (EF) — prompt & kategori kini dirakit server, bukan lagi disuntikkan klien per scan.

- Tahap A — ReceiptValidator (`lib/services/receipt_scan_validate.dart`): cek kewajaran hasil scan (total vs jumlah item, tanggal, item duplikat, total tak wajar) + banner "Periksa lagi" di ReceiptResultSheet sebelum disimpan; tes unit validator. Commit 9165ab3; CI 39582509597 SUCCESS.
- Tahap B — CurrencyResolver (`lib/services/receipt_currency.dart`) + `applyFxConversion` di jalur hasil scan: struk mata uang asing terdeteksi dari simbol/kode pada teks struk, nominal dikonversi ke IDR memakai kurs app_config `fx_rates` (fail-open: tanpa kurs -> tanpa konversi), baris kurs tampil di sheet hasil; tes deteksi + konversi. Commit b5d8d01 + fix cd92ea5 (regex batas kata untuk simbol dolar Singapura agar 'US$' tidak terbaca SGD); CI 39584811975 SUCCESS.
- Tahap C — NoteBuilder + Pengaturan AI Scan: `lib/services/ai_scan_note_builder.dart` menyusun catatan scan dari potongan merchant/tanggal/item/total/pemilik (penanda [STRUK] dipertahankan; nama pemilik hanya tampil bila muncul di teks struk) dengan prefs ai_scan_note_enabled/ai_scan_note_order/ai_scan_owner_name + layar Lainnya > Pengaturan AI Scan (saklar, urutan potongan, nama pemilik); dipakai jalur vision + OCR + fallback — saklar mati -> catatan kosong; tes susunan/urutan/saklar/pemilik. Commit 754acde; CI 39587628857 SUCCESS.
- Tahap D — Retry foto sama + badge + status berjalan: byte foto terakhir disimpan di memori selama alur scan (vision: `scanReceiptVisionBytes`, OCR: `scanReceiptBytes`); sheet error 3 aksi (Coba Lagi foto sama / Ganti Foto / Isi Manual) menggantikan error inline pada kegagalan scan — Isi Manual mengembalikan perilaku lama (error inline + dialog teks OCR mentah); teks status scanning berganti ("Memindai struk\u2026" / "Menganalisis\u2026") via `ScanStatusText`; badge sisa kuota AI (check_quota) + badge promo dari app_config `ai_promo` (fail-open) di kartu scan TxInputSheet; sheet Ollo memakai sheet error yang sama. `supabase/migration_29_ai_promo.sql` disiapkan (seed ai_promo='FREE', pola migration_28, on conflict do nothing) — BELUM ter-apply, jalur dashboard Jhon/Sendy. Commit f1e4ecf; CI 39589173105 SUCCESS.
- Tahap E — Efisiensi pipeline EF: klien berhenti mem-pin model untuk kind receipt (pin chat bergambar tetap); EF `mang-ai-chat` merakit prompt receipt di server (kategori = 10 bawaan + lapis atas kategori transaksi org dari DB via service-role, fail-open) dan menormalisasi keluaran model (JSON berantakan / format baris) jadi JSON ketat {merchant, date, total, category, items[]} — kompatibel mundur (request gaya lama tetap diterima, model klien yang allowlist tetap dihormati); klien menyisakan satu parser JSON (`parseReceiptScanJson` + ekstraksi objek seimbang; parser format baris dipensiunkan, fixture keluaran EF hijau); kill switch pipeline bbox OCR via app_config `scan_ocr_bbox` (default menyala, fail-open). File EF repo sinkron md5 dengan staging VM (b45689d7). DEPLOY EF versi baru via dashboard PENDING — app 284 jangan dirilis sebelum EF baru ter-deploy. Commit f9a4934 + fix bertahap 6ed5657 (mimeType), fa1d71f, 8eca3c2 (konflik analyze strict prefer_const_* vs const_with_non_const di ScanOverlay — tuntas via style Theme runtime); CI final 39594582400 SUCCESS.
- Rilis: CI final 39595736744 SUCCESS; bump 2.82.17+284 (pubspec + app_info) + AUDIT + changelog ID/EN; APK terunduh via jalur rilis (watchdog/Jhon), EF mang-ai-chat versi 284 LIVE, migration_29 ter-apply (ai_promo='FREE').

## 2.82.16+283 (2026-10-21)
Mang AI Lingkar Belajar ala Quick Record Ollo (batch 281D): Mang AI
belajar dari koreksi user — event koreksi tersimpan & tersinkron,
alias merchant jadi hint prompt, aturan parse dari server, masking
PII sisi klien. Migration 28 (manual via dashboard) — app fail-open
penuh bila belum dijalankan. Kontrak server EF tidak berubah;
review-first tetap (semua eksekusi lewat kartu konfirmasi).
- [AI] Tahap 1 (88f8e3c): event koreksi ai_correction.dart —
  buildCorrectionEvent murni (bandingkan nilai AI vs nilai final
  di form konfirmasi: tipe/jumlah/dompet/kategori/catatan) ->
  store prefs ai_correction_events (cap 200) -> syncCorrectionEvents
  best-effort ke tabel ai_correction_events (migration_28, RLS
  own, append-only). Jalur _PendingActionCard meneruskan nilai AI
  asal sebagai pembanding. Tes ai_correction 6 kasus.
- [AI] Tahap 2 (2692d43): memori alias merchant
  ai_merchant_alias.dart — normalizeMerchantKey +
  trigramSimilarity (Jaccard ala pg_trgm, ambang 0.35) +
  findAliasFor (count tertinggi menang); upsert dari pencatatan
  terkonfirmasi (form & simpan langsung, selalu nilai final) ke
  prefs (cap 100) + upsert Supabase user_merchant_aliases; alias
  yang cocok disuntikkan sebagai PETUNJUK KEBIASAAN USER ke prompt
  Mode Catat. Tes ai_merchant_alias 11 kasus.
- [AI] Tahap 3 (7aa08c8): aturan parse dari server
  ai_parse_rules.dart — config JSON di app_config kunci
  quick_record_rules (seed migration_28) dibaca via
  AppConfigService (cache memori 1 jam + cache prefs, fail-open
  berlapis ke bawaan app); blok ATURAN PARSE DARI SERVER
  disuntikkan ke prompt Mode Catat. Ubah nilai via SQL Editor =
  perilaku parse berubah tanpa rilis app. Tes ai_parse_rules
  5 kasus termasuk fixture override.
- [AI] Tahap 4 (aebeffe): masking PII ai_pii.dart — pola kartu
  13-19 digit (polos/berpemisah), konteks rek/kartu 10-12 digit,
  telepon 08/+62 dimasking di titik kirim _send (prompt, riwayat,
  konteks data) + teks OCR jalur scan struk. Nominal (termasuk
  format titik ribuan & miliaran tanpa konteks) TIDAK ikut
  termasking — diuji eksplisit, total 11 kasus. Bubble lokal tetap
  menampilkan teks asli user.
- [Docs] assets/changelog_id.md diperbarui (penanda versi
  terpasang + catatan 2.82.16+283).
- Rilis: CI final 39574354970 SUCCESS; rilis 2.82.16+283 (APK SSR-SPACE-2.82.16-283-arm64.apk ±41MB di /sdcard/Download/SSR-SPACE/, backup Telegram terkirim, last_version.txt 2.82.16+283). migration_28 SUDAH di-apply ke Supabase live 21 Okt ±16:37 WIB (verifikasi dashboard lolos).

## 2.82.15+282 (2026-10-21)
Mang AI Mode Asisten ala Ollo (batch 281C): satu layar chat, dua mode
terpisah (saklar Catat/Asisten) dengan system prompt, konteks, dan
action sah yang berbeda per mode. Mode Catat = perilaku 281 persis.
Tanpa migration/dep baru; kontrak server EF tidak berubah.
- [AI] Tahap 1 (716cfe9): saklar mode SegmentedButton di
  ai_chat_screen; _ChatMsg.mode memisahkan riwayat + konteks per mode
  (arsip sesi ai_chat_session kini menyimpan mode per pesan,
  kompatibel arsip lama); aiAssistantSoul (analis: action sah HANYA
  navigate; minta catat -> sarankan pindah Mode Catat);
  aiAssistantContextBlock tanpa kontrak Catat; aiChat() meneruskan
  system kustom ke aiChatViaCli. Tes ai_soul +2.
- [AI] Tahap 2 (f93f96b): context builder terstruktur
  ai_assistant_context.dart — AssistantSnapshot (saldo per dompet,
  masuk/keluar bulan berjalan, 5 kategori pengeluaran teratas,
  agregat per hari 7 hari terakhir, tagihan terdekat, target nabung;
  semua dari service existing, fail-open per seksi) + kontrak viz:
  parseChatViz (saldo|rincian_kategori|tren_ringkas, limit 1-8)
  sebagai field baru parseChatReply; kartu _VizCard merender angka
  dari snapshot lokal — model hanya memilih jenis kartu. Tes
  parse +3, konteks +3.
- [AI] Tahap 3 (7235763): personalisasi ai_persona.dart (persona
  santai/formal/ringkas/detail, instruksi kustom, nama panggilan;
  prefs ai_persona/ai_custom_instruction/ai_user_nickname)
  disuntikkan ke blok konteks kedua mode; UI lewat sheet Memori AI
  -> Personalisasi Mang AI. Memori riwayat diperpanjang:
  aiHistoryTurns 10 -> 16, aiHistoryChars 300 -> 400, +
  rollingHistoryDigest (digest ekstraktif lokal pesan lama, maks
  ~700 char, tanpa panggilan model). Tes ai_soul +4, persona +3.
- [Docs] assets/changelog_id.md diperbarui (penanda versi
  terpasang + catatan 2.82.15+282).
- Rilis: CI run 39565292453 (build-apk) SUCCESS — hijau.

## 2.82.14+281 (2026-10-21)
Mang AI paket aksi (batch 281, adaptasi alur Ollo Assistant): chat
bisa bernavigasi dan mengelola data lewat kartu konfirmasi - tidak
ada eksekusi senyap. Tanpa migration/dep baru.
- [AI] Parser ai_chat_parse dibuat lenient: kontrak
  {"reply","action"} diekstrak dari prosa/fence (pola sama seperti
  normalisasi server EF v3) sebagai lapis pengaman kedua; fix
  6b9802a escape backslash di extractContractJson.
- [AI] Tahap 1 (7d6c7b3): action navigate - model memilih target,
  app memetakan ke route resmi (kChatNavTargets); target asing
  ditolak aman (target_invalid, command null), teks tetap tampil.
- [AI] Tahap 2 (a162c64): action add_wallet (nama unik
  case-insensitive, wallet_type cash|ewallet|bank, opening_balance
  bilangan bulat >= 0) + add_category (nama unik, kind in/out hanya
  keterangan), dieksekusi via kartu konfirmasi.
- [AI] Tahap 3 (dfbe424): action edit_last + delete_last atas
  transaksi terakhir yang dicatat via chat pada sesi itu -
  referensi _lastChatTx ditangkap dari id hasil add() (jalur
  _saveAction) + pencocokan ketat hasil form (jalur _runAction;
  ketidakcocokan = tanpa referensi, aman). Edit membuka form
  editing berisi usulan model (user meninjau + simpan sendiri);
  hapus WAJIB dialog konfirmasi eksplisit terpisah sebelum
  delete(). Kontrak ai_soul diperluas + 6 kunci strings baru
  (ai_cmd_edit_last dkk) + grup tes parser baru (8 tes).
- [Server] 281A (fe34c3c): EF mang-ai-chat v4 - glm-5.3-flash-free
  jadi lapis ke-6 VISION_FALLBACKS, file EF repo tersinkron md5
  identik dengan versi dashboard, AUDIT 280 difinalisasi.
- [Docs] assets/changelog_id.md diperbarui (penanda versi
  terpasang + catatan 2.82.14+281).
- Rilis: CI run 39558219518 (build-apk) SUCCESS — hijau.

## 2.82.13+280 (2026-10-21)
Mang AI pindah ke server (adaptasi opencode-free-bridge): chat AI +
scan struk tidak lagi bergantung OpenCode lokal di Termux — siap
dibagikan ke user lain. Tanpa migration/dep baru.
- [AI] File baru lib/services/ai_server_client.dart: aiChatViaServer
  memanggil Edge Function mang-ai-chat (JWT + anggota org + kuota
  check_quota server-side); komposisi prompt identik jalur lama
  (chatHistoryBlock + dataContext + masking nomor >=10 digit);
  system = system pemanggil, fallback aiSoul (dulu default dari
  native Kotlin); gambar sebagai part image_url data-URI + model
  nemotron-3.5-super-vl-free; 403/QUOTA_EXCEEDED -> noteQuotaHit +
  pesan kuota; 401 -> sesi berakhir.
- [AI] ai_cli_client jadi router: provider 'server' (default) |
  'zen'; cabang 'local' dihapus dari jalur eksekusi (MethodChannel
  hanya untuk zen 'complete'; completeWithImage tak dipakai lagi);
  aiChatViaCli tambah parameter kind (chat|receipt|quick) yang
  diteruskan ke server; aiHasKey: server = ada sesi Supabase,
  zen = hasKey native.
- [AI] ai_key_store: aiProviderId 'zen' hanya bila prefs 'zen',
  selain itu 'server' (nilai lama 'local'/null bermigrasi otomatis);
  fungsi password/baseUrl lokal dipertahankan (data user lama),
  tidak lagi dipakai UI/jalur baru.
- [UI] ai_chat_screen: dialog provider 2 opsi (server/zen), field
  baseUrl + password lokal dihapus; chip provider server/zen;
  _providerId default 'server'; klasifikasi error lokal diganti
  ai_err_server (gateway/upstream); pesan kuota habis / sesi
  berakhir dari server ditampilkan apa adanya.
- [Scan] vision_scan_service: syarat password OpenCode lokal
  dihapus; dua panggilan aiChatViaCli teruskan kind 'receipt';
  label provider berasal dari respons server (mang-ai-server).
- [Strings] 2 kunci baru ai_prov_server + ai_err_server ID+EN.
- [Backend] Salinan repo Edge Function supabase/functions/
  mang-ai-chat/index.ts (isi persis versi ter-deploy; gateway
  Cloudflare Worker oc-relay membentuk request ala OpenCode CLI
  ke free-tier OpenCode).
- [Docs] AUDIT 279 difinalisasi (CI run 39429657792 SUCCESS);
  assets/changelog_id.md diperbarui (penanda versi terpasang +
  catatan 2.82.13+280).
- Rilis: CI run 39490038933 (build-apk) SUCCESS — hijau.

## 2.82.12+279 (2026-10-20)
Perbaikan logika Billing dari tes user di 2.82.11+278: pengguna Pro
permanen masih ditawari membeli paket QRIS — render-gate saja,
tanpa ubah logika bisnis/pembayaran/API/state/routing.
- [Billing] build() billing_screen.dart: flag isPermanentPro (plan
  Pro + expiresAt kosong). Bila permanen, _QrisPlansSection tidak
  dirender — diganti catatan kecil (SizedBox lg + Text
  bl_pro_permanent_note, bodyMedium). Pro bertanggal tetap melihat
  seksi QRIS untuk perpanjangan. _FreePlanCard, _VipCodeTile, fetch
  plan, daftar keuntungan Pro (278) tidak berubah.
- [Strings] 1 kunci baru bl_pro_permanent_note ID+EN.
- [Docs] AUDIT 278 difinalisasi (CI run 39426719379 SUCCESS);
  assets/changelog_id.md diperbarui (penanda versi terpasang +
  catatan 2.82.12+279).
- Rilis: CI run 39429657792 (build-apk) SUCCESS — hijau.

## 2.82.11+278 (2026-10-20)
Permintaan user: tampilkan semua keuntungan Pro di penawaran Pro —
tampilan saja, tanpa ubah logika bisnis/pembayaran/API/state/routing.
- [UI] Daftar 9 keuntungan Pro di seksi "Bayar Pro via QRIS" Billing
  (lib/screens/lainnya/billing_screen.dart, _QrisPlansSection): blok
  checklist di antara subjudul dan kartu paket — workspace, anggota,
  auto-track, dompet, budget, Mang AI, target nabung tanpa batas,
  utang-piutang & tagihan rutin tanpa batas, export laporan PDF
  (angka batas Gratis persis lib/services/plan_limits.dart). Ikon
  centang meniru pola _checkItem di _PlanCard.
- [Strings] 10 kunci baru bl_benefit_title + bl_ben1..bl_ben9 ID+EN.
- [Docs] AUDIT 277 difinalisasi (CI run 39423984711 SUCCESS);
  assets/changelog_id.md diperbarui (penanda versi terpasang +
  catatan 2.82.9+276 / 2.82.10+277 / 2.82.11+278).
- Rilis: CI run 39426719379 (build-apk) SUCCESS — hijau.

## 2.82.10+277 (2026-10-20)
Fix UI dari tes user di 2.82.9+276 — restyle murni, tanpa ubah logika
bisnis/API/state/routing.
- [UI] Divider menu global jadi samar: dividerTheme tema terang di
  lib/theme/app_theme.dart kini memakai color Ind.lineL
  (0xFFE5E5EA); sebelumnya tanpa warna sehingga Divider tampil hitam
  pekat di semua layout menu. Tema gelap tidak diubah (sudah
  AppColors.lineDark).
- [UI] Kartu Pro legacy Rp25.000/bulan dihapus dari Billing: class
  _ProPlanCard + pemakaiannya di lib/screens/lainnya/billing_screen.dart
  dibuang; const proPrice di lib/services/billing_service.dart ikut
  dihapus (satu-satunya pemakai adalah kartu itu). Harga resmi sekarang
  dari plan_pricing QRIS (Rp30.000 6 bulan / Rp120.000 1 tahun /
  Rp133.000 permanen). Kartu Gratis, seksi QRIS, tile VIP tidak berubah.
- Rilis: CI run 39423984711 (build-apk) SUCCESS — hijau.

## 2.82.9+276 (2026-10-20)
Batch 2b pembayaran QRIS — UI klien untuk backend yang sudah live
(migration_26 plan_pricing/payment_orders + Edge Functions
create-qris-order, confirm-qris-order, qris-notif-webhook di project
tkuwmwyxptqhloxqdkhs).
- [Service] services/qris_payment_service.dart: fetchQrisPlans (query
  plan_pricing aktif urut harga), createQrisOrder + confirmQrisOrder
  lewat functions.invoke — hasil QrisResult, pesan error server
  diteruskan jujur ke UI; fetchQrisOrder best-effort untuk polling.
- [UI] Seksi "Bayar Pro via QRIS" di Billing (di bawah kartu Pro, di
  atas tile VIP): kartu per paket server (6bulan Rp30.000/180 hari,
  1tahun Rp120.000/365 hari, permanen Rp133.000) + tombol Bayar QRIS.
  State muat sendiri: gagal muat seksi tidak menjatuhkan layar.
  Kartu Gratis/Pro/VIP lama tidak diubah isinya.
- [UI] widgets/qris_payment_sheet.dart: sheet pembayaran — QR besar
  (dep baru qr_flutter ^4.1.0), nominal amount_total dengan 3 digit
  terakhir (kode unik) ditebalkan + warna aksen, instruksi bayar
  persis, countdown dari expires_at, tombol "Saya sudah bayar"
  (pending -> awaiting_confirmation), polling status tiap 15 detik:
  paid -> sukses + reload Billing; expired -> QR dinonaktifkan +
  tombol Buat QR baru; rejected -> status akhir ditampilkan.
- [Strings] 19 kunci bl_qris_* ID+EN. Tanpa migration baru.
- Rilis: CI run 39419841947 (build-apk, analyze+test lolos) dan
  39419841898 (rls-test) hijau; APK arm64 42437752 byte di
  /sdcard/Download/SSR-SPACE/SSR-SPACE-2.82.9-276-arm64.apk (byte
  cocok aset release); release ci-apk hanya berisi versi ini (4 aset
  ABI) sehingga prune retensi 3 versi tidak menghapus apa pun.
## 2.82.8+275 (2026-10-19)
Batch temuan user di 2.82.7+274: 2 bug + 1 request adaptasi (tanpa ubah logika
bisnis; model TxFilter utuh).
- [B1] Detail transaksi: lingkaran ikon tampil karakter aneh karena raw Icon()
  pakai fontFamily PhosphorDuotone yang TIDAK ter-bundle (pubspec hanya declare
  PhosphorFill) -> ganti ke DuoIcon SVG-first; mapping 0xe041/0xe093 ke
  Arrow_Down_MD/Arrow_Up_MD sudah ada di cool_icons.dart. tx_row.dart sudah
  DuoIcon, tidak diubah.
- [B2] Panel filter: _FilterSheet tanpa background -> tembus pandang di dark
  mode. Tambah backgroundColor DribTokens.cardOf di showModalBottomSheet +
  wrapper Container opaque.
- [R1] Panel filter di-restyle pill-dropdown ala konsep Ollo (tanpa merek/aset/
  teks Ollo): 4 baris Periode/Jenis/Kategori/Rentang Nominal, tap expand/
  collapse via state lokal; semua fungsi filter dipertahankan (types multi,
  cats multi cap-20, _pickDate, min/maks nominal, Terapkan/Bersihkan); 5 kunci
  strings baru; widget privat _PillRow; sadar dark mode; tanpa ungu/indigo.
- Rilis: CI run 39150714439 hijau; APK arm64 42306492 byte di
  /sdcard/Download/SSR-SPACE/SSR-SPACE-2.82.8-275-arm64.apk; release ci-apk
  di-prune watchdog ke 4 aset 2.82.8-275 (catatan: retensi 3 versi tidak
  dipatuhi watchdog - aset 2.82.7-274 terhapus dari release); Telegram msg 373
  terkirim via watchdog 00:49 WIB (koordinator SKIP kirim ulang anti-duplikat).
## 2.82.7+274 (2026-10-18)
Wave 5 audit 4-skill-dev: 13 NICE-TO-HAVE tersisa (tanpa ubah logika bisnis;
audit menghitung 12, daftar rinci berisi 13 — semua dikerjakan).
- [N1] fromMap: field wajib (id, org_id) validasi eksplisit -> ArgumentError
  jelas, bukan string literal "null" (transaction.dart, wallet.dart + test).
- [N2] add() non-atomik: job backfillMissingCodes() tiap start (cap 100)
  mengisi kode TX yang tertinggal bila app mati antara insert & mint;
  urutan insert-first dipertahankan (nomor tak terbakar).
- [N3] monthMix: validasi tipe res sebelum cast (null/array -> fallback cache,
  bukan TypeError); _mixFromMap defensif (rows non-List -> [], baris non-Map
  di-skip).
- [N4] TransactionService.add(): Future<String?> -> Future<String>;
  2 null-check palsu di notif_track_service.dart di-unwrap.
- [N5] Beranda: groupDayBuckets/calmWeeks/_todaySummary di-memoize per
  identitas list (bukan tiap build); _greetingCard terima summary memo.
- [N6] main(): SupabaseConfig.init + SharedPreferences.getInstance paralel
  via Future.wait; atribusi error tetap dipisah via _guardedInit.
- [N7] resolveWalletId: memo memori TTL 60 dtk (org+label -> id);
  mapping eksplisit prefs tetap diutamakan.
- [N8] ai_chat pickImage: tambah maxHeight 1600 (sebelumnya hanya maxWidth).
- [N9] AGENTS.md: inventaris permission/komponen Manifest yang di-inject CI
  (android/ tidak di repo) + catatan allowBackup default true.
- [N10] firebase_ai_parser _aiLog: print hanya di debug (assert) -> rilis
  no-op; assert jaga log tetap satu baris (anti bocor isi struk ke logcat).
- [N11] share_intake: tolak file >25MB sebelum readAsBytes (kunci rcp_too_big).
- [N12] A11y: PremiumButton dibungkus Semantics (role button + status);
  display nominal dibacakan screen reader.
- [N13] prepaid_lib pin exact 1.0.1 (sebelumnya ^1.0.1); daftar 3 patch
  plugin CI didokumentasikan di AGENTS.md + aturan pin exact.
- CI hijau run 39145284552 (langsung hijau, tanpa fix-forward).
- APK 2.82.7-274-arm64 (42306200 byte, cocok aset release).
- RILIS: anomali Wave 4 TIDAK terulang — keempat varian (arm64/full/v7a/x64)
  2.82.7-274 ter-upload. Prune "sisakan 3 terbaru": tidak ada yang dihapus
  (hanya 1 versi di release; aset 2.82.6-273 tertimpa --clobber oleh CI).

- **2.87.1+319 (2026-12-16)**: ikon launcher baru "Anyaman S" (pilihan Sendy dari 6 konsep) menggantikan ikon default Flutter — repo tidak punya folder android/, jadi aset di `assets/icon/launcher/` (legacy mipmap 5 density + adaptive foreground/monochrome + background krem) disuntik step CI "Icon launcher Anyaman S" di apk.yml sesudah `flutter create`. Bump patch dari 2.87.0+318, changelog ID+EN.

- **2.88.1+321 (2026-12-17)**: icon pack brand hasil generate image model (132 PNG 192px di `assets/icons/brand/`: 22 bank + 14 e-wallet + 96 merchant) dipasang ke transaksi & dompet. Deteksi murni Dart `lib/services/brand_icon.dart` (230 kata kunci + alias, pencocokan kata utuh, terpanjang menang, nama kata-umum berkualifikasi) + widget `BrandIcon` fallback ikon lama. Tile poster Beranda 44px berganti ikon brand bila catatan/kategori cocok; baris non-poster dapat tile brand 40px hanya bila terdeteksi (selain itu tampilan lama persis); `WalletArt` menampilkan logo brand (40px di tile dompet 46, badge poster tetap 18) menggantikan badge monogram, fallback monogram/SVG lama. Test `brand_icon_test` (positif/negatif kata utuh). Bump patch dari 2.88.0+320, changelog ID+EN, tanpa dep/migration/logika bisnis.

- **2.88.2+322 (2026-12-17)**: batch audit P1-5 "Beranda & daftar rapi" (murni visual/UX). Default dashboard pengguna belum-pernah-atur dipangkas 14 -> 6 kartu inti (`kDashboardDefaultVisible`: budget/allowance/networth/pace/dream/reminder; sisanya opt-in via Susun, prefs tersimpan tidak di-reset — `resolveDashboardHidden`). Transaksi terakhir Beranda maks 10 baris total + Lihat semua. Grafik periode: sumbu nilai ringkas `amtCompact` (rb/jt/M, ikut mask), gridline, lebar batang maks 28, sorot bucket berjalan (`PeriodBar.isCurrent`), ketuk batang = nominal, judul eksplisit Pengeluaran. TxRow: dedup badge dompet vs tile brand sama, varian default selalu punya tile 40 (brand/kategori/arah), chip pencatat hanya anggota lain. Tile kategori sadar tema `catTileFor` (gelap = tint + ikon diterangkan) di TxRow/Budget/Laporan. Test dashboard/tx_row/home_period diperbarui+ditambah. Tanpa dep/migration/logika bisnis.

- **2.88.5+325 (2026-12-17)**: batch audit P0-3 "Pintu masuk". Alur lama install baru: Splash -> Auth -> consent 4 hal -> intro fitur 4 slide -> workspace -> nama+PIN -> Beranda. Alur baru: Splash -> Welcome 1 layar (3 nilai inti + consent ringkas) -> "Mulai catat" mode tamu ATAU Masuk/Daftar. Guest: `guest_store.dart` prefs JSON lokal (dompet Kas otomatis, catat/ubah/hapus via TxInputSheet yang sama cabang guestOrgId, saldo lokal), banner daftar; fitur cloud menunggu akun (batas jujur). Migrasi: hanya bila login dari banner guest (flag pending) -> dialog -> dompet dicocokkan nama/dibuat, tx dipindah kronologis, `guest_migrated_ids` anti-dobel, data guest dibersihkan sesudah tuntas; login biasa tak melihat data guest. Terdaftar baru: splash auto-setup workspace (pakai yang ada atau buat "Ruangku"+Kas), onboarding selesai otomatis nama dari email, PIN ditawarkan via snackbar (`pin_offer_pending`), fallback OrgSwitcher lama bila gagal. Pengguna lama: sesi/PIN/data tak disentuh, consent/intro lama tetap. Izin notifikasi tetap just-in-time di fitur terkait (tidak diminta di depan). Test `guest_store_test` (Kas otomatis, CRUD lokal, migrasi anti-dobel, welcome consent gate). Tanpa migration/dep baru; RLS/auth tidak dilonggarkan.
- **2.88.4+324 (2026-12-17)**: HOTFIX regresi P1-4 dari screenshot HP Sendy. (1) Konten tab tumpang tindih saat pindah nav: akar `AnimatedOpacity` di dalam `TickerMode(enabled: tab aktif saja)` membekukan fade-out tab keluar (opacity nyangkut 1). Diganti `SsrTabStack` stateful satu AnimationController: hanya tab aktif + tab keluar selama transisi yang terpaint, sisanya `Offstage` (state dipertahankan), pindah beruntun restart dari tab terakhir, reduce-motion instan. Widget test pindah beruntun cepat -> settle hanya tab aktif visible. (2) Insight Mang AI Laporan menampilkan JSON mentah + sisa fence instruksi: `cleanInsightText` baru di `ai_chat_parse.dart` (ekstrak reply, urai bersarang, lenient, buang fence; gagal -> kosong), Laporan memakai di cache+fresh, cache rusak jatuh ke fetch baru, teks tak bersih tak di-cache/ditampilkan. Test `cleanInsightText` 4 kasus. Tanpa migration/dep/logika bisnis.
- **2.88.3+323 (2026-12-17)**: batch audit P1-4 "Motion inti" (murni motion/haptic). Satu token `SsrMotion` (press 120/micro 160/standard 240/sheet 320/screen 400, keluar 70%, enter/exit/move, stagger 28ms maks 6, `SsrMotion.dur` satu pintu reduce-motion); `GlassDuration` dipensiunkan. Widget bersama `ssr_motion_widgets.dart` (`SsrPressable`, `AnimatedAmount` count-up sadar mask, `SsrCrossfade`, `SsrStaggerItem`, centang stroke `SsrSuccessCheck`, peta `SsrHaptics`). Sukses simpan NON-BLOKIR: Lottie partikel 950ms yang di-await pensiun (dep+aset lottie dilepas dari pubspec; file aset lama masih di repo, tak terbundel), centang stroke 240ms+haptic medium, sheet Ollo pop seketika, umpan balik ganda Budget (flash+snackbar) jadi snackbar saja. Shell: indikator tab meluncur + ikon skala, konten tab crossfade+geser searah (state dipertahankan), FAB rotasi 45° saat sheet Aksi Cepat terbuka, stagger QA skala 0,92. Segmented thumb meluncur sungguhan (terukur) + haptic selection. Beranda: count-up surplus/masuk/keluar, meter share + batang grafik animate-in/animate-on-change, kartu dashboard stagger masuk, menu pintasan `SsrPressable`. Skeleton->konten crossfade Transaksi/Laporan/Budget/Dompet (+Beranda existing ditokenkan), shimmer mati saat reduce-motion. Transisi rute iOS-style di tema, sheet token via `sheetAnimationStyle`. Test `ssr_motion_test` baru + segmented ios_chrome disesuaikan. Tanpa migration/logika bisnis; dep berkurang (lottie).


## P0-1 Fondasi aman (2026-12-17, 2.88.6+326)
- Kunci AI bawaan bersama dikeluarkan dari APK: dart-define SSR_NINE_DEFAULT_KEY dihapus dari CI, default provider = server (EF mang-ai-chat JWT+kuota), 9router hanya kunci milik pengguna. Rotasi kunci lama di router + hapus GitHub Secret menyusul SESUDAH rilis ini terpasang (versi lama mati saat rotasi; min-version disiapkan).
- Hapus akun: RPC delete_my_account (migration_36) SECURITY DEFINER auth.uid(); workspace tunggal ikut terhapus, workspace bersama tetap hidup + kepemilikan berpindah. UI Pengaturan: ketik HAPUS + PIN bila ada.
- Privacy policy publik: https://pos-ssr.site/privacy.html, tertaut Pengaturan + Welcome.
- Min-version kill-switch: app_config min_version_* (anon read khusus kunci itu), seed 320 aman, fail-open offline, cache wajib tetap memblokir. Naikkan via update app_config min_version_code.

- **2.88.7+327 (2026-12-17)**: HOTFIX Mang AI lambat/menggantung (laporan Sendy 22:10, jawaban tampil ±2 menit). Akar terbukti: jawaban di ±120 dtk hanya mungkin jalur nine kunci tersimpan (retry diam 60+60 dtk di ai_nine_client; server/zen timeout 30 dtk pasti error), chip membaca provider mentah, kuota/badge ikut mentah. Fix: provider efektif satu sumber (aiEffectiveProviderId: nine tanpa kunci sendiri -> server, chip/kuota/badge benar; kunci sendiri tetap nine), timeout chat 60 dtk, retry diam hanya gagal cepat <20 dtk (server+nine; receipt/vision tak diubah), pagar UI 85 dtk -> kartu error jaringan + Coba lagi, indikator progres teks 15/40 dtk, konteks dipangkas (riwayat 10x300, tanpa duplikat pesan baru, fakta asisten 10 + ringkasan 8), _walletNames timeout 5 dtk. Test fondasi_aman timeout/retry. Tanpa migration/dep; rotasi kunci lama TIDAK dilakukan.

- **2.88.8+328 (2026-12-17)**: HOTFIX ganti model Mang AI jalur 9router (arahan Sendy 22:48 "ganti model harusnya" + "api key tetap"; bukti 22:47 kartu "Koneksi bermasalah [9router] Timeout" sesudah 60 dtk). Benchmark nyata router.pos-ssr.site pakai kunci yang sama dari config opencode HP (nilai kunci tidak dicetak), prompt pendek ID, 2x per kandidat: `fastest` kosong 3,1 dtk (combo reasoning), bzl/* + tokenharbor free kredit habis (503/402/429), sb/google/gemini-3.5-flash-lite median 2,0 dtk (gaya app max_tokens 2400: 1,6 dtk, vision 2,9 dtk), sb/google/gemini-3.1-flash-lite 1,8/1,9 dtk vision 2,6, sb/openai/gpt-4.1-mini 1,6, sb/openai/gpt-4o-mini 4,4/1,9 vision 4,1, sb/anthropic/claude-haiku-4.5 3,0, oc/mimo-v2.6-flash-free 10,7. Default baru `sb/google/gemini-3.5-flash-lite`; tersimpan `fastest`/default lama bermigrasi otomatis (resolveNineModel), pilihan manual lain dihormati, kunci TIDAK diganti/dirotasi, min-version TIDAK dinaikkan. Fallback otomatis rantai gemini-3.1-flash-lite -> gpt-4.1-mini -> gpt-4o-mini (semua vision, scan struk aman; receipt 2 model pertama rantai timeout lama), chat teks anggaran total 75 dtk / percobaan maks 25 dtk, 401/403 langsung berhenti, progres UI "nyoba model lain…" (onFallback -> bubble typing). EF mang-ai-chat TIDAK memakai alias fastest (model free OpenCode + vision nemotron + fallback sendiri) -> tidak diubah. Test migrasi/chain/budget. Tanpa migration/dep/logika bisnis lain.

- **2.88.10+330 (2026-12-18)**: P1-6 Data tak hilang (roadmap audit premium; Sendy "lanjut bro" 00:41) + pindah setting 9router dari chat ke Pengaturan Mang AI (Sendy 00:42). Backup format 2: `local{goals,debts,bills,billPayments,splits}` ikut file JSON/terenkripsi (store prefs masing-masing, `split_store.dart` baru memisahkan load/save patungan dari layar); format 1 lama tetap ter-restore, app lama menolak format 2 jujur (bad-version). Restore gabung entitas lokal per id stabil (`mergeLocalById`, cap store dihormati, entri rusak dihitung), tagihan di-remap dompet per nama (`walletName` ikut ekspor), budget kini benar-benar di-restore (upsert org+kategori+bulan — dulu ikut backup tapi tak pernah pulih). Cap transaksi 2.000 -> 20.000: ekspor berchunk 500 + hitung total server, restore insert chunk 200, keduanya progres UI; terpotong = pesan eksplisit berapa tidak ikut. Restore idempoten transaksi: id asal dipertahankan, dicek ke org tujuan sebelum insert, bentrok PK workspace lain dicoba id baru sekali; kode TX tidak di-mint per baris (backfill bertahap). Impor CSV: file picker (`file_picker` 10.3.3 exact, SAF tanpa izin storage) + tempel lama tetap; alias header keterangan/jumlah/akun, tanggal ISO berjam + dd/MM/yy; pratinjau valid/bermasalah/duplikat, dedup sidik jari tanggal|jenis|nominal|dompet|kategori|catatan terhadap data live rentang file + dobel di file (per lineNo), cek gagal/offline = tak ada yang dilewati diam-diam. Setting provider: sheet 9router/Server/Zen + key/base/model dicabut dari `ai_chat_screen`, jadi `AiProviderSettings` di Pengaturan Mang AI (perilaku simpan identik, key tak disentuh); chip chat label saja, label segar sepulang pengaturan. KEPUTUSAN sinkron cloud target/utang/tagihan/patungan: TIDAK dikerjakan batch ini — butuh 4 tabel + RLS workspace + migrasi yang harus dijalankan manual + aturan konflik dua HP; risikonya data, bukan sekadar kode. Lantai backup lengkap menutup kehilangan saat ganti HP; sinkron cloud sisa eksplisit untuk batch tersendiri. Keterbatasan: patungan membawa userId peserta apa adanya (akun beda = nama peserta bisa tak terpetakan); entitas lokal melebihi cap store saat gabung dihitung dilewati; dedup CSV sidik persis — pembelian identik sah di hari sama yang sudah tercatat akan dianggap duplikat. Test: backup format2 round-trip/format1/bad-version/merge idempoten+cap/backup_id+cappedCount, CSV alias+baris rusak+dedup+fingerprint, widget `ai_provider_settings_test`. BELUM TERVERIFIKASI di HP: backup->restore nyata, impor file dari storage, chip chat + gear.
- **2.88.9+329 (2026-12-18)**: P0-2 Offline tulis (roadmap audit premium; Sendy "lanjut" 00:17). Outbox persisten prefs JSON (`tx_outbox_v1`, pola guest_store, tanpa SQLite/dep/migration): catat/edit/hapus yang gagal jaringan masuk antrean FIFO id transaksi uuid client — kolom `transactions.id` uuid PK membuat retry idempoten (cek id sebelum insert; konflik 23505 dicek id/source_hash, sudah tercatat = selesai, tidak dobel). Semua jalur tulis melewati `TransactionService.add/update/delete` (manual, Ollo, suara, scan, AI chat, auto-track notifikasi, NFC, import, migrasi guest) sehingga satu titik sisip menutup semua; restore backup insert langsung TIDAK lewat outbox (operasi massal online, dicatat keterbatasan). Coalesce: create+update gabung payload, create+delete batal total, update+delete jadi delete. Optimistic UI: overlay di list/listMonth/listByWallet/listMonthPage halaman pertama/getById (termasuk tanpa cache bulan itu), chip "Menunggu sinkron"/"Gagal sinkron" kedua varian TxRow, banner shell + dialog gagal (coba lagi/buang per catatan), saldo dompet + agregat monthMix ikut delta antrean (update/delete delta hanya bila snapshot cache ada — tanpa snapshot banner jadi penanda jujur). Flush: start app, netOnline kembali, enqueue, backoff 15/30/60/120/300 dtk; jaringan + JWT kedaluwarsa (PGRST301) = retry, penolakan server (FK dompet terhapus 23503, RLS 42501, baris hilang TX_GONE) = gagal permanen tertandai + lanjut operasi berikut, tidak hilang diam-diam. Keterbatasan jujur: deteksi online pasif (hasil panggilan nyata, tanpa plugin konektivitas) — flush juga dicoba berkala backoff; edit/hapus pending yang tanggalnya jauh di masa lalu bisa memicu halaman berikut Transaksi (dedupe id dipasang); konflik edit dua perangkat = last-write-wins saat sinkron (tanpa versioning server). Test baru `tx_outbox_test` (coalesce, FIFO, stop jaringan, gagal permanen, retry idempoten, klasifikasi, overlay, delta, round-trip JSON). API key/min-version/harga/receipt/Lynk tidak disentuh. BELUM TERVERIFIKASI di HP: mode pesawat catat->online, edit/hapus pending, banner/dialog gagal.

- **2.88.11+331 (2026-12-18)**: P2-7 Harga & paywall (roadmap audit premium; Sendy "Gas skema A bro" 01:23). Harga skema A: 6 bulan Rp30.000 tetap, 1 tahun Rp120.000 -> Rp49.900 (~Rp4.158/bln, hemat 17% vs 6 bln), permanen Rp133.000 -> Rp99.000 sekali bayar; Lynk Rp15.000 di luar app tidak disentuh. Sumber kebenaran `plan_pricing` diperbarui migration_37 (upsert aditif, dijalankan via Supabase Management API + terbaca balik 30000/49900/99000); QRIS dinamis mengikuti price_idr server, pengguna sudah bayar masa aktif/haknya tidak berubah. Client fallback harga skema A (`pro_pricing.dart`) tampil saat fetch gagal/offline dengan catatan jujur harga bisa berubah online + nominal QRIS selalu dari server; kartu paket per-bulan + badge Hemat 17% dihitung dari harga tampil, durasi/manfaat lokal ID/EN (benefits server ID-only tak lagi ditampilkan), expiry permanen 9999 dikenali. Trial Pro 14 hari sekali per akun server-side: RPC `start_pro_trial`/`trial_eligibility`, entitlement source=trial jalur org_plan yang sama (semua gate server terbuka), unique index anti-ulang, pernah Pro (entitlement/QRIS lunas/owner org Pro) ditolak TRIAL_USED, bukan owner TRIAL_NOT_OWNER jatah tak hangus, double-tap idempoten, habis kembali Gratis data utuh; mulai eksplisit dari paywall dengan konfirmasi tanggal berakhir tanpa kartu/auto-bayar, sisa hari tampil paywall + label Profil. plan_status diperluas kunci trial (kunci lama + source vip dipertahankan, app lama aman). requirePro: ekor teks lokal tr() + alasan gate jadi banner paywall tak hilang tertutup halaman. Gate lokal fallback + ekspor PDF + label Profil kini lewat plan_status agar trial/VIP terbaca (sebelumnya org.plan saja). Paywall stagger SsrMotion 28ms maks 6 reduce-motion instan. RLS CI kini menerapkan migration_26+37 + T43 (harga, trial mulai/idempoten/habis/ulang/bukan-owner/anon). Test baru pro_pricing + billing_paywall widget (fallback tanpa server). BELUM TERVERIFIKASI di HP: mulai trial nyata + tampilan paywall.
- **2.88.12+332 (2026-12-18)**: Sinkron cloud target/utang/tagihan/patungan (sisa eksplisit P1-6; Sendy "lannut ke fitur lain aja" 01:51). migration_38 (aditif, dijalankan via Supabase Management API + verifikasi katalog: 4 tabel `savings_goals`/`debt_records`/`recurring_bills`/`bill_splits`, RLS aktif, policy member ALL pola wallets/budgets, grant anon dicabut, trigger LWW; re-apply idempoten): baris per entitas per workspace, PK (org_id,id), payload jsonb = toJson model lokal (riwayat bayar tagihan ikut payload.payments), updated_at cap client, deleted_at tombstone. Id client uuid stabil: generator baru uuid v4; id warisan timestamp/'g...' dinormalisasi uuid v5 deterministik per jenis+id lama sehingga migrasi/restore dari salinan yang sama tidak menggandakan di perangkat mana pun. Lokal kini per-workspace (prefs `<kunci>@<org_id>`, tamu `@guest-local` tak pernah sinkron, kunci lama diadopsi workspace aktif pertama); store tak lagi memotong daftar (cap buat tetap di layar/restore) agar entitas perangkat lain tak terhapus truncasi; cap riwayat bayar 200->1000. Aturan konflik: last-write-wins per entitas berdasar updated_at; hapus=tombstone, tombstone lebih baru menang atas salinan hidup lebih tua (trigger server menolak update lebih tua, jadi push basi tak menimpa); seri: lokal kotor dipertahankan lalu didorong, selain itu server menang; warisan/restore belum sinkron cap dasar epoch (kalah dari cloud lebih baru, tetap naik bila cloud kosong; restore sesudah sinkron tak dobel per id). Siklus: pull+gabung+push saat app start/ganti workspace/online kembali/perubahan lokal; offline = antre dirty-flag+updated_at persisten terkirim saat online, tx outbox tak disentuh; gagal sinkron data lokal utuh + bar tenang di shell (antre/gagal, ketuk coba lagi), tanpa banner berisik. Backup format 2 tetap; entitas tamu ikut pindah+naik cloud sesudah migrasi guest disetujui. RLS CI menerapkan migration_38 + T44 (member CRUD 4 tabel, upsert id sama tak dobel, tombstone tak bangkit, non-member kosong+insert ditolak, anon permission denied). Test baru entity_sync_logic (uuid v5 vektor, dedup migrasi, LWW, tombstone, baseline restore, antre offline) + entity_sync_store (scope workspace, adopsi warisan, tamu->akun, riwayat tagihan, tombstone antre). Keterbatasan jujur: cap updated_at dari jam client (jam perangkat miring bisa memenangkan edit lama); riwayat bayar LWW menyatu dengan tagihannya; entitas warisan diadopsi workspace aktif pertama (bukan per asal-usul); pull mengambil semua baris workspace (kecil: cap puluhan). BELUM TERVERIFIKASI di HP: naik cloud nyata, dua perangkat, ganti workspace, offline->online.
- **2.88.13+333 (2026-12-18)**: Icon empty-state hasil generate image model untuk semua menu kosong (Sendy screenshot Utang/Langganan/Budget 06:17, "generate icon yg ada di background tiap menu ini pake ai models lu, jangan pake coding", lalu Gas "Pasang sekalian generate semua menu kosong lain" 06:21). 10 ilustrasi soft 3D clay emerald/mint/emas/krem digenerate image model (bukan SVG/coding), latar hitam dihilangkan flood-fill jadi PNG transparan terverifikasi mode gelap+terang, dioptimasi 512px total 399.747 byte di `assets/illustrations/gen_*.png`: utang (dompet+koin+catatan+panah bolak-balik), langganan (kalender+panah berulang+lonceng), budget (celengan+ring chart), dompet (dompet kartu), laporan (grafik batang), transaksi (struk+panah masuk/keluar), workspace (amplop undangan+anggota), target (toples koin+bendera), tagihan (lembar tagihan rumah+segel centang+lonceng), patungan (struk terbelah dua+simbol bagi). Mapping 28 pemakaian: tiap menu gambarnya sendiri (sebelumnya berbagi: utang pakai icon dompet, langganan pakai laporan, budget/tagihan/target satu gambar); keadaan belum-ada-workspace di semua layar -> workspace; pengumuman -> workspace (amplop); impor CSV -> transaksi; kartu tabungan Budget + kekayaan bersih + target -> target; daftar undangan kosong -> workspace. EmptyView kini cabang Image.asset untuk .png tinggi 150 (SVG tetap 120), kontainer kosong Transaksi 260->340 agar tak overflow; kartu tabungan (64) dan undangan (110) Image.asset langsung. SVG lama empty_budget/empty_dompet/empty_laporan/empty_riwayat/empty_transaksi/empty_undangan/savings dihapus sesudah grep bukti nol referensi; wallet_*.svg + cat_*.svg tetap (masih dipakai). Logika bisnis tidak disentuh. BELUM TERVERIFIKASI di HP: tampilan icon di menu kosong nyata + mode terang.
- **2.88.14+334 (2026-12-18)**: Asisten suara hybrid Indonesia+AI (screenshot Sendy 06:43 omongan Indonesia jadi "Morgan Lewis"; Gas "hybrid: Indonesia dulu + AI buat hasil akhir" + "full animation di tengah display" 06:46). Akar: voiceLocaleAttempts=[null,'id-ID'] dan loop berhenti di start pertama sukses (default Inggris), id-ID tak pernah dicoba. Fix: attempts ['id-ID','id_ID',null] di sheet suara + mic tx_input, retry otomatis locale berikutnya bila recognizer menolak bahasa (language_not_supported/unavailable, mapping native Kotlin+Java) sebelum ada caption. Sheet suara naik 92% display: orb berdenyut + waveform 28 bar dari RMS recognizer nyata (onRmsChanged dikabelkan throttle 50ms, fallback denyut halus, reduce-motion statis), caption satu teks (dobel caption+preview dihapus). Rekaman WAV PCM 16kHz mono maks 30dtk via AudioRecord native (Kotlin+Java, cache app, dihapus sesudah proses/batal) dikirim sekali saat Stop & Proses ke model AI provider efektif 9router (Gemini, part input_audio wav format OpenAI-compatible terdokumentasi Google; pass-through 9router BELUM TERVERIFIKASI di HP) minta JSON ketat {transcript,amount,type,category,wallet,title} divalidasi keras klien (kategori/dompet harus persis daftar user). JSON rusak -> parse lokal transkrip AI; AI gagal/timeout 25dtk/offline/rekaman bisu (mic konflik OEM, peak<=600)/provider server-Zen -> parse on-device id-ID. EF mang-ai-chat TIDAK diubah: deploy + audio gateway tak terbukti dari sini, user server jatuh on-device (jujur, bukan pura live). Draft berlabel sumber AI/Perangkat. Tes unit locale/retry/RMS + validasi JSON/fallback AI. BELUM TERVERIFIKASI di HP: caption Indonesia live, gelombang ikut keras-lembut, AI 9router menerima audio, mic konflik rekaman di device Sendy.
- **2.88.15+335 (2026-12-18)**: Fix asisten suara dari vonis HP Sendy 07:16 atas +334 (screenshot full animation, waveform titik datar, err:no_match/st:dengar/id-ID, tombol Coba Lagi; "gagal"). Diagnosis: locale id-ID terbukti dicoba (diagnostik), recognizer no_match + RMS datar = mic conflict nyata — AudioRecord merebut mic, recognizer dengar senyap; lubang +334 jalur error membuang rekaman (yang berisi suara) dan dead-end Coba Lagi, AI tak pernah dicoba. Fix: rekaman sumber audio utama (start sebelum recognizer), waveform/orb dari level PCM AudioRecord native sendiri (onLevel peak per buffer throttle 50ms, post main thread, Kotlin+Java; normalizePcmLevel skala akar; reduce-motion tetap statis), error recognizer apa pun / status done kosong / recognizer gagal start -> otomatis _process AI dari rekaman (state Memproses suara), Coba Lagi hanya rekaman bisu (peak<=600) + caption kosong atau AI gagal + caption kosong, diagnostik err:.../st:dengar/id-ID dipertahankan. Stop & Proses tetap selama listening walau caption kosong. Caption live id-ID tetap bonus, fallback parse caption, label Sumber hasil AI/Perangkat tetap. Cek alternatif: EXTRA_PREFER_OFFLINE dan EXTRA_SPEECH_INPUT_*_SILENCE_LENGTH TIDAK ada di intent (grep workflow) — bukan penyebab, tak diubah. Tes unit voiceErrorAction (bersinyal->AI, bisu->retry) + normalizePcmLevel. BELUM TERVERIFIKASI di HP: gelombang gerak dari PCM, AI 9router menerima audio (rantai belum pernah terbukti), draft hasil akhir.
- **2.88.16+336 (2026-12-18)**: Fix asisten suara putaran 3 dari vonis HP Sendy 10:24 atas +335 (terpasang, masih gagal persis sama: waveform datar, err:no_match/st:dengar/id-ID, tombol cuma Coba Lagi). Kesimpulan: peak rekaman <=600 DAN recognizer no_match — AudioRecord + SpeechRecognizer bersamaan di POCO/MIUI membuat DUA-DUANYA bisu, bukan salah satu menang. Fix sheet utama mode REKAMAN-SAJA: startRecord(onLevel) saja, recognizer tidak dijalankan selama rekaman; waveform/orb dari onLevel PCM; auto-stop hening VoiceSilenceTracker (bicara peak>1200 lalu level rendah 1,6 dtk) + batas maks 20 dtk (tracker + Timer jaring pengaman); caption live diganti status jujur berhenti-otomatis; Stop & Proses tetap sepanjang listening. Proses: rekaman bersinyal -> AI jalur sama; AI gagal/offline -> error jujur voice_err_ai + diagnostik err:ai_gagal/peak:<n>; rekaman bisu -> err:bisu/peak:<n>; file gagal dibaca -> err:rekam_gagal/peak:<n>. startRecord gagal -> fallback SEQUENTIAL recognizer-saja caption id-ID lama (isAvailable tak lagi menggagalkan sheet bila rekaman bisa). tx_input_sheet tidak diubah. Native Kotlin/Java tidak disentuh (onLevel +335 cukup; handler Dart didaftarkan sebelum startRecord). Tes unit VoiceSilenceTracker (belum bicara, hening 1,6 dtk, geser jendela, ambang ketat, maks 20 dtk, reset). BELUM TERVERIFIKASI di HP: waveform gerak dari rekaman-saja, auto-stop hening, AI 9router menerima audio (rantai belum pernah terbukti), draft hasil akhir.

- **2.88.17+337 (2026-12-18)**: Motion AI Energy (Sendy "lanjut ke motion design" 12:16; adaptasi orisinal pola referensi Threads @nazrielnr, tanpa aset/brand penulis, caption referensi sendiri bilang motion-nya bikin lag jadi versi ini sengaja ringan). Widget bersama baru `lib/widgets/ai_energy.dart`: `AiEdgeGlow` overlay IgnorePointer+RepaintBoundary cahaya spektrum keliling tepi (SweepGradient berputar 7dtk, 3 lapis stroke blur mask, TANPA BackdropFilter baru) hanya saat AI bekerja — voice sheet listening/processing dan Mang AI `_sending` — fade token sheet/keluar 70%, reduce-motion glow statis tipis tanpa hue berjalan dan loop controller berhenti; `AiStatusMorph` fade+blur+slide 240ms untuk status voice (per fase) dan teks typing Mang AI (per tahap/fallback); `AiHeadlineReveal` sapuan gradien+blur menurun sekali saat sheet suara muncul; `AiSpringEntrance` overshoot kecil 420ms voice sheet; `AiEnergyRing` cincin spektrum tombol kirim Mang AI hanya saat `_sending` (fungsi stop tidak dibuat karena memang belum ada; ikon morph kirim->auto_awesome). Voice: halo orb + halo per bar waveform mengikuti level PCM asli (`aiEnergyHaloAlpha`). Mang AI: prompt bar kapsul existing dapat FocusNode — fokus = AnimatedPadding naik 6px + glow lembut tepi bawah kapsul; Scaffold dibungkus Stack edge glow. Logika voice/AI/provider/model/harga/API key/min-version/P2-8 tidak disentuh; rainbow hanya penanda energi AI, tema app tidak berubah; tidak ada await animasi, loop dekoratif hanya edge glow + ring saat AI aktif. Tes `ai_energy_test` (aktif hanya saat bekerja, alpha halo, opacity glow, morph status, reduce-motion headline). BELUM TERVERIFIKASI di HP: rasa glow/spring/halo, prompt bar fokus, reduce-motion nyata.
- **2.88.18+338 (2026-12-18)**: Liquid Glass + Poles Visual AI (vonis HP Sendy atas +337 12:42: aman tapi kurang menarik — edge glow terlalu tipis/dim, orb mint flat, waveform kecil, ruang hitam kosong, headline polos; Gas "batch liquid glass + poles visualnya"). `AiLiquidGlassPanel` baru di `ai_energy.dart`: membran translucent dari atas voice sheet, tepi bawah sine-wave CustomPaint (envelope tengah) + rim iridescent cyan/violet + sorotan kaca, amplitudo gelombang dari level PCM asli (`aiLiquidWaveAmplitude`), menjepit 200->80px seperti lensa saat processing (`aiLiquidPanelHeightFactor`), TANPA BackdropFilter, RepaintBoundary, loop berhenti saat idle, reduce-motion statis. Orb mic kaca berlapis (radial mint terang kiri-atas -> teal gelap, cincin putih tipis, highlight elips, halo lebih besar), waveform bar 6.5px tinggi maks 84 gradien mint->cyan + halo lebih kuat, edge glow lapis (30/.10, 15/.18, 5.5/.34, 2.6/.78), headline gradien mint->cyan->violet MENETAP sesudah sapuan, komposisi panggung tengah-atas. Mang AI: glow prompt bar alpha .5 blur 26, border fokus 2px, cincin tombol kirim lebih terang. Logika rekam/auto-stop/AI/chat/provider/harga/API key/min-version/P2-8 tidak disentuh. Tes baru amplitudo/faktor panel/alpha glow/widget menjepit. BELUM TERVERIFIKASI di HP: rasa liquid glass, keterbacaan headline di bawah membran, lag saat gelombang+waveform jalan bareng, reduce-motion nyata.

- **2.88.19+339 (2026-12-18)**: Ringan + Draft Glass (vonis HP Sendy atas +338 13:41: ss1 asisten suara BERAT dan masih sederhana — garis gelombang memotong headline, orb mint raksasa flat dengan tanda hitam kecil (spinner onPrimary gelap), waveform titik flat saat memproses, ruang hitam kosong, tombol abu mati; ss2 perintah alur suara->proses->draft motion canggih glass style). PERFORMA: edge glow 4 lapis blur (sigma 16.7+8.3+3.1) -> 2 lapis 1 blur sigma 4; waveform 28 AnimatedContainer+28 boxShadow blur -> satu CustomPainter AiWaveform (1 halo gradien, bar tanpa blur); panel liquid 200->132px, painter 5 draw -> 3 (gelombang kedua+gloss+blur rim dibuang), amplitudo maks 34->21; loop dekoratif terkuantisasi ~30fps (aiQuantizedPhase); blur ImageFiltered status morph + headline dibuang; setState level di-throttle ~30fps (tracker hening tetap tiap callback); pulse berhenti total di luar listening-belum-ada-level; orb 148->118, cincin 3->2, shadow blur maks 72->30. VISUAL: headline di bawah tepi gelombang (ruang aman 104px), chip contoh ucapan, spinner putih + ikon mic jelas, waveform bernapas saat memproses (aiWaveBarLevel), tombol memproses gradien mint hidup. MOTION: satu sheet berkesinambungan showVoiceFlowSheet — fase draft di sheet yang sama (AiSpringEntrance), VoiceDraftBody bersama sheet mandiri; draft AiGlassCard (gradien translusen+rim 1px, tanpa BackdropFilter), nominal 34px menonjol, chip dompet/kategori, baris AiStaggerIn 45ms, tombol Edit glass/Simpan mint. Logika rekam/auto-stop/AI/provider/model/harga/API key/min-version/P2-8/bottom nav/Mang AI tidak disentuh. Tes: batas lapis glow/blur, kuantisasi fase, napas waveform, panel 132->59.4. BELUM TERVERIFIKASI di HP: rasa ringan/FPS nyata, morph draft, keterbacaan glass, reduce-motion nyata.

- **2.88.20+340 (2026-12-18)**: Bersih Mang AI (permintaan Sendy 15:05, screenshot ikon kunci dilingkari): IconButton vpn_key 'Pengaturan AI' di header Mang AI dihapus beserta fitur native-nya total — AiSettingsActivity.kt dihapus, case openSettings + komentar di AiFlutterBridge.kt dihapus, injeksi manifest activity di apk.yml dihapus, aiOpenSettings() mati di ai_cli_client.dart dihapus, README native dibersihkan. Chip label provider (9router/server/zen) di atas composer dihapus + SizedBox-nya; state _providerId/_providerLabel + fetch/refresh-nya ikut dibuang karena hanya untuk chip. Runtime Zen (hasKey/complete/ZenProvider/AiKeyStore), logika provider/9router/server, kunci tersimpan, model, kuota, suara, harga, min-version, P2-8 tidak disentuh. Ikon tune (Pengaturan Mang AI) + psychology (memori) + chip PRO tetap. Tes baru mang_ai_bersih_test (pindai sumber: nol vpn_key/openSettings/AiSettingsActivity/chip provider, tune+psychology tetap). BELUM TERVERIFIKASI di HP: tampilan header tanpa kunci, composer tanpa chip.

- **2.88.21+341 (2026-12-18)**: Header Beranda monokrom N2/O2 + ikon clay (Sendy memilih mockup FigCraft N dark/O light 15:35 "ini bagus tinggal gua mau rapihin lagi" + "ini juga", arah monokrom murni 15:33 "mode darknya gua ngga mau ada aksen hijaunya, dan light pun sama pure hitam dan putih aja", ikon clay generate image AI dipilih 15:43 "Pasang set clay ini, Gas bangun bro"). Header diganti: avatar lingkaran monokrom (putih huruf hitam di dark, hitam huruf putih di light), 3 ikon clay aset generate (chat Mang AI bubble spark, tema bola bulan-matahari, mata iris glossy) tile putih kontras radius 12 agar terbaca dua mode, mata tersembunyi = redup + coret; judul besar Beranda dihapus diganti eyebrow BERANDA di kartu; kartu sapaan satu permukaan radius 24 (eyebrow letter-spaced, sapaan waktu + nama depan workspace, sub-sapaan, hairline, ringkasan hari ini data asli, pill workspace titik monokrom; tap kartu tetap sheet transaksi hari ini); baris workspace terpisah dihapus (pindah ke kartu); segmented periode ramping radius 18 tinggi 36 pil terpilih putih teks hitam (dark) / hitam teks putih (light) via override warna SsrSegmented (pemakai lama tak berubah), Kalender tetap pil terpisah bisa ketuk ulang. Nol aksen hijau/emerald/mint di header. Perilaku dipertahankan: chat membuka Mang AI, ikon tema membuka Pengaturan (perilaku lama), mata toggle mask saldo, avatar tap profil, periode/Kalender persis. Kartu Surplus/grafik/daftar/logika bisnis/Mang AI/voice/harga/API key/min-version/P2-8 tidak disentuh. Aset clay_chat/clay_theme/clay_eye.png 256px di assets/illustrations. Tes baru header_monokrom_test (pindai sumber + aset ada). BELUM TERVERIFIKASI di HP: tampilan header dark/light, keterbacaan ikon clay ukuran kecil, sapaan nama.
- **2.88.22+342 (2026-12-18)**: Layar PIN security E2 Neon Ring (Sendy memilih mockup FigCraft E 16:22 "yg ini bagus tapi kurang center ikon nya", minta rapihin, lalu Gas pasang E2 16:38). Restyle lock_screen saja: eyebrow KEAMANAN, ring outline ganda + tile + ikon gembok clay generate image AI (clay_lock.png 256px, offset koreksi -6/+1.5 dari pusat ring agar center visual, sama dengan mockup terverifikasi), judul Terkunci 32, kapsul pill PIN 208x16 isian mengikuti digit, keypad radius 24 gap 16 angka center, baris bawah biometrik (bila aktif) + 0 + hapus outline tekan-lama bersihkan. Dark hitam ring putih keypad glass gelap; light cermin putih ring hitam keypad abu muda; monokrom murni nol hijau dua mode. Perilaku persis: verifikasi PIN 6 digit otomatis, salah PIN, lockout + ticker, biometrik otomatis sekali + manual, navigasi unlock. PinField/PinPad bersama (budget/settings/onboarding) tidak disentuh. Header +341/Mang AI/suara/harga/API key/min-version/P2-8 tidak disentuh, tanpa BackdropFilter. Tes baru pin_e2_test (pindai sumber + aset ada). BELUM TERVERIFIKASI di HP: tampilan PIN dark/light, center ikon, rasa keypad.

- **2.88.23+343 (2026-12-18)**: Performa unlock -> Beranda (vonis HP Sendy 17:01 atas +342: "setelah masukin pin loading masuk ke beranda lama, lemot"). Diagnosa dari kode, 4 akar: (1) SsrTabStack membangun 4 tab frame pertama — initState Transaksi (1 query+favs), Budget (3 query sekuensial), Laporan (figures+wallets+tx sekuensial + 12 RPC monthMix year-flow + insight AI) berebut network/CPU dengan Beranda, total ~30 request Supabase bersamaan; (2) Beranda _load menunggu Future.wait 12 query sekaligus (hist 12 bulan 500 baris, listMonth penuh duplikat halaman, 3 RPC month figures, gamifikasi, wallet+balances, limits, bills/debts/goals lokal) sebelum setState pertama — skeleton menunggu query TERLAMBAT, cache-first hanya pill Month bila cache ada; (3) MainShell initState langsung menembak EntitySync.syncNow (pull+push cloud), TxOutbox flush, rescan shade, pengumuman; (4) PBKDF2-HMAC-SHA256 100k iterasi package cryptography Dart murni (tanpa cryptography_flutter) memblokir main isolate — terukur 100k HMAC-SHA256 Dart JIT ~995 ms di POCO (AOT lebih cepat tapi tetap ratusan ms macet, pill PIN berhenti). Kandidat dicek bukan akar: ikon clay 256px ~35KB (decode murah, kini cacheWidth sesuai tampil), chart bars digambar sesudah data, stagger per kartu sesudah tampil, build O(n) sudah memo identity, tak ada FutureBuilder, restyle PIN +342/header +341 tak menambah beban (beban lama baru terasa). Perbaikan: SsrTabStack lazy-build (tab dibangun saat pertama dipilih, state awet sesudahnya; _reloadAll hanya reload tab aktif + tandai kotor jadi kompatibel); Beranda dua fase (inti transaksi+angka hero tampil dulu — 2 request pill Month — fase berat hist/listMonth/prev-figures/gamifikasi/wallet/limits/bills/debts/goals baru dimulai sesudah inti agar tak berebut, kartu menyusul setState akhir sama, indeks futs dipertahankan, pill non-bulan barRows tetap fase inti agar hero eksak); kerja latar shell ditunda 700 ms sesudah frame pertama (listener tetap sejak awal, timer dibatalkan di dispose); PBKDF2 via compute isolate latar (algoritma/iterasi 100k/hasil hash identik, perilaku PIN/lockout/biometrik tak berubah); cacheWidth clay lock 176 + header/mata 108. Tampilan PIN E2/header monokrom, harga/paywall/Lynk, API key/GitHub Secret/min-version, P2-8, Mang AI, suara tidak disentuh; tanpa animasi dekoratif baru, tanpa BackdropFilter. Tes baru perf_unlock_test (widget lazy tab + pindai sumber dua fase/tunda sync/PBKDF2 isolate). BELUM TERVERIFIKASI di HP: rasa unlock -> Beranda, kartu menyusul tanpa kedip mengganggu, tab lain pertama dibuka, sinkron tetap jalan.

- **2.88.24+344 (2026-12-18)**: Profil full hitam-putih + ikon clay + foto profil (Gas Sendy 18 Des dari 3 screenshot Profil +342 semua menu hijau tua di kartu putih; aset sheet clay + maskot disetujui "Pasang semua ini, Gas bangun bro"). 36 ikon clay hitam-putih hasil generate image AI (3 sheet grid 4x3, dipotong per sel flood-fill latar transparan, grayscale murni, 256px, `assets/illustrations/clay_profil_*.png`) dipasang ke 39 menu Profil + toggle Samarkan dalam tile putih kontras radius 12 pola header +341 (cacheWidth 108); Bantuan memakai ulang ikon info (tentang), Kirim masukan memakai ulang nodes undang, Bagikan memakai anggota, Privasi memakai gembok PIN (menu di kode tanpa ikon sheet khusus). Layar Profil monokrom murni dark/light nol hijau: avatar inisial, chip Pro, chip Menyala pelacakan, badge pengumuman, toggle Samarkan, label+ikon seksi, back/search, aksi dialog semua hitam-putih/abu; menu, urutan, dan perilaku tiap menu persis sama. Foto profil baru (`lib/widgets/profile_avatar.dart`): ketuk avatar Profil -> sheet grid 8 maskot clay (`clay_maskot_*.png`: kucing kacamata, burung hantu, robot, panda koin, rubah syal, astronot, beruang topi, katak mahkota) / Unggah foto pribadi dari galeri (image_picker existing, maks 512px, disalin ke folder dokumen app lokal saja, TIDAK diunggah server) / Pakai inisial; pilihan persisten SharedPreferences `profile_avatar_choice` (`initial`|`maskot:<nama>`|`photo:<path>`), izin galeri ditolak = pesan sopan ID+EN, avatar terpilih ikut header Beranda mengganti inisial. Tanpa dep/migration baru, tanpa BackdropFilter/animasi berat; PIN E2, header selain avatar, perbaikan performa +343, Mang AI/suara, harga/paywall/Lynk, API key/GitHub Secret/min-version, P2-8 tidak disentuh. Tes baru `profile_mono_test` (aset ada, nol hijau Profil, 39 menu utuh ber-clay, persistensi+lokal, avatar Beranda, cacheWidth). BELUM TERVERIFIKASI di HP: Profil dark/light nol hijau, ikon terbaca, pilih maskot, unggah foto, balik inisial, restart pilihan awet, avatar Beranda ikut, menu tetap jalan.

- **2.88.25+345 (2026-12-18)**: Kartu debit Beranda + tumpukan kartu Dompet + ikon app kucing clay + ikon kategori clay hitam-putih (Gas Sendy 18 Des 18:33 "gas semuanya" + "pastikan lu siapkan untuk tema gelap dan terang"; acuan 5 gambar generate disetujui). (1) Beranda: kartu surplus gradient Tema Kartu diganti kartu debit datar `DebitSurplusCard` di posisi sama bawah pill Hari/Minggu/Bulan/Tahun/Kalender, grafik pengeluaran tetap; gelap kartu hitam teks putih, terang kartu putih teks hitam, nol hijau; SSR SPACE/DEBIT serif Fraunces, maskot `clay_maskot_kucing.png` existing dalam lingkaran, chip+contactless elemen UI, pola gelombang crop acuan `debit_wave.png` tint tema, hairline+radius 20; angka dinamis label SURPLUS/DEFISIT + nominal serif + Selisih periode + Masuk/Keluar ketuk sheet lama + nama pemegang (nama workspace bila ada, fallback SENDY SYAH) + bar share/persen kecil B/W; samarkan nominal + ganti periode + ketuk nominal ke Laporan persis lama, logika/query/hitungan tidak berubah. (2) Dompet: daftar baris diganti `WalletCardStack` tumpukan vertikal overlap (strip atas 68dp nama+tipe+logo terlihat untuk ketuk, kartu terbawah/front penuh saldo serif + SSR SPACE DEBIT + gelombang), total aset atas + form Dompet baru bawah + strip komposisi tetap, ketuk masuk detail persis lama, semua dompet tampil; logo brand existing (+321) di lingkaran pojok kanan atas dimonokromkan grayscale (gelap + invert = logo putih kartu hitam, terang = logo hitam kartu putih), tanpa brand fallback inisial B/W, ikon kecil kiri hilang. (3) Ikon app kucing clay lingkaran latar hitam semua density + adaptive foreground transparan safe-zone + monochrome siluet + background #000000 (pola +319). (4) Ikon kategori 10 clay B/W dari sheet terang+gelap (slice per tile pad warna tile, grayscale murni terverifikasi, 256px, `clay_cat_<kunci>_light/dark.png`) varian ikut tema di semua permukaan ikon kategori: halaman Kategori, pemilih kategori sheet catat + Ollo, daftar transaksi (TxRow + TransactionItem), budget, rekap laporan, target nabung, draft suara; custom/tak dikenal fallback Lainnya/tag, meta ikon kustom user tetap menang; halaman Kategori titik warna jadi tangga abu + Simpan/+/Kembalikan bawaan/back/hapus hitam-putih ikut tema, perilaku tambah/hapus/simpan/reset tidak berubah; emoji kategori di chip/dropdown dibuang. Tanpa dependency baru, tanpa BackdropFilter/animasi berat, cacheWidth Image.asset; PIN E2, header +341, Profil +344, perf +343, Mang AI/voice, harga, API key/min-version, P2-8 tidak disentuh. Tes baru `debit_stack_clay_test` (widget kartu debit + tumpukan dompet + ikon clay dark DAN light, grayscale nol hijau, samarkan nominal, strip ketuk, pemetaan 10 kategori + fallback, aset ada, pindai sumber permukaan). BELUM TERVERIFIKASI di HP: kartu debit dark/light + ganti periode + samarkan, tumpukan dompet banyak dompet scroll + ketuk strip + logo terbaca, ikon launcher/adaptive/themed di launcher, ikon kategori dark/light semua permukaan, halaman Kategori B/W.
- **2.88.26+346 (2026-12-18)**: Reports/Saving/Wallets/Quick/Nav clay hitam-putih + perf scroll semua UI (Gas Sendy 18 Des 19:25 dari 5 screenshot +345; Beranda light/dark + Wallets design dipuji, jangan diubah rasanya). Aset 13 slice dari 4 sheet generate disetujui (robot+sparkle, transfer, jar, quick 5, nav 5; flood-fill gradien + closing + inpaint, grayscale murni, ikon 192px jar 384px, transparan). (1) Reports: Insight robot clay 46 cacheWidth138, tile lavender + emoji robot di string dibuang; Likely transfers ikon transfer clay; donut bulan + donut rekap tangga abu, bar 12 bulan ink/abu, tombol export tile B/W, expand link ink, empty clay_nav_reports; nominal masuk/keluar semantik tetap; kategori clay +345 tetap; TxRow slivers lazy onTap yang hilang dipulihkan + ValueKey. (2) Saving goals: jar clay B/W ganti gen_target, tema monokrom lokal (primer ink untuk Create/Save/switch/fokus/back/outlined), progress ink; form/perilaku tetap; kartu tabungan Budget ikut jar + cacheWidth192. (3) Wallets: design utuh, animasi klik tekan 0,985/turun 2px -> angkat 1,015/naik 6px/bayangan menguat 150ms lalu detail, haptic light, reduce-motion langsung, strip tetap ketuk, scroll bebas. (4) Quick Actions: 5 ikon clay tile abu/charcoal, label Expanded tak terpotong kiri, sheet gelap/terang, aksi tetap. (5) Bottom nav: 4 tab + tombol tengah clay, aktif pill ink hitam/putih + skala/opacity, nol hijau. (6) PERF akar terukur dari kode: Beranda ListView(children) semua seksi dibangun frame pertama -> ListView.builder closure seksi lazy + RepaintBoundary debit/grafik + AnimatedContainer bersarang di tween batang dibuang; Budget ListView(children) -> builder entri; Reports detectTransferPairs O(out x in) parse tanggal loop dalam tiap build -> memo identitas list+filter, grafik RepaintBoundary; Transaksi applyTxFilter + where tanpa-dompet 2x/build -> sekali, groupDayBuckets sort ulang tiap build -> memo identitas; decode gambar: EmptyView 512px untuk 150dp -> cacheWidth450, BrandIcon tanpa cacheWidth -> size*3, jar budget 512 untuk 64dp -> 192; wallet stack shadow+ColorFiltered per kartu -> RepaintBoundary per kartu. Tanpa dependency/BackdropFilter baru; API key/min-version, harga, P2-8, Mang AI cleanup +340, voice, logika bisnis/state/routing tidak disentuh. Tes baru clay_nav_quick_346_test (aset, pindai sumber nol warna lama, wallet angkat<=180ms + scroll bebas, perf guard) + tes wallet +345 disesuaikan delay animasi. BELUM TERVERIFIKASI di HP: rasa scroll/lag sesudah perf, animasi angkat kartu dompet, nav/quick/reports/saving clay gelap+terang, label Add Transaction utuh.
