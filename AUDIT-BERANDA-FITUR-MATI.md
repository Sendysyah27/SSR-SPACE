# AUDIT — Fitur Beranda SSR-SPACE yang Tidak Berfungsi / Mati

- Repo: `~/workspace/ssr-space-audit` (clone publik `Sendysyah27/ssr-space`)
- Versi: **2.83.0+298**, HEAD `2417d2a`
- Tanggal audit: 1 Des 2026
- Peminta: Sendy — *"di wireframe beranda ada beberapa fitur yg masih ngga berfungsi, harusnya lu perbaiki"* (tanpa menyebut nama fitur, jadi SEMUA fitur Beranda diperiksa satu per satu di kode)
- Metode: baca kode, bukan tebak-tebakan. File utama `lib/screens/beranda/beranda_screen.dart` (2.795 baris, dibaca penuh) + service terkait + `grep` pemakaian tiap setting/value-notifier di seluruh `lib/`.
- Batasan: TIDAK mengubah kode, TIDAK push, TIDAK pakai bridge HP (bridge POCO mati). Status "MATI" di bawah = terbukti dari kode. Yang butuh cek live di Supabase/HP ditandai jelas, bukan divonis.

## Keputusan Sendy (1 Des 2026 21:27 WIB)

Pill periode: **WIRE PENUH — satu batch sendiri** (bukan dihapus). Artinya hero, pace, health, dan insight harus mengikuti periode yang dipilih (Day/Week/Month/Year/Calendar), bukan cuma bulan berjalan. Batch perbaikan pill periode dikerjakan terpisah dari batch perbaikan parser/dark mode/performa.

---

## Ringkasan eksekutif

Ada **3 fitur yang MATI total (placebo — UI-nya ada, efeknya nol)**, 3 yang **SEPARUH jalan**, 1 yang **SEMBUNYI fail-open**, dan 1 yang **perlu verifikasi live**. Yang paling parah dan paling mungkin dirasakan Sendy: **pill periode Day/Week/Month/Year/Calendar di atas kartu saldo — diketuk apa pun, angka Beranda tidak berubah sama sekali**, karena memang belum pernah di-wire ke pemuatan data (komentar di kode mengakuinya terang-terangan).

| # | Fitur | Status | Bukti utama |
|---|-------|--------|-------------|
| 1 | Pill periode Day / Week / Month / Year / Calendar | **MATI** (placebo) | `beranda_screen.dart:1403-1460`, `app_settings.dart:74-79` |
| 2 | Pengaturan tema gradient kartu saldo (navy/ocean/midnight/steel) | **MATI** (ujung buntu) | `settings_screen.dart:688-733`, `widgets/restyle/balance_card.dart` (0 pemakai) |
| 3 | Susun urutan menu Beranda (`homeMenuOrder`) | **MATI** (tanpa UI, tanpa konsumen) | `app_settings.dart:43,247`, 0 pemanggil `setHomeMenuOrder` |
| 4 | Widget home "Hari Ini" (snapshot) | **SEPARUH** (refresh channel dimatikan) | `today_widget.dart:71-81`, `.github/workflows/apk.yml:548` |
| 5 | Sheet rincian Masuk/Keluar hero + "Transaksi Terakhir" | **SEPARUH** (hanya 100 transaksi pertama) | `transaction_service.dart:84`, `beranda_screen.dart:1201-1230` |
| 6 | Mode Susun kartu dashboard | **SEPARUH** (hanya 5 dari 14 kartu) | `dashboard_cards.dart:7`, `beranda_screen.dart:707-770` |
| 7 | Streak / XP / Level / badge server (gamifikasi) | **PERLU VERIFIKASI LIVE** (fallback lokal menutupi) | `gamification_service.dart:71-92`, `AUDIT.md:675` |
| 8 | Kartu Dana Darurat + Target + Level (satu blok try) | **SEMBUNYI** (gagal satu = hilang tiga, diam-diam) | `beranda_screen.dart:560-640` (blok darurat+goal+XP) |
| 9 | Chip skor kesehatan "vs kemarin" | Minor (label tidak jujur) | `beranda_screen.dart` (`health_prev_` prefs), `strings.dart:2269` |

---

## 1. [MATI] Pill periode Day / Week / Month / Year / Calendar — placebo total

**Yang dilihat user:** lima pill di atas kartu saldo. Diketuk "Day" / "Week" / "Year" / "Calendar", pill-nya pindah aktif (warna berubah), tapi angka saldo, surplus, masuk/keluar, dan daftar transaksi **tidak berubah sama sekali**. Pill "Calendar" bahkan tidak membuka kalender apa pun.

**Bukti:**
- `lib/screens/beranda/beranda_screen.dart:1403-1460` (`_PeriodPills`): `onTap` hanya memanggil `setHomePeriod(p)` — tidak ada `_load()`, tidak ada perubahan `month`, tidak ada filter apa pun. Komentar di kode mengakuinya:
  > "UI + state saja: pemuatan data Beranda tetap berbasis bulan (MonthPicker) - wiring penuh ke day/week/year butuh perubahan logika bisnis, sengaja tidak dilakukan."
- `lib/services/app_settings.dart:74-79`: komentar yang sama di definisi `homePeriod` — *"UI + state saja (belum di-wire ke pemuatan data Beranda yang tetap berbasis bulan via MonthPicker)"*.
- `grep homePeriod` di seluruh `lib/`: **konsumen satu-satunya adalah `_PeriodPills` itu sendiri**. Tidak ada satu pun tempat lain yang membaca `homePeriod.value`. State-nya hanya disimpan ke prefs (`home_menu_order`… tepatnya `_kHomePeriod`) dan dibaca lagi saat buka app — sebagai hiasan.
- Pengaturan "Periode default Beranda" di Settings (`settings_screen.dart:1152`, `setHomeDefaultPeriod`) memang ada UI-nya — tapi efeknya hanya menentukan pill mana yang menyala saat pertama buka. Tetap tidak mengubah data.

**Penyebab:** fitur dirilis sebagai "UI dulu, wiring nanti" (ala Ollo) dan wiring-nya tidak pernah dikerjakan. Tidak ada bug runtime — memang belum diimplementasikan.

**Perbaikan yang diusulkan:**
- Opsi A (jujur + cepat): hapus pill Day/Week/Year/Calendar, sisakan label "Bulan ini" — atau beri badge "segera" dan nonaktifkan tap-nya, supaya tidak menipu.
- Opsi B (benar): wire `homePeriod` ke `_load()` — `day` → agregat hari ini (`listRange` 1 hari + hero hari ini), `week` → 7 hari terakhir, `year` → agregat tahun berjalan (butuh RPC agregat baru atau `listRange` 12 bulan yang sudah ada), `calendar` → buka `showDatePicker` lalu set `month` ke bulan yang dipilih. Ini perubahan logika bisnis — butuh 1 batch sendiri + tes. Hero, pace, health, dan insight semuanya mengasumsikan "bulan berjalan", jadi jangan wire setengah-setengah (hanya hero berubah, kartu lain tetap bulanan = lebih membingungkan).

---

## 2. [MATI] Pengaturan tema gradient kartu saldo — ujung buntu

**Yang dilihat user:** di Pengaturan ada kartu pilihan tema kartu saldo: navy / ocean / midnight / steel. Diketuk, pilihan tersimpan (centang pindah) — tapi **tidak ada satu pun kartu di app yang berubah**.

**Bukti:**
- `lib/screens/lainnya/settings_screen.dart:688-733` (`_CardThemeCard`): UI pemilih tema ada dan memanggil `setCardTheme(t)` — setter-nya jalan dan menyimpan ke prefs.
- `lib/widgets/restyle/balance_card.dart:13,25,90`: satu-satunya konsumen `cardTheme` adalah widget `BalanceCard` ("Null = ikut pengaturan global [cardTheme]").
- `grep -r "restyle/balance_card" lib/` dan `grep -rln "BalanceCard" lib/`: **nol layar yang mengimpor/menggunakan `BalanceCard`**. Widget itu mati (dead code).
- Hero saldo Beranda saat ini adalah `_surplusCard` (`beranda_screen.dart:1261-1360`) — container custom pakai `scheme.surface`, tidak membaca `cardTheme` sama sekali.

**Penyebab:** hero saldo lama (`BalanceCard` gradient) diganti `_surplusCard` gaya Paper Ledger, tapi pengaturannya tidak ikut dimatikan/dipindah. Setting hidup, targetnya sudah tidak dipakai.

**Perbaikan yang diusulkan:**
- Opsi A (cepat): hapus `_CardThemeCard` dari Settings (atau sembunyikan) sampai ada kartu yang memakainya.
- Opsi B: terapkan `cardTheme` ke `_surplusCard` — 4 varian gradient latar hero sesuai pilihan (navy/ocean/midnight/steel), dengan teks tetap kontras (perhatikan dark mode — ini terkait temuan audit dark-mode Profil). Opsi B ini sekaligus menjawab permintaan Sendy "Beranda style fresh baru, premium".

---

## 3. [MATI] Susun urutan menu Beranda (`homeMenuOrder`) — tanpa UI, tanpa konsumen

**Yang dilihat user:** tidak ada. Justru itu masalahnya — setting ini tidak terlihat di mana pun, tapi kodenya ada dan memberi kesan fitur "susun menu" sudah tersedia.

**Bukti:**
- `lib/services/app_settings.dart:43` (`homeMenuOrder = ValueNotifier<List<String>>([])`), `:138` (load dari prefs `_kHomeMenuOrder`), `:247` (setter `setHomeMenuOrder`).
- `grep setHomeMenuOrder` di luar `app_settings.dart`: **nol pemanggil**. `grep homeMenuOrder` di luar `app_settings.dart`: **nol**.
- `_HomeMenuRow` (`beranda_screen.dart:1564-1640`) — 4 ikon Anggaran/Berulang/Target/Tagihan — urutannya hardcode statis, tidak membaca `homeMenuOrder`.

**Penyebab:** fondasi setting dibuat (kemungkinan disiapkan untuk mode Susun), tapi UI pengaturan + wiring ke `_HomeMenuRow` tidak pernah dibuat.

**Perbaikan yang diusulkan:** putuskan salah satu — (a) hapus `homeMenuOrder` + `_kHomeMenuOrder` + setter dari `app_settings.dart` (bersihkan dead code), atau (b) sambungkan: `_HomeMenuRow` membaca `homeMenuOrder` (fallback urutan default bila kosong) + tambahkan atur urutan di mode Susun dashboard atau di Settings. Jangan dibiarkan menggantung.

---

## 4. [SEPARUH] Widget home "Hari Ini" — snapshot ditulis, refresh-nya dimatikan

**Yang dilihat user:** widget di home screen Android menampilkan "Keluar hari ini" + "Sisa budget". Angkanya bisa basi berjam-jam setelah transaksi baru tercatat, karena widget tidak pernah diminta menggambar ulang saat data berubah.

**Bukti:**
- `lib/services/today_widget.dart:71-81` (`requestWidgetRefresh()`): **sengaja di-disable** — `return` langsung, dengan komentar: *"DIAG-FIX 2026-10-14: MethodChannel invokeMethod(refresh) tersangka FC silent (native crash tak tertangkap Dart). Disable sementara — widget tetap update via snapshot SharedPreferences yang dibaca provider native secara periodik."*
- Provider native (`.github/workflows/apk.yml:523-621`, `TodayWidgetProvider.java`, di-inject CI karena `android/` tidak di-commit) hanya membaca prefs `flutter.widget_snapshot` di `onUpdate` sistem — jadwal sistem, bukan saat data berubah. Komentar AGENTS.md juga mengakuinya: *"widget refresh ikut onUpdate sistem (bisa basi, label tanggal jujur)"*.
- Yang masih jalan: penulisan snapshot di `_pushTodaySnapshot` (`beranda_screen.dart`) + fan-out varian budget/saldo (`refreshWidgetBudgetSnapshot` / `refreshWidgetBalanceSnapshot`) — datanya benar, hanya tampilannya yang menunggu jadwal sistem.
- Dugaan yang SUDAH dibantah: komentar di `today_widget.dart:243` bilang kunci `wg_balance_meta` "belum ada" sehingga `tr()` mengembalikan kunci mentah. **Salah — kunci itu ADA** (`lib/utils/strings.dart:927`: `'{n} dompet · {d}'`). Komentar stale, bukan bug.

**Penyebab:** perbaikan darurat FC 2.13.1 (MethodChannel `refresh` memicu native crash) — channel dimatikan dan tidak pernah dihidupkan lagi dengan cara yang aman.

**Perbaikan yang diusulkan:** ganti `requestWidgetRefresh()` dengan pemicu yang aman: (a) `AppWidgetManager.requestPinAppWidget`… bukan — yang benar: kirim broadcast `ACTION_APPWIDGET_UPDATE` eksplisit ke `TodayWidgetProvider` lewat MethodChannel yang dibungkus try-catch + timeout (tanpa `invokeMethod(refresh)` yang dulu crash), atau (b) pakai `WorkManager`/alarm periodik 30 menit untuk `onUpdate`. Verifikasi di device: catat transaksi → widget berubah dalam ≤1 menit. Sampai ada perbaikan, tambahkan keterangan jujur di Settings ("widget diperbarui berkala oleh sistem").

---

## 5. [SEPARUH] Sheet rincian Masuk/Keluar hero + "Transaksi Terakhir" — hanya 100 transaksi pertama

**Yang dilihat user:** ketuk angka Masuk/Keluar di hero → sheet daftar transaksi bulan itu. Ketuk "Lihat semua" di "Transaksi Terakhir" → layar transaksi. Tapi sheet hero **hanya berisi 100 transaksi pertama bulan itu** — kalau transaksi user >100/bulan, daftarnya terpotong diam-diam padahal header sheet menampilkan total dari RPC yang eksak.

**Bukti:**
- `lib/services/transaction_service.dart:84`: `const txPageSize = 100;`
- `beranda_screen.dart:236`: `_load()` memuat `listMonthPage(orgId, month)` — satu halaman pertama saja, tanpa paginasi lanjutan. Komentar: *"Display: halaman terbaru saja (cukup untuk 7 bucket x 5)"*.
- `_monthFiltered(items, 'in'/'out')` (`beranda_screen.dart:1201-1230` dipakai sheet hero) dan `buckets.take(7)` + `b.items.take(5)` (daftar "Transaksi Terakhir") semuanya memfilter `items` — yaitu 100 baris pertama itu. Tidak ada `loadMore` di Beranda.
- Angka hero sendiri BENAR (dari RPC `month_mix`, `beranda_screen.dart:243-268`, dengan fallback `listMonth` + cache bila RPC gagal) — jadi yang salah hanya drill-down-nya, bukan totalnya. Kontras ini yang bikin bug-nya menipu: total benar, rinciannya kurang.

**Perbaikan yang diusulkan:** sheet rincian hero sebaiknya query sendiri per tipe (`listMonthPage` dengan filter tipe, atau `listMonth` penuh untuk bulan itu) — jangan pakai `items` halaman Beranda. Atau tampilkan jujur di sheet bila terpotong ("menampilkan 100 terbaru dari N"). Untuk "Transaksi Terakhir" 7 bucket × 5 item, 100 baris pertama umumnya cukup — tapi sheet Masuk/Keluar harus lengkap.

---

## 6. [SEPARUH] Mode Susun kartu dashboard — hanya 5 dari 14 kartu

**Yang dilihat user:** ketuk "Susun" di seksi Dashboard → bisa geser/sembunyikan kartu. Tapi hanya 5 kartu yang ikut: Budget, Fitur, Utang, Jatah harian, Kekayaan bersih. Sembilan kartu lain — Streak, Skor kesehatan, Pace, Insight mingguan, Dana darurat/Target, Level, Minggu tenang, Pengingat, Transaksi terakhir — **tidak bisa disusun atau disembunyikan**.

**Bukti:**
- `lib/services/dashboard_cards.dart:7`: `kDashboardDefault = ['budget', 'fitur', 'utang', 'allowance', 'networth']` — hanya 5 id yang dikenal.
- `beranda_screen.dart:707-770` (`_dashSection`): mode Susun hanya mengiterasi `dashOrder`. Kartu lain di-render terpisah di `_content` (`beranda_screen.dart:1150-1230`) di luar sistem order/hidden.

**Penyebab:** desain bertahap — sistem susun dibuat hanya untuk "kartu dashboard", kartu-kartu Loop 1/2 (streak/health/pace/insight) ditambahkan di luar sistem itu.

**Perbaikan yang diusulkan:** daftarkan kartu lain ke `kDashboardDefault` (dengan id baru: `streak`, `health`, `pace`, `insight`, `dream`, `level`, `calm`, `reminder`) + perpanjang `_dashCard()` — atau, bila sengaja dibatasi, beri keterangan di mode Susun ("hanya kartu Dashboard yang bisa disusun"). Yang sekarang: user menekan "Susun" dan mengira semua kartu bisa diatur.

---

## 7. [PERLU VERIFIKASI LIVE] Streak / XP / Level / badge server — fallback lokal menutupi bila RPC belum ada

**Yang dilihat user:** kartu Streak menampilkan angka, baris Level menampilkan "Lv N", layar Arcade menampilkan badge. Semuanya BISA tampil dari hitungan lokal — sehingga tidak kelihatan bila sisi server-nya mati.

**Bukti:**
- `lib/services/gamification_service.dart:71-92` (`fetchGamification`): memanggil RPC `gamification_status`. *"Selalu `null` saat gagal (RPC belum ada, offline, atau error apa pun) — pemanggil fallback hitung lokal."*
- `_load()` Beranda: bila `gameStatus == null` → streak dihitung lokal dari `listDates` (`dailyStreak`), XP dari `fallbackXp` (`game_badges.dart:119-123`: `tx*10 + streak*5 + badge*50`). `syncAchievements(null)` = no-op — **notifikasi badge baru tidak pernah tampil** bila server mati.
- `AUDIT.md:675`: *"User wajib jalankan `supabase/migration_21_gamification.sql` manual (idempotent, sekali)."* File migration-nya ada di repo (`supabase/migration_21_gamification.sql`), dan skill `ssr-space-dev` mencatat *"Supabase migrations 20 & 21 not confirmed applied"*.
- `lib/screens/lainnya/arcade_screen.dart:228-242`: pola yang sama — server dulu, fallback lokal.

**Status:** dari kode TIDAK BISA divonis mati/hidup. Yang bisa dikatakan: **bila migration_21 belum dijalankan di Supabase, maka seluruh gamifikasi server (streak lintas-device, XP/level otoritatif, 8 badge server, notifikasi pencapaian) mati — dan Beranda akan tetap terlihat normal karena fallback lokal**. Ini jebakan fail-open yang rapi.

**Perbaikan / verifikasi yang diusulkan:**
1. Cek di Supabase Dashboard → SQL Editor: `select * from pg_proc where proname = 'gamification_status';` — ada = server hidup, tidak ada = jalankan `migration_21_gamification.sql`.
2. Bila sudah hidup tapi tetap fallback, cek `client_errors` (tabel error monitoring) untuk konteks `gamification_status`.
3. Jangka panjang: tampilkan penanda jujur di Arcade ("mode lokal — server belum aktif") bila `fetchGamification` null, supaya tidak ada klaim palsu.

---

## 8. [SEMBUNYI] Dana Darurat + Target + Level mati bersama bila satu query gagal

**Yang dilihat user:** suatu hari kartu Dana Darurat/Target hilang, dan baris Level mendadak menampilkan Lv 1 / XP 0 — tanpa pesan error apa pun.

**Bukti:**
- Di `_load()`, perhitungan dana darurat + goal terdekat + `clean30` + `gameXp` dibungkus **satu blok `try` yang sama** (sekitar `beranda_screen.dart:560-640`), dengan `catch (_)` yang me-reset semuanya: `em = null; near = null; gameXp = 0;`.
- Pemicu gagal bisa dari mana saja di blok itu: `loadGoals()` (baca prefs goals — `goal_store.dart:10-22`), query `listMonth` untuk `clean30`, atau `fetchBudgetLimits`. Satu gagal → ketiga fitur mati bersama.
- Pola yang sama (lebih ringan) ada di blok health/pace: `catch (_)` → `hb = null; notes = []; snapBudgetLeft = null; dashBudgets = []; dashAvgOut = 0;` — kartu kesehatan + pace + jatah + budget hilang sekaligus, diam-diam.
- Setiap kartu lalu disembunyikan oleh guard `if (x != null)` / `SizedBox.shrink` — tidak ada pesan "gagal memuat" untuk kartu individual. Hanya kegagalan total `_load()` yang menampilkan `ErrorView`.

**Perbaikan yang diusulkan:** pecah blok try-catch per fitur (darurat, goal, XP masing-masing try sendiri — pola yang sudah dipakai untuk `dashDebts` dan `dashNet` di `_load()`), dan bila sebuah kartu gagal dimuat, tampilkan kartu dengan pesan "gagal memuat, ketuk untuk coba lagi" alih-alih menghilang.

---

## 9. [Minor] Chip skor kesehatan: "vs kemarin" padahal vs load terakhir

**Bukti:** delta skor disimpan tiap `_load()` ke prefs `health_prev_$orgId` (`beranda_screen.dart`, blok health) dan dibandingkan dengan load sebelumnya — bisa 5 menit lalu di hari yang sama. Labelnya (`strings.dart:2269`): `'{p} poin vs kemarin'`. Bila user buka app 3x sehari, "vs kemarin"-nya berubah tiap buka.

**Perbaikan:** simpan skor beserta tanggalnya (`health_prev_date_$orgId`); tampilkan chip hanya bila tanggal tersimpan = kemarin, atau ubah label jadi "vs sebelumnya".

---

## Yang sudah diperiksa dan DINYATAKAN JALAN (bukan bug)

Supaya laporan ini tidak dibaca sebagai "semua rusak" — fitur-fitur berikut diverifikasi bekerja dari kode:

| Fitur | Bukti |
|---|---|
| Hero surplus/defisit (angka eksak RPC) | `monthMix` RPC + fallback `listMonth` + cache; `beranda_screen.dart:236-268` |
| Ketuk angka surplus → tab Laporan | `MainShell` meneruskan `onLaporan: () => _select(3)` (`main_shell.dart:356-361`); `beranda_screen.dart` hero `onTap` aktif bila callback ada |
| Tombol Catat / Budget / Laporan / Profil | keempat callback diteruskan `MainShell` (`main_shell.dart:356-361`); fallback navigasi langsung bila null |
| MonthPicker (bulan lalu, kunci bulan berjalan) | `month_picker.dart:19,25` — tombol next dimatikan di bulan berjalan |
| Menu 4 ikon (Anggaran/Berulang/Target/Tagihan) | `_HomeMenuRow` navigasi ke 4 layar existing |
| Grid 8 fitur (Dompet, Berulang, Langganan, Patungan, Utang, Target, NFC, Pelacakan) | `_DashFeatureGrid` — semua tile punya `onTap` ke layar nyata; `SubscriptionsScreen` deteksi nyata via `subscription_detect.dart`; `NfcCardsScreen` memakai `NfcManager` (bukan stub) |
| Streak harian + grace 1 hari | `calm_streak.dart:51-89` — logika benar, milestone 3/7/14/30/100 |
| Skor kesehatan 0-100 + dialog rincian 40/30/20/10 | `health_score.dart`, `_HealthCard._openBreakdown` |
| Banner pace + kartu nudge (2 kategori tercepat habis) | `_PaceBanner`, `_NudgeCard` — nudge memang display-only by design (komentar di kode) |
| Insight mingguan + tombol tutup | `weekly_insight.dart` (butuh belanja minggu lalu — bila kosong, kartu tidak muncul, by design), `_dismissInsight` tulis prefs |
| Kartu Dana darurat + Target (bila datanya ada) | `goal_forecast.dart:116` (`emergencyFund`), `goal_store.dart:10` (prefs lokal) |
| Baris Level → Arcade | `_LevelRow` → `_openArcade`; `levelFor` mentok Lv 7 sesuai kunci `lvl_1..lvl_7` (`strings.dart:2588-2594`) |
| Kartu Minggu tenang (8 dot) | `calmWeeks` — preseden operator `~/` sudah benar (`7 - diff ~/ 7`) |
| Pengingat tagihan (maks 5 terdekat) + "Lihat semua" | `_ReminderCard`, `_nearestBills` |
| Saran tagihan jatuh tempo: Catat (prefill sheet + rekam bayar + majukan periode) / Lewati (majukan periode) | `_BillsSuggest`, `_recordBill`, `_skipBill` |
| Transaksi terakhir per hari + ketuk baris → detail | `DayHeader` + `TxRow`, `_openTxDetail` |
| Sapaan per jam + ringkasan hari ini (ketuk → sheet) | `_greetingCard`, `_todaySummary` |
| Mask toggle (samarkan nominal) | `MaskToggle` + notifier global `maskAmounts` |
| Ikon AI Chat + gear Pengaturan + avatar → Profil | AppBar actions Beranda, semua ter-wire |
| Mode Susun (untuk 5 kartu dashboard) | `_dashMove` / `_dashToggleHide` + simpan prefs — bekerja, hanya cakupannya sempit (temuan #6) |

---

## Urutan perbaikan yang disarankan (untuk batch berikutnya)

1. **Pill periode (#1)** — putuskan: hapus/sembunyikan ATAU wire penuh. Ini yang paling terlihat "tidak berfungsi" oleh user. Jangan dibiarkan placebo.
2. **Tema kartu saldo (#2) + Susun menu (#3)** — bersihkan atau sambungkan; keduanya setting mati yang berdampingan dengan Beranda. Opsi B #2 (terapkan `cardTheme` ke hero baru) sekalian memenuhi permintaan wireframe "Beranda fresh premium".
3. **Verifikasi migration_21 (#7)** — satu query di Supabase; bila belum jalan, jalankan — menghidupkan streak/XP/badge/notifikasi server yang selama ini mungkin hanya fallback lokal.
4. **Sheet rincian hero (#5)** — query sendiri, jangan pakai 100 baris halaman Beranda.
5. **Pecah try-catch darurat/goal/XP (#8)** + **refresh widget (#4)** + **perluas Susun (#6)** + **label "vs kemarin" (#9)** — batch polish.

## Catatan untuk wireframe Beranda (disampaikan ke tim mockup)

- Pill periode JANGAN digambar sebagai fitur jalan bila belum di-wire — di mockup baru, gambar pill periode hanya bila diputuskan Opsi B (#1); bila Opsi A, ganti dengan label "Bulan ini" + MonthPicker.
- Hero baru (fresh premium) sebaiknya memakai `cardTheme` yang sudah ada (#2) — jadi setting tema yang sekarang mati itu akhirnya punya target.
- Tambahkan di mockup: status jujur widget home + penanda "mode lokal" gamifikasi bila server belum aktif (#4, #7).
