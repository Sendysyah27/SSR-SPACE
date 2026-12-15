# Rombakan UI/UX iOS Hibrida SSR Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Seluruh 47 layar SSR SPACE memakai chrome iOS hibrida di tema terang dan gelap dalam satu rilis big bang 2.85.0+315, tanpa mengubah perilaku produk, data, atau logika.

**Architecture:** Fondasi token dan tema di `lib/theme/` diubah sekali, lalu widget bersama (`SectionCard`, `LabeledSectionCard`, `NavTile`, segmented, state views) diubah internalnya dengan API tetap sehingga layar pemakai berubah serentak. Sesudah itu shell, Beranda, tab utama, auth, workspace, hub, subhalaman, dan sheets disapu per area di branch `feat/ios-hybrid` dengan satu commit per task. Rilis terjadi sekali saat branch digabung ke main dan di-push; tidak ada rilis antara.

**Tech Stack:** Flutter 3.47.8 di CI (`.github/workflows/apk.yml:2114` menjalankan `flutter analyze`, `flutter test`, build APK split-per-abi), Dart murni untuk format lokal, MaterialApp + `AppTheme.light()/dark()` existing, tanpa dep pub baru.

**Spec:** `docs/superpowers/specs/2026-12-15-ios-hybrid-design.md`

## Global Constraints

- Token terang persis: grouped `#F2F2F7`, surface `#FFFFFF`, label `#1C1C1E`, secondary `#636366`, separator `#C6C6C8`, primary `#0E4B44`, fill `Color(0x1F767680)`. Token gelap persis: grouped `#000000`, surface `#1C1C1E`, label `#F2F2F7`, secondary `#98989D`, separator `#38383A`, primary `#5FCBB0`, fill `#2C2C2E`, onPrimary `#000000`.
- Destruktif teks: terang `#B23A2E`, gelap `#E88A79`. System red `#FF3B30` dilarang untuk teks. Chip danger gelap memakai tint `#E88A79` alpha 0.16, bukan `scheme.error` langsung.
- Warna arti uang, warna brand dompet, warna slot kategori, aset Coolicons, dan font Plus Jakarta Sans tidak berubah. SF Pro tidak dibundel. Tidak ada `CupertinoApp` dan tidak ada `BackdropFilter` blur real-time.
- Radius: kartu grup 16, hero 20, input 10, tile 10, tombol 14, chip 8, pill 999 hanya untuk status/tag. Bayangan hanya untuk hero melayang, kartu saldo gradient, dan dialog/sheet beralasan.
- Hero saldo adalah pengecualian gradient: pilihan Tema Kartu pengguna (`cardTheme`) dan semua pemakai gradient existing tetap berfungsi.
- Large Title hanya di 4 tab akar. Judul teks AppBar kompak keempat tab dikosongkan, semua aksi AppBar existing tetap muncul tepat satu kali. Halaman push mempertahankan judul AppBar kompaknya.
- Nol migration, nol dep baru, nol ubah service/data/auth/Supabase/logika input. `TxInputSheet` hanya disentuh chrome-nya.
- `flutter` tidak ada di Termux (hanya `dart` di PATH). Langkah `flutter test` pada plan ini dijalankan bila executor memiliki flutter, selain itu dicatat tertunda ke gate CI Task 14 dan tidak boleh diklaim sudah jalan lokal. Gate lokal tiap task: `dart format` file yang disentuh bersih dan grep audit pada langkah task.
- Kerja di branch `feat/ios-hybrid` di repo yang sama (serial, satu sesi). CI hanya trigger dari push ke `main` (`.github/workflows/apk.yml:4`), jadi tidak ada CI per commit lokal. Commit lokal per task wajib kecil agar error terisolasi saat gate akhir.
- Versi naik sekali tepat sebelum rilis: `pubspec.yaml` dan `lib/utils/app_info.dart:3` menjadi `2.85.0+315`, entri baru teratas di `assets/changelog_id.md`.
- Semua pasangan teks baru minimal rasio 4.5 (normal) atau 3.0 (besar/grafis). Target sentuh kontrol minimal 44.

## Review Focus

- Lebar 360dp dengan font scale 1.3: judul baris, nominal, dan header seksi tidak overflow (ellipsis, bukan error layout). Dipin oleh widget test Task 3 pada NavTile 360dp scale 1.3, dan pemeriksaan Task 6 pada header Beranda.
- Branch loading/error Beranda tidak membawa Large Title, branch konten membawanya: pengguna tidak melihat judul ganda dan tidak kehilangan orientasi. Dipin oleh inspeksi struktur Task 6 dan QA device Task 14.
- Permukaan gelap menyatu: kartu `#1C1C1E` di atas grup hitam dan isi sheet di atas kontainer sheet harus tetap terbaca sebagai lapisan terpisah lewat perbedaan surface dan hairline, bukan menyatu jadi satu hitam. Dipin oleh assertion dekorasi Task 3 dan theme assertion Task 2.
- Segmented iOS di tema gelap: thumb `#48484A` dengan teks label gelap harus terbaca dan kontainer fill harus terlihat dari thumb. Dipin oleh style resolution test Task 4 di kedua tema.
- Aksi AppBar hilang atau dobel setelah judul tab dikosongkan dan ikon chat Mang AI ditambah: setiap aksi existing tepat satu kali. Dipin oleh inventaris aksi Task 5 dan hitung kemunculan ikon pada langkah Task 6.

## File Structure

- Fondasi tema: `lib/theme/app_theme.dart` (token `Ind`/`AppColors`, `AppTheme`), `lib/theme/dribbble_tokens.dart` (mirror token), `lib/theme/tokens.dart` (radius/elevasi), `lib/theme/glass.dart` (permukaan solid), `lib/theme/app_typography.dart` (hanya bila plan menemukan duplikasi skala).
- Widget fondasi: `lib/widgets/section_card.dart`, `labeled_section_card.dart`, `drib_card.dart`, `nav_tile.dart`, `state_views.dart`, `status_chip.dart`, `bank_track_row.dart`, `wallet_row.dart`, `wallet_art.dart`.
- Kontrol: `lib/widgets/tx_type_selector.dart`, `category_chips.dart`, `primary_button.dart`, `pin_field.dart`, `pin_pad.dart`, `numpad_key.dart`, `tx_numpad.dart`, `skeletons.dart`, `mask_toggle.dart`, `month_picker.dart`.
- Shell dan tab: `lib/screens/shell/main_shell.dart`, `lib/screens/beranda/beranda_screen.dart`, `lib/screens/transaksi/transactions_screen.dart`, `lib/screens/budget/budgets_screen.dart`, `lib/screens/laporan/reports_screen.dart`, `lib/screens/dompet/wallets_screen.dart`, `lib/screens/dompet/wallet_detail_screen.dart`, `lib/widgets/tx_row.dart`, `day_header.dart`, `tx_day_slivers.dart`.
- Auth dan workspace: folder `lib/screens/auth/` (8 file), `lib/screens/workspace/` (5 file).
- Hub: `lib/screens/lainnya/other_screen.dart`, `settings_screen.dart`, `settings_search.dart`, lalu 24 file subhalaman lain di folder yang sama.
- Sheets: `lib/widgets/tx_input_sheet.dart`, `tx_detail_sheet.dart`, `receipt_result_sheet.dart`, `qris_payment_sheet.dart`, `scan_overlay.dart`, `scan_error_sheet.dart`, `input_mode_sheet.dart`, `lib/widgets/entry/` (6 file), `lib/widgets/premium/` (4 file).
- Test: buat `test/ios_chrome_test.dart`, ubah `test/dark_mode_contrast_test.dart`, sesuaikan hanya assertion gaya pada test yang sudah ada bila pecah karena gaya.

---

### Task 1: Fondasi token kedua tema

**Files:**
- Modify: `lib/theme/app_theme.dart:42-69` (kelas `Ind`), `lib/theme/app_theme.dart:5-29` (token chip/destruktif di `AppColors`), `lib/theme/dribbble_tokens.dart:18-133` (nilai mirror), `lib/theme/tokens.dart:16-68` (radius dan elevasi), `lib/screens/budget/budgets_screen.dart` (hanya rename field `Ind.*` mekanis, pemakai `Ind.` di luar tema hanya file ini selain `status_chip.dart` dan `dribbble_tokens.dart` menurut grep recon), `lib/widgets/status_chip.dart` (hanya bila membaca field `Ind` lama)
- Test: Create `test/ios_chrome_test.dart`, Modify `test/dark_mode_contrast_test.dart:63-106`

**Interfaces:**
- Consumes: tidak ada.
- Produces (nama persis untuk semua task berikut): `Ind.groupedL=Color(0xFFF2F2F7)`, `Ind.groupedD=Color(0xFF000000)`, `Ind.surfaceL=Color(0xFFFFFFFF)`, `Ind.surfaceD=Color(0xFF1C1C1E)`, `Ind.labelL=Color(0xFF1C1C1E)`, `Ind.labelD=Color(0xFFF2F2F7)`, `Ind.secondaryL=Color(0xFF636366)`, `Ind.secondaryD=Color(0xFF98989D)`, `Ind.separatorL=Color(0xFFC6C6C8)`, `Ind.separatorD=Color(0xFF38383A)`, `Ind.primaryL=Color(0xFF0E4B44)`, `Ind.primaryD=Color(0xFF5FCBB0)`, `Ind.fillL=Color(0x1F767680)`, `Ind.fillD=Color(0xFF2C2C2E)`, `Ind.onPrimaryD=Color(0xFF000000)`. Field `green`/`red`/`orange` grafik dipertahankan nama dan nilainya. `AppColors.destructiveTextL=Color(0xFFB23A2E)`, `AppColors.destructiveTextD=Color(0xFFE88A79)`, `AppColors.chipWarnBgDark=Color(0x29E88A79)`. `SsrRadius.card=16`, `hero=20`, `input=10`, `tile=10`, `button=14`, `chip=8`, `pill=999`. `DribTokens.cardRadius=16`, semua nama field DribTokens tetap.

- [ ] **Step 1: Buat branch kerja**

```bash
git status --porcelain
git branch --show-current
```
Hasil yang diharapkan: branch aktif `feat/ios-hybrid` di worktree `../SSR-SPACE-ios-hybrid` (dibuat controller saat setup SDD, jangan buat branch kedua). Working tree hanya boleh kotor pada dua file docs untracked milik plan ini (`docs/superpowers/specs/2026-12-15-ios-hybrid-design.md` dan `docs/superpowers/plans/2026-12-15-ios-hybrid.md`). Bila branch masih `main`, jalankan `git checkout -b feat/ios-hybrid` tepat sekali. Bila ada kekotoran lain, berhenti dan lapor, jangan menimpa perubahan pengguna.

- [ ] **Step 2: Write the failing test**

Isi awal `test/ios_chrome_test.dart` hanya assertion token dan kontras kunci berikut (helper luminance mengikuti pola `test/dark_mode_contrast_test.dart:16-35`):

```dart
test('token Ind kedua tema persis spec', () {
  expect(Ind.groupedL, const Color(0xFFF2F2F7));
  expect(Ind.groupedD, const Color(0xFF000000));
  expect(Ind.surfaceL, const Color(0xFFFFFFFF));
  expect(Ind.surfaceD, const Color(0xFF1C1C1E));
  expect(Ind.labelL, const Color(0xFF1C1C1E));
  expect(Ind.labelD, const Color(0xFFF2F2F7));
  expect(Ind.secondaryL, const Color(0xFF636366));
  expect(Ind.secondaryD, const Color(0xFF98989D));
  expect(Ind.separatorL, const Color(0xFFC6C6C8));
  expect(Ind.separatorD, const Color(0xFF38383A));
  expect(Ind.primaryL, const Color(0xFF0E4B44));
  expect(Ind.primaryD, const Color(0xFF5FCBB0));
  expect(AppColors.destructiveTextL, const Color(0xFFB23A2E));
  expect(AppColors.destructiveTextD, const Color(0xFFE88A79));
  expect(AppColors.chipWarnBgDark, const Color(0x29E88A79));
});
```

Tambahkan test kontras yang menghitung blend tint chip gelap di atas `Ind.surfaceD` secara manual dan menegaskan pasangan teks berikut minimal 4.5: labelL di surfaceL, secondaryL di groupedL, labelD di surfaceD, secondaryD di groupedD, primaryD di groupedD, destructiveTextD di surfaceD, destructiveTextD di atas tint hasil blend.

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart`
Expected: FAIL compile dengan pesan field `groupedL`/`primaryL` tidak terdefinisi. Di Termux tanpa flutter, catat langkah tertunda CI dan lanjut hanya setelah Step 2 jelas mereferensikan nama baru.

- [ ] **Step 4: Implement token**

Di `Ind`, ganti field dan nilai mengikuti mapping spec bagian 5 (rename: `scaffoldL->groupedL`, `scaffoldD->groupedD`, `card2L->surfaceL`, `ink->labelL`, `inkD->labelD`, `lineL->separatorL`, `lineD->separatorD`, `blue->primaryL`, `blueD->primaryD`; `surfaceD`/`secondaryL`/`secondaryD` nama tetap, nilai baru). Tambahkan `fillL`, `fillD`, `onPrimaryD`. Di `AppColors` tambahkan tiga token destruktif/chip di atas, jangan ubah token chip terang existing. Di `DribTokens` samakan nilai mirrornya dengan token baru (`bg=groupedL`, `bgOf` gelap = `groupedD`, `cardOf` gelap = `surfaceD`, `navy=labelL`, `textSecondary=secondaryL`, `border=separatorL`, `cardRadius=16`), nama helper `*Of` tetap. Nilai gradient existing di `DribTokens` (`balanceGradient`, `oceanDeep`, `midnightBlue`, `steelBlue`) tidak berubah. Di `tokens.dart` samakan `GlassRadius.lg=16` untuk kartu grup dan pertahankan skala spacing existing. Perbaiki semua pemakai field lama hasil grep `Ind\\.` (app_theme, dribbble_tokens, budgets_screen, status_chip) dalam commit ini supaya tree selalu compile. `Ind.heroShadow` dipertahankan untuk hero melayang.

- [ ] **Step 5: Update test kontras existing**

Di `test/dark_mode_contrast_test.dart`, ganti ekspektasi persis ke token baru: kartu gelap sekarang `Color(0xFF1C1C1E)`, `Ind.inkD->Ind.labelD`, `Ind.blueD->Ind.primaryD`, `Ind.lineD->Ind.separatorD`, `Ind.scaffoldD->Ind.groupedD`. Helper `*Of` tetap diharapkan mengembalikan token DribTokens/Ind yang sama seperti sebelumnya secara peran.

- [ ] **Step 6: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart test/dark_mode_contrast_test.dart`
Expected: PASS. Lokal Termux: `dart format lib/theme/app_theme.dart lib/theme/dribbble_tokens.dart lib/theme/tokens.dart test/ios_chrome_test.dart test/dark_mode_contrast_test.dart` dan grep `Ind\\.(scaffoldL|scaffoldD|ink|inkD|lineL|lineD|blue|blueD)\\b` tidak ada hasil di `lib/`.

- [ ] **Step 7: Commit**

```bash
git add lib/theme/app_theme.dart lib/theme/dribbble_tokens.dart lib/theme/tokens.dart lib/screens/budget/budgets_screen.dart lib/widgets/status_chip.dart test/ios_chrome_test.dart test/dark_mode_contrast_test.dart
git commit -m "design: fondasi token iOS hibrida kedua tema"
```

### Task 2: Tema komponen global AppTheme

**Files:**
- Modify: `lib/theme/app_theme.dart:107-455` (`AppTheme.light()` dan `dark()`)
- Test: `test/ios_chrome_test.dart` (tambah group theme)

**Interfaces:**
- Consumes: semua token Task 1.
- Produces: `AppTheme.light()` dan `dark()` dengan komponen bagian 7 spec. Tidak ada API baru.

- [ ] **Step 1: Write the failing test**

Tambahkan test yang membangun kedua tema dan menegaskan: `scaffoldBackgroundColor` sama dengan grouped token, `colorScheme.surface` sama dengan surface token, `inputDecorationTheme.fillColor` sama dengan fill token, `dividerTheme.thickness == 0.5`, `bottomSheetTheme.shape` adalah RoundedRectangleBorder vertikal radius 20 dan `showDragHandle == true`, switch terpilih resolve ke primary token. Nilai persis dari Global Constraints.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart`
Expected: FAIL pada assertion fill thickness dan sheet sebelum tema diubah.

- [ ] **Step 3: Implement komponen tema simetris**

Terapkan spec bagian 6 dan 7: text theme diperbarui persis tabel spec (displaySmall 32/w700, titleLarge 22/w600, titleMedium 17/w600, definisikan titleSmall 15/w600, bodyLarge 16 height 1.45, bodyMedium 14 height 1.4, bodySmall 13 warna secondary per tema, labelLarge 14/w600). AppBar ditambah `shape` hairline bawah separator. Input memakai fill token, radius `SsrRadius.input`, border fokus primer 1.6 existing dipertahankan warnanya ke primary token. Switch: track terpilih primary, thumb terpilih putih, `trackOutlineColor` transparan semua state, track tidak terpilih fill sekunder alpha (resolve via WidgetStateProperty, nilai alpha mengikuti fill token per tema supaya tidak ada hex baru di luar token). Slider thumb/track aktif primary. BottomSheet surface + radius atas 20 + drag handle. DialogTheme radius 14 background surface. SnackBar radius 14, terang bg labelL teks putih, gelap bg labelD teks groupedD. Divider thickness 0.5 warna separator. ListTile minTileHeight 44. ColorScheme error memakai destructiveText per tema. SearchBar/DropdownMenu theme: pertama verifikasi nama field API Flutter 3.47.8 lewat dokumentasi resmi Flutter (context7 atau docs) pada langkah ini dan catat nama field yang terbukti di pesan commit; hanya tulis field yang terbukti ada, bila tidak terbukti lewati field itu dan catat di handoff sebagai batas, jangan menebak API. Durasi dan kurva `SsrMotion` tidak diubah pada task ini.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart test/dark_mode_contrast_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_theme.dart test/ios_chrome_test.dart
git commit -m "design: tema komponen AppTheme gaya iOS kedua mode"
```

### Task 3: Widget kartu, baris fondasi, header, dan state

**Files:**
- Modify: `lib/widgets/section_card.dart`, `lib/widgets/labeled_section_card.dart`, `lib/widgets/drib_card.dart`, `lib/theme/glass.dart`, `lib/widgets/nav_tile.dart`, `lib/widgets/status_chip.dart`, `lib/widgets/state_views.dart`, `lib/widgets/bank_track_row.dart`, `lib/widgets/wallet_row.dart`, `lib/widgets/wallet_art.dart`
- Test: `test/ios_chrome_test.dart` (widget group)

**Interfaces:**
- Consumes: token Task 1, tema Task 2.
- Produces: `sectionCardDecoration(BuildContext context, {Color? color, Color? borderColor})` tanda tangan tetap, hasil datar radius 16 tanpa shadow. `SsrLargeTitleBar({required String title, Widget? trailing})` di `section_card.dart`. `SsrBackButton({VoidCallback? onPressed, String? tooltip})` di `nav_tile.dart`, default aksi `Navigator.maybePop`. `LabeledSectionCard` dan `GlassLabeledCard` konstruktor tetap persis, label pindah ke luar kartu. Mekanisme separator yang dipilih pada Step 1 dicatat di Interfaces commit ini dan dipakai Task 7 sampai 12.

- [ ] **Step 1: Inventaris call site label seksi**

Run: `grep -rn "LabeledSectionCard(\|GlassLabeledCard(" lib/screens lib/widgets`
Klasifikasikan tiap children: (a) banyak baris sejenis, (b) konten tunggal, (c) campuran teks/spacer/baris. Pilih mekanisme separator satu saja untuk semua pemakai berdasarkan klasifikasi: interleave otomatis di dalam kedua widget seksi hanya di antara anak yang bukan `SizedBox`, atau wrapper baris eksplisit di call site bila klasifikasi menunjukkan interleave merusak. Tulis pilihan dan alasan satu baris di badan pesan commit task ini.

- [ ] **Step 2: Write the failing test**

Tambahkan widget test: (1) `LabeledSectionCard` label render di atas batas atas kartu (posisi y teks label lebih kecil dari posisi y container kartu) pada tema terang; (2) `NavTile` pada viewport 360x640 dengan textScaler 1.3 tidak melempar exception dan style judulnya fontSize 16; (3) `SsrBackButton` menampilkan ikon chevron kiri sebelum widgetnya ada akan gagal compile (red yang sah untuk nama baru); (4) dekorasi `sectionCardDecoration` terang memiliki `boxShadow` null/kosong dan warna surface token.

- [ ] **Step 3: Implement kartu grup**

`sectionCardDecoration` menjadi datar: warna `color ?? scheme.surface`, radius `SsrRadius.card`, border hanya bila `borderColor` diberikan, shadow dihapus. `DribCard` memakai dekorasi yang sama lewat `cardOf` dan padding default existing tetap. `GlassCard`/`GlassPanel`/`GlassChip`/`glassSliverDecoration` diganti permukaan solid `DribTokens.cardOf(context)` plus border separator, parameter `blur`/`opacity`/`borderOpacity` dipertahankan di API dan diabaikan (sudah menjadi pola existing di file ini), gradient putih dan shadow kartu dihapus.

- [ ] **Step 4: Implement label di luar kartu**

Di `LabeledSectionCard` dan `GlassLabeledCard`, susunan menjadi Column: header (ikon opsional 14 primer + teks label gaya bodySmall 13 sekunder dengan ellipsis 1 baris), SizedBox 8, kartu grup berisi children dengan separator sesuai pilihan Step 1 (indent 16, thickness 0.5, warna separator per tema, tidak ada separator sesudah anak terakhir). Margin luar widget tetap menghormati parameter `margin` existing.

- [ ] **Step 5: Implement NavTile, status chip, baris , dan state**

`NavTile`: judul 16/w400 warna `inkOf`, subjudul 13/w400 warna `secondaryOf`, leading tile 32x32 radius 8 dengan bg primer alpha (terang 0.12 dari `primaryL`, gelap 0.18 dari `primaryD`, resolve via brightness context) dan glyph 18 warna `primaryOf`, chevron existing ukuran 14 warna sekunder. `StatusChip` danger gelap memakai `AppColors.chipWarnBgDark` dengan teks `destructiveTextD`; terang tidak berubah. `state_views`: EmptyView wadah ikon menjadi lingkaran fill token dengan glyph sekunder, judul titleMedium, subjudul bodySmall, aksi tombol existing; LoadingView dan ErrorView hanya mengikuti token tema. `WalletRow`: radius tile monogram menjadi 10, warna brand tidak berubah, chevron hanya bila row memang push detail (pertahankan kondisi existing, jangan menambah navigasi baru). `WalletArt`: hanya samakan radius wadah ke token tile bila call site menunjukkan kartu, warna brand tetap. `BankTrackRow`: chrome baris mengikuti input/switch tema, fungsi dropdown/kategori/switch tidak berubah sama sekali.

- [ ] **Step 6: Implement SsrLargeTitleBar dan SsrBackButton**

`SsrLargeTitleBar` di `section_card.dart`: Padding(20, 16, 20, 8) berisi Row dengan Expanded Text title gaya 32/w700 letterSpacing -0.4 warna label dari textTheme yang ditimpa di widget, trailing opsional 44. `SsrBackButton` di `nav_tile.dart`: IconButton 44 dengan ikon chevron kiri Material (bukan CupertinoIcons) warna `primaryOf`, tooltip dari parameter atau null, onPressed default maybePop.

- [ ] **Step 7: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart test/dark_mode_contrast_test.dart`
Expected: PASS, termasuk NavTile 360 scale 1.3 tanpa exception. Lokal: `dart format` semua file task.

- [ ] **Step 8: Commit**

```bash
git add lib/widgets/section_card.dart lib/widgets/labeled_section_card.dart lib/widgets/drib_card.dart lib/theme/glass.dart lib/widgets/nav_tile.dart lib/widgets/status_chip.dart lib/widgets/state_views.dart lib/widgets/bank_track_row.dart lib/widgets/wallet_row.dart lib/widgets/wallet_art.dart test/ios_chrome_test.dart
git commit -m "design: kartu grup datar, NavTile, header, dan state gaya iOS"
```

### Task 4: Kontrol segmented, PIN, dan pad

**Files:**
- Modify: `lib/widgets/tx_type_selector.dart`, `lib/widgets/category_chips.dart`, `lib/widgets/pin_field.dart`, `lib/widgets/pin_pad.dart`, `lib/widgets/numpad_key.dart`, `lib/widgets/tx_numpad.dart`, `lib/widgets/skeletons.dart`, `lib/widgets/mask_toggle.dart`, `lib/widgets/month_picker.dart`, audit saja `lib/widgets/primary_button.dart`
- Test: `test/ios_chrome_test.dart` (segmented group), test existing `category_chips_test.dart` dan test pin yang ditemukan dengan `ls test/*pin*`

**Interfaces:**
- Consumes: token Task 1, tema Task 2.
- Produces: `ssrSegmentedStyle(BuildContext)` tanda tangan tetap dengan perilaku iOS. Segmented terpilih terang: bg `Ind.surfaceL`, teks `Ind.labelL` w600. Segmented terpilih gelap: bg `Color(0xFF48484A)` (konstan lokal bernama di file ini, satu-satunya hex segmented gelap yang diizinkan), teks `Ind.labelD` w600. Kontainer: bg style segmented `Ind.fillL`/`Ind.fillD` resolve via brightness, segmen tidak terpilih transparan, border antar segmen transparan. `TxTypeSelector({required String value, required ValueChanged<String> onChanged})` tidak berubah.

- [ ] **Step 1: Write the failing test**

Widget test memompa `TxTypeSelector` pada tema terang dan gelap, mengambil `SegmentedButton` dan resolve ButtonStyle-nya untuk state selected dan unselected. Assert: selected bg terang sama dengan `Ind.surfaceL` (jelas bukan primary), selected bg gelap sama dengan konstan thumb di atas, unselected bg transparan, teks selected gelap lolos kontras minimal 4.5 terhadap thumb gelap yang dihitung helper test Task 1.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart`
Expected: FAIL karena selected hari ini terisi primary (`tx_type_selector.dart:12-17`).

- [ ] **Step 3: Implement ssrSegmentedStyle**

Tulis ulang resolve di `ssrSegmentedStyle`: brightness dari `Theme.of(context).brightness`, background selected thumb token per tema, unselected transparan, foreground selected label token, unselected `bodySmall` color, side transparan semua state, textStyle existing 13/w600. Bila widget test Step 1 menunjukkan artefak border sambungan SegmentedButton yang tidak bisa diperbaiki lewat style ini setelah satu kali percobaan perbaikan style, terapkan fallback spec: widget kustom di file yang sama dengan API publik `TxTypeSelector` persis sama dan `ssrSegmentedStyle` dipertahankan sebagai adapter yang mengembalikan style thumb untuk call site lain, animasi 150ms. Catat percobaan dan keputusan di pesan commit.

- [ ] **Step 4: Implement chrome kontrol lain**

`CategoryChips`: tidak terpilih fill `Ind.fillL/fillD` teks label, terpilih primary solid teks onPrimary, radius pill dipertahankan. `PinField`: border empty memakai separator penuh dari tema berjalan (bukan alpha), filled primer alpha rendah, error destruktif token, ukuran kotak existing tetap. `PinPad`/`TxNumpad`/`NumpadKey`: key fill token fill, radius 12, tanpa shadow/elevation, teks 17. Logika input PIN dan numpad tidak disentuh (diff pada file logika ini hanya boleh berisi warna/radius/padding). `skeletons`: warna mengikuti fill/surface dari scheme. `mask_toggle`: target 44 dengan tooltip existing. `month_picker`: chrome mengikuti input/dialog tema. `primary_button`: hapus hanya override shadow/elevation lokal bila bertabrakan dengan tema Task 2, API dan state loading tetap.

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart test/category_chips_test.dart` dan test pin yang ada (`ls test/*pin*`).
Expected: PASS. Grep lokal: tidak ada perubahan pada fungsi `pinKeyInput` (diff file logikanya kosong di luar konstanta gaya).

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/tx_type_selector.dart lib/widgets/category_chips.dart lib/widgets/pin_field.dart lib/widgets/pin_pad.dart lib/widgets/numpad_key.dart lib/widgets/tx_numpad.dart lib/widgets/skeletons.dart lib/widgets/mask_toggle.dart lib/widgets/month_picker.dart lib/widgets/primary_button.dart test/ios_chrome_test.dart
git commit -m "design: segmented iOS, PIN pad, dan kontrol gaya grup"
```

### Task 5: Shell tab bar datar dan tombol + flat

**Files:**
- Modify: `lib/screens/shell/main_shell.dart:309-330` (sheet aksi), `lib/screens/shell/main_shell.dart:419-512` (pill Mang AI, FAB, shell body), `lib/screens/shell/main_shell.dart:713-812` (`_DockedNav`, `_NavBtn`), `lib/screens/beranda/beranda_screen.dart:219-230` (tambah callback)
- Test: `test/ios_chrome_test.dart` hanya assertion grep tidak dibuat sebagai test; verifikasi visual ditunda Task 14

**Interfaces:**
- Consumes: token Task 1, chrome sheet Task 2.
- Produces: `BerandaScreen({..., this.onMangAi})` dengan field baru `final VoidCallback? onMangAi;` opsional (pola callback existing di `beranda_screen.dart:220-230`). Shell tetap memiliki satu-satunya pemanggil `_openMangAi`.

- [ ] **Step 1: Inventaris aksi AppBar tab akar**

Run: `grep -n "AppBar(" lib/screens/beranda/beranda_screen.dart lib/screens/transaksi/transactions_screen.dart lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart`
Baca tiap blok AppBar dan tabelkan di pesan commit: aksi existing per tab (ikon, callback, tooltip). Tabel ini menjadi acceptance Step 3 dan Task 6: tidak ada aksi hilang dan tidak ada aksi dobel.

- [ ] **Step 2: Implement tab bar datar**

Hapus `BottomAppBar` notch (`CircularNotchedRectangle`) dari `_DockedNav`, ganti kontainer: bg `Ind.surfaceL/D` dengan alpha 0.94 di atas scaffold grouped (resolve warna dari brightness), border atas separator 0.5, tinggi isi 49 ditambah padding bawah safe area existing dari Scaffold, 4 `_NavBtn` dengan ikon 24 dan label 10 (terpilih w600 primer token, tidak terpilih w500 sekunder token), tanpa pill indikator. `_tabLoaded/_tabDirty/_reloadTab/_reloadAll` dan semua lifecycle tidak berubah sebaris pun di luar builder tab bar, pill, FAB, dan sheet.

- [ ] **Step 3: Implement tombol + dan hapus pill**

Hapus FAB `centerDocked` bergradient dan pill Mang AI melayang. Tambahkan tombol lingkaran flat diameter 48 warna primary token glyph tambah putih (terang) / onPrimaryD (gelap), posisi melayang 12 di atas tab bar di tengah memakai Stack yang sudah ada di `build` shell, `InkWell` pada `_openQuickActions`, tooltip dari `tr('qa_sheet_title')`, satu shadow melayang token hero. `_QaSheet` hanya diselaraskan chrome sheet-nya (radius atas mengikuti tema 20, grabber existing dipertahankan), item dan animasi stagger existing tidak berubah. Strip offline `_OfflineBar` hanya diselaraskan warnanya ke token destruktif alpha rendah, teks dan tombol muat ulang existing tidak berubah.

- [ ] **Step 4: Wire callback Mang AI dari Beranda**

Tambahkan field opsional `onMangAi` ke `BerandaScreen`, teruskan `_openMangAi` dari `MainShell` pada konstruksi Beranda. Task 6 yang memasang tombolnya; task ini berhenti pada interface dan pemanggilan shell.

- [ ] **Step 5: Verify**

Run: `grep -n "CircularNotchedRectangle\\|centerDocked\\|_openMangAi" lib/screens/shell/main_shell.dart`
Expected: notch dan centerDocked nol hasil, `_openMangAi` masih ada dan kini juga diteruskan ke Beranda. `dart format lib/screens/shell/main_shell.dart lib/screens/beranda/beranda_screen.dart`.

- [ ] **Step 6: Commit**

```bash
git add lib/screens/shell/main_shell.dart lib/screens/beranda/beranda_screen.dart
git commit -m "design: tab bar datar iOS, tombol tambah flat, pill Mang AI pindah"
```

### Task 6: Beranda pilot screen

**Files:**
- Modify: `lib/screens/beranda/beranda_screen.dart` (AppBar sekitar baris 1510, `_body`/`AnimatedSwitcher` sekitar 1550, hero gradient sekitar 1985-2013, kartu dashboard dan quick action internal)
- Test: test existing yang menyentuh Beranda/dashboard sesuai hasil `ls test/*beranda* test/*dashboard* test/*home*`

**Interfaces:**
- Consumes: `SsrLargeTitleBar` (Task 3), `onMangAi` (Task 5), segmented style (Task 4), dekorasi kartu grup (Task 3).
- Produces: pola header tab akar final untuk Task 7: AppBar kompak tanpa teks judul berisi aksi hasil inventaris Task 5 persis satu kali, ikon chat Mang AI tambahan memanggil `widget.onMangAi` bila tidak null.

- [ ] **Step 1: Write the failing check**

Catat daftar aksi AppBar Beranda hasil Task 5 (avatar profil ke `onProfil`, mask, gear settings, dan ikon chat baru). Buat catatan perubahan: teks judul AppBar dihapus, semua callback di tabel tetap terhubung ke aksi yang sama persis sesudah perubahan.

- [ ] **Step 2: Implement header**

AppBar kompak Beranda: `title` dikosongkan, actions berisi avatar profil existing, mask toggle existing, ikon chat baru (glyph chat Coolicons existing `AppIcons`, tooltip dari string Mang AI existing bila kunci ada, bila tidak ada kunci baru dilarang: pakai semantics label dari kunci existing yang bermakna sama atau tanpa ikon bila tidak ada kunci terbukti, dan catat pilihan itu di commit), gear settings existing. Urutan kiri ke kanan mengikuti inventaris. Di branch konten `_body()` tambahkan `SsrLargeTitleBar(title: tr('nav_beranda'))` sebagai item pertama scroll konten. Branch loading dan error tidak diubah strukturnya dan tidak membawa Large Title.

- [ ] **Step 3: Implement hero dan kartu Beranda**

Hero: pertahankan `_heroGradient(cardTheme)`, struktur dalam, chip SURPLUS, hairline Masuk/Keluar, dan nominal; selaraskan radius ke `SsrRadius.hero` (20) dan teks di atas gradient ke token onGradient existing (`DribTokens.onNavy`). Pill periode dan segmented dalam Beranda memakai `ssrSegmentedStyle` bila call site-nya memakai fungsi itu, bila memakai style lokal Beranda sendiri, ganti style lokalnya ke fungsi yang sama tanpa mengubah nilai periode dan state `homePeriod`. Menu pintasan 4 ikon dan grid deep-link menjadi tile permukaan grup radius 16 tanpa shadow. Kartu dashboard (budget, allowance, net worth ringkas, utang ringkas, streak/health, recurring, save30) memakai dekorasi kartu grup Task 3, warna peran ring/bar existing dipertahankan. Quick action bar melayang Beranda diintegrasikan menjadi baris grup statis di dalam konten (hapus lapisan melayang keduanya, tombol + shell adalah satu-satunya melayang). Urutan kartu dari prefs dashboard, mode Susun, callback `onCatat/onBudget/onLaporan/onProfil`, dan semua reload tidak berubah.

- [ ] **Step 4: Verify**

Run: `grep -n "nav_beranda\\|onMangAi\\|SsrLargeTitleBar" lib/screens/beranda/beranda_screen.dart` dan test Beranda/dashboard/home yang ada.
Expected: `nav_beranda` muncul sebagai teks Large Title dan tidak lagi sebagai teks AppBar, ikon chat tepat satu kemunculan, test existing hijau. `dart format lib/screens/beranda/beranda_screen.dart`.

- [ ] **Step 5: Commit**

```bash
git add lib/screens/beranda/beranda_screen.dart
git commit -m "design: Beranda pilot Large Title, hero gradient, kartu grup"
```

### Task 7: Tab Transaksi, Budget, Laporan, dan Dompet

**Files:**
- Modify: `lib/widgets/tx_row.dart`, `lib/widgets/day_header.dart`, `lib/widgets/tx_day_slivers.dart`, `lib/screens/transaksi/transactions_screen.dart`, `lib/screens/budget/budgets_screen.dart`, `lib/screens/laporan/reports_screen.dart`, `lib/screens/dompet/wallets_screen.dart`, `lib/screens/dompet/wallet_detail_screen.dart`
- Test: test budget/dashboard/laporan yang ada sesuai `ls test/*budget* test/*dashboard* test/*report* test/*wallet*`

**Interfaces:**
- Consumes: `SsrLargeTitleBar`, `sectionCardDecoration` datar, `ssrSegmentedStyle`, token palet Task 1 (termasuk migrasi `emeraldBright` pada budgets).
- Produces: `TxRow` konstruktor tetap, internal menjadi baris datar tanpa kartu per baris. `DayHeader` menjadi header seksi di luar kartu. Konsumen berikutnya (Task 8 sampai 12) memakai pola yang sama untuk daftar mereka.

- [ ] **Step 1: Write the failing check**

Untuk tiap tab: catat teks judul AppBar existing (untuk dikosongkan pada tab akar di Step 3, dipertahankan pada detail dompet) dan daftar aksi AppBar dari inventaris Task 5. Untuk TxRow: catat semua pemanggil (`grep -rn "TxRow(" lib/screens lib/widgets`) dan latar di belakangnya, daftar ini menentukan pembungkus grup pada Step 2.

- [ ] **Step 2: Implement TxRow datar dan grup harian**

`TxRow` internal: hapus pembungkus kartu per baris, pertahankan badge, judul, subjudul waktu/kode, nominal tabular berwarnaperan, chip status, dan handler ketuk existing. `DayHeader` menjadi header luar kartu gaya footnote sekunder. `tx_day_slivers.dart`: dekorasi sliver memakai `sectionCardDecoration` baru, dan daftar baris dalam satu hari dibungkus satu kartu grup per segmen hari dengan separator inset antar TxRow sesuai mekanisme Task 3. Jalur virtualisasi (CustomScrollView mode baca) dan jalur eager tidak berubah strukturnya.

- [ ] **Step 3: Implement header 4 tab**

Transaksi, Budget, Laporan: AppBar kompak tanpa teks judul dengan semua aksi existing tetap, `SsrLargeTitleBar` sebagai item pertama scroll konten dengan teks judul tab existing. Detail dompet: AppBar kompak tetap berjudul nama dompet existing, tanpa Large Title, tombol back memakai `SsrBackButton` bila AppBar-nya halaman push (Leadings existing yang berupa back button bawaan diganti, callback back tetap perilaku pop yang sama).

- [ ] **Step 4: Implement chrome per layar**

Transaksi: search bar memakai tema search Task 2 (fill radius 10), chips filter memakai CategoryChips Task 4, strip Masuk/Keluar/Surplus menjadi kartu grup, daftar mode baca dibungkus grup harian Step 2. Budget: kartu budget memakai dekorasi grup, warna ring/bars mempertahankan peran existing, kartu tabungan mempertahankan gold, dialog hapus memakai tema dialog dan token destruktif Task 1. Ganti pemakaian `AppColors.emeraldBright` di budgets ke `Ind.primaryD`/`Ind.primaryL` sesuai pasangan terang/gelap existing di call site tersebut. Laporan: kartu ringkasan dan rekap memakai grup, warna grafik fl_chart diganti ke token peran Task 1 per tema (grid separator alpha, teks sumbu sekunder), segmented periode memakai style Task 4, reorder section dan export tidak berubah. Dompet: daftar dompet dibungkus satu kartu grup berisi WalletRow dengan separator, total aset menjadi seksi berlabel Task 3, strip tabungan mempertahankan gold. Detail dompet: ringkasan grup dan transaksi grup harian yang sama dengan Transaksi.

- [ ] **Step 5: Verify**

Run: `grep -rn "TxRow(" lib/screens lib/widgets` untuk memastikan tiap pemanggil TxRow kini berada di dalam kartu grup atau di atas grouped bg yang disediakan pemanggilnya, dan test terkait di atas.
Expected: tidak ada TxRow yatim di atas permukaan putih polos tanpa kartu, test hijau. `dart format` semua file task.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/tx_row.dart lib/widgets/day_header.dart lib/widgets/tx_day_slivers.dart lib/screens/transaksi/transactions_screen.dart lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart lib/screens/dompet/wallets_screen.dart lib/screens/dompet/wallet_detail_screen.dart
git commit -m "design: tab utama grup harian dan kartu datar"
```

### Task 8: Layar auth

**Files:**
- Modify: `lib/screens/auth/auth_screen.dart`, `feature_intro_screen.dart`, `intro_consent_screen.dart`, `lock_screen.dart`, `onboarding_screen.dart`, `set_password_screen.dart`, `splash_screen.dart`, `theme_step_screen.dart`
- Test: test auth/pin/link yang ada sesuai `ls test/*auth* test/*pin* test/*password*` dan widget test pin Task 4

**Interfaces:**
- Consumes: input/tombol tema Task 2, `PinField`/`PinPad` Task 4, `SsrBackButton` Task 3.
- Produces: tidak ada API baru. Pola form grup auth dipakai ulang Task 9 dan 10.

- [ ] **Step 1: Inventory AppBar dan error text**

Run: `grep -rn "AppBar(\|errorText\|successText" lib/screens/auth`
Catat halaman push ber-AppBar (untuk leading `SsrBackButton`) dan semua pemakaian token teks yang dipensiunkan Task 12 (di sini terutama `set_password_screen.dart`), pemetaan per tema mengikuti spec bagian 5 butir 6.

- [ ] **Step 2: Implement per layar**

Splash: chrome mengikuti token grup, wordmark dan aset existing tidak berubah. Intro consent, feature intro, onboarding: judul besar rata kiri (gaya Large Title lokal layar ini, bukan widget tab), poin sebagai baris grup atau daftar polos, tombol primer penuh existing. Auth: field memakai tema input, tombol primer tema, pilihan workspace sebagai baris grup chevron. Lock: judul headline tema, PinField dan PinPad Task 4, tanpa tombol buka (auto-verify existing tetap). Theme step: pilihan tema menjadi kartu grup yang dapat diketuk dengan keadaan terpilih memakai border primer dan indikator existing yang setara, tanpa segmented. Set password: form grup yang sama dengan auth dan token errornya dimigrasi ke token destruktif Task 1.

- [ ] **Step 3: Verify**

Run: test auth/pin yang ada dan `grep -rn "errorText\|successText" lib/screens/auth` (nol hasil).
Expected: hijau dan nol token pensiun di folder auth. `dart format lib/screens/auth/*.dart`.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/auth test/ios_chrome_test.dart
git commit -m "design: auth, lock, dan onboarding gaya grup iOS"
```

### Task 9: Layar workspace

**Files:**
- Modify: `lib/screens/workspace/family_screen.dart`, `invite_screen.dart`, `org_switcher_screen.dart`, `space_activity_screen.dart`, `workspace_detail_screen.dart`
- Test: test workspace/family/invite yang ada sesuai `ls test/*workspace* test/*family* test/*invite* test/*space*`

**Interfaces:**
- Consumes: kartu grup dan NavTile Task 3, dialog tema Task 2, token destruktif Task 1.
- Produces: tidak ada API baru.

- [ ] **Step 1: Implement chrome grup**

AppBar kompak berjudul existing dengan `SsrBackButton` untuk halaman push. Daftar anggota, aktivitas, dan pilihan workspace menjadi baris dalam kartu grup dengan separator mekanisme Task 3. Invite memakai input dan tombol tema. Detail workspace: zona bahaya memakai teks destruktif token Task 1 (ganti pemakaian `errorText`/`Colors.red` teks di file ini), dialog hapus dan dialog PIN mengikuti tema dialog, sakelar mode Bendahara mengikuti tema switch global tanpa mengubah gate PIN dan RPC.

- [ ] **Step 2: Audit pengecualian identitas**

Run: `grep -n "purple\|pink" lib/screens/workspace/org_switcher_screen.dart lib/widgets/wallet_row.dart`
Pertahankan fill identitas sesuai spec bagian 5 butir 6. Bila avatar org memakai teks di atas tint pastel, catat pasangan aktualnya untuk Task 12 dan jangan mengubahnya di task ini selain lewat token yang sudah ada.

- [ ] **Step 3: Verify**

Run: test terkait di atas. Expected: hijau, tidak ada teks merah sistem `#FF3B30`/`Colors.red` untuk teks destruktif di folder workspace.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/workspace
git commit -m "design: workspace dan keluarga gaya grup iOS"
```

### Task 10: Hub Profil, Pengaturan, dan pencarian pengaturan

**Files:**
- Modify: `lib/screens/lainnya/other_screen.dart`, `lib/screens/lainnya/settings_screen.dart`, `lib/screens/lainnya/settings_search.dart`
- Test: test settings/search/hub yang ada sesuai `ls test/*setting* test/*search* test/*other*`

**Interfaces:**
- Consumes: `LabeledSectionCard`/`GlassLabeledCard` label luar Task 3 (settings adalah pemakai terbesarnya, 19 kemunculan menurut recon), `NavTile` baru, segmented Task 4, tema switch/slider Task 2.
- Produces: pola hub final. Task 11 hanya meniru pola ini di subhalaman.

- [ ] **Step 1: Implement hub Profil**

Sebelum edit, catat daftar judul seksi existing `other_screen.dart` (untuk perbandingan Step 4). `other_screen.dart` dipertahankan sebagai route Profil dengan semua seksi dan tujuan existing. Chrome seksi dan barisnya sepenuhnya berasal dari widget Task 3, jadi perubahan langsung di file ini dibatasi pada: penghapusan pembungkus kartu lama yang tersisa (bila ada), penyesuaian margin seksi setelah label pindah ke luar, dan AppBar kompak berjudul existing dengan back button Task 3. Tidak ada NavTile yang hilang atau berubah tujuan.

- [ ] **Step 2: Implement Settings**

Terapkan pola yang sama pada semua kartu pengaturan: label seksi di luar kartu, baris switch mengikuti tema global, pemilih segmented memakai Task 4, slider memakai tema Task 2, kartu pratinjau Tema Kartu dipertahankan berfungsi (preview gradient existing, nilainya tidak diubah). Setiap baris pengaturan yang membuka dialog atau layar lain mempertahankan callback dan kunci strings existing persis.

- [ ] **Step 3: Implement pencarian pengaturan**

Search field memakai tema search Task 2, hasil berupa baris grup dengan aksi existing untuk hasil hub dan rute (route names existing tidak diganti), highlight hasil mengikuti warna primer token tema bukan hex lokal baru.

- [ ] **Step 4: Verify**

Run: `grep -rn "LabeledSectionCard(\|GlassLabeledCard(" lib/screens/lainnya/settings_screen.dart lib/screens/lainnya/other_screen.dart` dan test terkait.
Expected: semua seksi settings kini memakai label luar dari Task 3 tanpa ada seksi hilang (bandingkan jumlah seksi sebelum sesudah dari daftar judul di Step 1 task ini yang dicatat executor sebelum edit). `dart format` ketiga file.

- [ ] **Step 5: Commit**

```bash
git add lib/screens/lainnya/other_screen.dart lib/screens/lainnya/settings_screen.dart lib/screens/lainnya/settings_search.dart
git commit -m "design: hub Profil dan Pengaturan label luar kartu"
```

### Task 11: Subhalaman Lainnya (24 file)

**Files:**
- Modify: `lib/screens/lainnya/ai_assistant_settings_screen.dart`, `ai_chat_screen.dart`, `ai_draft_screen.dart`, `ai_scan_settings_screen.dart`, `announcements_screen.dart`, `arcade_screen.dart`, `backup_screen.dart`, `bill_splits_screen.dart`, `billing_screen.dart`, `categories_screen.dart`, `debts_screen.dart`, `goals_screen.dart`, `help_screen.dart`, `import_preview_screen.dart`, `net_worth_screen.dart`, `nfc_cards_screen.dart`, `notif_settings_screen.dart`, `recurring_bills_screen.dart`, `roadmap_screen.dart`, `save30_screen.dart`, `scan_draft_list_screen.dart`, `subscriptions_screen.dart`, `track_wizard_screen.dart`, `update_log_screen.dart`
- Test: suite penuh relevan per file lewat `ls test/*` yang cocok dengan nama layar

**Interfaces:**
- Consumes: semua fondasi Task 1 sampai 4, pola hub Task 10.
- Produces: tidak ada API baru. `BankTrackRow` dan segmented pada file-file ini sudah diubah di Task 3 dan 4, task ini hanya menyelaraskan pemakainya.

- [ ] **Step 1: Inventaris per file sebelum edit**

Run: `grep -rn "AppBar(" lib/screens/lainnya` dan `grep -rn "SegmentedButton" lib/screens/lainnya`.
Untuk tiap file catat: (a) AppBar push yang perlu leading `SsrBackButton`, (b) segmented yang belum memakai `ssrSegmentedStyle`, (c) warna chrome hardcoded `Color(0x` di file itu. Daftar ini menjadi checklist file per file pada task ini.

- [ ] **Step 2: Implement sapuan per file**

Untuk tiap file pada checklist: AppBar kompak berjudul existing + `SsrBackButton` bila push, segmented diganti memakai `ssrSegmentedStyle(context)` tanpa mengubah nilai dan callback, kartu dan baris mengikuti dekorasi Task 3, bubble chat pada `ai_chat_screen` memakai primer solid untuk bubble pengguna dan permukaan grup untuk asisten dengan composer mengikuti tema input (perilaku streaming dan parsers tidak disentuh), `notif_settings_screen` dan `track_wizard_screen` memakai BankTrackRow Task 3 tanpa mengubah resolusi dompet/kategori dan gate-nya. Warna hardcoded chrome pada file diganti token Task 1. Perilaku, strings, grafik data, dan alur tiap layar tidak berubah.

- [ ] **Step 3: Verify**

Run: `grep -rn "Color(0x" lib/screens/lainnya` dan bandingkan dengan catatan Step 1.
Expected: warna tersisa hanya yang masuk allowlist spec (fill identitas, gradient Tema Kartu, warna aksi sheet) dan dicatat executor per kejadiannya. Jalankan test yang cocok dengan layar yang diubah dan catat nama test yang benar-benar dijalankan di pesan commit.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/lainnya
git commit -m "design: subhalaman Lainnya gaya grup iOS"
```

Catatan: bila satu file subhalaman ternyata membutuhkan perubahan di luar chrome (misalnya AppBar action yang hilang saat leading diganti, atau segmented yang callbacknya bergantung pada style), berhenti pada file itu, selesaikan file lain, dan laporkan file tersebut sebagai blocker terpisah. Jangan diam-diam mengubah perilakunya.

### Task 12: Sheets, entry, premium, dan sapuan palet akhir

**Files:**
- Modify: `lib/widgets/tx_input_sheet.dart`, `lib/widgets/tx_detail_sheet.dart`, `lib/widgets/receipt_result_sheet.dart`, `lib/widgets/qris_payment_sheet.dart`, `lib/widgets/scan_overlay.dart`, `lib/widgets/scan_error_sheet.dart`, `lib/widgets/input_mode_sheet.dart`, `lib/widgets/entry/voice_listening_sheet.dart`, `voice_draft_sheet.dart`, `receipt_draft_review.dart`, `ollo_entry_sheet.dart`, `ocr_scan_sheet.dart`, `ocr_camera_screen.dart`, `lib/widgets/premium/premium_section_header.dart`, `premium_card.dart`, `premium_button.dart`, `glass_sheet.dart`
- Test: test tx_input, receipt, scan, qris, pine/premium yang ada sesuai `ls test/*tx_input* test/*receipt* test/*scan* test/*qris* test/*premium*` (nama persis dari hasil ls executor)

**Interfaces:**
- Consumes: tema sheet Task 2, segmented Task 4, kartu grup Task 3, token Task 1.
- Produces: tidak ada API baru. Pada akhir task ini identifier token pensiun wajib nol di `lib/`: `emeraldBright`, `successText`, `errorText`, `blueLight`.

- [ ] **Step 1: Implement chrome sheets**

Semua sheet memakai radius atas 20 dan grabber setara: bila call site memakai `showModalBottomSheet` biasa, tema Task 2 yang bekerja dan tidak ada kode tambahan; bila sheet kustom ber-background transparan, samakan grabber dan radius kontainernya dengan pola `_QaSheet`. `TxInputSheet`: background sheet menjadi grouped, isi dibungkus kartu grup permukaan, baris tanggal/jam/dompet mengikuti pola baris grup dengan nilai sekunder rata kanan, segmented mengikuti Task 4, tombol simpan memakai PrimaryButton tema. DILARANG mengubah: resolver ketik cepat, validasi per field, prefill OCR/voice, fokus numpad, alur simpan. Diff pada fungsi-fungsi itu harus kosong. `OcrCameraScreen` dan area kamera `ScanOverlay` tetap gelap penuh (pengecualian kamera spec). `premium/*` diselaraskan ke dekorasi grup dan tombol tema tanpa mengubah API publik file-file itu.

- [ ] **Step 2: Sapuan palet pensiun**

Run: `grep -rn "emeraldBright\|successText\|errorText\|blueLight" lib/`
Setiap hasil dimigrasi mengikuti spec bagian 5 butir 6: teks sukses ke primer per tema, teks error ke destruktif per tema, `blueLight` ke token fill/surface per tema, `emeraldBright` ke `primaryD`. Untuk pasangan teks identitas ungu/pink/oranye yang aktual dipakai sebagai teks, tambahkan atau gelapkan varian teks yang terbukti dari call site sampai minimal 4.5 di atas bg aktualnya, hitung ulang rasionya dengan helper yang sama seperti test Task 1 dan tulis pasangan (fg, bg, rasio) di pesan commit. Fill identitas tidak diubah.

- [ ] **Step 3: Grep audit akhir kode**

Run:
```bash
grep -rn "BackdropFilter" lib/ || true
grep -rn "Cupertino" lib/ || true
grep -rn "Color(0x" lib/screens lib/widgets | wc -l
grep -rn "BoxShadow" lib/widgets lib/theme lib/screens | head -40
```
Expected: BackdropFilter nol, Cupertino nol, daftar `Color(0x` dan `BoxShadow` tersisa hanya yang masuk allowlist spec bagian 10 dan 14, executor menuliskan daftar allowlist aktualnya di pesan commit (file:baris dan alasan).

- [ ] **Step 4: Verify**

Run: test terkait sheets di atas dan `flutter test` penuh bila flutter tersedia.
Expected: hijau. `dart format` semua file task. Diff `tx_input_sheet.dart` diperiksa manual: tidak ada perubahan pada resolver, validasi, prefill, dan handler simpan.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets
git commit -m "design: chrome sheets dan sapuan palet pensiun"
```

### Task 13: DESIGN.md, versi, changelog, dan catatan proyek

**Files:**
- Modify: `DESIGN.md`, `pubspec.yaml:4`, `lib/utils/app_info.dart:3`, `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`, `docs/superpowers/specs/2026-12-15-ios-hybrid-design.md` (status saja bila perlu), `docs/superpowers/plans/2026-12-15-ios-hybrid.md` (checkbox saja bila executor menandai progres di file)
- Test: `test/changelog_parse_test.dart` dan test parity strings yang ada (cari dengan `ls test/*changelog* test/*string*`)

**Interfaces:**
- Consumes: hasil visual final Task 1 sampai 12.
- Produces: rilis siap push dengan versi `2.85.0+315`.

- [ ] **Step 1: Tulis DESIGN.md baru**

Ganti isi `DESIGN.md` mengikuti spec bagian 13: satu arah aktif iOS Hibrida SSR 2026-12-15 dengan rujukan ke spec, palet kedua tema persis Global Constraints plan ini, tipografi Plus Jakarta Sans dengan skala Large Title sampai Caption, ikon Coolicons, motif grup iOS hairline, MOTION 1, navigasi 4 tab plus Profil route dan tombol + sheet, batas sadar (tanpa blur asli, tanpa SF Pro, ripple Material dipertahankan, Large Title tidak sticky, hero saldo gradient pengecualian). Lapisan arah lama (Paper Ledger, Industrial, Ledger Premium) dipadatkan menjadi riwayat 3 sampai 5 baris atau dihapus seluruhnya mengikuti isi akhir file, tidak ada palet lama yang tersisa sebagai instruksi aktif.

- [ ] **Step 2: Bump versi dan changelog**

Ubah `version: 2.84.0+314` menjadi `version: 2.85.0+315` di `pubspec.yaml` dan `AppInfo.version` menjadi string yang sama. Tambahkan seksi teratas `Yang baru di 2.85.0` di `assets/changelog_id.md` dengan isi user-facing berbahasa Indonesia (tampilan baru ala iOS di kedua tema, tab bar baru, kartu grup, segmented dan switch baru, identitas warna uang tetap), dan sesuaikan baris versi terpasang di file yang sama mengikuti pola entri di atasnya. Jangan mengklaim fitur data baru di changelog.

- [ ] **Step 3: Catat proyek dan verify**

Tambahkan catatan rilis ini di `AGENTS.md` (baris status fitur sesuai pola entri terakhir file itu) dan entri changelog di `AUDIT.md` bagian 7 mengikuti pola entri sebelumnya, pada commit yang sama dengan kode agar aturan docs proyek terpenuhi (docs tidak di-commit sendirian). Run: test changelog dan parity strings yang ada.

- [ ] **Step 4: Commit**

```bash
git add DESIGN.md pubspec.yaml lib/utils/app_info.dart assets/changelog_id.md AGENTS.md AUDIT.md docs/superpowers/specs/2026-12-15-ios-hybrid-design.md docs/superpowers/plans/2026-12-15-ios-hybrid.md
git commit -m "design: DESIGN.md iOS hibrida, versi 2.85.0+315, changelog"
```

### Task 14: Rilis big bang, gate CI, dan APK

**Files:**
- Tidak ada file baru kecuali commit perbaikan bila CI merah (perbaikan memakai file yang sama dari task terkait)

**Interfaces:**
- Consumes: branch `feat/ios-hybrid` lengkap Task 1 sampai 13.
- Produces: APK arm64 `SSR-SPACE-2.85.0-315-arm64.apk` di `/sdcard/Download/SSR-SPACE/` dan daftar QA device untuk owner.

- [ ] **Step 1: Gabung ke main dan push**

```bash
git checkout main
git merge --ff-only feat/ios-hybrid
git push origin main
```
Bila merge bukan fast-forward karena main bergerak selama pengerjaan, berhenti dan selesaikan konflik secara manual per file, jangan memaksa dengan strategi overwrite.

- [ ] **Step 2: Pantau CI sampai vonis**

```bash
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```
Expected: analyze, test, dan build hijau. Bila merah, baca log run, perbaiki pada commit kecil di main dengan pesan `fix: ...` mengikuti pola proyek, push lagi, dan ulangi langkah ini. Versi tetap `2.85.0+315` selama belum ada APK terbit dari CI yang hijau (belum ada rilis yang dibatalkan ke pengguna).

- [ ] **Step 3: Unduh APK berpola dan verifikasi file**

```bash
gh release download ci-apk -p "SSR-SPACE-2.85.0-315-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber
ls -l /sdcard/Download/SSR-SPACE/SSR-SPACE-2.85.0-315-arm64.apk
python3 -c "import zipfile; z=zipfile.ZipFile('/sdcard/Download/SSR-SPACE/SSR-SPACE-2.85.0-315-arm64.apk'); print('zip ok', len(z.namelist()), 'entries'); z.testzip()"
```
Expected: file ada, ukuran terlaporkan ke owner, zip utuh. Jangan unduh rilis tanpa pola `-p`.

- [ ] **Step 4: Handoff QA device**

Sampaikan daftar QA dari spec bagian 14 persis (Beranda light/dark termasuk keempat varian gradient hero, Transaksi, input transaksi, Budget, Laporan, Dompet, Profil dan Settings, lock screen, font scale 1.3, Mang AI dari sheet + dan ikon chat Beranda) dan sebutkan bahwa screenshot terang dan gelap dari owner adalah gate visual terakhir. Sertakan laporan Delivery Gate antislop pada handoff yang sama: satu baris PASS/FAIL per kelompok (kontras terhitung, target sentuh, keadaan kosong/loading/error, dosis shadow/glass/radius, tidak ada kontrol mati, kedua tema terverifikasi) dengan bukti commit dan perintah yang benar-benar dijalankan, bukan klaim. Bila screenshot menunjukkan kesalahan visual, buat commit perbaikan `fix:` dengan bump patch berikutnya sesuai aturan proyek (`2.85.0+316` + entri changelog) dan ulangi Step 2 sampai 3. Jangan mengklaim rombakan terverifikasi visual sebelum screenshot itu diperiksa.
