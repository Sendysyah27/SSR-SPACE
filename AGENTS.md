# AGENTS.md — SSR SPACE

Panduan kerja untuk agent / contributor di repo ini. Baca dulu sebelum ubah kode.

---

## 1. Identitas projek

| | |
|---|---|
| Nama | **SSR SPACE** |
| Path | `/data/data/com.termux/files/home/SSR SPACE` |
| Remote | `https://github.com/Sendysyah27/SSR-SPACE.git` |
| Versi | `2.8.0+50` (`pubspec.yaml`) |
| Stack | Flutter (stable) + Supabase (Auth + Postgres RLS) + Notification Listener |
| Bahasa UI | Indonesia |
| Build | GitHub Actions (`.github/workflows/apk.yml`), **bukan** lokal Termux |
| APK hasil | artifact `ssr-space-apk` di run Actions terakhir |
| Package id | `com.ssr.space.ssr_space` (`ownPackage` di `notif_track_service.dart`) |

**Bukan lagi app offline sqflite penuh.** Storage utama = Supabase cloud per workspace. Spec lama di `docs/superpowers/specs/` sebagian basi — lihat bagian update di situ (ada catatan 2026-09-24).

---

## 2. Tujuan produk (goal)

**Tagline resmi (keputusan 2026-09-25):** ***Simple. Secure. Reliable. Your Finance Space.***
(Kata "Offline" dibuang dari tagline lama; storage tetap Supabase cloud. Posisi = ruang keuangan pribadi yang tenang, bukan klaim teknis offline.)

Aplikasi Android pencatatan keuangan harian untuk user Indonesia:

1. **Catat pemasukan & pengeluaran** multi-dompet (Kas, DANA, Bank, dll).
2. **Workspace (org)** multi-user: satu workspace = buku kas bersama / pribadi.
3. **Auto-track notifikasi bank & dompet digital** → jadi transaksi otomatis di workspace aktif (fitur pembeda utama).
4. Budget per kategori per bulan, laporan CSV/PDF, kode transaksi `TX-000001`.
5. Sesi aman: PIN + lockout, auto-lock 5 menit background.

---

## 3. Workflow yang SUDAH dilakukan (riwayat kerja)

Urutan penting — jangan diulang salah:

### 3.1 Fase awal (sebelum audit 2026-09-24)
1. Scaffold Flutter + session enterprise (PIN hash SHA-256+salt, lockout 5x→60s).
2. Desain `DESIGN.md`: palet kertas/zamrud, motif ledger, bottom nav 5 tab, dial ENERGY 1 / RHYTHM 2 / MOTION 1.
3. Migrate arsitektur dari “offline sqflite” → **Supabase SaaS** (auth, org, RLS).
4. Fitur inti: beranda surplus, transaksi, budget, laporan CSV/PDF, billing Midtrans edge fn.
5. Kode TX via RPC `mint_tx_code` + tabel `tx_sequences` (RLS deny direct).
6. **Auto-track notifikasi** bank/e-wallet → transaksi + badge “Otomatis”.
7. Tambah daftar bank: BRI, BNI, BTN, Jenius, Jago, Blu, CIMB, KEB Hana, ISAKU, dll.
8. CI: `flutter test` + `flutter build apk --release` + signing keystore dari GitHub Secrets.
9. Design pass: `DESIGN.md` + theme zamrud + `rp()` tabular + state standar.

### 3.2 Fase audit mendalam (2026-09-24) — fokus auto-track
Audit dilakukan dengan lensa **security-and-hardening** (threat model RLS + input notif).

Temuan utama yang dieksekusi:

| Prioritas | Temuan | Status |
|-----------|--------|--------|
| **P0** | RLS `join own org` hanya cek `user_id = auth.uid()` → user login manapun bisa auto-join org korban | ✅ fixed (`migration_07`) |
| **P0** | `mint_tx_code` SECURITY DEFINER tanpa cek membership → siapa pun bisa bakal sequence org lain | ✅ fixed |
| **P1** | Auto-track tanpa `wallet_id` → saldo multi-dompet tidak ikut | ✅ fixed (mapping pref + auto-match nama) |
| **P1** | `category` = nama app (`"DANA"`) → budget kacau | ✅ fixed (pref `track_cat_*`, default null) |
| **P1** | `date` selalu `current_date` server | ✅ fixed (kirim `ymd(waktu terima)`) |
| **P1** | Match package = substring bebas (`blu`, `dana`, `btn`) → false positive | ✅ fixed (allowlist prefix titik) |
| **P1** | Hash dedup permanen tanpa hari → notif identik beda hari ditolak | ✅ fixed (hash per hari) |
| **P1** | `mintCode` sebelum insert → nomor TX terbakar bila insert gagal | ✅ fixed (insert dulu, mint+update) |
| **P2** | WIP `createdAt` tanpa constructor → analyzer error | ✅ fixed |
| **P2** | Test hanya parse | ✅ ditambah `notif_track_test` |
| **P0 regression** | `migration_07` policy SELECT `org_members` self-ref → **RLS recursion** → “Gagal memuat dompet” | ✅ fixed (`migration_08`) |

### 3.2b Roadmap scale (disepakati 2026-09-24, sesi brainstorm)

Arah pengembangan ke **skala banyak user** — urutan wajib dijaga, jangan melompat:

| Fase | Isi | Status |
|------|-----|--------|
| **Fase 1** | **Fitur inti:** foreground service auto-track (`specialUse`) + invite workspace (token hash + RPC `join_org_by_invite`, `migration_10`) | ✅ done 2.3.6+19: kode selesai, CI milestone 2 hijau (run `36075349074`); catatan: `migration_10` masih dijalankan manual user, foreground service baru aktif setelah install APK baru |
| Fase 2 | Hardening: rate limit auto-insert (A3), audit log (A4), error monitoring, backup DB (D5), `flutter analyze` di CI (D1) | ✅ **done 2.3.7+20** (2026-09-25): D1 analyze CI (`739fbb4`+`e7e88e8`, run `36090886163`); A3+A4+monitoring+D5 (`74d85c5`…`105beaf`), CI run `36098447278` hijau penuh. Catatan: `migration_11_hardening.sql` masih dijalankan manual user |
| Fase 3 | Scale ops: cek limit plan Supabase, dependabot/pin actions SHA (D4), test RLS server-side | ✅ **done 2026-09-25**: limit plan ✅ (spike, rekomendasi AUDIT §4 — free cukup, **waspada pause 7 hari inaktif**, naik Pro $25/bln saat launch Fase 4); D4 dependabot + pin SHA ✅ (`.github/dependabot.yml` + 4 action di-SHA, D2 sekalian: checkout v7.0.1 / setup-java v6.0.1); **F3-c test RLS CI** ✅ (`rls-test.yml` + `supabase/test/`, 40+ assert — **nemukan 2 P0/penting → migration_12**); **F3-d retention + backup** ✅ (migration_13 pg_cron + `backup-db.yml` mingguan). Sisa backlog: D8 heartbeat anti-pause |
| Fase 4 | Monetisasi: billing Midtrans per plan + limit kuota | 🟡 jalan (2026-09-25): kuota locked (Gratis: workspace 2, anggota 3, auto 150/bln, CSV saja) + `plan_limits.dart` + template PDF premium (`report_pdf.dart`, run `36153839333` hijau, 62 test) + **tegak 4 titik** (`89080a1`, run `36155923567` hijau, 67 test, APK `kuota-gratis`). Sisa: bayar Midtrans (snap→webhook→upgrade) |

### 4.14 Diskusi baru: riwayat dompet, kelompok laporan, PIN budget, settings (2026-09-25/26)

- **F1 riwayat dompet** (`3e089b6`, run `36186962893` hijau): ketuk baris → `WalletDetailScreen` + `listByWallet`.
- **F2 kelompok laporan:** chip filter Semua/Masuk/Keluar/Transfer + `transfer_detect.dart` (out+in nominal sama, dompet beda, ≤10 mnt, suggest-only badge, tanpa merge) + test.
- **F3 edit budget:** ketuk kartu → dialog edit limit → popup PIN (`verifyPin`) → simpan.
- **F4 settings:** `SettingsScreen` (ID/EN, kurs API `open.er-api.com` + cache, font 0.85–1.3, ganti PIN via OTP email) + `strings.dart` (seluruh copy UI), `currency.dart` (`amt()` sadar kurs, input dikonversi balik ke IDR), `monthLabel`/`dayLabel` & status notif mengikuti bahasa. PDF ikut bahasa app, angka tetap IDR. Material bawaan (dialog sistem) ikut bahasa HP, bukan app — batas sadar.
- **Follow-up i18n (2026-09-26, `207f512`+`8127fcf`, run `36204732391` hijau, 79 test):** commit F4 (`43feacc`) pecah analyze — `tr()` di dalam `const` (SnackBar/Text/InputDecoration/items/segments di 8 file) → drop `const` induk, `const` tetap di argumen murni (EdgeInsets, DuoIcon); import `fl_chart` yang terbuang dikembalikan; `unused_import` foundation di `currency.dart` dibuang; `_historyTitle` (method state) → top-level `txHistoryTitle()` karena dipakai `_TxHistorySection` (StatelessWidget). **Pelajaran CI: `flutter analyze` fatal bahkan untuk info** (`prefer_const_constructors` 1 baris = run merah).
- **Fix `transfer_detect` (2026-09-26, `833cc49`, run sama hijau):** greedy out-terawal dulu mengklaim `in` bersama sebelum lirik yang lebih dekat (test T3 `o2` vs `o1` gagal: Expected `o2`, Actual `o1`) → kumpulkan semua kandidat lalu pasangkan dari **gap terkecil global** (`_Candidate`, `usedOut`+`usedIn`). Diverifikasi lokal via `dart` murni (4/4 PASS) sebelum commit — pola ini bisa dipakai lagi untuk logika murni lain.
- **Waktu detail TxRow (2026-09-26, `84bee1b`+`553e9fd`, run `36210627031` hijau, 83 test):** helper `txWhenLabel()` di `datetime.dart` ("26 Sep 2026 • 12:04", tanggal saja bila jam kosong, sembunyi bila tak ada data) + baris `bodySmall` secondary tabular di `TxRow` bawah chips → Transaksi, Laporan, Riwayat Dompet otomatis dapat. Test `datetime_test.dart` (4 assert, ISO dibangun dari `DateTime` lokal biar aman TZ runner). Diverifikasi lokal via `dart` + stub `tr()` (7/7 PASS).
- **Koreksi instan auto-track (2026-09-26, 3 commit + 1 fix, run `36217156334` hijau, 90 test):** (1) `0506288` kategori global — `app_categories.dart` (10 default, sanitize trim/dedupe/cap-20, prefs `app_categories`, notifier; load di `main`) + `CategoriesScreen` (tambah/hapus/simpan/reset) di kartu Data Lainnya; (2) `0766aac` `CategoryChips` (wrap StatusChip → isi controller, ikut notifier) di form transaksi + budget; (3) `766c063` overlay 30 detik (`flutter_overlay_window` 0.5.0, entry `overlayMain`, shareData JSON, auto-tutup; Manifest+izin diinject CI) + sematan teks notif foreground 3 menit (`pinNotice`/`clearNotice`, ketuk → buka app) + sheet koreksi (chip kategori + catatan + Simpan/Lewati → `update()`, pending `pending_correct_tx` di prefs, dibuka MainShell saat resume/foreground) + toggle & izin overlay di notif_settings; fix `5f0c9a8` (import ganda, LabeledSectionCard). Tanpa `flutter_local_notifications` (pakai notif service yang ada — hindari desugar/AGP). Batas sadar: overlay tak di lockscreen (verifikasi di device); sheet tak dibuka bila app background (tunggu resume).
- **Peringatan tanpa-dompet (2026-09-26, opsi C lanjutan audit allowlist `ff8d84d`):** akar selisih Home vs Dompet = (1) beda metrik (surplus sebulan vs total aset sepanjang waktu), (2) `transfer` diabaikan Home tapi dihitung Wallet, (3) transaksi null-wallet masuk Home tapi tak masuk `wallet_balance`. Form manual ternyata **sudah wajib dompet** (`tx_validation.dart:10`) → kerja sisa: `tx_wallet_check.dart` (`hasNoWallet`/`noWalletTotal`) + test (5 assert, lokal `dart` 10/10); chip danger di `TxRow`; banner + filter di riwayat Transaksi; guard `_onEvent` tahan insert bila wallet null (`st_need_wallet`, Simpan manual tetap bisa).
- **SeaBank + Tes overlay (2026-09-26):** transfer SeaBank→BCA Rp17.000 — BCA tercatat (Income), SeaBank "unreadable". Allowlist benar; akar = classifier tak kenal "melakukan transfer … senilai Rp…" → out-key baru + test teks asli (regresi 7/7 lokal). Overlay tak muncul padahal toggle+izin ON → tersangka forceSave-tanpa-offer atau blokir MIUI; diagnosis = tombol Tes overlay di kartu Koreksi instan.
- **BigText fallback (2026-09-26, akar SeaBank "unreadable"):** plugin hanya baca `EXTRA_TEXT`, SeaBank taruh isi di BigText → `pubspec` pin `1.0.0` + patch Java via step `apk.yml` (assert keras). Verifikasi akhir di device.
- **Optimasi CI (2026-09-26):** build 9–10 → 12+ mnt karena tanpa cache (build apk 10m21s/85%). Pasang cache Flutter+pub+Gradle (pin SHA) + `paths-ignore` docs. Hemat terasa dari run kedua.
- **Auto-gabung transfer (2026-09-26, minta user):** pasangan out+in auto+auto (nominal sama, dompet beda, ≤10 mnt) langsung jadi 1 baris `transfer` — `pickAutoMerge()` + `_tryAutoMerge()` fail-open di `_onEvent` (histori lama tak diubah; kode TX milik OUT). `summary()` kenal transfer.
- **Ganti PIN magic-link (2026-09-26):** template email terkunci (perlu SMTP) → OTP 6 digit buntu → ganti PIN via deep-link: kirim link → ketuk → tukar token jadi sesi (`pin_link_verify.dart`, `app_links`, intent-filter CI). User wajib tambah redirect `com.ssr.space.ssrspace://login-callback` di Dashboard → Auth → URL Configuration.
- **Workspace premium (2026-09-26, SDD subagent):** detail workspace (anggota ID+peran, kick, hapus + ketik-nama + PIN) via RPC `migration_14` (wajib user jalankan) + assert T12-T15. Spec `docs/superpowers/specs/2026-09-26-workspace-premium-design.md`, plan `docs/superpowers/plans/2026-09-26-workspace-premium.md`.
- **Input transaksi premium (2026-09-26, `686316b`+`cfb0d54`, run `36251716559` hijau, 123 test):** tab Transaksi = riwayat saja (strip ringkasan Masuk/Keluar/Surplus-Defisit, rumus = beranda, transfer diabaikan); input pindah ke `TxInputSheet` via tombol **+ tengah `centerFloat`** (semua tab) / aksi + AppBar / ketuk baris (edit + hapus). Numpad custom 1-9/000/0/hapus (tanpa keyboard sistem, sadar desimal kurs, minor-eksak). Tanggal wajib default hari ini + jam opsional → kolom `date` + `created_at` custom (param `createdAt` baru di payload/add/update, **tanpa migration**). Logika murni `tx_input_logic.dart` (lokal `dart` 30/30) + `test/tx_input_test.dart` (21 case). Eksekusi pakai 3 subagents paralel (shell / test / review); review menemukan `localeCode` tak ke-import + `unused theme` sebelum push; CI sempat merah 1x (`)` kurang di numpad + `dangling_library_doc_comments` info). Batas sadar: `onCatat` Beranda masih navigasi ke tab (bukan buka sheet langsung).
- **Tabungan premium (2026-09-26, `5af4d82`+`2b2e920`, run `36254042802` hijau, 127 test):** konvensi kategori Tabungan/Savings **tanpa migration** (`saving.dart` murni: `isSavingCategory`/`savingOutOf`/`inOfMonth`, lokal `dart` 14/14 + `test/saving_test.dart`). Budget: kartu target emas (`SsrColors.saving` `#B45309` + soft, ilustrasi `savings.svg` dari Assets polish, chip `Tercapai` bila ≥100%) + banner bila total limit > pemasukan (hanya bila ada pemasukan) + hapus budget via PIN. Laporan: donut 3 iris (masuk/belanja/tabungan, legenda 3 kolom). Dompet: strip emas rincian + filter hanya-tabungan. Eksekusi: fondasi sendiri + 2 subagents layar paralel + review read-only (temukan `clamp→num` + 3 `prefer_const` + `hasSaving` dead → fix; lalu `const_with_non_const` karena `BorderRadius.circular` bukan const → revert). Batas sadar: banner limit mencakup target tabungan; legenda 3 kolom bisa sempit di 360dp (follow-up bila mengganggu).
- **Fix blank hitam/abu (2026-09-27, `d2c75d6`, run `36273729676` hijau, 127 test):** vonis via `client_errors` (SS dashboard user): (1) hapus budget → `Bad state: No element`, stack `pop→pop→_submitPin:291` — `PinField.onCompleted` menembak tiap listener fire (teks+focus) saat 6 digit → pop ganda ikut pop route app → guard `_fired` sekali-tembak (reset saat teks memendek), lindungi `pin_dialog` juga; (2) ganti workspace → `Bad state: Stream has already been listened to` — `overlayListener` sekali-dengar di-listen tiap MainShell baru, initState baru vs dispose lama overlap saat `pushReplacement` → `overlay_bus.dart` (satu shared subscription + registri callback) + try/catch; `ensureListening` notif aman (cancel-dulu). Bonus: `AppInfo.version` → `2.3.9+22` (label error basi). Pelajaran: investigasi via tabel error lebih cepat dari tebak kode.
- **Profil, settings ramping, dan diet APK (2026-09-27, SDD 10 task, iris4 run `36282567001` hijau; iris5 + fix wave digabung push penutup):** hub Profil ganti menu Lainnya (seksi Data, Pelacakan, Cadangan, Workspace, Tampilan, Bahasa, Pengingat, Keamanan, Tentang; tiap baris buka layar nyata atau dialog P2, nol dead tap) + `SettingsScreen` kartu baru (mata uang bawaan, Top-N, animasi, gaya list, gaya tanggal, gaya hero emerald-calm, pengingat harian exact + persist reboot via `flutter_local_notifications` + `timezone`, stub widget hari ini, reset memori koreksi, ganti PIN magic-link) + pencarian pengaturan (`settings_search.dart`, kunci rute `p2`/`hub`) + impor CSV tempel-teks dengan pratinjau mapping + Tentang statis + changelog aset. Diet: baseline 65M (iris1) jadi 67M universal / 24.4M arm64 (iris4, +2M dari dep notif; native dominan libflutter 11.7M + libapp 10.8M, dex 8.6M kena backport desugar) + split per-ABI + size-report + minify aman tanpa rules custom. Task 10 penutup: audit diet (lepas `sqflite` + `path` dari pubspec, bukti grep nol import; seluruh SVG/lottie/font/changelog terbukti dipakai, nol hapus file) + 7 microfix review + 7 one-pager P2 di `docs/superpowers/specs/2026-09-26-p2-*.md` (semua tanpa migration). Batas sadar: smoke device ikut checklist AUDIT §5.
- **Fix wave review final (2026-09-27, digabung push penutup):** kejujuran + dedup se-cabang: subtitle `msg_p2` di 5 kartu settings; `imp_pick` jadi Tempel/Paste CSV; About nyata (bagi app + masukan via share sheet, dialog Bantuan/Privasi/Tentang dengan `AppInfo.version`); `parseHeaderNames` + `resolveToWalletId` murni di `csv_import_logic` (dipakai layar + tile, 4 expects baru); `InstantCorrect.clearMemory()` dipakai settings + hub (dialog hub pakai judul `st_reset_correct`); main pakai notifier reminder; validasi setter `app_settings` + fallback load; `_load` changelog tanpa try/catch; o_mask tetap hub-close (tanpa kunci pas, lihat laporan task-10).
- **Batch P2 (2026-09-27, 7 spec tanpa migration, run `36289760838` hijau):** reminder-copy (`reminder_copy.dart` murni + 14 kunci `rmc_*` + body dinamis di `ReminderService`); calm-streak (`calm_streak.dart` murni + kartu 8 dot di Beranda, data bulan tampil, kosong → sembunyi); reports-topn (`reports_topn.dart` murni + `_CategoryRecap` Top-8+Others + susun section via `ReorderableListView` + prefs `reports_section_order`); recurring-bills (`recurring_bills.dart` + `RecurringBillsScreen` di hub Data + kartu saran Beranda Catat/Lewati + prefill `TxInputSheet`); subcategory (`category_meta.dart` format `A > B` + picker warna/ikon di `CategoriesScreen` + field sub di sheet, budget tolak `>`, agregasi budget/laporan grup lapis atas); wallet-svg (3 SVG redrawn + `WalletArt` di `WalletRow`+header detail); widget-QS (`widget_snapshot.dart` murni + `today_widget.dart` penulis prefs + provider & tile native diinject CI `apk.yml`). Batas sadar: widget refresh ikut `onUpdate` sistem (bisa basi, label tanggal jujur); fallback teks native ID; sheet koreksi instan tak kenal sub (tetap top-level).
- **Histori bayar + pace tabungan (2026-09-27, follow-up Ollo §7, run `36291123007` hijau):** `PaymentEntry` + prefs `recurring_payments` (cap-200) + `recordPayment()` murni; Catat di Beranda merekam entry (nominal master, nominal asli di baris tx) + majukan nextDue; tile tagihan `Terbayar {n}x` + dialog riwayat; `savingPace()` murni (butuh/hari, aktual/hari, onTrack, proyeksi) + baris pace di `_SavingCard` (sembunyi bila tercapai). Tanpa migration. Antislop mode During (dial DESIGN.md 2/2/2, tanpa bahasa visual baru).
- **Paket R Ollo (2026-09-27, 4 spec + 4 plan, SDD 8 task, run `36295796206` hijau, 212 test):** R1 grup per-hari (`tx_day_group.dart` + `DayHeader` di Transaksi/Laporan/Riwayat Dompet); R2 filter statistik per-dompet session-only di Laporan (export CSV/PDF tetap sebulan penuh, strict-scope); R3 picker Most-used (prefs `wallet_use_count`, hook manual/koreksi saja, stale diabaikan); R4 komposisi Liquid/Savings/Investments (tipe baru client-only, strip sembunyi bila <2 bucket). Semua tanpa migration/dep baru. Fix round: sort-test ekspektasi ids + eviksi insertion-index (sort Dart tak stabil).
- **New Design Emerald Noir (2026-09-27, spec + plan, SDD 11 task, run `36306110156` hijau, 212 test):** rombak visual full-app ke dark-first premium (token noir 9 warna + `SsrTheme.noir()`, kontras AA terukur 8/8, ikon Phosphor Duotone penuh 22 situs, segmented diseragamkan mint-filled via `ssrSegmentedStyle()`, P2-noise disapu jadi satu baris per seksi, legenda laporan anti-potong). Visual-only: tanpa migration/dep baru/logic berubah. Fix round: unifikasi 4 segmented + token noirBg.
- **Ledger Premium ganti noir (2026-09-27, otoritas prompt + HTML user, SDD 8 task + fix waves, run `36313239571` hijau, 212 test):** otoritas = prompt + HTML user (spec `2026-09-27-ledger-premium-design.md`, noir SUPERSEDED). Token `AppColors` 14 hex exact + `AppTheme.light()/dark()` + wiring `main` system; ikon SVG 12 kategori (`svgForCategory`, subtitle `{date} · {time} · {code}`, prefix U+2212); radius 24/12/999 + SectionCard/StatusChip/PrimaryButton/PinField; hero emeraldDeep + tag SURPLUS gold; ring budget (jebol rust, 1 urgent gold, on-track emerald) + donut emerald/rust/gold + rekap ala TxRow. Adaptasi tercatat T6: separator `·` (bukan `•`); `emeraldBright #45B79B` khusus dark (emerald exact 1.91 gagal AA; bright 7.69 dua arah, onPrimary dark = bgDark, thumb switch bgDark); chip neutral sadar-tema (dark = lineDark/inkSoftDark 5.74); rust teks AA hanya di surface terang (5.94) — di surfaceDark 2.93 jadi untuk fill/grafik saja. Tunda jujur T6: token noir + `SsrTheme.noir()` + teal `0F766E` BELUM dihapus (30 file masih baca `SsrColors`, migrasi sisa = follow-up; hapus sekarang = build pecah). Aturan gold: SURPLUS + 1 ring urgent + tabungan (donut/kartu/legenda) + wadah ikon TxRow-masuk (warisan T2). T7/T8 susulan (ruling: hybrid tak diterima): migrasi 30 file sisa ke AppColors hingga grep noir/teal NOL; noir + `SsrTheme.noir()` resmi dihapus.

Keputusan produk Fase 1: **foreground service penuh** (bukan opt-in), start dari `track_master`; parser/gate `_onEvent` TIDAK berubah.

### 3.3 Workflow teknis wajib setiap perubahan
```
1. Analisa / baca file terkait
2. Ubah kode + test (TDD kalau logika murni: parse, hash, gate)
3. Bump version wajib (Skema A §7): `pubspec.yaml` + `AppInfo.version` samakan, catat di AUDIT §7
4. git add → commit message jelas → push origin main
4. pantau: gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
5. bila hijau: gh run download <run-id> -n ssr-space-apk
6. file final → /sdcard/Download/SSR-SPACE/ (rapi, nama jelas)
7. bila ubah SQL: JELASKAN migration apa yang harus user jalankan di Supabase
8. **SELESAI → catat hasil kerja di AGENTS.md (status/fitur) + AUDIT.md (changelog §7) secara LOKAL saja** — jangan commit docs sendirian (hemat 1 run CI); commit docs ikut digabung ke update berikutnya
```

**Jangan commit tanpa diminta user** (peraturan global HP ini), kecuali user sudah bilang “commit” / “lanjut push”.

**Aturan docs (2026-09-25, diubah 2026-09-26):** setiap pekerjaan selesai (fix, fitur, redesign, migration) **wajib dicatat lokal** di `AGENTS.md` + `AUDIT.md` — minimal changelog commit di AUDIT.md §7 dan baris status terkait di AGENTS.md. **Jangan commit docs sendirian** (satu commit docs = satu run CI full yang sia-sia); commit + push docs **digabung ke update berikutnya**, begitu seterusnya. Doc lokal boleh tertinggal ≤1 sesi dari push, jangan lebih.

### 3.4 Workflow Supabase migration
Semua SQL di `supabase/`. User jalankan manual di **Dashboard → SQL Editor**.

Urutan install fresh (Batch 7: 16 file 02..19 disquash):
```
schema.sql
migration_squashed.sql   ← gabungan 02..19 (baseline; ekuivalen dump-terbukti)
```
DB produksi yang sudah jalan 02..19 tak perlu apa-apa. Migration baru
berikutnya lanjut nomor 20 (`migration_20_*.sql`, glob tetap urut benar).

**Aturan RLS (jangan dilanggar):**
- Policy SELECT di `org_members` **TIDAK BOLEH** subquery ke `org_members` lagi → infinite recursion.
- Cek owner/admin pakai helper `public.is_org_admin(org_id)` (SECURITY DEFINER).
- Semua akses data org lewat `exists (select from org_members where org_id=... and user_id=auth.uid())` di tabel tsb.
- Policy di **`org_invites`** juga wajib lewat `is_org_admin` saja — jangan subquery `org_members`.
- Join workspace lain **HANYA** lewat RPC `join_org_by_invite`; jangan bikin jalur insert `org_members` baru selain `join own org` (created_by) dan RPC itu.
- `org_invites` menyimpan **hash sha256 token** saja, tidak pernah token asli.

---

## 4. Fitur yang telah update (detail per 2026-09-25, v2.3.7+20)

### 4.1 Sesi & auth
- Splash → **intro + persetujuan (user baru / belum setuju)** → Auth email/password Supabase → pilih/buat workspace → `MainShell`.
- **IntroConsentScreen** (`lib/screens/auth/intro_consent_screen.dart`): PageView 4 halaman (brand tagline → 3 nilai fitur → kesadaran finansial → syarat & persetujuan + checkbox). Centang wajib sebelum "Setuju & mulai". Disimpan di prefs `consent_v1` (timestamp ISO); gate ada di `SplashScreen._boot` **sebelum** cek workspace. User lama juga lihat sekali (flag belum pernah ada). Gagal tulis prefs → snackbar, tetap di layar.
- PIN: hash SHA-256 + salt 16 byte di storage; 5 salah → lockout 60 detik; auto-lock 5 menit.
- Verifikasi email wajib (resend tersedia).

### 4.2 Workspace (org)
- Buat: insert `organizations` dengan **`created_by = auth.uid()`** + insert self sebagai `owner` di `org_members`.
- RLS create org: `with check (created_by = auth.uid())`.
- RLS join: self hanya bila `created_by = auth.uid()`, ATAU `is_org_admin(org_id)` (owner/admin).
- Active org disimpan di prefs: `active_org_id`, `active_org_name`.
- Switch workspace di Lainnya → Ganti workspace.

### 4.3 Dompet
- CRUD sederhana (nama + type: cash/ewallet/bank).
- RLS: member org saja yang bisa baca/tulis.
- **Belum ada saldo terhitung otomatis** dari mutasi (lihat backlog).

### 4.4 Transaksi
- Tipe: `in` | `out` | `transfer` (transfer = 2 leg via `wallet_id` + `to_wallet_id`).
- Kode TX: di-insert **tanpa code dulu**, lalu `mint_tx_code` + UPDATE — gagal insert tidak bakal nomor.
- Urutan list: `date` DESC, `created_at` DESC.
- Badge “Otomatis” bila `source_package != null`.

### 4.5 Auto-track notifikasi (fitur inti)

**Pipeline:**
```
Android NotificationListener
  → NotifTrack.ensureListening()  (dipanggil di MainShell.initState)
  → _onEvent(ServiceNotificationEvent)
  → filter berurutan:
       1. bukan app sendiri
       2. package cocok allowlist (prefix)
       3. track_master == true
       4. track_<Label> != false
       5. session Supabase aktif
       6. active_org_id terisi
       7. amount > 0 dan type in/out terbaca
  → resolve wallet_id (pref track_wallet_<Label> atau auto-cocok nama)
  → kategori dari track_cat_<Label> (opsional, default null)
  → TransactionService.add(date: ymd(at), sourcePackage, sourceHash)
  → status di NotifTrack.recent (max 20, RAM saja)
```

**Allowlist package** (`lib/services/notif_parse.dart`) — match `package == prefix` atau `startsWith(prefix + '.')`:

| Label | Prefix package |
|-------|----------------|
| myBCA | `com.bca.mybca` |
| BCA | `com.bankcentralasia`, `com.bca.main`, `com.bca` |
| Livin Mandiri | `com.mandiri.mobile`, `com.bankmandiri` |
| DANA | `id.dana` |
| OVO | `com.vnoo.ovo`, `com.ovo`, `ovo.id` |
| GoPay | `com.gojek.app`, `com.gojek.gojek`, `com.gojek.gopay` |
| ShopeePay | `com.shopee`, `com.shopeepay` |
| SeaBank | `com.seabank`, `id.co.seabank`, `id.co.bankbkemobile`, `id.co.bankbke` |
| BRI | `com.bri.brimo`, `id.co.bri.brimo`, `com.bri.browser` |
| BNI | `com.bni`, `id.co.bni`, `src.com.bni` |
| BTN | `com.btn`, `id.co.btn` |
| Jenius | `com.btpn`, `id.co.btpn` |
| Jago | `id.co.jago`, `com.bankjago`, `com.jago.digitalBanking` |
| Blu | `com.bca.digital`, `id.co.bca.blu`, `com.bcadigital.blu` |
| CIMB | `com.cimb`, `com.octo`, `id.co.cimbniaga` |
| KEB Hana | `id.co.kebhana`, `co.id.myhana.app` |
| ISAKU | `com.isaku` |

Urutan list penting: **myBCA sebelum BCA**.

> **Catatan package (2026-09-25, A0):** SeaBank di Play Store memakai package lama BKE → **`id.co.bankbkemobile.digitalbank`** (bukan KEB Hana). KEB Hana asli = **`co.id.myhana.app`** (MyHana). Selalu verifikasi package asli dari Play Store / App info device sebelum menambah prefix.

**Parser:**
- Nominal: regex `Rp` pertama; `1.234.567` → 1234567; `10.800,00` → 10800.
- Klasifikasi: keyword in / out; bila **dua-duanya** ada → `null` (tidak dicatat, user bisa Simpan manual).
- Hash dedup: `sha256(YYYY-MM-DD | package | title | content)` — unik per org (index `unique_tx_hash`).

**Prefs keys:**
| Key | Arti |
|-----|------|
| `track_master` | master on/off (default **false**) |
| `track_<Label>` | toggle per app (default true) |
| `track_wallet_<Label>` | wallet id tujuan |
| `track_cat_<Label>` | kategori belanja (opsional) |
| `active_org_id` / `active_org_name` | workspace aktif |

**UI:** Lainnya → Pelacakan otomatis  
- Izin notification listener  
- Master switch  
- Per app: toggle + dropdown dompet + field kategori  
- “Pindai notifikasi aktif” + daftar recent + tombol Simpan manual  
**Batasan sadar (by design / sisa backlog):**

- **Foreground service (Fase 1):** `lib/services/foreground_track.dart` menjaga proses hidup selama `track_master` ON + session aktif (Android saja, service type `specialUse`), mati saat master OFF / logout. Start/stop dipanggil dari `main.dart` (init), `notif_settings` (toggle), `main_shell` (init/resume), `other_screen` (logout). Gate `_onEvent` TIDAK berubah karenanya. Izin Manifest (`FOREGROUND_SERVICE_SPECIAL_USE` + service) di-inject CI (`apk.yml`); `android/` tidak di-commit. OEM agresif masih bisa kill → status jujur via `ForegroundTrack.isRunning`, jangan janji "selalu aktif".
- Plugin **tidak mengekspos timestamp notif asli** → tanggal = waktu diterima event.
- Isi pesan full **tidak diupload**; yang dikirim: amount, type, package, hash, category, note, date, wallet_id.

### 4.6 Budget & laporan
- Budget per kategori per bulan (`budgets`: org_id, category, month, limit_amount).
- Progress spent dari transaksi `type=out` bulan berjalan, grouping `category` (null → “Lainnya”).
- Laporan: filter bulan, total in/out, export CSV + PDF via share_plus.

### 4.7 Design system
- Lihat `DESIGN.md` — wajib dipatuhi untuk UI baru.
- **Font global (2.3.9+22):** Plus Jakarta Sans (`SsrFonts.body`, semua layar) + Anton (`SsrFonts.display`, wordmark) + Phosphor Fill (`SsrFonts.icon`, layar intro) — dibundel di `assets/fonts/`, tetap jalan offline. Jangan tambah `fontFamily` hardcoded (kecuali monospace kode invite yang sengaja).
- Uang selalu `rp()` + `FontFeature.tabularFigures`.
- Aksen zamrud `#0F766E`, danger bata `#B3261E`, kertas `#FAFAF7`.
- Bottom nav 5 tab; reload beranda/budget/laporan tiap pindah tab (`MainShell._select`).

### 4.8 Build & release
- Push `main` → Actions: `flutter pub get` → generate `android/` bila belum → inject NotificationListenerService ke Manifest → `flutter analyze` (wajib 0 issue, tambahan Fase 2 D1) → `flutter test` → inject signing dari secrets → `flutter build apk --release --dart-define=SUPABASE_*` → upload artifact.
- Secrets: `SSR_KEYSTORE_B64`, `SSR_KEYSTORE_PASS`, `SSR_KEY_ALIAS`, `SSR_KEY_PASS`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`.
- Folder `android/` **tidak di-commit** (di-generate CI).
- **Patch plugin pihak ketiga (NICE-TO-HAVE #N13):** CI mem-patch 3 plugin
  di `~/.pub-cache` via heredoc Python (fragil bila plugin bump). Daftar patch:
  1. notification_listener_service (pin exact 1.0.0): baca EXTRA_BIG_TEXT
     bila EXTRA_TEXT kosong (SeaBank taruh detail di BigText).
  2. receive_sharing_intent (pin exact 1.8.1): samakan Java+Kotlin ke 17
     (compileOptions + kotlinOptions jvmTarget).
  3. prepaid_lib_flutter_null_safety (pin exact 1.0.1): jcenter→mavenCentral,
     namespace dari package= di manifest plugin, compileSdk minimal 35.
  Aturan: SEMUA versi plugin yang di-patch CI wajib pin exact di pubspec
  (tanpa ^). Tiap bump plugin: cek ulang pola patch masih cocok (assert CI
  akan vonis cepat bila tidak), lalu update daftar ini.
- **Inventaris Manifest (NICE-TO-HAVE #N9):** `android/` tidak di repo = blind
  spot audit; permission & komponen di-inject CI (`apk.yml`). Daftar per
  2.82.7+274 — ubah daftar ini tiap tambah permission di CI:
  - Permission: INTERNET, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED,
    FOREGROUND_SERVICE_SPECIAL_USE, NFC, RECORD_AUDIO, USE_BIOMETRIC,
    WRITE_EXTERNAL_STORAGE (maxSdkVersion 29), MANAGE_EXTERNAL_STORAGE.
  - Service `notification.listener.service.NotificationListener`:
    `android:exported="true"` + permission BIND_NOTIFICATION_LISTENER_SERVICE
    (wajib true — sistem yang bind).
  - Service `com.pravera.flutter_foreground_task.service.ForegroundService`:
    `exported="false"` + property SPECIAL_USE.
  - Receiver `ScheduledNotificationBootReceiver`: `exported="false"`.
  - Receiver `.TodayWidgetProvider`: `exported="false"`.
  - Activity `.ai.AiSettingsActivity`: `exported="false"`.
  - Catatan keamanan: `android:allowBackup` **dipaksa `false` oleh CI**
    (sejak 2.83.0+295) + `FlutterSharedPreferences.xml` dikecualikan di
    `backup_rules.xml`/`data_extraction_rules.xml` → prefs Flutter
    (chat/memori AI, penanda PIN) tak ikut cloud backup maupun transfer
    perangkat. PIN sendiri di flutter_secure_storage (Wave 2 #7).

### 4.9 Fase 2 hardening (v2.3.7+20)

- **A3 rate limit auto-insert:** trigger `before insert` di `transactions` (`supabase/migration_11_hardening.sql`) — maks **10 auto-insert (`source_package != null`) / 60 detik / org**, index partial pendukung. Lewat batas → `raise 'RATE_LIMITED'`. Client: `saveErrorStatus()` (`notif_track_service.dart`) → status recent **"Dibatasi, terlalu banyak. Coba lagi."** (dipakai di `_onEvent` + `forceSave`). Insert form manual tidak kena limit.
- **A4 audit log:** tabel `audit_logs` + trigger SECURITY DEFINER: `tx_auto_insert` (meta: tx_id, amount, type, package, date) dan `org_join` (meta: role). RLS: SELECT member saja, **tanpa** INSERT/UPDATE/DELETE client. Tanpa UI (baca via Dashboard).
- **Error monitoring in-house:** `lib/services/error_reporter.dart` — `ErrorReporter.init()` di `main()` (`FlutterError.onError` + `PlatformDispatcher.onError` + `runZonedGuarded`), `capture()` dipanggil di catch pipeline notif/backup. Anti-flood murni Dart: dedupe `context|message` per 60 menit + maks 20 event/jam, gagal upload = drop senyap. Tabel `client_errors` (RLS tulis+baca milik sendiri). **Tanpa PII**: hanya message/stack/context/`app_version` (`AppInfo.version`, ikut bump pubspec).
- **D5 backup manual:** Lainnya → **Cadangkan data** → 3 CSV (`dompet/transaksi/budget-ssr-space.csv`) via share sheet. Builder murni di `lib/services/backup_export.dart`. Tanpa jadwal otomatis (pg_cron = backlog Fase 3).

### 4.10 Fase 3 (mulai 2026-09-25) — scale ops

- **Cek limit plan Supabase (spike):** free plan 2026 = 500 MB DB, 5 GB egress, 50k MAU, 500k edge fn invocations, max 2 project; **project pause setelah 7 hari inaktif** (diperketat 2026-02-01) — cegah via aktivitas harian DB/API atau email warning Supabase. Rekomendasi + trigger naik Pro: lihat AUDIT §4.
- **D4 supply chain:** `.github/dependabot.yml` (github-actions, weekly, digroup jadi 1 PR) + semua action di `apk.yml` **di-pin ke commit SHA** dengan komentar versi (dependabot yang update). D2 ikut selesai: `checkout` v4→**v7.0.1**, `setup-java` v4→**v6.0.1**, `flutter-action`→**v2.23.0**, `upload-artifact` v4→**v7.0.1**. SHA via `git ls-remote` (jangan pernah karangan).
- **F3-c test RLS server-side:** workflow `.github/workflows/rls-test.yml` (trigger push `supabase/**` + PR + manual) → service `postgres:16` → `supabase/test/run.sh` = `setup.sql` (stub role `anon`/`authenticated`/`service_role` + schema `auth` + `auth.uid()` baca GUC `test.user_id` + default privileges) → `schema.sql` → `migration_02..12` → `rls_test.sql` (assert T01–T11: regresi recursion, isolasi baca/tulis lintas org, join org korban, mint_tx_code, rate limit, audit log, client_errors, invite hash/idempoten/exhausted/anon, tx_sequences, wallet_balance). `migration_13` dilewati harness (butuh pg_cron). **Jalankan lokal:** `SSR_RLS_DB_URL=postgresql://… bash supabase/test/run.sh`.
- **Temuan test → `migration_12_join_fixes.sql` (wajib user jalankan):** [P0] bikin workspace baru gagal sejak migration_07 (subquery `organizations` di policy kena RLS "member read org" → chicken-and-egg; fix helper `is_org_creator` SECURITY DEFINER); [minor] `join_org_by_invite` cek EXHAUSTED sebelum idempoten → re-join member selalu error (urutan cek dibetulkan).
- **F3-d retention + backup:** `migration_13_retention.sql` (pg_cron, idempotent: `client_errors` 30 hari, `audit_logs` 180 hari, `cron.job_run_details` 14 hari — anti warning upgrade Supabase) + workflow `backup-db.yml` (cron Senin 02:00 UTC + manual; pg_dump via container `postgres:18-alpine` → artifact 30 hari; **butuh secret `SUPABASE_DB_URL`**, kalau kosong job skip dengan warning, bukan gagal). **Status akhir 2026-09-25:** migration_12 + 13 sudah user jalankan; secret diset (session pooler URI) → run `36110689118` hijau, artifact `ssr-space-backup` 63 KB.

### 4.11 Privacy mode — samarkan nominal (2026-09-25)

- **State:** prefs `mask_amounts` (default OFF) + `ValueNotifier` global `maskAmounts` di `lib/utils/mask.dart`; dimuat di `main()` via `loadMaskAmounts(prefs)`.
- **Format:** `amt(value)` → `rp(value)` bila mati, placeholder `Rp ••••••` bila menyala. `mask.dart` me-`export` `money.dart` (jadi `rp` tetap tersedia).
- **Rebuild global:** `MainShell.body` dibungkus `ValueListenableBuilder(maskAmounts)` → toggle langsung bikin semua tab ulang-build tanpa reload data.
- **Titik pakai:** beranda (surplus + masuk/keluar), transaksi (list via `TxRow` + label dropdown dompet), dompet (saldo + total), budget (spent/limit), laporan (in/out/net), recent notif. **Billing sengaja tetap `rp()`** (harga plan app, bukan uang user).
- **Toggle:** ikon mata di `AppBar` Beranda (`lib/widgets/mask_toggle.dart`) + tile **Tampilan → Samarkan nominal** di Lainnya. Billing/field input form tidak ikut disembunyikan.
- **Test:** `test/mask_test.dart` (asli/menyamar + default OFF + persist prefs).

### 4.12 Refactor struktur lib/ + widget bersama (2026-09-25)

**Hard constraint: struktur saja — pixel, warna, spacing, font, behavior wajib identik.**

- **Fase A** (`112c64d`, CI run `36123125093` hijau): `lib/core/{saas,session,format,theme}` → `lib/{services,utils,theme}` + `lib/screens/<fitur>/` (auth, shell, beranda, transaksi, dompet, budget, laporan, lainnya, workspace). Import-only, nol ubah kode.
- **Fase B** (`19e979d`): 5 widget baru — `NavTile`, `WalletRow`, `BankTrackRow`, `LabeledSectionCard`, `TxTypeSelector` — plus dekomposisi `build()` besar per layar dan dedup `_orgId`/`activeOrgId` → `lib/utils/org_prefs.dart`. **Re-use wajib** 5 widget lama (`SectionCard`, `StatusChip`, `TxRow`, `PrimaryButton`, `PinField`) — dilarang bikin duplikat paralel.
- **Fix Fase B** (`33dcd31`): 2 error analyze — `nav_tile` `Text(String?)` (String? tak otomatis promote) dan `RecentNotifTile._saveButton/_pickTypeAndSave` yang akses `context` di luar `build` → `BuildContext` dilewatkan eksplisit. CI run `36126303610` hijau penuh (analyze → test → APK `2.3.9+22-refactor`).
- **Fase E (2026-09-25, SELESAI):** bedah sisa `build()` >50 baris di 10 layar — `transactions` (`6673fd6`), `notif_settings` (`669b540`), `billing` (`0508afc`), `reports` (`1ad05f3`), `auth`+`wallets` (`836d9ac`), `org_switcher`/`splash`/`main_shell`/`onboarding` (`066ef76`…`21a46f1`). Semua `build()` layar kini <50 baris; **3 widget lama di-scope out** (`pin_field` 72, `tx_row` 69, `bank_track_row` 54 — kohesif, wajar). Run batch akhir `36133546126` hijau → APK `SSR-SPACE-2.3.9-22-fasee-bedah-build.apk`. Detail ekstraksi per layar: AUDIT §4 "Fase E".
- **Aturan tambah widget baru:** cek dulu isi `lib/widgets/` (12 file); nominal wajib lewat `amt()`; nilai styling harus **persis** sama — beda satu angka pun = jangan digabung (parameterisasi eksplisit atau pisah).
- **Verifikasi:** `flutter` tak ada di Termux → bukti = CI analyze/test hijau + screenshot before/after manual di device user (tiap layar yang disentuh).

### 4.13 Polish visual "Fintech Ledger" (2026-09-25, staged — belum commit)

Visual-only 8 layar (detail: AUDIT §4 "Polish visual"). Fondasi: `phosphor_flutter`/`flutter_svg`/`lottie`/`skeletonizer`, `fl_chart`→1.2.0, Fraunces bundel (`SsrType`), `AppIcons` duotone (render via `PhosphorIcon`). Empty berilustrasi (copy UD identik), sukses Lottie `check_pop`, donut Laporan (mask-aware), gauge Budget, hero SURPLUS ber-shadow+sheen, 7 skeleton ganti spinner. Aset sumber: `/sdcard/Assets/SSR-SPACE-polish/`. Semua `build()` <50; copy Indonesia identik; `notif_track_service`/auth/Supabase tak disentuh. CI (analyze→test→APK) + APK ke `/sdcard/Download/SSR-SPACE/` jalan setelah user bilang "commit".
- **Hasil CI (`b89d797`…`80fce1f`, run `36148631602` hijau):** analyze 0 issue, 60 test lulus, APK `SSR-SPACE-2.3.9-22-polish-ledger.apk`. Temuan: `phosphor_flutter` 2.1.0 tak kompatibel stable (`IconData` final) → **font `Phosphor-Duotone.ttf` divendor** (`assets/fonts/`, family `PhosphorDuotone`), ikon via `AppIcons`+`DuoIcon` mandiri, dep dilepas. Pola const baru: field `static const`, `const` hanya di call-site full-const (lihat AUDIT §7).

---

## 5. Struktur repo (penting)

```
SSR SPACE/
├── AGENTS.md                 ← file ini
├── AUDIT.md                  ← audit + backlog detail
├── DESIGN.md                 ← arah visual (wajib)
├── README.md
├── pubspec.yaml
├── assets/fonts/             ← PJS variable + Anton + Phosphor-Fill (bundled)
├── .github/workflows/        ← apk.yml, rls-test.yml, backup-db.yml
├── lib/
│   ├── main.dart
│   ├── theme/       (app_theme: SsrColors, SsrSpace, SsrRadius, SsrFonts)
│   ├── utils/       (money/rp, datetime/ymd, mask/amt, org_prefs, app_info)
│   ├── services/    (auth, wallet, transaction, budget, dashboard,
│   │                 notif_parse, notif_track_service, invite_service,
│   │                 invite_token, foreground_track, supabase_config,
│   │                 session_service, error_reporter, backup_export,
│   │                 tx_input_logic (murni, numpad + tanggal/jam),
│   │                 app_settings, currency, csv_import_logic (murni),
│   │                 reminder_service + reminder_schedule (murni), …)
│   ├── models/      (wallet, transaction, wallet_balance)
│   ├── screens/     ← satu folder per fitur:
│   │   ├── auth/    (splash, intro_consent, auth, lock, onboarding)
│   │   ├── shell/   (main_shell)
│   │   ├── beranda/ transaksi/ dompet/ budget/ laporan/
│   │   ├── lainnya/ (other, notif_settings, billing, settings,
│   │   │             settings_search, import_preview, update_log, categories)
│   │   └── workspace/ (invite, org_switcher)
│   └── widgets/     (section_card, status_chip, tx_row, primary_button,
│                     pin_field, nav_tile, wallet_row, bank_track_row,
│                     labeled_section_card, tx_type_selector, mask_toggle,
│                     month_picker, state_views, tx_numpad, tx_input_sheet)
├── test/            (session, notif_parse, notif_track, budget, dashboard, …)
├── supabase/
│   ├── schema.sql
│   ├── migration_02 … migration_13
│   ├── test/        (run.sh, setup.sql, rls_test.sql — CI rls-test.yml)
│   └── functions/create-snap/
└── docs/superpowers/ (spec + plan historis)
```

> **Catatan path:** struktur di atas berlaku sejak refactor 2026-09-25 (`112c64d` + `19e979d`).
> Spec lama di `docs/superpowers/specs/` masih menulis path lama (`lib/core/saas/…`,
> `lib/screens/*_screen.dart`) — jangan ditiru, cek struktur di atas.

---

## 6. Perintah berguna

```bash
# status & log
git status && git log --oneline -15

# commit + push + pantau CI
git add -A && git commit -m "feat: …" && git push origin main
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status

# unduh APK terbaru (rilis rolling ci-apk, bebas kuota artifact)
# WAJIB pakai -p pola versi baru saja; tanpa pola = seluruh arsip ikut keunduh
gh release download ci-apk -p "SSR-SPACE-2.9.0-71-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber

# cek SS (screenshot) terbaru dari user — bukti bug / package app / UI device
ls -t /sdcard/DCIM/Screenshots | head -5
# → lalu read file terbaru namanya Screenshot_<YYYY-MM-DD-HH-MM>... ; jangan nebak isi SS tanpa buka

# lokal: flutter TIDAK terpasang di Termux ini → test jalan di CI saja
```

---

## 7. Aturan kontribusi / agent

1. **Bahasa commit:** `feat:` / `fix:` / `chore:` / `design:` + deskripsi singkat EN atau ID konsisten.
2. **UI baru** → ikuti `DESIGN.md` + cek `antislop` bila ada sesi UI.
3. **Ubah RLS / SQL** → tulis migration baru (`migration_09_…`), jangan edit history; update `README` urutan; ingatkan user jalankan di Supabase.
4. **Jangan** hardcode secret di repo.
5. **Jangan** policy org_members self-recursive.
6. **Test** untuk logic murni (parse, hash, budget math) wajib; jalankan via CI.
7. File deliverable → `/sdcard/Download/SSR-SPACE/`. **Tester: hanya varian kecil `*-arm64.apk`** (universal di-skip, hemat tempat & share). **Unduh APK wajib berpola: `gh release download ci-apk` SELALU pakai `-p "<nama-file-versi-baru>"`; JANGAN pernah tanpa pola** (rilis rolling berisi seluruh arsip lama, ikut keunduh semua).
8. Konfirmasi sebelum commit besar / push kalau user belum minta.
10. **Konvensi penanganan error (fix #17):** `catch (_)` telanjang DILARANG tanpa
    komentar alasan. Swallow HANYA boleh untuk operasi best-effort yang
    kegagalannya tidak mengubah kebenaran data/fitur (contoh: tulis cache
    lokal, log diagnostik) — dan WAJIB ada komentar `// best-effort:` +
    `debugPrint` agar kegagalan tetap terlacak. Error yang memengaruhi user
    (gagal simpan, gagal restore, gagal auth) TIDAK boleh di-swallow: tampilkan
    pesan jujur ke user dan/atau lempar ulang. Pemetaan error trigger Postgres
    WAJIB lewat `lib/services/pg_trigger_codes.dart` (kontrak tunggal).
9. **Version wajib naik tiap update app (Skema A):** setiap perubahan kode (`lib/`, `supabase/`, `.github/`, `pubspec.yaml`, `assets/`) yang di-push ke `main` wajib bump version — `pubspec.yaml` (`version:`) dan `lib/utils/app_info.dart` (`AppInfo.version`) harus identik; fix kecil → `+build` saja (`2.3.9+22` → `2.3.9+23`), fitur/perilaku baru → `+patch/minor`; catat versi baru di `AUDIT.md` §7. **Tiap bump version wajib tambah entri `assets/changelog_id.md`** (seksi "Yang baru di X.Y.Z" paling atas + sesuaikan "Versi terpasang") — changelog adalah janji ke user, jangan basi. Docs-only (`AGENTS.md`/`AUDIT.md`/`README.md`/`docs/`) boleh tanpa bump. Tanpa bump = jangan push.

---

## 8. Kontak / environment

- HP: Termux Android, working dir home.
- `dart` ada lokal; **`flutter` tidak** — analyze/test = CI.
- `gh` CLI ter-login ke `Sendysyah27`.

<!-- antislop:start -->
## antislop
For UI, copy, people, mobile layout, or code comments work, read `antislop.md` (core) and then the skill for the task:
- UI / visual: `skills/antislop-ui/SKILL.md`
- Copy & text: `skills/antislop-copywriting/SKILL.md`
- People / accessibility: `skills/antislop-human/SKILL.md`
- Mobile / responsive: `skills/antislop-layoutmobile/SKILL.md`
- Code comments: `skills/antislop-code/SKILL.md`
Before starting, ask the user when antislop applies: during the work, or after it is done.
<!-- antislop:end -->
- **Pilihan tema Otomatis+Noir (2026-09-27, SDD 7 task, run CI berikut):** prefs `app_theme_choice` + `themeChoice` (default `otomatis`, fail-safe) + `SsrTheme.noir()` restore dari `0bdeb7b` + wiring `main` (noir → theme+darkTheme kembar, themeMode tetap system) + picker SegmentedButton di settings + `ThemeStepScreen` setup user baru (setelah consent, sebelum auth) + 127 `AppColors.` mati di 14 file dikonversi ke colorScheme (mapping spec §3; emeraldDeep/gold/chip TETAP; overlay TETAP). Bump `2.4.3+26`. **`SsrTheme.noir()` resmi dihapus 2026-09-28** -> tema Otomatis pakai `AppTheme.light()`, Noir pakai `AppTheme.dark()`. Spec `docs/superpowers/specs/2026-09-27-theme-chooser-design.md`, plan `docs/superpowers/plans/2026-09-27-theme-chooser.md`.
- **Fix 5 bug user (2026-09-28, `932c420`+`94c1201`, run `36359719439` hijau, 218 test):** (1) tema tak bisa balik Otomatis — `setThemeChoice` tolak semua selain `noir` → terima `otomatis`+`noir`, tolak sisanya (test tetap harapkan invalid no-op); (2) CSV round-trip — `15000.0` dibaca 150000 (buang titik tanpa nolnya) → pecahan nol 1-2 digit dibuang bareng titik, `.000` tetap ribuan, desimal tunggal `10.5` didukung; alias header `dompet_id`/`ke_dompet_id` (format cadangan); `matchWalletId` kenal UUID; pratinjau kosong tampilkan mapping + alasan tombol mati (`imp_need_wallet`); ekspor laporan tambah kolom `dompet,ke_dompet` + nominal bulat tanpa `.0`; (3) ikon kategori — meta tersimpan tapi nol konsumen → notifier global `categoryMeta` (seed di `main`, update tiap save) + `svgForMetaIcon`/`metaSlotColor` dipakai `TxRow._TxBadge` + `_RecapBadge` (tanpa meta = tampilan ledger lama); (4) settings — kartu Bahasa/Mata uang/Font dibungkus builder (reaktif), pintu hub bawa `focus` + auto-scroll (`SettingsScreen(focus)`), 6 hasil search `hub_*` beraksi nyata (toggle mask/dialog/share) bukan no-op — review menemukan delegate kembalikan `route` bukan titleKey → route distinktif `hub_mask/hub_about/...`; (5) ganti PIN via PIN lama dulu (`checkOld` → `verifyPin`, lockout jujur, tanpa-PIN langsung ke baru) + email magic-link jadi cadangan "Lupa PIN?" (kunci baru `st_pin_old/next/forgot`). Pelajaran: `dart` tanpa `--enable-asserts` memberi PASS palsu (2 fail CI lolos lokal) — selalu `--enable-asserts`; CI sempat merah 1x (fix `.0` setengah: `15000.0`→`150000`). Bump `2.4.4+27`. APK `SSR-SPACE-2.4.4-27-fix-5bug-arm64.apk`.
- **Batch ikon+bantuan+profil (2026-09-28, `6a3f01f`, run `36361554023` hijau, 220 test):** (A) pratinjau `_CatRow` WYSIWYG — dot warna tetap, ikon render `SvgPicture` resolusi sama dgn TxRow (meta → `svgForMetaIcon`+warna, default → `svgForCategory`+tint primary; vonis SS: outline-Phosphor vs SVG-ledger); (B) `changelog_id.md` ditulis ulang (2.4.5 + 2.4.3/2.4.4 + inti tetap; versi terpasang jujur) + aturan baru §7: tiap bump version wajib entri changelog; (C) `HelpScreen` (tutorial 6 + FAQ 6, `hp_*` 27 kunci ID+EN, `test/help_test.dart`) dibuka hub Tentang + search `help` (route `hub_help`→`help`); (D) avatar inisial workspace di leading Beranda → tab Profil via `onProfil` (pola `onCatat`). Bump `2.4.5+28`. APK `SSR-SPACE-2.4.5-28-bantuan-profil-arm64.apk`.
- **Notif tiap tersimpan (2026-09-28, `1bb6720`+fix `1e7f0ec`, run `36365717961` hijau, 222 test):** tiap auto-catat + Simpan manual (`forceSave` tangkap `txId` + `offer()`) munculkan overlay bubble; bila overlay tak tampil (popup OFF/tanpa izin/blokir OEM) → fallback head-up `AutoSavedNotify` (channel `ssr_auto_saved` HIGH, id stabil `autoSavedId`, ketuk → app → sheet koreksi via pending). Tanpa ganda, tanpa dep/migration baru. CI merah 1x (`show()` v22 named-only). Bump `2.4.6+29`. APK `SSR-SPACE-2.4.6-29-notif-tersimpan-arm64.apk`.
- **Fix head-up selalu tampil (2026-09-28, `d1340a0`, run `36367696687` hijau):** vonis SS + Tes overlay gagal di HP user: MIUI menelan `showOverlay` tanpa error → `shown=true` palsu → fallback tak jalan (hanya teks sematan servis). Revisi disetujui: head-up `AutoSavedNotify` SELALU ditembakkan tiap `offer()` (overlay tetap dicoba dulu). Bump `2.4.6+30`. APK `SSR-SPACE-2.4.6-30-notif-headup-arm64.apk`.
- **Fix QRIS ISAKU (2026-09-28, `14de952`, run `36370503290` hijau):** vonis SS shade: "Pembayaran QRIS statis diterima Rp100.000" mengandung `pembayaran`+`diterima` → dua-arah → null → dilewati. Fix sempit di `classifyNotif`: `diterima` kalahkan `pembayaran`-generik saja (sinyal keluar eksplisit tetap ambigu); test teks asli + regresi. Bump `2.4.6+31`. APK `SSR-SPACE-2.4.6-31-qris-isaku-arm64.apk`. Sisa: notif "Transaksi Belanja" tanpa Rp terlihat tak bisa dicatat tanpa nominal.
- **Pending QRIS-merchant GoPay (2026-09-28, `66dd759`, run `36373607447` hijau):** alur dua notif dari SS user — (1) sukses tertahan di saldo merchant, (2) susulan "Pencairan dana berhasil Rp100.000" = dana benar cair. `isMerchantQrisPending` (GoPay + qris + in, kecuali mengandung `cair`) → status `st_pending_settle`, tak insert + tak merge; kunci masuk baru `pencairan/dicairkan/dana cair` → notif cair tercatat Masuk dan boleh merge. TX-000041 lama (kaki "diterima") jadi tak valid menurut aturan baru — histori tak diubah. Bump `2.4.6+32`. APK `SSR-SPACE-2.4.6-32-qris-pending-arm64.apk`.
- **Ketik cepat lokal (2026-09-28, `c11d279`+`23a0237`, run `36382853168` hijau):** user pilih mesin lokal (gratis/offline) atas AI-cloud; `quick_input_parse.dart` murni (nominal rb/jt/k, jenis in/transfer/out, alias kategori, dompet sumber = disebut duluan; lokal `dart --enable-asserts` 15/15) + kolom Ketik cepat di `TxInputSheet` prefill live (tambah-saja, Simpan tetap konfirmasi) + `test/quick_input_test.dart` (8 test). CI merah 1x (`unused var best` info). Bump `2.4.7+33`. APK `SSR-SPACE-2.4.7-33-ketik-cepat-arm64.apk`.
- **Validasi device ISAKU→GoPay (2026-09-28):** bayar QRIS dari ISAKU, masuk ke GoPay — ISAKU-out + GoPay-in (telat, "bergantian") keduanya tercatat lalu **auto-merge jadi 1 baris transfer** (nominal sama, dompet beda, ≤10 mnt). Perilaku sesuai desain, tanpa ubah kode.
- **Desain PIN + pad on-screen (2026-09-28, `2.4.10+38`, run `36405433332` hijau):** vonis SS user "design pin jelek": akar pil emerald = regresi `3f43bbb` (TextField `PinField` tak lagi `Opacity(0)` → kena `focusedBorder` tema `app_theme.dart`; kotak empty border alpha 0.4 nyaris invisible). `PinField` kini display-only (nol TextField → bug + IME mati di akar; kotak 40×48 gap 8, empty outline penuh / filled primer 8% / selected primer / error); `PinPad` baru (4×3, `NumpadKey` diekstrak dari `TxNumpad` jadi `numpad_key.dart`, logika `pinKeyInput` murni (**nol di depan sah**, lokal `dart --enable-asserts` 12/12)); `LockScreen` badge lingkaran lock + headlineSmall + **auto-verify 6 digit** (tombol Buka dihapus, salah → clear + guard `_verifying`); onboarding + `_NewPinForm` → StatefulWidget (`_activePin`, auto-advance, ketuk pilih kolom); pad juga di `pin_dialog` + hapus budget (content dibungkus scroll, aman landscape) + settings `checkOld`. Test: 3 case `pinKeyInput` di `tx_input_test` + `test/pin_field_test.dart` (3 widget test). CI merah 1x: `NumpadKey` kasih `Material` `borderRadius`+`shape` ganda (warisan `TxNumpad`, assertion runtime; latent karena tak pernah dibuild test & mati di release) → fix `8340ca8` buang `borderRadius` di Material. Tanpa dep/migration; changelog 2.4.10 ✓. APK `SSR-SPACE-2.4.10-38-pinpad-arm64.apk`.
- **E-Money NFC (2026-09-28, SDD 4 task, run `36420797043` hijau):** spike A LULUS device (Mandiri: saldo konsisten histori, tipe 1/2001, init=false bukan gate) → fitur read-only: `nfc_emoney_logic.dart` (parse/sort/mask/cap, `test/nfc_emoney_test.dart` 8 test) + `nfc_emoney.dart` (initOnce/read/prefs `nfc_cards`/`nfc_history_checks`, tanpa top-up) + `NfcCardsScreen` (tile hub Data, sheet hasil + taut dompet + hapus); dep pin `prepaid_lib_flutter_null_safety: ^1.0.1` + 4 patch CI + izin NFC (required=false) + minSdk 26 (Android 8.0+). Tanpa migration. Batas sadar: Flazz/TapCash/JakCard belum terbukti device; vendor unverified. Bump `2.4.11+45`. APK `SSR-SPACE-2.4.11-45-nfc-arm64.apk`.
- **NFC + dompet lengkap (2026-09-28, run `36435488420` hijau):** gate NFC 3-state (`flutter_nfc_kit ^3.6.2`); kartu→dompet (saldo-awal + tawar selisih dua arah, kategori `Saldo awal`/`Penyesuaian`, rollback); rename/type tanpa PIN, hapus PIN + kosong saja (FK backstop), saldo-awal umum. Tanpa migration. Bump `2.4.12+46`. APK `SSR-SPACE-2.4.12-46-nfc-dompet-arm64.apk`.
- **Optimalisasi 2.5.0+47 (2026-09-28, spec `docs/superpowers/specs/2026-09-28-optimalisasi-design.md`, plan `docs/superpowers/plans/2026-09-28-optimalisasi.md`, run `36447227862` hijau, 260 test):** (P1) sheet cepat — `WalletCache` TTL 60 dtk (buka dari snapshot + refresh diam-diam, dingin via `Future.wait`), debounce ketik-cepat 300 ms; (P2) nav 4 tab, `OtherScreen` jadi route Profil via avatar (`nav_profil`, `nav_lainnya` dihapus, tap avatar 44px); (P3) koreksi instan DIHAPUS total (5 file + dep overlay + inject CI + `pinNotice`) → `AutoSavedNotify.showSaved` murni + `TxDetailSheet` read-only via `last_detail_tx`; (P4) pengingat mingguan id 7002 (`nextWeekly` 6/6 lokal, `wd_1..7`, default Minggu 20:00). CI merah 1x (`initialize` v22 named-only + unused import). Tanpa migration/dep baru. APK `SSR-SPACE-2.5.0-47-optimalisasi-arm64.apk`. We Space = roadmap §6 spec, bukan scope ini.
- **We Space 2.6.0+48 (2026-09-28, spec `docs/superpowers/specs/2026-09-28-we-space-design.md`, plan `docs/superpowers/plans/2026-09-28-we-space.md`, run `36462622027` hijau, 265 test):** mode Bebas/Bendahara per workspace (`organizations.space_mode`, `migration_15`, helper `can_write_space` + RPC `set_space_mode` + trigger `tx_manual_insert` + audit kick; RLS T16–T20 lulus lokal via Postgres Termux); `space_logic.dart` murni (lokal `dart --enable-asserts` 15/15) + `SpaceService` (mode/activity/seen prefs) + 13 kunci `sp_*`; badge pencatat di `TxRow` (`createdBy` model, tanpa nama/email); switch mode PIN-gate di detail workspace; layar Aktivitas Space + pintu hub + badge + route search; gate tulis jujur (`SpaceException` → `sp_only_treasurer` di tx/wallet/sheet/auto-track). Tanpa dep/FCM baru. Pelajaran: `library;` tanpa nama dihapus (risiko analyze); `_txError` perlu cabang `SpaceException` eksplisit (kalau tidak, pesan jujur tenggelam jadi generik).
- **Coolicons + aset ledger (2026-09-29, lokal, tanpa commit/push):** full Coolicons v4.1 (442 SVG + PNG + Webfont + Sprite, CC BY 4.0 Kryston Schwarze, atribusi `ATRIBUSI.md`) di `/sdcard/assets/Coolicons-v4.1/` (14M); staging siap-APK di `/sdcard/assets/SSR-SPACE-coolicons/` (subset 28 SVG kurasi 120K + 6 ledger baru `cat_invest/donate/family/sport/pet/sos` gaya `cat_*` + `cool_icons.dart` murni + `INTEGRASI.md`); cermin lokal uncommitted (`assets/icons/coolicons/`, 6 `cat_*.svg`, `lib/theme/cool_icons.dart`); verifikasi lokal SVG OK 6/6 + `dart --enable-asserts` 10/10. Belum: entri `pubspec` assets, bump version + changelog, kredit layar Tentang, sambung `svgForCategory` — ikut push berikutnya.
- **Wizard catat + scan struk (2026-09-29, run `36524609353` hijau):** catat 2 langkah (jenis+kategori grid ikon ledger → Lanjut → form; edit langsung form); scan struk ML Kit on-device via kamera/galeri, hasil prefill form = preview (tanpa auto-save, foto dihapus, tanpa upload); `receipt_parse.dart` murni (lokal `dart --enable-asserts` 10/10, teks struk Indomaret asli) + `test/receipt_parse_test.dart`; dep `image_picker` + `google_mlkit_text_recognition` (tanpa izin Manifest, intent sistem). CI merah 1x (enum + kurung). Tanpa migration. Batas sadar: APK arm64 36.4M (+12M model Latin). Bump `2.8.0+50`. APK `SSR-SPACE-2.8.0-50-wizard-scan-arm64.apk`.
- **Polish a11y (2026-10-05, lokal, belum push/CI):** tindak lanjut audit impeccable native 10/20 — 5 IconButton ikon-saja → tooltip + label Semantics tombol hapus numpad/PIN + tokenize 1 hardcode emas + bump `2.8.0+56` + changelog. Visual/behavior nol berubah. Detail: AUDIT §7.
- **Virtualisasi riwayat (2026-10-05, lokal, belum push/CI):** tindak lanjut P1 audit — `tx_day_slivers.dart` + `CustomScrollView` di transaksi/dompet/laporan (mode baca) + kartu via `DecoratedSliver`; path reorder laporan tetap eager. Pixel/behavior nol berubah + bump `2.8.0+57` + changelog. Detail: AUDIT §7.
- **Distill ikon (2026-10-05, lokal, belum push/CI):** tindak lanjut P1 audit — 15 badge ledger → Coolicons (sport/pet/sos tetap, tak ada padanan) + Material terakhir → DuoIcon + hapus font Phosphor-Duotone mati (568KB, 55/55 ikon resolve Coolicons) + bump `2.8.0+58` + changelog. Detail: AUDIT §7.
- **CI infra (2026-10-06):** kuota artifact penuh → APK pindah ke rilis rolling `ci-apk` via `gh release upload --clobber` di `apk.yml` (+`permissions: contents: write`, tanpa action baru) + bump `2.8.0+59` + changelog. Unduh: `gh release download ci-apk -D /sdcard/Download/SSR-SPACE/`.
- **Budget alerts (2026-10-06, SDD 4 task, branch `feat/budget-alerts`):** trigger `check_budget_alert` AFTER INSERT belanja (fail-open, agregasi grup lapis-atas, null → Lainnya) + tabel `budget_alerts` (member-read saja, tanpa backfill) + `warn_pct` custom 1–100 per budget + banner Budget + badge hub Profil (seen via prefs) + assert RLS T21–T25. **User wajib jalankan `migration_16` manual.** Bump `2.8.0+60`.
- **Fix scan struk (2026-10-08, lokal, belum push/CI):** vonis = R8/shrink tanpa keep-rules men-strip class ML Kit → NPE `processImage` di device (7 fix konversi gambar sebelumnya menembak layer yang salah). Opsi A: step `apk.yml` tulis `proguard-rules.pro` (`-keep com.google.mlkit.**` + dontwarn 4 modul bahasa) + wiring ke block release KTS/Groovy; `receipt_scan_service.dart` kembali ke `InputImage.fromFilePath` resmi (±40 baris konversi NV21 dibuang); dep `image` dilepas + `test/receipt_nv21_test.dart` dihapus; parser + strings + sheet tak tersentuh. Bump `2.8.0+61` + changelog. Verifikasi akhir = CI hijau + scan device kamera/galeri.
- **Fix parser total Indomaret (2026-10-08, TDD RED 4-merah → GREEN 10/10 lokal):** OCR 2.8.0+61 jalan tapi total null (Rp0 + `rcp_partial`) — regex `total` literal tak tahan OCR cacat. `receipt_parse.dart` saja: `_isTotalLine()` (buang spasi, `0`→`o`), prefix sebelum ekor tunai/kembali di baris gabung, intip baris-berikut murni-angka; postcode/TUNAI/KEMBALI/DPP/HARGA JUAL dijamin tak kepilih. 6 test baru + struk nyata user (`_t3`, 25.000) di `test/receipt_parse_test.dart`. Service/strings/sheet nol ubah (tanpa upload, foto tetap dihapus). Bump `2.8.0+62` + changelog.
- **Dialog teks OCR mentah (2026-10-08):** device 2.8.0+62 tetap Rp0 padahal parser lolos 10/10 → teks mentah device yang cacat, perlu bukti asli. `lastRawOcrText` di service (reset tiap scan, isi setelah `processImage`, memori saja) + dialog `SelectableText` tiap selesai scan (sukses/gagal; kosong → `rcp_raw_empty`) + 3 kunci strings. Tanpa upload, foto tetap dihapus, teks mentah tak masuk `ErrorReporter`/DB. Bump `2.8.0+63` + changelog.
- **Parser OCR-acak (2026-10-08, TDD RED 5-merah → GREEN 5/5 lokal):** bukti mentah device: `TOTAL BELANJA :` tanpa angka + `25,000` nyasar 3 baris. Prioritas baru: baris-TOTAL → `PURCHASE:` (QRIS) → modus standalone (suara ≥2, seri = tolak). Bonus RED: peek H2 comot TUNAI saat banyak angka nyasar → peek kini hanya bila 1 angka nyasar. 5 test baru (`_t4` mentah user + purchase/modus/seri). Bump `2.8.0+64` + changelog.
- **Grand + anti-cacah + tanggal (2026-10-08, TDD RED 4-merah → GREEN 8/8 + regresi 7/7 lokal):** 2 struk gagal device — BANGOR (Grand mangled → 73.636, harusnya 81.000) + KOPI (Rp1 + 2029). Fix `receipt_parse.dart`: Grand valid override total; Grand cacat → tender e-money (tunai hanya tanpa KEMBALI); threshold Rp100 + tolak baris cacah (`item|qty|pax`); tahun ≤ now+1. 8 test baru (`_t5/_t6` + grand/tunai/cacah/threshold/tanggal). CI merah 2x: vonis awal salah cabut `v!` (8200-an error `unchecked_use_of_nullable`) → vonis benar = `amount!`/`grand!` yang redundan (terpromosi `== null ||`); pelajaran: baca kolom warning, jangan asal. Bump `2.8.0+67` (lint-only, tanpa ubah perilaku) + changelog.
- **Relasi aritmetika (2026-10-08, TDD RED 4-merah → GREEN 5/5 + regresi 15/15 lokal):** Kopi Kenangan 2.8.0+67 Rp0 — label tanpa angka + 6 angka nyasar @1x. Fix: triple tunai-kembali (tepat 1 set + label → nilai tengah; temuan debug: 1 triple terbaca 2 arah) + jumlah-item (subset ≥2, NPWP/TRXID/poinku/tanggal/voucher dikecualikan, cap 12). Tanpa label/triple-ganda → null. 5 test baru (`_t7` + triple/ambig/itemsum). Bump `2.8.0+68` + changelog.
- **Item hanya produk (2026-10-08, TDD RED 2-merah → GREEN 5/5 lokal):** catatan device sampah (`Server KK 1`, `ML-F 1`, `Order Date: 48`) — reproduksi persis di RED. Fix items: nama ≥3 huruf + harga ≥Rp100 + `_fragKey` (server/wifi/order/alamat/NPWP/member/dsb) + total-toleran di loop item. 3 test baru (`_t8` + note + NPWP). Bump `2.8.0+69` + changelog.
- **Anti-sampah kontak (2026-10-08, TDD RED 6-merah → GREEN 8/8 lokal):** note `19,900 · ihatsApp + 7818` — 2 mekanisme terbukti: merchant fallback comot angka murni + keyword cacat lolos guard literal. Fix: merchant wajib ≥3 huruf + `_phoneLine` (`+digit`, digit polos ≥8) + `_fragKey` kontak (whatsapp/telp/hp/http/@/dsb) + gabung fragmen + tolak caps-tengah (`[a-z][A-Z]`). 5 test baru (`_t9` + merchant/phone/fragmen/caps). Bump `2.8.0+70` + changelog.
- **Polish + fix 8 temuan (2026-10-09, run `37899152461` hijau):** gear settings AppBar Beranda + search auto-fokus + 8 fix audit (PDF try, guard month, substring aman, mounted 6 layar, kode mati, komen). Langsung hijau. Bump `2.12.1+75`. APK `SSR-SPACE-2.12.1-75-arm64.apk`.
- **LOOP 4 Gamifikasi (2026-10-09, run `37893446103` hijau):** 8 badge + 3 tantangan opt-in + 7 level, 1 layar Arcade + baris Beranda. XP deterministik, tanpa migration/dep. Lokal 24/24, CI 11 test baru, merah 1x (`int?` lolos cek). Bump `2.12.0+74`. APK `SSR-SPACE-2.12.0-74-arm64.apk`.
- **LOOP 3 Goals (2026-10-09, run `37891373844` hijau):** target nabung prefs (auto sejak dibuat/manual) + GoalsScreen hub Data + forecast jujur + dana darurat 3 level + kartu Beranda. Lokal 26/26, CI 9 test baru, merah 3x (beda pola widget baru). Bump `2.11.0+73`. APK `SSR-SPACE-2.11.0-73-arm64.apk`.
- **LOOP 2 Smart Nudges (2026-10-09, run `37878590894` hijau):** nudge pace maks 2 + insight mingguan dismissable + banding bulan di Laporan (top 3). Offline-first lokal, tanpa migration/dep. Lokal `dart --enable-asserts` 23/23 (temu off-by-one minggu), CI 6 test baru, merah 2x (`_ymd` ganda + `!` tak perlu). Bump `2.10.0+72` + changelog. APK `SSR-SPACE-2.10.0-72-arm64.apk` (pola `-p` spesifik).
- **LOOP 1 Daily Touch (2026-10-09, `5ac0d76`, run `37874816407` hijau):** streak harian (grace 1 hari, milestone 7/30/100) + health score 0-100 (40/30/20/10 + delta + dialog rincian) di Beranda + pace budget per kategori (aman/waspada+tanggal/bahaya) di Budget + ringkasan di Beranda. Offline-first lokal, tanpa migration/dep. Lokal `dart --enable-asserts` 25/25, CI 18 test baru. Bump `2.9.0+71` + changelog. APK `SSR-SPACE-2.9.0-71-arm64.apk`.
- **Form catat jelas + OCR semua kategori (2026-10-08, 2 bagian, SDD chat-design approved):** B1 — label Nominal + error berlabuh per-field (`validateTxField`/`TxInvalid`, `validateTxInput` delegasi, test lama hijau) + chips ber-state aksen (`CategoryChips.selected/onPick` + test widget) + caption ketik-cepat + judul Langkah 1/2 + Kembali (ganti Ubah) + hint tanggal + helper dompet-tujuan + banner asal-struk + subkategori lipat; 9 kunci strings. B2 — `receipt_kind.dart` murni (registry `kReceiptDocPatterns` minimarket/dining/generic + `detectReceiptKind` + `suggestReceiptCategory` merchant→item, guard daftar) + `test/receipt_kind_test.dart` (8 test, lokal `dart --enable-asserts` 8/8); sheet pakai saran (menang atas default Belanja). Tanpa migration/dep/upload; foto tetap dihapus. Bump `2.8.0+65` + changelog.
- **Fix FC 2.13.1 aman (2026-10-10, systematic-debugging, tanpa bypass):** vonis H1 MethodChannel widget + broadcast native tiap Beranda + H2 izin notif diminta di `main()` startup. Widget channel DISABLE sementara (prefs-only + try-catch + `catchError`, tanpa inject `apk.yml`); schedule silent di startup (`interactive=false`), izin hanya via toggle settings (`notificationsAllowed` + `st_notif_denied`, `interactive:true`); heads-up max/high kembali. Tanpa migration/dep. Bump `2.13.7+84`.
- **Sprint Batch 1 (2026-10-10, bounded, `2.14.0+85`):** (1) lupa password — `AuthService.resetPassword/updatePassword`, `PinLinkVerify.consume` terima `type=recovery` → flag `passwordRecovery`, `SetPasswordScreen` (validasi murni `newPasswordError` + test), routing Splash (initial-link anti-race) + AuthScreen/MainShell (hangat); (2) invite `tryParseInviteDate` fail-closed (rusak → kedaluwarsa, label `–`) + test. Tanpa migration/dep/config Dashboard baru (pakai ulang callback PIN). Roadmap: `docs/SPRINT_ROADMAP.md`, audit: `docs/SPRINT_AUDIT.md`.
- **Sprint Batch 2 (2026-10-10, bounded, `2.15.0+86`):** (1) `TrackWizardScreen` 3 langkah (izin → master → mapping pakai ulang `BankTrackRow`, flag `track_wizard_done`) + tombol/banner di notif_settings; (2) pagination Transaksi (`listMonthPage` range 100 + `txPageHasMore` murni + test, infinite scroll + footer + caption jujur `tx_partial`); `listMonth` lama tak disentuh. Tanpa migration/dep.
- **Sprint Batch 3 (2026-10-10, bounded, `2.16.0+87`, keputusan Hibrida):** kuota server-side `migration_17` (RPC `check_quota` + trigger `trg_auto/member/workspace_quota` → `QUOTA_EXCEEDED`; suite RLS T28-T30 lulus lokal via Postgres Termux) + gate klien server-dulu-lokal-fallback (`canAutoTrack/Invite/CreateWorkspaceServer`) + mapping error (`saveErrorStatus`, `iv_quota`) + Billing jujur (tombol palsu → chip `bl_soon`, tanpa baris pending). **User wajib jalankan `migration_17` manual.** Tanpa dep baru.
- **Sprint Batch 4 (2026-10-10, bounded, `2.17.0+88`):** (1) login Google — dep `google_sign_in ^6.3.0`, native dulu (`signInWithIdToken`, batal = diam) → gagal config fallback browser `signInWithOAuth` (deep-link ditangani plugin otomatis; AuthScreen dengar `onAuthStateChange` + guard `_navigated`); (2) biometrik — dep `local_auth` aktif (`BiometricAuth` fail-closed + notifier `biometricEnabled` default OFF + `_BiometricCard` + auto-coba & tombol di LockScreen + `markUnlocked()`), PIN selalu fallback; `secure_storage` DITUNDA jujur (butuh refactor sync→async). CI: izin `USE_BIOMETRIC` + `google-services.json` kondisional dari secret. User wajib: kredensial Google Cloud + Providers→Google ON (+SHA-1 untuk native). Tanpa migration.
- **Sprint Batch 5 (2026-10-10, bounded, `2.18.0+89`):** (1) angka eksak skala penuh — RPC `month_mix` + `month_figures.dart` murni (fold + fallback converter + test) + `monthMix()` service; Beranda hero/health/pace dari fold (display halaman-1, count `figN`); Laporan rekap/banding dari fold + display infinite scroll + ekspor full-load cap-2000; (2) heartbeat anti-pause 3 lapis (`heartbeat` + `touch_heartbeat` + cron guarded + `heartbeat.yml` tiap 3 hari + touch harian di main). Suite RLS T31/T32 lulus lokal. **User wajib jalankan `migration_18` manual.** Tanpa dep baru.
- **Fix Google native (2026-10-10, `2.18.0+90`):** vonis = `serverClientId` tak dikirim → audien idToken salah → Supabase tolak → fallback browser. `googleWebClientId` dari dart-define `GOOGLE_WEB_CLIENT_ID` (secret CI, kosong = perilaku lama) + wiring 2 build command + log alasan gagal native. User wajib: Web OAuth client ID di secret + provider Supabase.
- **Fix biometrik diam (2026-10-10, systematic-debugging, `2.18.0+91`):** vonis = `authenticate()` butuh `FlutterFragmentActivity`, template CI `FlutterActivity` → `no_fragment_activity` tiap tap + ditelan (`false` sunyi). Inject CI ganti MainActivity ke Fragment (Kotlin+Java) + `BiometricAuth.lastError` + pesan `bio_failed` di LockScreen + `test/biometric_auth_test.dart` (fail-closed tanpa platform). `canCheckBiometrics` tak butuh itu → tombol tetap muncul (sesuai laporan).
- **Sprint Batch 6 (2026-10-10, bounded, `2.19.0+92`):** realtime sync — `RealtimeSync` (1 channel/org: tx/anggota/dompet/budget, debounce 2 dtk → reload 4 tab, lifecycle ikut MainShell, reconnect plugin + fallback reload-resume) + `migration_19` (REPLICA IDENTITY FULL + publication guarded) + RLS T33 + `test/realtime_sync_test.dart`. Tanpa dep/migration manual selain 19. **User wajib jalankan `migration_19` manual.**
- **Sprint Batch 7 (2026-10-10, bounded, `2.19.0+93`):** squash 16 file 02..19 → `migration_squashed.sql` (gabung verbatim + guard pg_cron ala 18; ekuivalen dump-terbukti vs rantai lama, suite 78 asserts hijau via baseline baru) + hapus `dashboard_service`(+test), `requestUpgrade`, dep `flutter_secure_storage` (nol referensi). Tanpa migration manual (DB lama tak perlu apa-apa).
- **Sprint Batch 8 (2026-10-10, bounded, `2.20.0+94`):** cache offline prefs (mix + halaman tx + BudgetMonth; toMap/fromMap baru; tulis-saat-sukses/baca-saat-jaringan-gagal, error server tetap rethrow) + `netOnline` pasif + banner global + reload saat online-kembali; tulis offline = error jujur (tanpa outbox). Tanpa migration/dep.
- **Sprint Batch 9 (2026-10-10, bounded, `2.21.0+95`):** backup JSON penuh + restore (`backup_json.dart` murni: build/parse/plan match-nama + strip + cap-2000 + test; service IO: fetchAll/save/share/tempel/restore hitung jujur; `BackupScreen` + tile hub; restore via tempel-teks pola impor-CSV — `file_picker` dibuang setelah melawan 3x: konflik win32 vs share_plus, churn API 11/12/13, AAR native tak cocok registrant). CSV/backup-CSV/impor/share sudah ada — tanpa duplikasi. Tanpa migration/dep baru.
- **Sprint Batch 10 (2026-10-10, bounded, `2.22.0+96`):** notifikasi lokal alert budget (`budget_alert_notify.dart`: kunci tampil bulan|kategori|level cap-60 + channel HIGH + ringkasan multi + izin sunyi + fail-silent; hook idempoten di sheet catat/auto-track ×2/resume; threshold warn_pct + dedup server + banner dipakai ulang, tanpa duplikasi). Tanpa migration/dep.
- **Sprint Batch 11 (2026-10-11, bounded, `2.23.0+97`):** Smart Subscription Tracker — `subscription_detect.dart` murni (grup label+nominal, jeda 21–40 hari, 3x=Pasti/2x=Mungkin, transfer/masuk/rusak dibuang; TDD RED gagal-file-hilang → GREEN 14/14 lokal `dart --enable-asserts`, `test/subscription_detect_test.dart` 10 test) + `SubscriptionsScreen` hub Data (pindai 4 bulan via `listMonth` fail-open per bulan, total/bulan, chip Pasti/Mungkin/Baru/Otomatis, Jadikan tagihan prefill `RecurringBill` + Abaikan prefs `subscription_ignored` cap-100) + 18 kunci `sub_*`. CI merah 1x (`dangling_library_doc_comments` kepala `///` → `//`). Tanpa migration/dep. APK `SSR-SPACE-2.23.0-97-arm64.apk`.
- **Sprint Batch 12 (2026-10-11, bounded, `2.24.0+98`):** Bill Splitter patungan — `bill_split.dart` murni (`equalShares` sisa-ke-pertama total-pas, `validateCustomShares` empty/nonPositive/mismatch, `debtsOf` lewati payer+lunas, `isFullySettled`, `shortMemberLabel` ID-8+Saya + `meSuffix` i18n; TDD RED gagal-file-hilang → GREEN 24/24 lokal, `test/bill_split_test.dart` 11 test) + `BillSplitsScreen` hub Data (wizard 3 langkah: pilih tx `out` 100 terakhir + judul fallback label tx → peserta centang + pembayar dropdown → Rata/Custom + pratinjau; detail utang "{a} berutang {m} ke {b}" + Tandai lunas/Batalkan + hapus; store prefs `bill_splits` cap-30) + 24 kunci `bs_*`. CI merah 1x (`ssrSegmentedStyle` ada di `tx_type_selector`, bukan `app_theme` → tambah import). Tanpa migration/dep. APK `SSR-SPACE-2.24.0-98-arm64.apk`.
- **Sprint Batch 13 Revisi (2026-10-11, bounded, `2.25.0+99`):** Utang-Piutang Tracker — target-nabung DIBATALKAN user (sudah ada di GoalsScreen; perubahan `savings_goal`/test di-revert bersih) → `debt_track.dart` murni (`DebtRecord` utang/piutang + nama/total/tanggal/catatan, `DebtPayment` riwayat, `remaining`/`paidTotal`/`isSettled`, `applyPayment` cap-di-sisa, `validatePayment` nonPositive/over, `debtTotals` sisa-dua-jenis; TDD RED gagal-file-hilang → GREEN 22/22 lokal, `test/debt_track_test.dart` 10 test) + `DebtsScreen` hub Data (kartu total sisa utang vs piutang, form jenis/nama/nominal/tanggal-picker/catatan, detail + dialog Bayar default=sisa + riwayat + hapus; store prefs `debts` cap-50) + 25 kunci `db_*`. CI: analyze+test hijau, build split-APK mati exit-143 (runner kill, bukan kode) → rerun hijau run `38124510760`. Tanpa migration/dep. APK `SSR-SPACE-2.25.0-99-arm64.apk`.
- **Sprint Batch 14 (2026-10-11, bounded, `2.26.0+100`):** Export Excel — dep baru `excel_plus ^2.23.0` (MIT pure-Dart, API terverifikasi via docs: rename/`[]`/`save`/`appendRow`/`setAutoFilter`/`freezePanes`/`rowsAsMaps`) + `report_xlsx.dart` (`buildReportXlsx`: sheet Transaksi, header identik CSV, nominal Int/DoubleCellValue, autoFilter A1:Gn, freeze baris 1) + `_exportXlsx` + tombol XLSX di `_MonthlySummary` (pakai ulang `_saveAndNotify`/`_exportItems`/`exportBaseName`, gratis spt CSV) + kunci `r_share_xlsx` + `test/report_xlsx_test.dart` (4 test round-trip). Langsung hijau run `38126792655` tanpa merah. Tanpa migration. APK `SSR-SPACE-2.26.0-100-arm64.apk` (40M, +1M dep).
- **Sprint Batch 15 (2026-10-11, bounded, `2.27.0+101`):** Widget home — snapshot `{date,text,text2,masked}` (text2 = sisa budget, kompatibel lama) + `refreshBudgetWidgetSnapshot(orgId)` (query sendiri: listMonth + limits, grup topOf tanpa-tabungan, definisi = pace/health) + channel `refresh` instan HANYA jalur simpan (sheet/auto/force/budget; timeout 2 dtk fail-silent; pelajaran FC 2.13.1 yang panggil tiap-load + sebab tak terisolasi) + Beranda inline tanpa-query (`snapBudgetLeft`, guard bulan berjalan) + inject apk.yml (layout `wg_line2` + GONE bila kosong, provider parse text2, periodik 0→30 mnt backstop, channel tahan FlutterActivity/FragmentActivity + assert keras, tap tak diubah). Test: text2 round-trip + `widgetBudgetLeft` + CI hijau run `38128457828` (bukti kompilasi native). Tanpa dep/migration. Verifikasi gambar/FC = device + `client_errors`. APK `SSR-SPACE-2.27.0-101-arm64.apk`.
- **Sprint Batch 16 (2026-10-11, architectural, `2.28.0+102`):** Dashboard Beranda — spec+plan (`docs/superpowers/specs+plans/2026-10-11-dashboard*`, SDD native 5 task, ledger `.superpowers/sdd/2026-10-11-dashboard/`): `dashboard_cards.dart` murni (order/hidden/lampu, TDD RED→GREEN 18/18 lokal; ruling: serialize dibuang, prefs stringList ala reports) + seksi bawah hero (order state + mode Susun panah/mata + dispatcher) + kartu budget traffic-light Top-3 (ambang warnPct, bar Spendee, CTA kosong, sembunyi bulan lampau) + grid 8 deep-link + utang ringkas prefs (CTA kosong). 9 kunci `dash_*`. CI langsung hijau run `38130492750`. Tanpa migration/dep. APK `SSR-SPACE-2.28.0-102-arm64.apk`.
- **Sprint Batch 17 (2026-10-11, bounded, `2.29.0+103`):** Cash-Flow Forecast — `cashflow_forecast.dart` murni (`dailyRate` abaikan transfer/rusak, `upcomingBills` window (from,from+30] + aktif, `projectForecast` 31 titik + min/end; TDD RED gagal-file → GREEN 10/10 lokal, `test/cashflow_forecast_test.dart` 6 test) + `_ForecastCard` di Laporan (LineChart garis + area + titik merah + garis nol + angka akhir bulan + banner danger, mask-aware, scheme-only) + load fail-open (`balances` + `listRange` 30d + `loadBills`, kartu sembunyi bila gagal, hanya bulan berjalan) + 4 kunci `cf_*`. CI langsung hijau run `38131845528`. Tanpa migration/dep. APK `SSR-SPACE-2.29.0-103-arm64.apk`.
- **Fix Excel rapih (2026-10-11, `2.29.0+104`, systematic-debugging, SS bukti):** vonis terukur per item (default lebar/format/style) — `xlsx_layout.dart` murni (`xlsxFitWidth`, TDD RED→GREEN 5/5 lokal) + builder `updateCell` per sel: lebar isi (catatan cap-50), tanggal sel-date `DD MMM YYYY`, nominal `standard_3/4`, header bold + teal700 + putih, indent + baris judul 22. CI merah 2x (vonis tepat: `indexByColumnRow` named-only + join di luar list) → hijau run `38133668958`. APK `SSR-SPACE-2.29.0-104-arm64.apk`.
- **Sprint Batch 18 (2026-10-11, bounded, `2.30.0+105`):** Voice Input — mic di kolom ketik-cepat → `VoiceInput` tipis (`speech_to_text ^7.5.0`, locale id-ID, `listenOptions`) isi `quickC` → pipeline `_applyQuick` existing (prefill, simpan tetap manual); `normalizeSpoken` murni di `quick_input_parse` (TDD RED→GREEN 5/5 lokal, test CI); ikon `User_Voice.svg` + `AppIcons.voice` (codepoint bebas `0xe1f0`); izin runtime mic + `RECORD_AUDIO` inject CI; 5 kunci `vc_*`. CI merah 2x (deprecated `localeId`/`partialResults` → `SpeechListenOptions`/`listenOptions`, vonis docs 7.5) → hijau run `38135041795`. Tanpa migration. Batas: butuh internet + hasil bisa dikoreksi. APK `SSR-SPACE-2.30.0-105-arm64.apk`.
- **Fix mic diam (2026-10-11, systematic-debugging, `2.30.0+106`):** vonis = `listen()` abaikan bool plugin + tanpa `onError` → error recognizer (no_match/timeout) mati sunyi, UI stuck "mendengarkan". Fix: `isListening` jujur (return `listen()` mentah dynamic, jangan dipercaya) + `onError`→`voiceErrorKey` murni (`vc_hear/vc_denied/vc_error`, TDD 8/8 lokal) + status selesai-tanpa-hasil jujur + silang-cek `hasPermission` + assert `RECORD_AUDIO` di inject. CI hijau run `38136908634`. Pelajaran: tanpa logcat device, vonis dari baca kode + docs API. APK `SSR-SPACE-2.30.0-106-arm64.apk`.
- **Fix mic lanjut (2026-10-11, riset user, `2.30.0+107`):** screenshot bukti "Gagal mulai mic" = start gagal (bukan dengar gagal). Fix: coba locale default dulu + retry id-ID (`voiceLocaleAttempts` murni, TDD), cegah offline (`vc_offline` via `netOnline`). Verifikasi docs: `hasPermission`/`isListening`/`errorMsg` stabil; `androidIntentLookup` dicatat next-step bila start tetap gagal. CI hijau run `38140252206`. APK `SSR-SPACE-2.30.0-107-arm64.apk`.
- **Fix voice root-cause (2026-10-11, izin+service OK device, `2.31.0+108`):** buktikan manifest (assert RECORD_AUDIO lolos CI, dialog izin muncul) → fokus kode: init SEKALI saat sheet dibuka (tunggu future, tanpa race) + `debugLogging:true` + hapus API mati + pesan init-gagal bawa hitungan locale (`vc_init_fail`). speech_to_text tetap `^7.5.0` (latest stable terverifikasi, tak perlu update). CI hijau. APK `SSR-SPACE-2.31.0-108-arm64.apk`.
- **Fix OCR Kopi + mic fallback (2026-10-11, `2.31.0+108`):** SS bukti reproduksi persis di RED (PT/Jakarta jadi item). Fix: item hanya zona pra-total berangka (`TOTAL:`+angka ikut batas; TOTAL telanjang bukan) + tolak `^(pt|cv|ud)`; regresi t8/t9 READ 3-merah → GREEN lokal + CI. Mic "Gagal mulai mic" (init OK) → fallback `androidIntentLookup` (hipotesis tertulis, docs). Butuh mentah OCR untuk cookie hilang. APK final `SSR-SPACE-2.31.0-108-arm64.apk` (40.332.383 utuh).
- **Sprint Batch 22 (2026-10-11, bounded, `2.32.0+109`):** Daily Allowance — `allowance.dart` murni (`daysLeftInMonth` inklusif, `dailyAllowance`, `allowanceLight` merah≤0/kuning-proyeksi-boncos/hijau; TDD RED gagal-file → GREEN 15/15 lokal incl. kabisat) + kartu dashboard ke-4 (dot lampu + nominal/hari + sisa hari, token sama kartu budget, sembunyi tanpa-budget/luar-bulan) + registry append-missing-defaults (user lama otomatis dapat kartu; TDD probe tangkap salah-ekspektasi `utang`). CI merah 1x (info `unnecessary interpolation`) → hijau run `38155384591`. Tanpa migration/dep. APK `SSR-SPACE-2.32.0-109-arm64.apk` (40.332.467; unduh sempat korup-resume, loop temp-file hingga byte-pas).
- **Sprint Batch 23 (2026-10-12, bounded, `2.33.0+110`):** Net Worth — `networth.dart` murni (aset = dompet buckets + piutang, net = aset − utang, walk-back estimasi; TDD RED→GREEN 7/7) + kartu dashboard ke-5 + `NetWorthScreen` (breakdown liquid/savings/investments/piutang/utang + tren LineChart 6 titik estimasi + footnote asumsi, mask-aware) + 9 kunci `nw_*`. CI merah 3x (import loadDebts, const chart, case ganda — terakhir vonis `unreachable_switch_default`... aktual: duplikat case dari edit ganda) → hijau run `38167132985`. Tanpa migration/dep. APK `SSR-SPACE-2.33.0-110-arm64.apk` (40.332.551).
- **Sprint Batch 24 (2026-10-12, bounded, `2.34.0+111`):** Shared Wallet Keluarga = Ringkasan Anggota (temuan jujur: invite/peran/saldo-bersama/pencatat SUDAH ada) — `family_summary.dart` murni (agregasi createdBy/bulan, transfer/null diabaikan; TDD RED gagal-file → GREEN 6/6 lokal) + `FamilyScreen` hub Workspace (total workspace + baris anggota peran + Masuk/Keluar + kick owner/admin via RPC existing + invite) + ikon `members` (`0xe1f1`→Users.svg) + route search + 6 kunci `fam_*`. CI langsung hijau run `38169914332`. Tanpa migration/dep. APK `SSR-SPACE-2.34.0-111-arm64.apk` (40.332.611 utuh sekali jalan).
- **Batch 25 FINAL (2026-10-12, `2.35.0+112`):** (1) mic — run fallback CI tadinya merah (tak terpantau, bukan kode) + pesan gagal kini bawa kode diagnostik (`formatMicDiagnostic` TDD, `vc_error_detail (err:x/st:y)`); (2) OCR zona sudah di +108; (3) polish: ellipsis 4 judul tile layar baru; (4) no-crash: audit `!`/cast/`first`/`~/` di layar baru — bersih (fail-open semua). CI hijau run `38176247150`. Tanpa migration/dep. APK `SSR-SPACE-2.35.0-112-arm64.apk` (40.332.715 utuh sekali jalan). Sisa device: kode diagnostik mic + teks OCR mentah cookie.
- **Sprint Batch 26 revisi (2026-10-12, bounded, `2.36.0+113`):** Smart Insights menempel existing (temuan audit: insight mingguan + budget-alert SUDAH ada; transfer & PDF jangan dibangun ulang) — `weekly_insight.dart` += `topWeekday/topDayTotal` + `TxAnomaly` (aturan eksplisit: ≥3x rata-rata kategori + lantai Rp50rb, cap 3, desc) + `_InsightCard` (baris hari + seksi janggal warn + tips) + 4 kunci `ins_*`; pemanggil Beranda nol berubah. TDD RED→GREEN 7/7 lokal + regresi lama aman. CI langsung hijau run `38185407438`. Tanpa migration/dep. APK `SSR-SPACE-2.36.0-113-arm64.apk` (40.332.775).
- **Sprint Batch 27 (2026-10-12, bounded, `2.37.0+114`):** Pengingat jatuh tempo — `DebtRecord.dueDate?` (absen/rusak=null, entri lama aman) + `due_reminder.dart` murni (`daysUntilDue`, `debtDues`/`billDues`, `notifPlan` H-3/H-1 masa-depan; TDD RED→GREEN 11/11 lokal) + `due_notify.dart` (channel `ssr_due`, ID stabil 71xxx/72xxx + prefs, jam 09:00, hook main + tiap mutasi) + `debt_store.dart` (pindah IO dari layar) + seksi upcoming 2 layar + editor deadline + 12 kunci `due_*`. CI merah 2x (v22 `zonedSchedule`+`cancel` named-only — vonis log) → hijau run `38188573742`. Tanpa migration/dep. APK `SSR-SPACE-2.37.0-114-arm64.apk` (40.332.879).
- **BATCH 28 (2026-10-12, bounded, `2.38.0+115`):** Pencarian & filter advanced Transaksi — `tx_filter.dart` murni (query kategori+catatan+kode, tipe, kategori, tanggal, nominal; TDD RED→GREEN 12/12 lokal + `test/tx_filter_test.dart`) + favorit prefs `tx_filter_favs` cap-10 + search bar + bottom-sheet filter + caption jujur + strip ikut tersaring + 21 kunci `txf_*`. CI hijau run `38194861502`. Tanpa migration/dep. APK `SSR-SPACE-2.38.0-115-arm64.apk` (40.464.131).
- **Sprint Batch 29 (2026-10-12, bounded, `2.39.0+116`):** Tantangan hemat 30 hari — `save30.dart` murni (hari-hemat ≤target, streak, milestone 7/14/21/30, sukses total ≤target*30, pro-rata stop-awal, saran top-3 non-tabungan; TDD RED→GREEN 14/14 lokal + `test/save30_test.dart` 12 test) + `save30_store` (aktif + riwayat cap-12) + `save30_notify` (channel `ssr_save30`, harian 20:00 ID 73xx + rayakan langsung, hook main-start) + `Save30Screen` (mulai/progres/saran/riwayat) + tile hub + link Arcade + badge ke-9 `save30` + wins→`challengesDone` (Arcade+Beranda, +50 XP) + 22 kunci `sv30_*`/`b_save30_*`. CI hijau run `38197036249`. Tanpa migration/dep. APK `SSR-SPACE-2.39.0-116-arm64.apk`.
- **BATCH 30 FINAL (2026-10-12, bounded, `2.40.0+117`):** Polish siap rilis — audit: About live-version + changelog OK, ikon/splash masih bawaan (ditunda jujur ke batch aset), substring semua berguard, hardcoded hanya endonim+Rp0, parity ID/EN 1039 kunci lolos → `strings_parity_test.dart` permanen (expose `stringTable`) + baca-ulang save30 (param mati dibuang, copy empty riwayat `sv30_hist_empty`). CI hijau run `38198459897`. Tanpa migration/dep. APK `SSR-SPACE-2.40.0-117-arm64.apk`.
- **BATCH 31 (2026-10-12, architectural `2.41.0+118`):** Redesign hibrida + logo + struk + voice — spec+plan docs, 4 commit ber-CI: (B) `wallet_brand.dart` monogram ±19 brand + badge `WalletArt` (TDD, fix lint interpolasi); (C) `ReceiptData` += alamat/kasir/telp/nostruk/jam/bayar + `lineItems` qty-terbukti + sheet seksi + SelectionArea (TDD 19/19 lokal); (D) voice native channel `ssr_space/voice` (SpeechRecognizer Kotlin+Java, queries manifest, lepas dep speech_to_text, mock-channel test); (A) 17 empty art + audit token/skema (no-churn). CI hijau run `38210380350`. Tanpa migration. APK `SSR-SPACE-2.41.0-118-arm64.apk`. Sisa device: hasil voice + struk nyata.
- **FIX parser struk (2026-10-12, bukti foto Indomaret):** vonis = struk 2 kolom (harga turun baris sendiri) + TOTAL telanjang jauh dari angka + modus seri. Fix: `_labelledTotal` (label TOTAL/GRAND telanjang + angka ≤3 baris + konfirmasi tender, grand dulu) + voucher dibuang dari votes + pairing FIFO nama-harga yatim khusus mirror + guard titik-Jl + merchant tolak nominal. TDD 14/14 lokal, suite penuh hijau run `38245934479` (lint fix ??= susulan). Tanpa migration/dep.
- **Batch gas-all (2026-10-12):** parser bukti-foto hijau (38245934479) + voice 2.42.0+119 network-jujur (38250213029) + M3 profil-hero 2.43.0+120 (38253559360, fix const susulan) + OCR spatial 2.44.0+121 (38256179006, fix null-comparison susulan). Riset opensource: boundingBox Y-X (savingor/receipt_recognition) + null-safety audit bersih. APK 2.44.0-121-arm64.
- **4 poin user (2026-10-12, `2.45.0+122`):** dialog catatan + classifier layout 5 kind + mic fallback ComponentName (Google>default). CI hijau run `38263008168` (fix exhaustive-switch susulan). Tanpa migration/dep. APK `SSR-SPACE-2.45.0-122-arm64.apk`.
- **Fix varian+dialog+rounded (2026-10-12, `2.45.0+123`):** _mergeVariants (varian gabung induk, pilihan pisah, guard 2-kata anti-glue TOKO) + showNoteDialog catchy (ikon+salin, dipakai TxRow + sheet) + grup harian Beranda jadi SectionCard. TDD 6/6 lokal. CI hijau run `38273637487`. Tanpa migration/dep. APK `SSR-SPACE-2.45.0-123-arm64.apk`.
- **AI parser hybrid (2026-10-13, `2.46.0+124`):** rule dulu, fallback Zen chat/completions (kimi-k2.5-free) bila tak confident; kunci di Keystore + kartu Settings; review draft editable -> prefill; timeout 30s + retry 1x. TDD 7/7 lokal. CI hijau run `38322987258` (fix ! + private-type susulan). Dep baru http + secure_storage. Tanpa migration.
- **Fix void+TotalProtect (2026-10-13, tanpa bump):** void-pair dibuang pre-pass + TotalProtect bukan total (boundary dua lapis) + total=terakhir-sebelum-tender (vonis: continue lewati penanda) + alias batas kata + AI trigger sum!=total + hint kunci Zen di Settings. TDD 20/20 lokal. CI hijau run `38332863735`. Tanpa migration/dep.
- **AI parser Firebase (2026-10-13, `2.48.0+126`):** Zen HTTP → Firebase AI Logic (tanpa kunci, aktif bila login Google); model `gemini-3.5-flash` (2.0 mati); CI inject plugin 4.5.0; link fail-open; settings status; run `38349661916` hijau (fix ambiguous_import). Tanpa migration. APK `SSR-SPACE-2.48.0-126-arm64.apk`. Prasyarat owner: Firebase console + secret. Follow-up: App Check (2026-11-02).
- **Fix model AI (2026-10-13, `2.48.0+128`):** `gemini-3.5-flash` → `gemini-flash-latest` (alias stabil resmi, ikut flash terbaru); run `38364432849` hijau. APK `SSR-SPACE-2.48.0-128-arm64.apk`.
- **OpenCode lokal di Mang AI (2026-10-15, `2.68.0+199`, run `38721435070` hijau):** `LocalOpenCodeProvider` (Kotlin, `AiProvider`) ke opencode serve lokal — sesi baru tiap request (POST /session → POST /session/{id}/message → DELETE), basic auth opencode+password, UA jujur `SSR-SPACE`, system parser-transaksi, tools-off; `LocalOpenCodeParser` murni (hanya part text, token dari info.tokens, dukung SSE) — TDD lokal via kotlinc 56/56; password di secure storage Dart (per-call arg, tak di-log); picker Zen/lokal + baseUrl + password di `ai_chat_screen` (chip + sheet); prefs `ai_provider`/`ai_base_url`; `AiFailure.EmptyResponse` + kode bridge EMPTY. Wire terverifikasi via probe serve 1.18.9 lokal (401 server user = butuh password, benar). Temuan jujur: `"tools":{}` diabaikan server (input 33-41rb, bukan <14rb) → field tak dikirim; token di-log tiap call (angka saja).
- **Fase 1 Entitlement+VIP (2026-10-16, `2.73.0+251`, SDD 9 task + 2 follow-up, CI hijau):** `migration_20` (user_entitlements/vip_codes/ai_usage, `org_plan()` + expiry + VIP-owner, RPC plan_status/redeem_vip_code/record_ai_usage, check_quota wallets/budgets/ai, trigger wallet/budget; RLS T34+ 101 ok lokal+CI) + gate klien (plan_limits 7/7/30/3/5/5, planStatus fallback-stale, Billing masa-Pro + dialog VIP, ai_quota 5 situs, QuotaExceededException + requirePro 5 call-site, restore jujur) + fix waves (revoke trigger, unique idempotency, NULL-kind, expired-renewal, double-tap 23505, dead-stub gate). CI merah 1x (2 info: null-aware + mounted debts) → hijau (rls-test + build-apk). Pelajaran unduh: `gh release download` restart-tiap-gagal → `curl -C -` resume loop hingga byte-pas. **User wajib jalankan `migration_20` manual.** Branch `feat/entitlement-vip`, menunggu merge ke main. APK `SSR-SPACE-2.73.0-251-arm64.apk`.
- **Fase 2 Widget+Quick-Entry (2026-10-17, `2.74.0+252`, SDD 5 task, CI hijau):** `quick_link.dart` murni (parse/antre 24 jam/gate) + snapshot budget/saldo (1 kunci per widget, fail-open) + wiring deep-link `ssrspace://quick-entry` (PIN-gate antre, anti-double-sheet) + share gambar → scan prefill (dep `receive_sharing_intent` pin 1.8.1) + native inject (2 provider + tombol catat + QS → sheet + shortcut + filter) + strings 7 kunci. CI merah 4x: mounted-guards (12x), dep 1.9.0→compileSdk 37 (downgrade 1.8.1), JVM target 11-vs-17 (patch CI dua sisi), shortcut label literal→@string, assert salah alamat. Pelajaran dep: cek compileSdk+JVM target di changelog SEBELUM pin. Tanpa migration. APK `SSR-SPACE-2.74.0-252-arm64.apk`.
- **Fase 3 Gamifikasi Server (2026-10-17, `2.75.0+253`, SDD 6 task, CI hijau):** gamifikasi pindah ke server (streak global lintas-device, XP/level server) — `migration_21` (indeks `transactions(created_by,date)` + tabel RPC-only `user_achievements` + RPC `gamification_status` hitung read-time + catat-saat-unlock, `ack_achievements` dedupe notif; RLS T35+ lulus lokal+CI) + `game_badges` pecah 8 server (`streak3/7/14/30/100`,`tx100`,`save1m`,`clean30`) + 3 lokal (`goal1/emsafe/save30`), milestone streak baru 3/14 + `gamification_service` (server-dulu, fallback lokal jujur) + `achievement_notify` (channel "Pencapaian") + wiring Arcade+Beranda. Tanpa dep baru. Commit: `8e4397e` `ac18a89` `09c5bcc` `7871561` `7b33d34` `3608c2f`. **`migration_21` sudah dijalankan user 2026-10-17.** Branch `feat/gamification-server`. CI hijau (rls `38991705492` + build `38991702839`). APK `SSR-SPACE-2.75.0-253-arm64.apk` (41.234.475 B).
- **Fix wave final review Fase 3 (2026-10-17, `2.75.0+254`):** samakan kontrak XP/level — `fallbackXp` bersama (semantik server `least(tx,200)*10 + streak*5 + badge server*50`) dipakai Beranda+Arcade, server `xp`/`level` menang saat ada, `calcXp` dibuang; notifikasi pencapaian tak lagi meledak saat pertama (filter `game_seen_badges` + ack semua id) & tak dobel dalam satu device (`AchievementSync` serial + set sesi); paritas `clean30` fallback ke `topOf`; dead field `stale`/`streakBest` dibuang; id notif stabil per badge; tes parser + sync (test seam). Spec §3/§4/§5/§8 dikoreksi jujur. Tanpa migration/dep baru.
- **Fix wave Fase 4 (2026-10-17, `2.76.0+256`, branch `feat/announcements-roadmap`):** tindak lanjut review whole-branch "Ready: With fixes" — (1) caption jujur `an_fallback_note` (`AnnouncementsResult.fromFallback` di `announcement_service` + layar Pengumuman) mengisi string mati; (2) baca offline tak balik "Baru" — jalur RPC sukses union prefs `ann_read_ids` (monoton, helper murni `unionReadIds`/`pendingReadIds`) + flush best-effort `ack_announcements` (guard batch existence di `migration_22` — id basi dilewati, skip FK); (3) test toleran `parseRoadmap` (null/non-list/non-Map/empty-id) + test helper. Tanpa dep/migration baru (migration_22 belum dirilis, diedit di tempat). Docs/CI menyusul di commit ini.
- **Fix layar putih saat boot (2026-10-17, `2.76.0+257`, branch `feat/announcements-roadmap`):** device lapor "blank putih setelah update". Akar via `/sdcard/ssr_debug.log`: `NoSuchMethodError SharedPreferencesApiRegistrar.getAll` tepat setelah `ErrorReporter init ok` (sebelum `Supabase init ok`) → `main()` mati di `SupabaseConfig.init()` (session storage pakai shared_preferences) → `runApp` tak pernah jalan. Pemicu: `pubspec.lock` tak di-commit → `pub get` drift `shared_preferences_android` 2.4.28 (build 2.74, 07:02) → 2.5.0 (12:xx); R8 full-mode (release minify) men-strip method Pigeon-nya (flutter#153075). Fix: (1) keep-rule `-keep class io.flutter.plugins.sharedpreferences.** { *; }` di `proguard-rules.pro` (`apk.yml`); (2) pin `shared_preferences: 2.5.6` + `dependency_overrides: shared_preferences_android: 2.4.28`; (3) guard `SupabaseConfig.init()`+`SharedPreferences.getInstance()` di `main.dart` → `_StartupErrorApp` (kunci `boot_fail_title`/`boot_fail_body`) alih-alih putih. Bukan soal migration. Tanpa migration baru.
- **Fase 4 Pengumuman + Roadmap + update-log (2026-10-17, `2.76.0+255`, SDD 6 task, branch `feat/announcements-roadmap`):** `migration_22_announcements.sql` (tabel RPC-only `announcements`/`roadmap_items`/`announcement_reads`, RPC `list_announcements`/`ack_announcements`/`list_roadmap`, seed idempotent; RLS T36a–f + `run.sh`) + parser murni (`announcement_parse`/`changelog_parse` + test lokal `dart --enable-asserts`) + `announcement_service` (server-dulu + fallback aset `assets/announcements_id.json`/`roadmap_id.json`, `ackAnnouncements` + prefs) + `announcement_notify` (channel "Pengumuman", id 7500+, dedupe prefs) + layar Pengumuman/Roadmap + update-log kartu per-versi (penanda versi terpasang) + wiring hub/search (`an_*`/`rm_*` ID+EN) + hook MainShell. Tanpa dep baru. **`migration_22` sudah dijalankan user 2026-10-17.** CI hijau. APK `SSR-SPACE-2.76.0-255-arm64.apk`.
- **P5 tambah 4 brand bank/e-wallet (2026-10-17):** lib/services/wallet_brand.dart 21 -> 25 brand: linkaja (LA, merah 0xFFD42B1E), permata (PM, teal 0xFF00A19A), bsi (BSI, hijau 0xFF009A44), danamon (DNM, hijau 0xFF007A33). Regex word-boundary tak berubah (fungsi brandForWallet utuh).
- **P3+P4 gaya list & palet kategori (2026-10-17, 3ee736f, push main):** P3: TxRow bungkus DribCard dengan ValueListenableBuilder(uiListStyle) - compact: padding vertikal 4, spacer judul 3, spacer subtitle/note 2; comfortable tetap; Dismissible tak tersentuh. P4: metaSlotColor slot 4 ungu jadi teal, slot 5 pink jadi oranye; tambah slot 8-11 (cyan/navy/oranye tua/hijau teal), total 12 warna, nol ungu/indigo/pink; _metaPalette generate(12). Tanpa migration/dep.
- **P1 varian gradient kartu (2026-10-17, cfd1c9f, push main):** DribTokens +3 gradient (oceanDeep navy-teal, midnightBlue, steelBlue; tanpa ungu); setting card-theme di Pengaturan (st_card_theme + 4 label ID/EN); BalanceCard ikut setting via ValueListenableBuilder(cardTheme). Tanpa migration/dep.
- **Ollo design adaptasi Batch 2 (2026-10-17, push main):** (1) tab periode Day/Week/Month/Year/Calendar di Beranda - pill navy aktif, state homePeriod (prefs home_period), UI+state saja (data tetap per bulan via MonthPicker); (2) menu 4 ikon pastel (Anggaran/Berulang/Target/Tagihan -> BudgetsScreen/RecurringBillsScreen/GoalsScreen/SubscriptionsScreen); (3) quick action bar melayang radius 24 (Asisten AI=voice, Scan, Chat AI=Mang AI, Tambah) melengkapi seksi Aksi Cepat; (4) grup Tampilan settings grid 2 kolom; (5) _CardThemeCard: 4 preview mini gradient asli + border navy/check; (6a) homeDefaultPeriod (prefs home_default_period) -> nilai awal homePeriod; (6b) balanceShowDecimal di-wire di CurrencyService.format (semua amt(); rp() tetap 0 desimal); (6c) SKIP jujur: reportSectionOrder + dashboard_order sudah ada. Tanpa migration/dep baru. Commit: af2c4f8, 5e78f9d, c5a84c2, 8f89f73, 1683252, 745c804.
- **Dark mode penuh 2.79.0+264 (2026-10-17, `d61848b`+`1352918`, run `39071131665` hijau):** TASK_A — `DribTokens.bgOf/cardOf(context)` (dark 0D1526/16203A) ganti hardcoded bg di 11 layar + card di 5 file (DribCard/nav/ring/pill); teks navy di atas kartu→onSurface/onSurfaceVariant; 6 dropdown settings→scheme.surface+onSurface; grafik (bar/donut/gauge/komposisi) varian dark 8FB4F7 + outline. Teks di atas gradient/tombol primer tetap. Tanpa migration/dep. Detail: AUDIT §7.
- **Paper Ledger tahap 1 (2026-11-21, lokal, belum commit):** arah desain baru dari mockup `/sdcard/Download/ssr-space-mockup-2026/` (dial ENERGY 1 / RHYTHM 2 / MOTION 1). Token `DribTokens` + `Ind` pindah ke kertas `#F5F4EF`/`#0C0D0B`, tinta `#191A16`, aksen emerald `#0E4B44`, border `#E2E0D8`; hero Beranda jadi satu permukaan putih radius 24 (nominal 34px tabular, hairline masuk/keluar, meter 4px, tanpa animasi/tiga bayangan), pill periode emerald-outline, menu pintasan netral. DESIGN.md mencatat arah + status migrasi (tahap 1 = token + Beranda; sisa layar menyusul). Bump `2.83.0+289` + changelog. Verifikasi = CI (flutter tak ada di Termux); lokal baru parse `dart format`.

- **Audit keamanan+kualitas + fix P0/P1 (2026-11-25, lokal, belum commit):** laporan `/sdcard/Download/SSR-SPACE-audit/audit-2026-11-25.md` (4 agen read-only). Fix: [P0] `migration_31_security_policies.sql` (org plan dipatok free di policy INSERT + CHECK role org_members + admin tak bisa insert owner) — **WAJIB user jalankan di SQL Editor**; [P1] backup ZipCrypto→AES-256-GCM (dep `cryptography`, marker SSR-ENC2, ENC1 tetap dibaca, `encryptBackup`/`decryptBackup` async); PIN SHA-256→PBKDF2 100k (upgrade otomatis hash lama); saldo dompet lewat `amt()` (tutup bocor mask); `maskPii` di `ai_correction`; subset catch senyap + gate CI `tool/check_silent_catch.sh` (baseline 169). Bump `2.83.0+293` + changelog. Verifikasi lokal: `dart analyze` backup_crypto bersih + suite RLS (Postgres Termux) hijau termasuk T37. Sisa P2/P3 di laporan.
- **P2 RLS batch 1 (2026-11-25, lokal, belum commit):** `migration_32_security_policies_p2.sql` (WAJIB user jalankan di SQL Editor) — `budgets` jadi SELECT member + tulis via `can_write_space(org_id)` (mode bendahara terkunci owner/admin), `subscriptions` read-only anggota (tulis service_role), `ai_correction_events`/`user_merchant_aliases`/`ai_assistant_feedback` wajib `user_id = auth.uid()` DAN `is_org_member(org_id)`; helper baru `is_org_member`. `supabase/test/run.sh` ikut apply mig 28/30/32; assert T38–T40 lulus lokal via Postgres Termux. Bump `2.83.0+294` + changelog. Ditunda: rate-limit invite (butuh kontrak return-code).
- **Webhook QRIS HMAC (2026-11-25, lokal, belum deploy):** `supabase/functions/qris-notif-webhook/{webhook_auth.ts,index.ts,webhook_auth_test.ts}` — signature HMAC-SHA256 atas `<timestamp>.<rawBody>`, jendela ±300 dtk, constant-time, legacy `x-webhook-secret` hanya via env `QRIS_ALLOW_LEGACY_SECRET=1`; watcher `~/qris-watcher/watcher.py` kirim timestamp+signature (secret lama tetap dikirim saat transisi). Verifikasi lokal: vector HMAC Python↔TS identik + 9 assert Node harness (deno binary HP rusak; `deno test` disiapkan untuk CI/PC). **SUDAH deploy 2026-11-25** via Supabase CLI 3.4.0 (`--use-api`, terpasang di `~/.local/bin/supabase` via `grun`) + watcher restart (1 instance). Verifikasi live: HMAC valid 200, signature salah/tampered/stale 401, legacy `x-webhook-secret` 401 setelah `QRIS_ALLOW_LEGACY_SECRET=0`; selftest watcher LOLOS.
- **P2 client batch A (2026-11-25, lokal):** `android:allowBackup="false"` dipaksa CI (blok manifest dipindah keluar loop dep yang dulu bisa skip diam) + `FlutterSharedPreferences.xml` dikecualikan di `backup_rules.xml`/`data_extraction_rules.xml` → chat/memori AI & penanda PIN tak ikut cloud backup/transfer. Lockout PIN: `lib/utils/lockout_logic.dart` murni (high-water anti jam-mundur, backoff 60 dtk → 2x, cap 24 jam) + wiring `session_service` (`pin_lock_level`, `pin_hw`, counter reset saat sukses) + `test/lockout_logic_test.dart` (6 skenario; verifikasi lokal `dart --enable-asserts`). Bump `2.83.0+295`.
- **AI 9router lokal (2026-11-25, `3f29f8c`+`fa0b4c6`, CI hijau run `45624561662`, analyze bersih, 945 test):** semua jalur AI (chat, asisten, insight laporan, scan struk vision+OCR) kini punya provider `nine` = 9router lokal `http://127.0.0.1:20128` (OpenAI-compatible) dan **default sejak 2.83.0+296**. `lib/services/ai_nine_client.dart` (Bearer key, `stream:false`, image data-URI, timeout 60/120 dtk) + `lib/services/nine_prompts.dart` murni (port EF mang-ai-chat: prompt receipt format baris + `normalizeReceiptContract` JSON ketat + `normalizeChatContract`) — jalur receipt tidak lagi `forceLocal`, karena EF tak ada; EF server tetap opsi. Gate kuota lokal = bebas (`aiQuotaAllows`/`aiShouldRecordUsage`, badge kuota disembunyikan). Key di Keystore `ssr_nine_api_key`; base/model prefs `ai_nine_base`/`ai_nine_model`; sheet provider 3 opsi (9router/Server/Zen) + field key/base/model. Verifikasi live: receipt teks 200 (26.862), vision gambar 200 (135.420), chat JSON 200 + normalizer lolos `parseReceiptScanJson`. Test `test/nine_prompts_test.dart`. Bump `2.83.0+296`. APK `SSR-SPACE-2.83.0-296-arm64.apk` (43.249.044 B, zip utuh).
- **SECURITY P2/P3 batch (2026-11-25, lokal, belum commit):** tindak lanjut audit `/sdcard/Download/SSR-SPACE-audit/audit-2026-11-25.md`. **[P2-4]** `supabase/migration_33_security_policies_p3.sql` (SUDAH dijalankan live 2026-11-25 via Management API) — `join_org_by_invite_v2(text) returns jsonb` kontrak kode `{code,org_id}` (`ok/invalid/expired/exhausted/already_member/rate_limited`, tak raise) + tabel RPC-only `join_attempts` (rate-limit 10/10mnt/user; attempt ikut commit karena tak raise); RPC lama `join_org_by_invite` dipertahankan; `run.sh` ikut apply mig 33; assert T41/T42 lulus lokal Postgres. **[P2-8]** revoke `enforce_member_quota`/`enforce_auto_quota` dari public/anon/authenticated. Client: `InviteService.joinOrgV2` (+ fallback RPC lama pada `PGRST202`), `inviteCodeMessage` murni, `org_switcher_screen` pakai v2, kunci `iv_ratelimited`/`iv_already_member`. **[P2-10/11]** artefak AI (memori/ringkasan/koreksi/alias + arsip chat) dienkripsi AES-256-GCM at-rest (`lib/services/ai_prefs_crypto.dart`, kunci device di secure storage, marker `SSR-AI1:`, migrasi plaintext transparan, fail-safe) + `normalizeMerchantKey` strip digit/mask PII. **[P2-12]** consent + opsi teks-saja scan struk. **[P2-13]** `ingat`/`ringkas` tak auto-disimpan (kartu konfirmasi) + `isInstructionLikeMemory`/`filterMemoryItems`. **[P3-1]** `diag_log` gate `kReleaseMode`. **[P3-2]** password >=8 + blocklist. **[P3-3/4]** `add_wallet` konfirmasi + saldo diketik; aksi AI `walletId:null` fail-closed. **[P3-5]** `_maskLongNumbers`→`maskPii` (nominal utuh) + `capPromptLength` 24k. **[P3-6/7/8]** EF: `mang-ai-chat` quota fail-closed 503; `create-qris-order` cap 5 order aktif/user + expire stale; `confirm-qris-order` wajib owner order / owner-admin org. **[P3-9]** buang jalur Zen-direct mati + `ai_key_store` tolak `http://` non-loopback. **[P3-10]** `kCategoryOpeningBalance`. **[3b]** step CI `Gate catch senyap` (`tool/check_silent_catch.sh`). Verifikasi: RLS harness 156 assert hijau, gate catch OK, `dart analyze` file murni bersih, crypto round-trip/filter/password test `dart --enable-asserts` lulus, 3 EF `node --experimental-strip-types --check` OK. Bump `2.83.0+297` lalu `2.83.0+298` (lint-only: buang import `dart:typed_data` redundan di `vision_scan_service.dart`). Ditunda: App Links (butuh domain hosting assetlinks), hasPin dari secure storage (defense-in-depth; allowBackup=false sudah menutup restore-lockout).
- **Fix parser promo + Rp1 reapply (lokal, belum commit, `2.83.1+308` di atas `d1ef4f6`):** fix yang sama dengan patch sesi lalu (`/sdcard/Download/SSR-SPACE-audit/local-fix-2.83.0+299.patch`, stash `promo-fix-2.83.0+299 pre-pull GH`) di-reapply manual di atas kode remote terbaru tanpa konflik: `isPromoNotif` frasa ketat + `kMinAutoAmount = 100` + `amountTooSmall` di `notif_parse.dart`, gate di `_onEvent` (return CapturedNotif kini, bukan void), status `st_promo_offer`/`st_too_small`. Dedup `ymd` P2-18 tidak ikut (remote masih menyimpan `ymd` di `notif_parse.dart`). Test 2 blok baru; lokal `dart --enable-asserts` 10/10 PASS; verifikasi akhir = CI.
- **Fix prompt Mang AI (lokal, belum commit, `2.83.1+309`):** vonis SS user 2026-12-09 (balasan Asisten prosa transkrip "Mang AI: Hai sen!..." lalu kosong). Akar: riwayat sebagai blok transkrip `User:/AI:` dalam satu user message (nine/server/zen) + soul Catat menumpuk di prompt Asisten → model `fastest` meniru transkrip; gagal senyap di bubble kosong. Fix: `buildChatMessages` (messages API asli) di `ai_soul.dart` untuk nine+server (zen flatten native, didokumentasikan), `sanitizeProseReply` untuk fallback `parse_gagal`, `replyIsUsable` gate di screen -> kartu retry `_AssistantStateCard` (bukan bubble kosong). Test `ai_soul_test.dart` 2 grup baru; lokal `dart --enable-asserts` ekstraksi repo 7/7 PASS; verifikasi akhir = CI.
- **Pendekkan jawaban Asisten (lokal, belum commit, `2.83.1+310`):** vonis SS user pasca messages API — balasan Asisten panjang penuh karena konteks terkirim rapi + soul tanpa batas keras + tanpa `max_tokens`. Fix: `aiAssistantSoul` "MAKS 3 kalimat" + konstanta `aiAssistantMaxSentences/aiAssistantMaxTokens (400)`; rem `max_tokens` di nine (!receipt) & server (EF teruskan apa adanya). Bukan bug typewriter (cap 2,8 dtk). Test `ai_soul_test.dart`; verifikasi akhir = CI.
- **Fix Mang AI kosong/timeout (2026-12-10, `3171d81`, run `48368461421` hijau, `2.83.1+312`):** vonis SS 00:52 + `usageHistory` 9router — request app `completion_tokens=1200` persis cap `max_tokens`, content kosong (reasoning combo `fastest` habiskan budget); probe payload app lokal+publik sehat. Fix jalur nine: retry 1x balasan kosong/timeout/network (denied tak diulang) + `chatReplyText` murni fallback `reasoning_content` + `aiAssistantMaxTokens` 1200->2400. Test lokal 8/8. Tanpa migration/dep. APK `SSR-SPACE-2.83.1-312-arm64.apk`.
- **NFC tap dari luar app + auto-record (2026-12-12, branch `feat/nfc-external-scan`, belum push/CI, `2.84.0+313`):** tempel kartu e-money saat app tertutup kini dispatch `NfcTapActivity` (tech-filter, inject CI) → deep-link `nfc-scan` + antrean pending 30 mnt (`nfc_scan_link` murni) → `ShareIntake` konsumsi + re-consume sesudah unlock (MainShell); menu NFC auto-scan saat dibuka dari luar + saldo langsung tercatat bila toggle auto-record aktif di menu NFC (`recordNfcAdjustment` bersama); tombol Cek NFC di widget. Test `nfc_scan_link_test`. Tanpa migration/dep baru. Spike device menyusul — klaim tempel-langsung jalan hanya sesudah spike lolos di device (jalur widget tetap jalan bila dispatch OEM gagal). Spec/plan: `docs/superpowers/specs|plans/2026-12-12-nfc-external-scan*`.
- **Update pasca-CI NFC luar app (2026-12-12, lokal, `2.84.0+313`):** merged ke main + push; run `48930963014` merah 1 lint (`use_build_context_synchronously` nfc_cards_screen:238) → fix `e756935` (guard mounted) → run `48931161269` hijau penuh (analyze+test+build). APK `SSR-SPACE-2.84.0-313-arm64.apk` (43.451.508 B, zip utuh) di `/sdcard/Download/SSR-SPACE/`. Sisa: spike device spec §7.
- **Rombakan iOS Hibrida SSR (2026-12-15, Task 13, `2.85.0+315`):** `DESIGN.md` ditulis ulang jadi satu arah aktif iOS Hibrida SSR (spec `docs/superpowers/specs/2026-12-15-ios-hybrid-design.md`, plan `docs/superpowers/plans/2026-12-15-ios-hybrid.md` ikut commit ini) — token kedua tema di `Ind`, tipografi Plus Jakarta Sans Large Title–Caption, Coolicons, motif grup iOS hairline, MOTION 1, navigasi 4 tab + Profil route + tombol + sheet; arah lama dipadatkan jadi riwayat 3-5 baris tanpa palet aktif lama. Batas sadar tercatat di DESIGN.md (tanpa blur asli/SF Pro, ripple Material dipertahankan, Large Title non-sticky, hero saldo gradient pengecualian, PIN dots dipertahankan). Hanya docs + 2 baris versi (pubspec + `AppInfo.version` identik) + changelog visual-only; tanpa migration/dep/perubahan kode produk di task ini. Test changelog/parity ditunda ke gate CI Task 14 (flutter tak ada di Termux; bukti lokal = grep sinkron versi).
