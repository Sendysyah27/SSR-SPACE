# AUDIT DARK MODE — Layar Profil (OtherScreen)

| | |
|---|---|
| Repo | SSR-SPACE, clone `~/workspace/ssr-space-audit` |
| HEAD | `2417d2a` — docs: catat migration_33 live + 3 EF deploy (v10/v5/v5) pasca 2.83.0+298 |
| Versi | 2.83.0+298 (`pubspec.yaml` / `AppInfo.version`) |
| Tanggal audit | 1 Des 2026, 21:21 WIB |
| Pelapor gejala | Sendy, 1 Des 2026 21:17 WIB |
| Bukti | `~/workspace/user/files/Screenshot_2026-12-01-21-17-41-744_com.ssr.space.ssr_space_1_lyul.jpg` (Profil, mode gelap, 921×2048) |
| Sifat | **Audit baca-kode saja. TIDAK ada file `lib/` yang diubah, TIDAK ada push, TIDAK ada akses HP/bridge.** |

## Ringkasan eksekutif

**Verdict: bug terkonfirmasi dari kode, bukan dari HP. Semua judul menu layar Profil tidak terlihat di mode gelap karena warnanya hardcoded gelap di atas kartu yang sudah gelap.**

Akarnya satu pola: kartu sudah sadar-tema (`DribTokens.cardOf()` → `#161713` saat gelap, `DribCard`), tapi **token warna teksnya tidak pernah dibuatkan varian gelap**. `DribTokens.navy` (`#191A16`, nyaris hitam) dan `DribTokens.textSecondary` (`#565A52`, abu gelap) dipakai mentah-mentah sebagai warna teks di `NavTile` dan `other_screen.dart`. Di kartu terang kontrasnya lolos AA (17,49:1 dan 7,05:1 — makanya bug tidak kelihatan di light mode), di kartu gelap kontrasnya **1,03:1 dan 2,56:1 — praktis nol**.

Ini kasus cermin dari FIX font Pengaturan 16 Okt 2026 ~18:40 WIB (catatan memori 2026-10-16: *"harusnya lu sesuaikan juga warna font nya"* → tugas FIX: *"Di kartu navy, SEMUA teks harus putih/terang... Cek satu-satu tiap kartu"*). Dulu teks gelap di atas kartu navy; sekarang teks gelap di atas kartu gelap (`cardOf`). Pola yang sama, permukaan yang berbeda — dan perbaikan Oktober itu tidak merembet ke `NavTile`/`other_screen.dart`, sehingga Profil lolos dari penyisiran.

**Yang rusak:** seluruh judul menu (14 tile di seksi Data + semua tile di 8 seksi lain), label seksi ("Data", "Pelacakan", dst.), nama workspace di header, dan sub-deskripsi (samar, 2,56:1).
**Yang masih benar:** ikon (kotak pastel terang + ikon hijau gelap), chevron, chip "Pro", avatar, judul AppBar "Profil", dan toggle "Samarkan nominal".
**Perkiraan effort:** kecil — 1 token helper baru + 3 file (`dribbble_tokens.dart`, `nav_tile.dart`, `other_screen.dart`) memperbaiki seluruh layar Profil; tapi ada temuan turunan di Pengaturan dan Dompet yang memakai pola sama (lihat §4).

---

## 1. Daftar tiap elemen teks yang tidak terlihat

Kontras dihitung WCAG (teks normal butuh ≥ 4,5:1 AA; judul besar ≥ 3:1). Latar dark mode: kartu `DribTokens.cardOf` = `#161713`, scaffold `DribTokens.bgOf` = `#0C0D0B`.

### 1.1 Kritis — tidak terlihat sama sekali (kontras ~1:1)

| # | Elemen (seperti di screenshot) | File:line | Warna sekarang | Kontras vs latar gelap | Warna seharusnya (token yang sudah ada di repo) | Kontras sesudah fix |
|---|---|---|---|---|---|---|
| 1 | **Judul SEMUA tile menu** — Dompet, Kategori, Budget, Transaksi, Tagihan rutin, Utang & Piutang, Patungan, Langganan terdeteksi, Target nabung, Tantangan 30 Hari, Pencapaian, Mang AI, Pengaturan AI Scan, E-Money NFC, plus semua tile di seksi Pelacakan / Cadangan / Workspace / Tampilan / Bahasa / Pengingat / Keamanan / Tentang (±30 tile) | `lib/widgets/nav_tile.dart:37` (`title`, `TextStyle color: DribTokens.navy`) | `DribTokens.navy` `#191A16` | **1,03:1** vs kartu `#161713` | `DribTokens.inkOf(context)` — **helper baru**, dark = `Ind.inkD` `#F2F1E9` (sudah ada di `lib/theme/app_theme.dart`); atau `Theme.of(context).colorScheme.onSurface` | **15,89:1** |
| 2 | **Label seksi** — "Data", "Pelacakan", "Cadangan", "Workspace", "Tampilan", "Bahasa & Uang", "Pengingat", "Keamanan", "Tentang" (di screenshot "Data" nyaris hilang) | `lib/screens/lainnya/other_screen.dart:695` (`_SectionLabel`, `color: DribTokens.navy`) | `DribTokens.navy` `#191A16` | **1,03:1** vs kartu `#161713` | Sama: `DribTokens.inkOf(context)` / `Ind.inkD` `#F2F1E9` | **15,89:1** |
| 3 | **Nama workspace di header** — "sendy syah" (di screenshot hilang total) | `lib/screens/lainnya/other_screen.dart:758` (`_HeaderCard`, orgName, `color: DribTokens.navy`) | `DribTokens.navy` `#191A16` | **1,11:1** vs scaffold `#0C0D0B` | Sama: `DribTokens.inkOf(context)` / `Ind.inkD` `#F2F1E9` | **17,19:1** |
| 4 | **Ikon kecil label seksi** — ikon panah "Data", ikon tiap label seksi (di screenshot ikut redup) | `lib/screens/lainnya/other_screen.dart:688` (`_SectionLabel`, `DuoIcon color: DribTokens.primaryStrong`) | `DribTokens.primaryStrong` `#0A3B35` | **1,45:1** vs kartu `#161713` | `Ind.blueD` `#5FCBB0` (token dark di `app_theme.dart`, dipakai `AppTheme.dark()` sebagai `primary`) | **9,14:1** (alternatif `AppColors.emeraldBright` `#45B79B` = 7,29:1) |

Satu baris kode (#1, `nav_tile.dart:37`) adalah penyebab ~30 judul menu yang hilang — `NavTile` dipakai semua tile di semua 9 seksi Profil. Ini menjelaskan kenapa gejalanya merata di seluruh layar, bukan satu-dua baris.

### 1.2 Parah — samar, di bawah ambang baca (kontras ~2,5:1)

| # | Elemen | File:line | Warna sekarang | Kontras vs latar gelap | Warna seharusnya | Kontras sesudah fix |
|---|---|---|---|---|---|---|
| 5 | **Sub-deskripsi semua tile** — "Atur daftar kategori transaksi", "Catat siapa berutang ke siapa.", "Bagi tagihan ke anggota workspace.", "Pola bayar berulang dari riwayatmu.", "Nabung biar ada tujuannya", "Belanja di bawah target, 30 hari.", "Badge, tantangan, level", "Catatan hasil scan & nama pemilik", "Tempel kartu, baca saldo", dst. (di screenshot hanya ini yang samar-samar terbaca — persis keluhan user) | `lib/widgets/nav_tile.dart:46` (`subtitle`, `color: DribTokens.textSecondary`) | `DribTokens.textSecondary` `#565A52` | **2,56:1** vs kartu `#161713` | `DribTokens.secondaryOf(context)` — **helper baru**, dark = `Ind.secondaryD` `#A9AB9F` (sudah ada di `app_theme.dart`, dipakai `AppTheme.dark()` sebagai `bodySmall`); atau `Theme.of(context).textTheme.bodySmall?.color` | **7,73:1** |
| 6 | **Sub-judul header** — "Pelacakan otomatis • Menyala" (di screenshot redup) | `lib/screens/lainnya/other_screen.dart:769` (`_HeaderCard`, `color: DribTokens.textSecondary`) | `DribTokens.textSecondary` `#565A52` | **2,76:1** vs scaffold `#0C0D0B` | Sama: `DribTokens.secondaryOf(context)` / `Ind.secondaryD` `#A9AB9F` | **8,36:1** |

### 1.3 Kosmetik — terlihat tapi salah (terlalu terang, bukan terlalu gelap)

| # | Elemen | File:line | Warna sekarang | Masalah | Warna seharusnya |
|---|---|---|---|---|---|
| 7 | **Divider antar tile** — 31× garis pemisah, di screenshot tampil sebagai garis terang mencolok di atas kartu gelap | `lib/screens/lainnya/other_screen.dart:887–1406` (31× `const Divider(height: 1, color: DribTokens.border)`) | `DribTokens.border` `#E2E0D8` (krem terang) | **13,62:1** — divider seharusnya halus, ini malah jadi elemen paling terang di kartu | `DribTokens.borderOf(context)` — **helper baru**, dark = `Ind.lineD` `#2A2B25` (kontras 1,26:1, pemisah halus) atau `AppColors.lineDark` `#2C2823` — sama persis dengan `dividerTheme` yang sudah dipakai `AppTheme.dark()` (`lib/theme/app_theme.dart`) |

### 1.4 Diverifikasi AMAN di layar ini (tidak perlu diubah)

| Elemen | File:line | Kenapa aman |
|---|---|---|
| Judul AppBar "Profil" | `other_screen.dart` (`_appBar`, `textTheme.titleLarge`) | Token tema: `AppTheme.dark()` → `Ind.inkD` `#F2F1E9`. Di screenshot putih terang. |
| Ikon tile 38×38 (kotak pastel + ikon hijau) | `lib/widgets/nav_tile.dart:77,80` (`_NavIconTile`, bg `Color(0xFFE3EEFD)`, ikon `DribTokens.primaryStrong`) | Ikon gelap di atas kotak pastel TERANG — kontras 10,60:1, tidak peduli mode. Inilah kenapa di screenshot hanya ikon yang "selamat". |
| Chevron `>` tiap baris | `lib/widgets/nav_tile.dart` (`DuoIcon`, `color: Theme.of(context).textTheme.bodySmall?.color`) | Sadar-tema: dark = `Ind.secondaryD`, 7,73:1. Di screenshot terlihat. |
| Avatar "S" + gradient hijau | `other_screen.dart:733` (gradient `0xFF0E4B44`→`0xFF0A3B35`, teks `Colors.white`) | Putih di atas hijau gelap — aman kedua mode. |
| Chip "Pro" (non-Pro) | `other_screen.dart:780,788` (bg `Color(0xFFE3EEFD)`, teks `DribTokens.primaryStrong`) | Pil terang + teks gelap, 10,60:1. Varian Pro (gradient + `#FFD9AE`) = 14,15:1. Keduanya aman. |
| Toggle "Samarkan nominal" (judul + subjudul) | `other_screen.dart` (`_AppearanceSection`, `SwitchListTile` tanpa `TextStyle` eksplisit) | Mewarisi `textTheme` tema gelap — aman. Satu-satunya baris teks Profil yang benar karena TIDAK meng-hardcode warna. |
| Scaffold + kartu (latar) | `other_screen.dart` (`DribTokens.bgOf`), `lib/widgets/drib_card.dart` (`DribTokens.cardOf`) | Sudah sadar-tema (`#0C0D0B` / `#161713` saat gelap). Latarnya benar — yang salah hanya teks di atasnya. |

### 1.5 Catatan: kenapa light mode tidak pernah ketahuan

| Token | Light mode (kartu `#FFFFFF`) | Dark mode (kartu `#161713`) |
|---|---|---|
| `DribTokens.navy` `#191A16` | **17,49:1** ✅ lolos AA | **1,03:1** ❌ |
| `DribTokens.textSecondary` `#565A52` | **7,05:1** ✅ lolos AA | **2,56:1** ❌ |
| `DribTokens.border` `#E2E0D8` | pemisah halus ✅ | **13,62:1** ❌ terlalu terang |

Token-token ini dirancang untuk kartu putih — dan di light mode semuanya lolos. Bug hanya muncul saat `cardOf()` menggelapkan kartu tanpa ada yang menggelapkan... eh, menerangkan teksnya.

---

## 2. Root cause — pola umumnya

### 2.1 Pola inti: kartu sadar-tema, teks tidak

`DribTokens` (`lib/theme/dribbble_tokens.dart`) punya **tepat dua** helper sadar-tema, dan keduanya hanya untuk latar:

```dart
static Color bgOf(BuildContext context)   // gelap -> 0xFF0C0D0B, terang -> bg
static Color cardOf(BuildContext context) // gelap -> 0xFF161713, terang -> card
```

Tidak ada `inkOf()` / `textOf()` / `secondaryOf()` / `borderOf()` / `primaryOf()`. Sementara itu token teksnya adalah konstanta mati:

```dart
static const Color navy = Color(0xFF191A16);          // teks utama — benar HANYA di light
static const Color textSecondary = Color(0xFF565A52); // teks sekunder — benar HANYA di light
static const Color border = Color(0xFFE2E0D8);        // divider — benar HANYA di light
static const Color primaryStrong = Color(0xFF0A3B35); // ikon/aksen — benar HANYA di light
```

Setiap `TextStyle(color: DribTokens.navy)` yang ditulis di atas `DribCard`/`SectionCard`/`cardOf` adalah bom waktu dark mode: benar di light, hilang di dark. Dan karena `const TextStyle(...)` dipakai di `NavTile`, warnanya bahkan tidak bisa di-override dari pemanggil — satu-satunya jalan adalah mengubah widgetnya.

### 2.2 Kenapa Profil kena paling parah

1. **Satu widget, 30+ pemakaian.** `NavTile` adalah satu-satunya pola baris menu Profil (dokumennya sendiri bilang: *"Satu-satunya tempat pola ini dipakai: layar Lainnya"*). Satu baris hardcode di `nav_tile.dart:37` melumpuhkan seluruh layar.
2. **Duplikasi pola yang sama di file layar.** `_SectionLabel` (`other_screen.dart:688,695`) dan `_HeaderCard` (`:758,769`) mengulang hardcode `navy`/`textSecondary`/`primaryStrong` secara lokal, bukan lewat `NavTile` — jadi memperbaiki `NavTile` saja tidak cukup; header + label seksi tetap gelap.
3. **Perbaikan Oktober tidak merembet.** FIX font Pengaturan (16 Okt 2026) menyasar kartu navy di Pengaturan; `NavTile` dan `other_screen.dart` tidak ikut disisir. Tidak ada guard yang mencegah pola ini terulang (lihat §3.7).
4. **Tidak ada token gelap yang "resmi" di `DribTokens`.** Token gelap yang benar SUDAH ADA di repo — `Ind.inkD` `#F2F1E9`, `Ind.secondaryD` `#A9AB9F`, `Ind.lineD` `#2A2B25`, `Ind.blueD` `#5FCBB0` di `lib/theme/app_theme.dart`, lengkap dengan `AppTheme.dark()` yang memakainya untuk `textTheme`/`colorScheme`/`dividerTheme`. Masalahnya: `DribTokens` dan `AppColors`/`Ind` hidup berdampingan tanpa jembatan — layar yang memakai `DribTokens` tidak pernah menyentuh token gelap `Ind.*`.

### 2.3 Konteks wiring tema (bukan penyebab, tapi perlu dicatat)

`lib/main.dart:190-191,237-240`: `theme: AppTheme.light()`, `darkTheme: AppTheme.dark()`, `themeMode: eff == 'gelap' ? ThemeMode.dark : ThemeMode.light`. Dark mode di SSR-SPACE adalah **pilihan eksplisit user** (`app_theme_choice` = `'gelap'`), bukan ikut sistem HP. Jadi `Theme.of(context).brightness == Brightness.dark` dapat diandalkan sebagai penanda — persis seperti yang sudah dipakai `bgOf()`/`cardOf()`. Tidak ada yang salah di wiring ini; bug murni di warna teks.

---

## 3. Rencana perbaikan konkret (per file, urut eksekusi)

**Prinsip:** tambah helper sadar-tema di SATU tempat (`dribbble_tokens.dart`), lalu ganti pemakaian hardcode di 2 file Profil. Jangan bikin token baru per layar — pakai `Ind.*` yang sudah ada. Jangan ubah light mode sedikit pun (nilai light helper = token lama persis).

### Langkah 1 — `lib/theme/dribbble_tokens.dart` (fondasi, 1 file)

Tambahkan 4 helper mengikuti pola `bgOf()`/`cardOf()` yang sudah ada:

```dart
/// Tinta teks utama sadar-tema: gelap -> Ind.inkD, terang -> navy.
static Color inkOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Ind.inkD : navy;

/// Teks sekunder sadar-tema: gelap -> Ind.secondaryD, terang -> textSecondary.
static Color secondaryOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Ind.secondaryD
        : textSecondary;

/// Border/divider sadar-tema: gelap -> Ind.lineD, terang -> border.
static Color borderOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Ind.lineD : border;

/// Aksen primer sadar-tema (ikon/teks aksen): gelap -> Ind.blueD, terang -> primaryStrong.
static Color primaryOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Ind.blueD
        : primaryStrong;
```

Butuh import `app_theme.dart` (untuk `Ind`) — cek tidak ada import cycle: `app_theme.dart` tidak mengimpor `dribbble_tokens.dart` (terverifikasi: `app_theme.dart` hanya impor `material.dart`). Alternatif tanpa import baru: tulis hex literal `#F2F1E9`/`#A9AB9F`/`#2A2B25`/`#5FCBB0` langsung di helper — tapi memakai `Ind.*` lebih benar (satu sumber kebenaran token gelap).
Nilai kontras hasil: teks utama 15,89:1, sekunder 7,73:1, ikon aksen 9,14:1 — semua lolos AA di kedua mode.

### Langkah 2 — `lib/widgets/nav_tile.dart` (memperbaiki ~30 judul + ~20 subjudul sekaligus)

| Baris | Sekarang | Ganti menjadi |
|---|---|---|
| 37 (`title`) | `const TextStyle(..., color: DribTokens.navy)` | `TextStyle(..., color: DribTokens.inkOf(context))` — **hapus `const`** (warna kini tergantung context) |
| 46 (`subtitle`) | `const TextStyle(..., color: DribTokens.textSecondary)` | `TextStyle(..., color: DribTokens.secondaryOf(context))` — hapus `const` |
| 77, 80 (`_NavIconTile`) | — | **JANGAN DIUBAH** — kotak pastel terang + ikon gelap sudah benar di kedua mode |

Efek samping positif: `input_mode_sheet.dart:48,65,82,99` memakai `NavTile` 4× di bottom sheet (latar dark = `Ind.surfaceD` `#161713`) — ikut sembuh tanpa sentuhan tambahan (lihat §4.1).

### Langkah 3 — `lib/screens/lainnya/other_screen.dart` (header + label seksi + divider)

| Baris | Elemen | Ganti menjadi |
|---|---|---|
| 688 (`_SectionLabel` ikon) | `color: DribTokens.primaryStrong` | `color: DribTokens.primaryOf(context)` (dark → `Ind.blueD`, 9,14:1) |
| 695 (`_SectionLabel` label) | `color: DribTokens.navy` | `color: DribTokens.inkOf(context)` — hapus `const` pada `TextStyle` |
| 758 (`_HeaderCard` nama) | `color: DribTokens.navy` | `color: DribTokens.inkOf(context)` — hapus `const` |
| 769 (`_HeaderCard` subjudul) | `color: DribTokens.textSecondary` | `color: DribTokens.secondaryOf(context)` — hapus `const` |
| 887–1406 (31× `Divider`) | `const Divider(height: 1, color: DribTokens.border)` | `Divider(height: 1, color: DribTokens.borderOf(context))` — hapus `const`; ATAU hapus parameter `color` sama sekali supaya ikut `dividerTheme` `AppTheme.dark()` (`AppColors.lineDark`, sudah benar). Opsi kedua lebih sedikit diff dan lebih konsisten dengan tema. |
| 733, 780–788 (avatar, chip Pro) | — | **JANGAN DIUBAH** — sudah aman (§1.4) |

Catatan `const`: `DribTokens.navy` dkk. dipakai di dalam `const TextStyle` / `const Divider`. Begitu warnanya jadi `inkOf(context)`, `const` harus dicopot di situs itu — ini perubahan mekanis, bukan perubahan visual di light mode (nilai light identik).

### Langkah 4 — `lib/widgets/labeled_section_card.dart` — `GlassLabeledCard` (teman sekasus, WAJIB ikut)

Ini temuan turunan paling serius: `GlassLabeledCard` (baris ~84–152) **memaksa SEMUA teks keturunannya jadi navy** lewat tiga lapis sekaligus di atas kartu `cardOf` (yang gelap saat dark):

- `textTheme.apply(bodyColor: DribTokens.navy, displayColor: DribTokens.navy)` (baris ~102)
- `DefaultTextStyle(style: const TextStyle(color: DribTokens.navy))` (baris ~118)
- Label `TextStyle(color: DribTokens.navy)` (baris ~125, 139) + `labelStyle`/`hintStyle`/`prefixIconColor`/`suffixIconColor` = `textSecondary` (baris ~108–114) + `dividerTheme: DribTokens.border` (baris ~104)

Perbaikan: ganti semua `DribTokens.navy` → `DribTokens.inkOf(context)`, `textSecondary` → `secondaryOf(context)`, `border` → `borderOf(context)` (butuh `context` — widget ini sudah `StatelessWidget.build(BuildContext context)`, tinggal pakai). Komentar baris ~100 *"teks default navy"* dan *"kartu putih flat"* sudah basi sejak kartu jadi `cardOf` — perbarui komentarnya. `LabeledSectionCard` biasa (baris ~36–56) TIDAK kena: labelnya pakai `Theme.of(context).textTheme.bodySmall` (sadar-tema) — jadikan itu pola rujukan.

### Langkah 5 — `lib/widgets/status_chip.dart` (verifikasi + perbaiki, parameter `dark` diabaikan)

`_bgOf(bool dark, ...)` dan `_fgOf(bool dark, ...)` menerima `dark` tapi **tidak pernah memakainya**: tone `accent` selalu `AppColors.chipAutoBg` (`#E4EFEA`, terang) + `scheme.primary`. Di dark mode `scheme.primary` = `Ind.blueD` `#5FCBB0` → kontras teks chip **1,67:1** (di light mode `Ind.blue` `#0E4B44` → 8,46:1, aman). Ini chip "Menyala"/"Mati" di seksi Pelacakan Profil dan badge angka pengumuman — belum terlihat di screenshot user (di bawah lipatan), jadi statusnya **terduga, wajib verifikasi di HP**. Perbaikan: di `_bgOf`/`_fgOf`, bila `dark` pakai varian gelap (mis. bg `Ind.surfaceD` + outline, atau bg `chipAutoBg` dipertahankan tapi fg diganti `Ind.blue` `#0E4B44` yang kontras 8,46:1 di atasnya). Pilih satu, ukur, jangan asal.

### Langkah 6 — Sapu layar lain yang memakai pola sama (lihat §4)

Sesudah Profil hijau, sapu dengan prioritas: `settings_screen.dart` (19× `GlassLabeledCard` — kemungkinan besar gelap juga), `wallet_row.dart` (Dompet), `tx_detail_sheet.dart`, `ai_viz_card.dart`, `qris_payment_sheet.dart`, `role_badge.dart`. Pola ganti sama: `navy` → `inkOf`, `textSecondary` → `secondaryOf`, `border` → `borderOf`. Jangan blind-replace repo-wide: 122 pemakaian `navy` termasuk yang sah (teks di atas gradient navy dengan `onNavy`, ikon di atas pastel terang) — triase per situs.

### Langkah 7 — Guard supaya tidak terulang (disarankan ikut dalam PR yang sama)

1. **Test kontras (murah, tanpa golden):** unit test yang membangun `NavTile` + `DribCard` di `ThemeData` `AppTheme.light()` dan `AppTheme.dark()`, lalu assert rasio kontras warna `title`/`subtitle` vs `cardOf` ≥ 4,5 di kedua mode. (Perhitungan WCAG sudah terbukti di audit ini — angkanya bisa dipakai sebagai ekspektasi.)
2. **Aturan review / grep-guard CI:** `TextStyle(color: DribTokens.navy|textSecondary)` dan `Divider(color: DribTokens.border)` di luar konteks gradient/pastel = temuan. Paling sederhana: grep di CI yang gagal bila pola itu muncul di file baru; atau catat di `AGENTS.md` sebagai aturan ("teks di atas kartu HARUS pakai `*Of(context)` / `colorScheme` / `textTheme`, jangan token `DribTokens` mentah").
3. **Checklist verifikasi HP (wajib sebelum bilang selesai):** ganti tema ke Gelap → screenshot Profil (9 seksi + header), Pengaturan, Dompet, lalu bandingkan tiap judul vs screenshot laporan ini. Patokan: judul harus terbaca tanpa mencondongkan HP; divider harus tipis nyaris tak terlihat, bukan garis terang.

### Proses rilis (sesuai AGENTS.md §7 repo)

Perubahan `lib/` wajib bump version Skema A: `pubspec.yaml` + `lib/utils/app_info.dart` (`AppInfo.version`) disamakan, tambah entri `assets/changelog_id.md`, commit + push `main`, pantau CI (`flutter analyze` → test → APK). Dokumen audit ini (file `.md` saja) boleh tanpa bump — gabungkan commit-nya ke update perbaikan, jangan commit docs sendirian.

---

## 4. Cek layar lain yang memakai widget/komponen sama

### 4.1 Terkonfirmasi ikut kena (pola identik, latar gelap yang sama)

| Tempat | Bukti | Dampak dark mode |
|---|---|---|
| `lib/widgets/input_mode_sheet.dart:48,65,82,99` — 4× `NavTile` | Memakai `NavTile` yang sama, di bottom sheet (latar dark `AppTheme.dark()` → `Ind.surfaceD` `#161713`) | **Judul + subjudul sheet ikut hilang.** Sembuh otomatis oleh Langkah 2, tanpa edit file ini. |
| `lib/screens/lainnya/settings_screen.dart` — **19× `GlassLabeledCard`** (baris 311, 355, 396, 421, 451, 502, 544, 584, 629, 655, 695, 810, 900, 1092, 1131, 1168, 1348, 1464, 1625) | `GlassLabeledCard` memaksa `bodyColor`/`DefaultTextStyle` = `navy` di atas `cardOf` gelap (§3 Langkah 4) | **Layar Pengaturan kemungkinan besar gelap juga di dark mode** — ironis, karena ini layar yang sama dengan FIX font Oktober. Verifikasi di HP wajib; perbaikannya satu file (`labeled_section_card.dart`). Catatan: sebagian isi Settings SUDAH benar (dropdown pakai `Theme.of(context).colorScheme.onSurface`, baris 365/433/522/525/1147) — yang rusak hanya yang dibungkus `GlassLabeledCard` + satu `textSecondary` baris 761. |
| `lib/widgets/wallet_row.dart:69,78,94` — `WalletRow` | Nama + saldo `color: DribTokens.navy`, jenis `color: DribTokens.textSecondary`, dipakai di daftar Dompet di dalam kartu gelap | **Nama dompet + saldo + jenis ikut hilang/samar di dark mode.** Perbaiki dengan `inkOf`/`secondaryOf` yang sama. Ikon pastel per jenis (`walletTypePastel`, baris 13–26) aman — pastel terang + glyph gelap, seperti `_NavIconTile`. |
| `lib/widgets/status_chip.dart` — `_bgOf`/`_fgOf` | Parameter `dark` diterima tapi diabaikan; tone `accent` di dark = `#5FCBB0` di atas `#E4EFEA` = **1,67:1** | Chip "Menyala" (seksi Pelacakan Profil), badge angka pengumuman, dan semua pemakai `StatusTone.accent`/`danger`/`ink` di dark mode. Status: terduga — verifikasi di HP (§3 Langkah 5). |

### 4.2 Perlu triase (memakai token sama, dampak tergantung latar di tiap situs)

Skala repo-wide dari grep `lib/`:

| Token | Jumlah pemakaian | File |
|---|---|---|
| `DribTokens.navy` | **122** | 36 file |
| `DribTokens.textSecondary` | **79** | 29 file |
| `DribTokens.border` | **77** | (divider/border) |

**Jangan blind-replace.** Sebagian sah: teks di atas gradient navy (`balanceGradient`/`oceanDeep`/`midnightBlue`, teksnya `onNavy` `#F5F4EF` — benar), ikon di atas pastel terang, dan layar yang memang selalu terang. Yang WAJIB ditriase: pemakaian di dalam `DribCard`/`SectionCard`/`GlassLabeledCard` (latar `cardOf`/`scheme.surface` = gelap saat dark). Daftar pemakai `DribCard` (latar gelap saat dark): `auth_screen`, `feature_intro_screen`, `beranda_screen`, `budgets_screen`, `wallet_detail_screen`, `wallets_screen`, `ai_assistant_settings_screen`, `billing_screen`, `other_screen`, `reports_screen`, `family_screen`, `workspace_detail_screen`, `tx_detail_sheet`, `tx_row` — dari 14 file ini, yang teksnya masih hardcode `navy`/`textSecondary` harus diperiksa satu per satu. File yang sudah dicek dan **bersih** di audit ini: `tx_row.dart` (pakai `scheme.onSurface`, baris 41–44, 121), `bank_track_row.dart` (nol hardcode `navy`/`textSecondary`).

### 4.3 Pola rujukan yang SUDAH benar (contoh untuk ditiru)

| Pola | Contoh | Kenapa benar |
|---|---|---|
| `Theme.of(context).colorScheme.onSurface` | `tx_row.dart:44`, `settings_screen.dart:365,433,522,525,1147` | `onSurface` dark = `Ind.inkD` `#F2F1E9`, otomatis ikut tema |
| `Theme.of(context).textTheme.*` tanpa override warna | `other_screen.dart` AppBar (`titleLarge`), `_AppearanceSection` `SwitchListTile`, `labeled_section_card.dart` `LabeledSectionCard` (label `bodySmall`) | `AppTheme.dark()` sudah mendefinisikan `textTheme` gelap lengkap (`inkD`/`secondaryD`) |
| `DribTokens.cardOf()` / `bgOf()` | `drib_card.dart`, `other_screen.dart` scaffold | Satu-satunya helper sadar-tema yang ada — dan justru ini yang membuktikan polanya: helper `*Of(context)` adalah cara repo ini menyelesaikan dark mode, teks hanya ketinggalan |
| `SectionCard` → `scheme.surface` | `lib/widgets/section_card.dart` (`sectionCardDecoration`) | Latar ikut `colorScheme`, gelap otomatis |
| Ikon gelap di atas pastel terang | `nav_tile.dart` `_NavIconTile`, `wallet_row.dart` `walletTypePastel` | Kontras tidak tergantung mode karena kotaknya selalu terang |

---

## Lampiran

### A. Tabel kontras lengkap (WCAG, dihitung dari hex di kode)

| Pasangan | Light (kartu `#FFFFFF`) | Dark (kartu `#161713` / bg `#0C0D0B`) |
|---|---|---|
| `navy` `#191A16` vs kartu | 17,49:1 ✅ | **1,03:1** ❌ |
| `navy` `#191A16` vs scaffold gelap | — | **1,11:1** ❌ |
| `textSecondary` `#565A52` vs kartu | 7,05:1 ✅ | **2,56:1** ❌ |
| `textSecondary` `#565A52` vs scaffold gelap | — | **2,76:1** ❌ |
| `border` `#E2E0D8` vs kartu | halus ✅ | **13,62:1** (terlalu terang) ❌ |
| `primaryStrong` `#0A3B35` vs kartu | aksen ✅ | **1,45:1** ❌ |
| `Ind.inkD` `#F2F1E9` vs kartu gelap (fix) | — | **15,89:1** ✅ |
| `Ind.secondaryD` `#A9AB9F` vs kartu gelap (fix) | — | **7,73:1** ✅ |
| `Ind.blueD` `#5FCBB0` vs kartu gelap (fix ikon) | — | **9,14:1** ✅ |
| `Ind.lineD` `#2A2B25` vs kartu gelap (fix divider) | — | **1,26:1** (pemisah halus) ✅ |
| `primaryStrong` di atas `#E3EEFD` (ikon tile, tidak berubah) | 10,60:1 ✅ | 10,60:1 ✅ |
| `StatusChip` accent dark: `blueD` di atas `chipAutoBg` | 8,46:1 (`Ind.blue`) ✅ | **1,67:1** ❌ (terduga) |

### B. File yang dibaca

- `lib/screens/lainnya/other_screen.dart` (seluruh file, 1.412 baris) — layar Profil
- `lib/widgets/nav_tile.dart` (seluruh file) — widget baris menu
- `lib/theme/dribbble_tokens.dart` (seluruh file) — token Dribbble
- `lib/theme/app_theme.dart` (seluruh file) — `AppColors`, `Ind`, `AppTheme.light()/dark()`
- `lib/widgets/drib_card.dart`, `lib/widgets/section_card.dart`, `lib/widgets/status_chip.dart`, `lib/widgets/labeled_section_card.dart`, `lib/widgets/wallet_row.dart`, `lib/widgets/tx_row.dart` (parsial), `lib/widgets/bank_track_row.dart` (grep), `lib/widgets/input_mode_sheet.dart` (grep), `lib/screens/lainnya/settings_screen.dart` (grep warna), `lib/main.dart:190-191,237-240` (wiring tema)
- Screenshot bukti: `~/workspace/user/files/Screenshot_2026-12-01-21-17-41-744_com.ssr.space.ssr_space_1_lyul.jpg`
- Riwayat FIX font Pengaturan: `~/memory/2026-10-16.md` (~18:37–18:40 WIB)

### C. Yang TIDAK dilakukan (batas audit)

- Tidak mengubah file `lib/` apa pun; tidak ada commit/push.
- Tidak memakai `termux-exec`/bridge HP (bridge POCO mati, sesuai instruksi tugas) — verifikasi visual di HP menjadi langkah lanjutan di tangan parent agent.
- Tidak mengaudit parser notifikasi (bagian lain dari permintaan user yang sama) — laporan ini khusus dark mode Profil.
- Angka kontras dihitung dari hex di kode, bukan diukur dari piksel screenshot — tapi screenshot mengonfirmasi hasil hitungan secara visual (judul hilang, subjudul samar, ikon selamat, divider terang).
