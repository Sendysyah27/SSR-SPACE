# Premium Input, Icons, Font Picker, and Live Voice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Satu rilis 2.87.0+318 berisi input melayang tanpa background di sheet input, ikon SVG premium garapan untuk ikon utama plus perbaikan semua ikon rusak, pilihan font di Pengaturan, perbaikan akar gagal Asisten Suara, dan caption suara live saat berbicara.

**Architecture:** Dispatcher ikon `SsrIcon` menjadi satu pintu render ikon aplikasi (SVG premium, lalu SVG Coolicons, lalu font Phosphor untuk codepoint tak terpetakan, lalu Material polos). Field sheet input memakai dekorasi melayang bersama berbasis tema input yang ada. Font efektif dibaca dari notifier `appFontFamily` saat tema dibangun dan `MaterialApp` dibangun ulang oleh pendengarnya. Jalur suara memakai partial result yang sudah dikirim native selama ini, dengan gate offline pasif dihapus dan stop menunggu hasil final sesaat sebelum parse.

**Tech Stack:** Flutter 3.47.8 di CI (analyze fatal untuk info), `flutter_svg` existing, `shared_preferences` existing, injeksi native CI untuk channel `ssr_space/voice` di `.github/workflows/apk.yml`, tanpa dep pub baru.

**Spec:** `docs/superpowers/specs/2026-12-15-premium-input-voice-design.md`

## Global Constraints

- Versi rilis `2.87.0+318` identik di `pubspec.yaml` dan `lib/utils/app_info.dart`; changelog mengikuti pola ID+EN+stamp file saat ini; `AGENTS.md`/`AUDIT.md` dicatat lokal dan ikut commit rilis ini, tidak commit docs sendirian.
- Tanpa `BackdropFilter` baru, tanpa dep pub baru, tanpa migration, tanpa perubahan service/data/auth/Supabase di luar perubahan perilaku suara pada Task 5. Chat AI teks tidak disentuh.
- Daftar ikon garapan tertutup: home, transactions, budget, reports, add, scan, voice, chat, settings, eye, eyeOff, search, close, check, trash, lock, calendar, wallet, chevronLeft, chevronRight, arrowDown, arrowUp, docOcr, backspace, camera. Gaya: grid 24, stroke 1.8, linecap/linejoin round, warna `currentColor` semantik agar `ColorFilter.mode` existing bekerja.
- Font persis empat opsi: `system` (default platform), `pjs` (Plus Jakarta Sans, default app), `fraunces`, `anton`; nilai prefs di luar himpunan itu selalu jatuh ke `pjs`. Tidak ada font dari unduhan.
- Input melayang hanya di `TxInputSheet` dan sheet Ollo. Label statis di atas field hanya bila string label pendek existing sudah ada (memakai ulang kunci yang sama); field berhint kalimat panjang hanya garis bawah. Tinggi sentuh field minimum 44.
- Suara: partial interim dan final dibedakan dari flag `final` pada callback `VoiceNative.onResult` existing; grace window stop 800-1500ms dipilih implementer dan dicatat di report; native stop tidak lagi langsung destroy recognizer (destroy pindah ke jalur akhir sesi).
- `flutter` tidak terpasang di Termux: langkah verifikasi lokal tiap task adalah `dart format` parse-check pada file yang disentuh (churn tall-style di luar hunk direvert), grep audit yang disebutkan task, dan aritmetika kontras bila task menyentuh warna teks. Klaim analyze/test hanya dari CI Task 7.

## Review Focus

- Perangkat yang recognizernya tidak mengirim partial sama sekali: sheet suara tetap menampilkan teks final yang benar dan tidak macet di keadaan interim kosong. Dipin oleh state machine Task 5 (caption menampilkan teks terakhir dari partial atau final, mana pun yang datang terakhir) dan QA device Task 7.
- Font Anton dipilih user lalu teks kecil dan nominal menjadi sulit dibaca: pratinjau kartu font memperlihatkan wujudnya pada ukuran badan, dan nominal mempertahankan fitur tabular bila font mendukungnya. Dipin oleh test resolusi Task 4 dan screenshot QA Task 7 pada Beranda scale 1.3.
- Ikon garapan terbaca buruk pada 20dp: gate visual per aset adalah screenshot QA; aset yang gagal dikembalikan pemetaannya ke Coolicons lama untuk ikon itu saja. Dipin oleh screenshot Aksi Cepat dan tab bar Task 7, bukan oleh unit test.
- Field melayang tanpa label pada field berhint panjang tidak ditemukan pengguna: hint tetap di dalam field dan garis bawah fokus terlihat di kedua tema. Dipin oleh screenshot sheet input terang/gelap Task 7.
- Dispatcher salah rute untuk ikon Material yang diteruskan lewat parameter generik: ikon Material harus tetap menggambar `Icon` polos persis satu lapis, bukan tumpukan DuoIcon. Dipin oleh widget test Task 1.

## File Structure

- Ikon: `lib/theme/app_icons.dart` (dispatcher `SsrIcon`, konstanta `chat`/`docOcr`/`camera`), `lib/theme/cool_icons.dart` (peta premium mendahului Coolicons), `assets/icons/premium/*.svg` (aset garapan), `pubspec.yaml` (registrasi folder aset).
- Input melayang: `lib/widgets/tx_input_sheet.dart`, `lib/widgets/entry/ollo_entry_sheet.dart`, dekorasi bersama bila perlu di `lib/theme/app_theme.dart` (hanya bila plan task menemukan lebih dari satu situs dekorasi yang sama persis, dicatat di report task itu).
- Font: `lib/services/app_settings.dart` (notifier+prefs), `lib/theme/app_theme.dart` (resolusi tema), `lib/main.dart` (pendengar rebuild), `lib/screens/lainnya/settings_screen.dart` (kartu font), situs eksplisit `fontFamily` hasil inventaris Task 4.
- Suara: `lib/widgets/entry/voice_listening_sheet.dart`, jalur mikrofon di `lib/widgets/tx_input_sheet.dart`, `lib/services/voice_native.dart` hanya bila grace-wait perlu penyesuaian kecil yang terbukti dari kode, `.github/workflows/apk.yml` (injeksi suara Kotlin dan Java).
- Test: `test/ios_chrome_test.dart` (grup ikon dispatcher, font, dan perilaku resolusi), test existing suara/quick-input sebagai jangkar regresi.
- Docs: `DESIGN.md`, `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`.

---

### Task 1: Dispatcher SsrIcon dan perbaikan semua situs ikon rusak

**Files:**
- Modify: `lib/theme/app_icons.dart` (tambah `SsrIcon` di samping `DuoIcon`), `lib/screens/shell/main_shell.dart` (tile `_QaSheet` sekitar 309-330 dan penggambarannya di `_staggerItem`), `lib/widgets/entry/voice_listening_sheet.dart` (ikon mikrofon sekitar 231), `lib/screens/auth/intro_consent_screen.dart` (sekitar 191) dan `lib/screens/lainnya/ai_chat_screen.dart` (sekitar 2503) serta `lib/widgets/entry/voice_draft_sheet.dart` (sekitar 160) hanya bila inventaris Step 1 membuktikan parameter ikonnya menerima `AppIcons`
- Test: `test/ios_chrome_test.dart` (grup dispatcher baru)

**Interfaces:**
- Consumes: `DuoIcon(IconData, {size, color, secondaryOpacity})` existing dan `CoolSvg.pathForCodePoint` existing.
- Produces: `SsrIcon(IconData icon, {double? size, Color? color})` di `app_icons.dart`. Perilaku persis: bila `icon.fontFamily == kPhosphorDuotoneFamily` delegasi ke `DuoIcon(icon, size: size, color: color)`; selain itu kembalikan `Icon(icon, size: size, color: color)` (parameter diteruskan apa adanya, `null` mengikuti `IconTheme` seperti `Icon` biasa).

- [ ] **Step 1: Inventaris situs ikon polos**

Run: `grep -rn "Icon(AppIcons\|Icon(icon\|Icon(it.icon" lib/screens lib/widgets`
Tabelkan tiap site: file:line, jenis data yang diteruskan (AppIcons font / Material / parameter generik dan semua nilai yang mungkin diterimanya dari pemanggilnya), dan keputusan migrasinya (ke `SsrIcon`, atau tetap `Icon` dengan alasan terbukti tidak pernah menerima AppIcons). Site yang wajib migrasi tanpa syarat pengecualian: `_QaSheet` di `main_shell.dart`, ikon mikrofon `voice_listening_sheet.dart`, dan setiap site parameter generik yang daftar pemanggilnya terbukti meneruskan `AppIcons.*`.

- [ ] **Step 2: Write the failing test**

Tambahkan grup `dispatcher ikon SsrIcon` ke `test/ios_chrome_test.dart` dengan tiga widget test: (a) `SsrIcon(AppIcons.add)` tidak menggambar `Icon` font PhosphorDuotone secara langsung dan tidak melempar exception (cari `SvgPicture` di tree; codepoint add sudah terpetakan Coolicons hari ini sehingga hasil yang benar adalah SVG, bukan tofu); (b) `SsrIcon(Icons.smart_toy_outlined)` menggambar tepat satu `Icon` Material dengan ikon itu (tidak ada tumpukan DuoIcon); (c) `SsrIcon` meneruskan size dan color ke rendernya (`tester.getSize` pada widget render pertama sama dengan size yang diberikan, dalam toleransi 0.5px).

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart --name "dispatcher ikon"`
Expected: FAIL compile (`SsrIcon` belum ada).

- [ ] **Step 4: Implementasikan dispatcher dan migrasikan site**

Tambahkan `SsrIcon` sesuai Interfaces. Migrasikan site-site dari tabel Step 1 yang ditandai migrasi, mengganti `Icon(...)` menjadi `SsrIcon(...)` dengan size/color yang sama persis. Site tile `_QaSheet` yang ikonnya Material murni (`text_snippet_outlined`, `smart_toy_outlined`) ikut lewat dispatcher yang sama (jalur Material-nya identik dengan `Icon` lama). Jangan ubah definisi `_QaItem` atau data tile selain widget penggambarnya.

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart --name "dispatcher ikon"`
Expected: PASS. Lokal: grep ulang Step 1 membuktikan nol site yang ditandai migrasi masih memakai `Icon` polos; `dart format` parse-check semua file disentuh.

- [ ] **Step 6: Commit**

```bash
git add lib/theme/app_icons.dart lib/screens/shell/main_shell.dart lib/widgets/entry/voice_listening_sheet.dart lib/screens/auth/intro_consent_screen.dart lib/screens/lainnya/ai_chat_screen.dart lib/widgets/entry/voice_draft_sheet.dart test/ios_chrome_test.dart
git commit -m "fix: semua ikon aplikasi lewat dispatcher SsrIcon"
```
Catatan executor: bila inventaris Step 1 membuktikan satu file di daftar commit ini tidak perlu diubah, keluarkan dari `git add` dan catat alasannya di report; jangan stage file tanpa diff.

### Task 2: Aset SVG premium garapan untuk ikon utama

**Files:**
- Create: `assets/icons/premium/home.svg`, `transactions.svg`, `budget.svg`, `reports.svg`, `add.svg`, `scan.svg`, `voice.svg`, `chat.svg`, `settings.svg`, `eye.svg`, `eye_off.svg`, `search.svg`, `close.svg`, `check.svg`, `trash.svg`, `lock.svg`, `calendar.svg`, `wallet.svg`, `chevron_left.svg`, `chevron_right.svg`, `arrow_down.svg`, `arrow_up.svg`, `doc_ocr.svg`, `backspace.svg`, `camera.svg` (25 file)
- Modify: `lib/theme/cool_icons.dart` (peta premium), `lib/theme/app_icons.dart` (konstanta `chat`, `docOcr`, `camera`), `pubspec.yaml` (daftar aset), site Material yang bermigrasi di Task 1 inventory lanjutan: `lib/screens/beranda/beranda_screen.dart` (ikon chat AppBar), `lib/screens/shell/main_shell.dart` (item Chat AI dan Scan OCR pada _QaSheet memakai konstanta baru), `lib/widgets/entry/ollo_entry_sheet.dart` (tombol kamera), `lib/widgets/entry/ocr_scan_sheet.dart` (ikon kamera)
- Test: `test/ios_chrome_test.dart` (grup pemetaan premium)

**Interfaces:**
- Consumes: `SsrIcon` dan jalur `DuoIcon` Task 1, `CoolSvg.pathForCodePoint` existing.
- Produces: `static String? premiumPathForCodePoint(int codePoint)` di `lib/theme/cool_icons.dart` (switch codepoint ke path aset premium, null bila tidak ada) dan konstanta baru di `AppIcons`: `chat = IconData(0xe1f2, fontFamily: kPhosphorDuotoneFamily)`, `docOcr = IconData(0xe1f3, fontFamily: kPhosphorDuotoneFamily)`, `camera = IconData(0xe1f4, fontFamily: kPhosphorDuotoneFamily)` setelah executor memverifikasi ketiga codepoint itu belum dipakai di `app_icons.dart` maupun `cool_icons.dart` (bila salah satu terpakai, pilih codepoint bebas berikutnya di rentang E000-F8FF dan catat di report). Urutan resolusi render menjadi: premium, lalu Coolicons, lalu fallback font `DuoIcon` existing.

- [ ] **Step 1: Verifikasi codepoint bebas dan inventaris site Material**

Run: `grep -n "0xe1f2\|0xe1f3\|0xe1f4" lib/theme/app_icons.dart lib/theme/cool_icons.dart` (harus nol hasil, atau executor mengganti angka bebas dan mencatatnya), dan `grep -rn "smart_toy_outlined\|text_snippet_outlined\|camera_alt\|Icons.camera" lib/screens lib/widgets` untuk menandai site persis yang memakai ikon Material konsep chat/ocr/camera di luar daftar tertutup spec (Beranda chat, _QaSheet, kamera Ollo, kamera ocr_scan_sheet). Site di dalam layar Chat AI dan feature intro tidak masuk daftar migrasi.

- [ ] **Step 2: Write the failing test**

Tambahkan grup `pemetaan ikon premium` ke `test/ios_chrome_test.dart`: untuk tiap codepoint ikon utama garapan (minimal home, add, scan, voice, eye, wallet, settings, chevron, chat baru, docOcr baru, camera baru), assert `premiumPathForCodePoint(cp)` mengembalikan string yang dimulai `assets/icons/premium/` dan file asetnya terdaftar (assert string persis per ikon dari daftar Files task ini); assert `SsrIcon(AppIcons.chat)` menggambar `SvgPicture` dengan path aset premium chat (bukan `Icon` Material).

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart --name "pemetaan ikon premium"`
Expected: FAIL compile (`premiumPathForCodePoint` dan konstanta baru belum ada).

- [ ] **Step 4: Gambar aset dan petakan**

Gambar 25 file SVG sesuai daftar Files: viewBox `0 0 24 24`, tanpa atribut warna isian selain `fill="none"` dan stroke `currentColor` semantik (atribut `stroke="currentColor"` pada grup/path, `stroke-width="1.8"`, `stroke-linecap="round"`, `stroke-linejoin="round"`), path geometris sederhana yang terbaca pada 20dp. Tambahkan switch premium di `cool_icons.dart` dan konsultasikan lebih dulu di jalur render `DuoIcon` (premium, lalu Coolicons, lalu font). Tambahkan tiga konstanta baru ke `AppIcons`. Daftarkan folder `assets/icons/premium/` di pubspec pada daftar aset yang sudah ada. Migrasikan site Material tertutup dari Step 1 ke konstanta baru lewat `SsrIcon`: Beranda AppBar chat, tile _QaSheet Chat AI dan Scan OCR (nilai `_QaItem.icon` diganti `AppIcons.chat`/`AppIcons.docOcr`), tombol kamera Ollo, ikon kamera ocr_scan_sheet. Warna dan ukuran site-site itu tidak berubah.

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart --name "pemetaan ikon premium"` dan grup dispatcher Task 1.
Expected: PASS. Lokal: `python3` validasi XML untuk ke-25 file (parse dengan `xml.etree`), grep nol `SegmentedButton`-style leftover tidak relevan di task ini; `dart format` parse-check file Dart yang disentuh. Daftar 25 nama file dari `ls assets/icons/premium/` dicatat di report apa adanya.

- [ ] **Step 6: Commit**

```bash
git add assets/icons/premium lib/theme/cool_icons.dart lib/theme/app_icons.dart pubspec.yaml lib/screens/beranda/beranda_screen.dart lib/screens/shell/main_shell.dart lib/widgets/entry/ollo_entry_sheet.dart lib/widgets/entry/ocr_scan_sheet.dart test/ios_chrome_test.dart
git commit -m "design: set ikon SVG premium garapan untuk ikon utama"
```
Catatan executor: bila satu aset garapan terbukti tidak terbaca pada pemeriksaan ukuran kecil oleh executor sendiri (render mental dari path), kembalikan pemetaan ikon itu ke Coolicons lama dalam commit yang sama dan catat alasannya di report; jangan memaksa ikon jelek masuk daftar.

### Task 3: Input melayang tanpa background di kedua sheet input

**Files:**
- Modify: `lib/widgets/tx_input_sheet.dart`, `lib/widgets/entry/ollo_entry_sheet.dart`, `lib/screens/shell/main_shell.dart` (tile _QaSheet saja)
- Test: test existing sheet input (`ls test/*tx_input* test/*ollo*` oleh executor) tetap hijau; assertion dekorasi baru hanya bila pola test existing memungkinkan tanpa pompa sheet penuh

**Interfaces:**
- Consumes: tema input Task 2 iOS hibrida (fill token lama hanya sebagai pembanding, dekorasi baru tidak memakai `filled`).
- Produces: dekorasi field melayang bersama untuk kedua sheet. Bila kedua file terbukti memakai `InputDecoration` dengan bentuk yang sama pada field yang sama, implementer bersidang satu helper lokal di salah satu file yang diimpor yang lain hanya bila tidak menimbulkan siklus import; bila tidak, duplikasi dekorasi kecil di kedua file dicatat alasannya di report. Helper (bila dibuat) berbentuk `InputDecoration floatingInputDecoration(BuildContext context, {String? label, String? hint, String? helper, String? error, Widget? prefixIcon})` atau bentuk setara yang dipilih dari struktur field existing, dan kedua sheet wajib memakai helper yang sama untuk field sejenis.

- [ ] **Step 1: Inventaris field kedua sheet**

Run: `grep -n "TextField\|TextFormField\|InputDecoration\|_fieldShell" lib/widgets/tx_input_sheet.dart lib/widgets/entry/ollo_entry_sheet.dart`
Tabelkan tiap field: sheet, peran (judul, catatan, ketik-cepat, lainnya), dekorasi saat ini, string label/hint existingnya, dan keputusan akhir (label statis dari kunci existing yang sama / garis bawah saja tanpa label baru). Field nominal dan baris nilai dompet/kategori (bukan text field) tidak masuk inventaris modifikasi.

- [ ] **Step 2: Implementasikan dekorasi melayang**

Untuk tiap field dari tabel: `filled: false`, tanpa border kotak permanen. Garis bawah: `enabledBorder` underline hairline separator, `focusedBorder` garis bawah primer 1.5, `errorBorder` dan `focusedErrorBorder` garis bawah destruktif. Label statis di atas hanya untuk field berlabel pendek existing (butir 3 keputusan di Interfaces), memakai kunci string yang sama dengan hint/lable existingnya; field berhint kalimat panjang (ketik-cepat, catatan Ollo) tanpa label tambahan. Hint, helper, dan error text existing dipertahankan kata dan posisinya relatif terhadap field. Di sheet Ollo, `_fieldShell` yang membungkus field disederhanakan mengikuti dekorasi yang sama tanpa mengubah struktur baris dan ikon pendampingnya. Tidak ada perubahan controller, validasi, parser, atau callback field mana pun (verifikasi dari diff: nol hunk pada fungsi selain builder dekorasi field).

- [ ] **Step 3: Luruhkan latar tile Aksi Cepat**

Di `main_shell.dart` bagian `_QaSheet`/`_staggerItem`: dekorasi tile berupa kotak berwarna (tint alpha per aksi) diganti tanpa latar: ikon garapan pada ukuran existing dan label di bawahnya langsung di atas permukaan sheet, ripple ketuk tetap terbungkus `InkWell` dengan radius lokal tile lama, dan warna aksi dipertahankan hanya pada glyph-nya. Animasi stagger, urutan item, callback, dan sheet containernya tidak berubah. Bila struktur tile existing terbukti memakai `Icon` polos yang sudah dimigrasi Task 1 ke `SsrIcon`, perubahan task ini hanya dekorasi kotaknya.

- [ ] **Step 4: Verify**

Run: grep hasil akhir membuktikan nol field input pada kedua file sheet yang masih memakai `filled: true` hasil override lokal (tema global tetap filled untuk layar lain, itu disengaja), nol kunci string baru di diff (`git diff lib/utils/strings.dart` kosong), dan tile Aksi Cepat tidak lagi mempunyai dekorasi kotak berwarna (grep dekorasi tile di `main_shell.dart` hanya berisi kode ripple/container transparan). `dart format` parse-check ketiga file. Test existing sheet input yang ditemukan Step 1 dijalankan bila flutter tersedia, selain itu dicatat deferred CI.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/tx_input_sheet.dart lib/widgets/entry/ollo_entry_sheet.dart lib/screens/shell/main_shell.dart
git commit -m "design: input melayang tanpa background di sheet input"
```

### Task 4: Pilihan font di Pengaturan

**Files:**
- Modify: `lib/services/app_settings.dart` (notifier, kunci prefs, load, setter), `lib/theme/app_theme.dart` (resolusi font tema + pembersihan situs eksplisit), `lib/main.dart` (pendengar rebuild), `lib/screens/lainnya/settings_screen.dart` (kartu font), file situs eksplisit dari inventaris Step 1 (termasuk `lib/theme/app_typography.dart`, `lib/widgets/tx_row.dart`, `lib/widgets/primary_button.dart`, `lib/widgets/status_chip.dart`, `lib/screens/beranda/beranda_screen.dart`, `lib/theme/dribbble_tokens.dart` bila situs `fontFamily` shorthands-nya muncul di inventaris)
- Test: `test/ios_chrome_test.dart` (grup font), test existing app_settings (`ls test/*app_settings*`)

**Interfaces:**
- Consumes: pola notifier+load+setter existing di `app_settings.dart` (kunci prefs `app_font_family`).
- Produces: `final appFontFamily = ValueNotifier<String>('pjs')` dan `Future<void> setAppFontFamily(String v)` yang hanya menerima `system|pjs|fraunces|anton` (lainnya jatuh ke `pjs`), plus fungsi resolusi yang dipakai tema: nilai efektif `String?` (null untuk `system`). `AppTheme.light()` dan `dark()` membaca resolusi itu setiap dipanggil untuk mengisi `ThemeData.fontFamily` dan `textTheme.apply(fontFamily:)`; `SsrFonts.body` tetap `'PlusJakartaSans'` sebagai konstanta kompatibilitas untuk situs yang memang harus selalu PJS (tidak ada situs teks seperti itu selain ikon font yang memang bukan teks).

- [ ] **Step 1: Inventaris situs font eksplisit**

Run: `grep -rn "fontFamily: SsrFonts.body\|fontFamily: DribTokens.fontFamily\|fontFamily: fontFamily\|SsrFonts.display" lib/`
Petakan tiap situs: file:baris, jenis gaya (teks badan/angka/brand), keputusan (hapus field agar mewarisi tema / pertahankan hanya bila situsnya adalah glyph ikon font yang memang bukan teks). Daftar ini menjadi acceptance pembersihan Step 4; situs brand/wordmark apa pun yang ditemukan dicatat dan dibiarkan hanya bila ia memakai family ikon, bukan family teks.

- [ ] **Step 2: Write the failing test**

Tambahkan grup `pilihan font` ke `test/ios_chrome_test.dart`: (a) `setAppFontFamily` menolak nilai di luar himpunan dan menyimpan nilai sah ke prefs mock (pakai `SharedPreferences.setMockInitialValues` dan baca balik kuncinya); (b) `AppTheme.light().fontFamily` dan `textTheme.bodyMedium.fontFamily` mengikuti nilai notifier yang disetel test (`fraunces`), dan kembali `PlusJakartaSans` untuk `pjs`, dan `null` untuk `system`; (c) urutan kembalikan notifier ke `pjs` di `addTearDown` agar test lain tidak terpengaruh.

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart --name "pilihan font"`
Expected: FAIL compile (notifier dan setter belum ada).

- [ ] **Step 4: Implementasikan notifier, tema, dan kartu pengaturan**

Di `app_settings.dart`: tambahkan kunci, notifier, baris load di `loadAppSettings` (validasi himpunan, rusak jatuh ke `pjs`), dan setter simetris pola file itu. Di `app_theme.dart`: kedua tema membaca resolusi notifier (fungsi privat resolusi di file itu) untuk `fontFamily` tema dan `textTheme.apply(...)`, lalu hapus field `fontFamily: SsrFonts.body` dari semua gaya yang diinventarisir Step 1 agar mewarisi tema. Di `main.dart`: bungkus rantai builder `MaterialApp` existing dengan `ValueListenableBuilder<String>` atas `appFontFamily` di lapisan terluar yang sama polanya dengan pendengar fontScale yang sudah ada, sehingga tema dibangun ulang saat pilihan berubah. Di `settings_screen.dart`: kartu baru di grup Tampilan berisi empat baris opsi, tiap baris adalah teks pratinjau satu-dua kata contoh yang dirender dengan font opsi itu (opsi `system` memakai `fontFamily: 'Roboto'` pada pratinjaunya agar akurat di Android), nama opsi memakai kunci existing bila ada atau teks nama font apa adanya, keadaan terpilih memakai pola kartu pilihan existing di file itu, ketuk baris memanggil setter. Baris Anton mendapat subteks peringatan keterbacaan memakai kunci baru `st_font_anton_warn` (ID+EN) bila pola kartu sejenis di file itu memang memakai subteks; bila tidak, peringatan itu tidak ditambah dan dicatat di report.

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart --name "pilihan font"` dan test app_settings existing.
Expected: PASS. Lokal: grep inventaris Step 1 kini nol situs `fontFamily: SsrFonts.body`/`DribTokens.fontFamily` di luar situs yang tercatat dipertahankan dengan alasan, dan `dart format` parse-check semua file disentuh.

- [ ] **Step 6: Commit**

```bash
git add lib/services/app_settings.dart lib/theme/app_theme.dart lib/main.dart lib/screens/lainnya/settings_screen.dart lib/theme/app_typography.dart lib/widgets/tx_row.dart lib/widgets/primary_button.dart lib/widgets/status_chip.dart lib/screens/beranda/beranda_screen.dart lib/theme/dribbble_tokens.dart lib/utils/strings.dart test/ios_chrome_test.dart
git commit -m "design: pilihan font di Pengaturan untuk seluruh aplikasi"
```
Catatan executor: file situs dari inventaris yang ternyata tidak perlu diubah dikeluarkan dari `git add` dan alasannya dicatat; jangan stage file tanpa diff.

### Task 5: Suara live dan perbaikan akar gagal Asisten Suara

**Files:**
- Modify: `lib/widgets/entry/voice_listening_sheet.dart`, `lib/widgets/tx_input_sheet.dart` (jalur mikrofonnya saja), `.github/workflows/apk.yml` (blok injeksi suara Kotlin dan Java, handler stop)
- Test: `test/ios_chrome_test.dart` (grup suara bila pola pompa yang ada memungkinkan), test parser/preview existing (`ls test/*voice* test/*quick*` oleh executor)

**Interfaces:**
- Consumes: protokol `VoiceNative` existing (`onResult(words, final)`, `onError(code)`, `onStatus(status)`), `normalizeSpoken` dan `parseQuickInput` existing, ikon suara garapan Task 2 lewat `SsrIcon`.
- Produces: tidak ada API publik baru. Perilaku baru yang teramati: (1) sheet suara tidak gagal sebelum izin hanya karena flag offline pasif; (2) teks interim tampil di sheet saat berbicara dan teks final menggantikannya; (3) stop menunggu hasil final sesaat sebelum parse; (4) keadaan error menampilkan baris diagnostik kode+fase+locale.

- [ ] **Step 1: Inventaris jalur suara saat ini**

Baca `voice_listening_sheet.dart` utuh dan blok mikrofon `tx_input_sheet.dart` (sekitar `_toggleMic`, `_initVoiceOnce`, dan pemakaian `VoiceNative` di file itu), serta kedua blok injeksi suara di `apk.yml` (`grep -n "onPartialResults\|\"stop\"\|showDragHandle\|EXTRA_PARTIAL_RESULTS" .github/workflows/apk.yml` lalu baca blok penuhnya). Catat di report: semua gerbang `netOnline` di jalur suara, titik destroy recognizer, dan apakah partial sudah sampai ke Dart pada kedua jalur. Inventaris ini menentukan apakah perubahan native cukup pada handler stop saja.

- [ ] **Step 2: Write the failing test**

Tambahkan test yang mampu dibuktikan tanpa recognizer perangkat: (a) unit/komponen untuk logika caption: dengan kumpulan callback simulasi, state sheet suara setelah partial menahan teks interim dan setelah final menahan teks final (pump sheet dengan `VoiceNative` yang digantikan seam existing bila ada; bila tidak ada seam dan pompa sheet penuh terbukti tidak realistis di test, turunkan ke test fungsi murni pemisah interim/final yang diekstrak dari sheet dan catat alasannya); (b) verifikasi grep-level yang dicatat sebagai test perilaku statis tidak dipakai sebagai pengganti: test tidak boleh hanya membaca file sumber. Bila pompa terbukti tidak feasible, executor berhenti pada bukti ini dan melapor NEEDS_CONTEXT sebelum implementasi UI, bukan diam-diam melewatkan test.

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart --name "suara"`
Expected: FAIL pada assertion interim/final (caption belum dirender sebagai teks interim/final yang berbeda, atau fungsi pemisah belum ada).

- [ ] **Step 4: Implementasikan perbaikan Dart di kedua jalur**

Di sheet suara: hapus gerbang `netOnline` di `_prepare` (izin dan isAvailable tetap); bedakan callback partial dan final pada state (teks interim terpisah dari teks final, final menimpa interim); render area caption dengan tinggi minimum cadangan yang menampilkan interim bergaya sekunder miring dan final bergaya label w600, plus baris pratinjau uraian dari `parseQuickInput` atas teks berjalan (nominal/kategori/dompet bila terurai, selain itu teks disposable nada "terdengar: ..." memakai kunci existing bila ada, tanpa kunci baru bila tidak ada yang cocok); alur stop menunggu flag final paling lama grace window yang dipilih (800-1500ms) sesudah `stop()` sebelum parse memakai teks terakhir yang diketahui; error state menambah baris diagnostik kecil berisi kode error, fase, dan locale percobaan terakhir memakai `formatMicDiagnostic` existing bila dapat dipakai ulang dari lokasi definisinya, selain itu format teks setara tanpa kunci baru. Di jalur mikrofon TxInputSheet: hapus gerbang `netOnline` yang identik (sekitar baris 399 HEAD recon), terapkan grace wait final yang sama pada jalur stop/toggle-nya, teks partial tetap masuk field ketik-cepat seperti hari ini. Ikon mikrofon pada sheet suara memakai `SsrIcon` (hasil Task 1-2). Pulsasi orb existing dipertahankan apa adanya.

- [ ] **Step 5: Implementasikan semantik stop di native**

Di kedua blok injeksi (`apk.yml` Kotlin dan Java): ubah handler `"stop"` agar hanya memanggil `stopListening()` tanpa `destroy()`. Pemanggilan `destroy()` tetap ada pada jalur akhir sesi existing (handler `start` yang menggantikan recognizer lama, dan jalur error/done bila blok existing sudah mempunyainya; bila belum, tambahkan destroy hanya di handler `start` berikutnya dan biarkan recognizer berhenti tanpa destroy sampai start berikutnya, dicatat di report). Assert keras existing di blok suara (channel tunggal, `EXTRA_PARTIAL_RESULTS`, `onPartialResults`) harus tetap lolos pola yang sama. Jangan ubah signature pesan channel.

- [ ] **Step 6: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart --name "suara"` dan test existing quick-input/parser yang ditemukan Step 1.
Expected: PASS. Lokal: grep membuktikan nol gerbang `netOnline` tersisa di kedua jalur suara (`grep -n "netOnline" lib/widgets/entry/voice_listening_sheet.dart lib/widgets/tx_input_sheet.dart` hanya boleh tersisa di luar jalur mikrofon dengan alasan dicatat), kedua blok native simetris pada handler stop, dan `dart format` parse-check file Dart yang disentuh. YAML `apk.yml` tidak diubah strukturnya di luar dua blok suara.

- [ ] **Step 7: Commit**

```bash
git add lib/widgets/entry/voice_listening_sheet.dart lib/widgets/tx_input_sheet.dart lib/services/voice_native.dart .github/workflows/apk.yml test/ios_chrome_test.dart
git commit -m "design: caption suara live dan perbaikan akar gagal suara"
```
Catatan executor: `voice_native.dart` hanya ikut stage bila benar-benar diubah; jangan stage file tanpa diff.

### Task 6: DESIGN.md, versi, changelog, dan catatan proyek

**Files:**
- Modify: `DESIGN.md`, `pubspec.yaml`, `lib/utils/app_info.dart`, `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`
- Test: `test/changelog_parse_test.dart` dan test parity strings existing (nama persis dari `ls test/*changelog* test/*string*`)

**Interfaces:**
- Consumes: keadaan kode hasil Task 1-5 di HEAD branch ini.
- Produces: rilis siap push dengan versi `2.87.0+318`.

- [ ] **Step 1: Perbarui DESIGN.md**

Baca DESIGN.md saat ini, lalu perbarui hanya bagian yang berubah oleh rilis ini: sub-bagian ikon (dispatcher `SsrIcon`, set garapan untuk ikon utama dengan precedence premium lalu Coolicons), input melayang di sheet input, pilihan font sebagai perilaku tema yang dapat dipilih user, dan suara live (caption interim/final, tanpa gerbang offline pasif). Nilai token dan arah lain yang tidak berubah tidak ditulis ulang.

- [ ] **Step 2: Bump versi dan changelog**

Ubah `pubspec.yaml` menjadi `version: 2.87.0+318` dan `AppInfo.version` menjadi string identik. Tambahkan entri teratas mengikuti pola file saat ini (header bersuffix versi, isi ID lalu EN visual-only: input melayang, ikon baru, pilihan font, suara live, warna uang tidak berubah), dan sesuaikan baris versi terpasang mengikuti pola entri di atasnya. Jangan mengklaim fitur chat yang berubah.

- [ ] **Step 3: Catat proyek dan verify lokal**

Tambahkan entri status di `AGENTS.md` dan baris di `AUDIT.md` bagian 7 mengikuti pola entri terakhir tiap file, termasuk membawa edit docs lokal yang memang sudah ada di working tree branch ini sebelum task berjalan (jangan menimpanya). Verifikasi lokal: `grep "^version:" pubspec.yaml` dan `grep "static const String version" lib/utils/app_info.dart` menunjukkan string identik 2.87.0+318; `git diff --stat` pada task ini hanya berisi file daftar task ini; `git diff lib/utils/strings.dart` hanya berisi kunci baru yang memang direncanakan plan ini bila ada, selain itu kosong. Audit grep final rilis: `grep -rn "BackdropFilter" lib/` nol hasil kode (komentar penjelas pola lama boleh ada dan dicatat), `grep -rn "Icon(AppIcons" lib/` nol hasil, dan `grep -rn "showDragHandle: false" lib/` hanya pada rute transparan ber-grabber kustom sesuai daftar siklus sebelumnya.

- [ ] **Step 4: Commit**

```bash
git add DESIGN.md pubspec.yaml lib/utils/app_info.dart assets/changelog_id.md AGENTS.md AUDIT.md
git commit -m "design: ikon premium, font, suara live di DESIGN, versi 2.87.0+318, changelog"
```

### Task 7: Final review gate, merge lokal, push, CI, dan APK

**Files:**
- Tidak ada file baru kecuali commit perbaikan dari loop CI dan fix wave final review (file mengikuti temuan)

**Interfaces:**
- Consumes: branch `feat/premium-input-voice` lengkap Task 1-6.
- Produces: `main` lokal berisi merge branch ini, lalu origin main berisi commit yang sama sesudah push atas pilihan finishing owner, dan APK `SSR-SPACE-2.87.0-318-arm64.apk` di `/sdcard/Download/SSR-SPACE/`.

- [ ] **Step 1: Whole-branch final review sebelum merge**

Controller menjalankan final review atas seluruh diff branch (bukan executor task ini): bila ada temuan Critical/Important, satu fix subagent mengerjakan seluruh daftar temuan dalam satu wave, lalu satu scoped re-review. Residual yang masih terbuka dicatat sebagai parked dengan ruling di ledger. Langkah merge pada Step 2 tidak dijalankan sebelum gate ini selesai.

- [ ] **Step 2: Merge lokal ke main**

```bash
git checkout main
git pull --ff-only origin main
git merge --ff-only feat/premium-input-voice
```
Bila fast-forward tidak mungkin karena origin/main bergerak selama pengerjaan, berhenti dan laporkan. Bila checkout utama membawa perubahan lokal tak ter-commit, hanya berkas yang hash-nya terbukti identik dengan versi branch yang boleh dibuang setelah bukti hash dicatat; selain itu berhenti dan tanyakan.

- [ ] **Step 3: Push dan pantau CI sampai hijau**

```bash
git push origin main
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```
Bila run merah, baca `--log-failed`, perbaiki dalam commit kecil `fix: ...` di main dengan versi tetap 2.87.0+318 (belum ada APK terbit dari run hijau mana pun), push lagi, dan ulangi langkah ini sampai analyze, test, build, dan upload rilis rolling semuanya hijau. Kegagalan assertions test baru dari plan ini diperbaiki di test atau kodenya sesuai akar masalah log CI, bukan dengan melonggarkan assertion diam-diam.

- [ ] **Step 4: Unduh dan verifikasi APK**

```bash
gh release download ci-apk -p "SSR-SPACE-2.87.0-318-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber
ls -l /sdcard/Download/SSR-SPACE/SSR-SPACE-2.87.0-318-arm64.apk
python3 -c "import zipfile; z=zipfile.ZipFile('/sdcard/Download/SSR-SPACE/SSR-SPACE-2.87.0-318-arm64.apk'); print('zip ok', len(z.namelist()), 'entries'); print('bad:', z.testzip())"
```
Expected: file ada, ukuran dilaporkan apa adanya, `testzip()` mengembalikan None. Jangan pernah unduh rilis tanpa pola `-p`.

- [ ] **Step 5: Handoff QA device**

Sampaikan daftar screenshot dari spec bagian 10: sheet input terang/gelap untuk input melayang, Aksi Cepat dan tab bar untuk ikon garapan, Pengaturan font pada dua opsi berbeda, sheet suara saat berbicara dan selesai, mode gelap Workspace Detail saat segmented disabled, dan skala font 1.3 di Beranda serta Pengaturan. Jangan klaim tampilan terverifikasi sebelum screenshot itu diperiksa; temuan dari sana masuk fix wave berikutnya dengan bump patch sesuai aturan proyek.
