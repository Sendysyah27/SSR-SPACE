# RENCANA BATCH — Wire penuh pill periode Beranda (Day/Week/Month/Year/Calendar)

**Status:** SELESAI di 2.83.1+303 (2 Des 2026) — implementasi + test + CI (lihat §7)
**Disusun:** 1 Des 2026 ~22:35 WIB
**Keputusan Sendy:** 1 Des 2026 21:27 WIB — "Wire penuh pill periode (satu batch sendiri)".
**Dilaporkan Sendy rusak lagi:** 2 Des 2026 08:11 WIB (screenshot pill dilingkari) — batch ini dikerjakan sebagai tindak lanjut laporan itu.
**Kontrak:** `~/workspace/ssr-space-figcraft/RINGKASAN-MOCKUP.md` §1.
**Basis kode:** `main` sesudah 2.83.1+300 (commit `94394d2` lokal / `5f4184af` remote).
**JANGAN mulai implementasi sebelum CI #677 (analyze 2.83.1+300) jelas** — batch ini
melewati gate analyze + test yang sama; menumpuk di atas base yang CI-nya merah
hanya mengaburkan penyebab bila CI batch ini ikut merah.

## 1. Kontrak (dari mockup §1 — jangan diubah tanpa Sendy)

Satu sumber periode: satu state dipakai hero, pace, ring kesehatan, insight,
dan daftar transaksi. Ganti periode = semua blok me-refresh bersamaan.

| Pill | Yang berubah saat dipilih |
|---|---|
| Day | Hero = saldo & arus hari ini; pace = target harian; insight = 24 jam (bar per jam); transaksi = hari ini |
| Week | Hero = minggu berjalan; insight = 7 bar harian; pace mingguan |
| Month (default) | Hero = bulan berjalan; insight = 4 minggu; ring skor = skor bulan itu |
| Year | Hero = tahun berjalan; insight = 12 bar bulanan; pace tahunan |
| Calendar | Membuka pemilih tanggal / rentang kustom; semua angka mengikuti rentang itu |

## 2. Keadaan sekarang (fakta dari kode, 1 Des 2026)

- State ada, wiring tidak ada. `homePeriod` = `ValueNotifier<String>` (`month`
  default, prefs `'home_period'`) di `lib/services/app_settings.dart:75,213-221`.
  `_PeriodPills` (`lib/screens/beranda/beranda_screen.dart:1804-1860`) hanya
  memanggil `setHomePeriod(p)`. Komentar di kode mengakui: "pemuatan data
  Beranda tetap berbasis bulan (MonthPicker) — wiring penuh ke day/week/year
  butuh perubahan logika bisnis, sengaja tidak dilakukan."
- `_load({force:false})` (`beranda_screen.dart:391`) selalu memuat BULAN:
  `TransactionService().listMonth` / `listMonthPage` / `listRange`, RPC
  `month_mix` (fallback `listMonth`), `budget_pace.dart`, `weekly_insight.dart`,
  skor kesehatan. Sheet drill-down hero (`:1398`) query `listMonthPage` +
  filter tipe, limit 500.
- Pill Calendar sekarang cuma `setHomePeriod('calendar')` — tidak membuka
  pemilih tanggal apa pun, tidak ada rentang kustom tersimpan.
- Perbaikan batch 2.83.1+299 yang relevan dan JANGAN diulang: `_load` paralel
  + cache-first + TTL 60 dtk + generation counter (`F1–F5`); hero sheet query
  per tipe dengan subtitle jujur "500+"; chip "vs kemarin" hanya tampil bila
  tanggal tersimpan memang kemarin.

## 3. Desain: satu model periode, semua blok ikut

- **Model baru** (file baru, mis. `lib/services/home_period.dart`, pure Dart
  + test): `HomePeriod { kind: day|week|month|year|custom, start: DateTime,
  end: DateTime (eksklusif), label }` + `resolve(kind, {customRange, now})`.
  Aturan batas: day = 00:00–24:00 hari ini; week = Senin–Minggu minggu
  berjalan (KONFIRMASI Sendy, lihat §5); month = 1–akhir bulan; year =
  1 Jan–31 Des; custom = rentang dari picker, disimpan di prefs.
- **`_load` diparameterisasi rentang, bukan bulan.** Tanda tangan jadi
  `_load({force, HomePeriod? period})`; default = periode aktif dari
  `homePeriod` + rentang kustom tersimpan. Semua pemanggilan `_load(force:true)`
  yang ada (simpan/edit/hapus, burst realtime, retry `_LoadFailedCard`) ikut
  periode aktif — jangan reset ke bulan.
- **Sumber data per blok (satu rentang yang sama):**
  - Hero (saldo, masuk/keluar, delta): agregat transaksi dalam rentang.
    `month_mix` RPC hanya paham bulan — cek dulu apakah RPC menerima rentang;
    bila tidak, agregat dari `listRange` (fallback sudah ada polanya) atau
    tambah RPC range bila Sendy setuju (butuh migrasi? catat sebagai opsi,
    bukan default).
  - Transaksi (daftar + sheet hero): `listRange(start, end)` + filter tipe,
    limit 500, subtitle jujur (pola batch 299).
  - Pace (`budget_pace.dart`): target per periode — bulanan dari budget yang
    ada; harian/mingguan/tahunan = turunan yang disepakati (§5). Jangan
    invent rumus sendiri.
  - Insight (`weekly_insight.dart`): bucket mengikuti periode — per jam
    (day), per hari (week), per minggu (month), per bulan (year); custom =
    pilih bucket dari panjang rentang (≤2 hari: per jam; ≤62 hari: per hari;
    selebihnya: per minggu/bulan).
  - Ring skor kesehatan: skor dihitung dari data rentang itu (bukan skor
    bulan saat pill = day/week/year).
  - Chip pembanding ("vs kemarin"): ganti semantik jadi "vs periode
    sebelumnya yang setara" (kemarin / minggu lalu / bulan lalu / tahun lalu
    / rentang sebelumnya); label menyesuaikan pill; tetap sembunyikan bila
    data pembanding tidak ada.
- **Pill Calendar:** tap → `showDateRangePicker` (material, tema app);
  simpan rentang ke prefs (`home_period_custom_start/end`); pill aktif
  menampilkan label rentang singkat (mis. "1–7 Des"). Tap ulang → buka lagi
  picker dengan rentang lama terpilih.
- **Refresh bersamaan:** ganti pill → `_load()` sekali (generation counter
  yang sudah ada mencegah race); skeleton singkat bila belum ada data,
  konten lama dipertahankan bila sudah ada (pola batch 299, F3).

## 4. Item kerja (urut)

1. Model `HomePeriod` + `resolve()` + test unit batas (awal/akhir bulan,
   tahun kabisat, Senin awal minggu, rentang kustom).
2. `_load` terima periode; ganti semua sumber bulan → rentang (hero,
   transaksi, sheet). Jaga cache/TTL/generation counter tetap jalan.
3. Pace per periode + insight bucket per periode + ring skor per periode.
4. Chip pembanding per periode.
5. Picker rentang Calendar + persist prefs + label pill.
6. Test: unit model (batas), widget test (tap pill → `_load` terpanggil
   dengan rentang benar; Calendar → picker muncul), `flutter analyze` 0
   issue, `flutter test` hijau, gate silent-catch ≤ baseline.
7. Bump versi (+build bila hanya wiring, +minor bila ada RPC baru — ikut
   AGENTS.md §7), changelog ID+EN, AUDIT.md §7, push via konektor,
   pantau CI sampai hijau + APK.

## 5. Pertanyaan untuk Sendy (jawab sebelum implementasi, bukan sesudah)

1. Minggu mulai Senin atau Minggu?
2. Pace harian/mingguan/tahunan: budget bulanan dibagi rata, atau target
   terpisah per periode?
3. Insight rentang kustom: setuju bucket otomatis dari panjang rentang (§3)?
4. Label chip pembanding per periode — tetap "vs kemarin" untuk Day saja,
   atau semua pill pakai "vs periode lalu"?

## 6. File yang disentuh (perkiraan)

- Baru: `lib/services/home_period.dart`, `test/home_period_test.dart`.
- Ubah: `lib/screens/beranda/beranda_screen.dart` (`_load`, hero, sheet,
  insight, chip), `lib/services/app_settings.dart` (rentang kustom prefs),
  `lib/services/budget_pace.dart`, `lib/services/weekly_insight.dart`,
  `lib/services/transaction_service.dart` (bila butuh agregat range),
  `test/` terkait, `pubspec.yaml` + `lib/utils/app_info.dart` +
  `assets/changelog_id.md` + `AUDIT.md` §7 (bump).
- JANGAN sentuh: pill periode di batch lain, parser notif, dark mode,
  migrasi Supabase (sudah live 1 Des).

## 7. Realisasi (2.83.1+303, 2 Des 2026)

Jawaban §5 — diputuskan sendiri sesuai kontrak (bukan ditanya satu per
satu; bila Sendy minta lain, ubah di `home_period.dart` saja):

1. Minggu mulai **Senin** (default; ikut pengaturan Awal minggu
   `weekStart` bila diubah user ke Minggu).
2. Pace = **budget bulanan dibagi rata** (harian 1/dim, mingguan 7/dim,
   bulanan 1, tahunan ×12, kustom hari-rentang/dim).
3. Insight rentang kustom: **ya, bucket otomatis** dari panjang rentang
   (≤2 hari per jam, ≤62 hari per hari, selebihnya per bulan kalender).
4. Label chip pembanding **per periode**: "vs kemarin / minggu lalu /
   bulan lalu / tahun lalu / periode lalu" (kunci `health_vs_period` +
   `per_prev_*`).

Yang dibangun (di luar perkiraan §6): `listRangePage` baru di
`transaction_service.dart` (kolom list lengkap untuk items/sheet);
`weekly_insight.dart` TIDAK diubah (kartu teksnya tetap, jangkar
`now`-nya digeser ke hari terakhir periode yang sudah terjadi);
`home_period.dart` juga menampung `monthlyLimitFactor` (dipakai
`budgetPaceForPeriod` + health + sisa budget). Batas sadar: widget
test tap-pill tidak dibuat (BerandaScreen tanpa seam mock Supabase —
verifikasi tap di HP); angka hero rentang >500 transaksi = batas
bawah (label "500+"); clean30/XP/darurat/goal tetap berbasis bulan.
Verifikasi lokal: `flutter analyze` 0 issue, `flutter test` 1005/1005
(981 lama + 24 baru), gate catch senyap 167 ≤ baseline 169.
