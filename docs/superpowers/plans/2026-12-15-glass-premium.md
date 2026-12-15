# Glass Premium Terukur Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tasks. Task 7 (release) starts only after the whole-branch final review gate described in Global Constraints.

**Goal:** Lapisan material kaca iOS mewah terukur (mesh statis + permukaan kaca simulasi di permukaan kunci) di atas fondasi iOS hibrida 2.85.0+315, dirilis sebagai 2.86.0+316 tanpa perubahan perilaku produk.

**Architecture:** Token mesh/glass baru di `Ind` dan widget `MeshBackground`/`glassDecoration` di `lib/theme/glass.dart` menjadi fondasi. Segmented bersama dibangun ulang sebagai thumb melayang `SsrSegmented<T>` dan semua call site dimigrasi dalam satu task. Shell membungkus seluruh scaffold dengan mesh, empat tab menjadi transparan, dan tab bar menjadi pill kaca melayang dengan tombol + di dalamnya. Kartu ringkasan di Beranda, Budget, Laporan, dan Dompet memakai dekorasi kaca bersama; daftar, form, sheet, dan PIN tetap solid.

**Tech Stack:** Flutter 3.47.8 di CI (`flutter analyze` fatal untuk info, `flutter test`, build APK), Dart lokal untuk format/parse, tanpa dep pub baru, tanpa `BackdropFilter`.

**Spec:** `docs/superpowers/specs/2026-12-15-glass-premium-design.md`

## Global Constraints

- Token mesh persis: terang `meshMintL #9FD8C0` alpha 0.30, `meshPeachL #F2C894` alpha 0.26, `meshSkyL #A8C8EC` alpha 0.22 di atas base `#F2F2F7`; gelap `meshEmeraldD #0E4B44` alpha 0.50, `meshTealD #0A3B35` alpha 0.45, `meshGoldD #C9A227` alpha 0.12 di atas base `#000000`. Token kaca: `glassFillL` putih 0.62, `glassFillSoftL` putih 0.45, `glassFillD` putih 0.08, `glassFillSoftD` putih 0.04, `glassBorderL` putih 0.65, `glassBorderD` putih 0.16, `glassBarL` putih 0.55, `glassBarD` hitam 0.45. Sebagai nilai ARGB konstan: alpha 0.30=`0x4D`, 0.26=`0x42`, 0.22=`0x38`, 0.62=`0x9E`, 0.45=`0x73`, 0.08=`0x14`, 0.04=`0x0A`, 0.65=`0xA6`, 0.16=`0x29`, 0.55=`0x8C`. (Ruling final review: nilai terkirim `meshEmeraldD` alpha 0.40 / `0x660E4B44`, bukan 0.50 pada baris historis ini — baris dipertahankan, anotasi ini yang mengikat; secondaryD AA 4.86 di 0.40 vs 4.46 di 0.50.)
- Tanpa `BackdropFilter` di mana pun di `lib/` pada rilis ini. Tanpa `Cupertino*` baru. Tanpa dep pub baru, tanpa migration, tanpa perubahan service/data/auth/Supabase/logika.
- Daftar permukaan kaca tertutup (spec §6.2): AppBar via tema, tab pill shell, hero specular saja, kartu registry Beranda + tile pintasan, kartu tabungan Budget, header ringkasan Laporan, kartu total Dompet, kartu ringkasan detail dompet, kontainer segmented. Di luar daftar itu semua tetap solid.
- Hero saldo: isi gradient Tema Kartu (`_heroGradient(cardTheme)`) tidak berubah sama sekali; hanya border specular dan radius token yang boleh menyentuh dekorasinya.
- Segmented: `SsrSegmented<T>` di `lib/widgets/tx_type_selector.dart` dengan API persis Task 2 plan ini; `TxTypeSelector` API publik dan nilai `in/out/transfer` tidak berubah; jalur re-tap calendar Beranda (pill terpisah selalu diketuk) dipertahankan persis perilakunya.
- PIN dots dipertahankan (filled = warna label penuh per tema). Sheet grabber hasil final review 2.85 (satu pola per jenis rute) tidak diubah di plan ini.
- Setiap pasangan teks di atas kaca minimal 4.5:1 untuk teks normal dan 3.0:1 untuk ikon/grafik, dihitung termasuk komposit blob mesh terburuk di bawahnya. Target sentuh kontrol minimal 44px.
- `flutter` tidak terpasang di Termux (hanya `dart`): langkah verifikasi lokal tiap task adalah `dart format` parse-check pada file yang disentuh (churn tall-style di luar hunk direvert) plus grep terarah; klaim lulus flutter test/analyze hanya boleh dari CI Task 7.
- Versi naik sekali di Task 6 menjadi `2.86.0+316` identik di `pubspec.yaml` dan `lib/utils/app_info.dart`, changelog mengikuti pola file. Docs di-commit bergabung dengan commit docs task tersebut, tidak commit docs sendirian.
- Urutan gate: pekerjaan implementasi di branch `feat/glass-premium`, whole-branch final review SEBELUM langkah merge/push Task 7 (ruling dari siklus sebelumnya), lalu merge lokal, push, CI, unduh APK berpola ke `/sdcard/Download/SSR-SPACE/`.

## Review Focus

- Teks sekunder 13px di atas kaca terang saat duduk di atas blob mint terkuat: pengguna membaca subtitle kartu tetap jelas, tidak pudar. Dipin oleh test kontras komposit terburuk Task 1 dan screenshot Beranda terang Task 7.
- Re-tap calendar Beranda setelah segmented dimigrasi: pengguna yang sudah di mode custom mengetuk Kalender lagi dan range picker terbuka lagi. Dipin oleh struktur yang dipertahankan di Task 2 (pill calendar terpisah selalu diketuk, terverifikasi grep) dan QA device Task 7.
- Konten tab terakhir tertutup pill: pengguna scroll Transaksi/Budget/Laporan sampai grup terakhir dan item itu terlihat penuh di atas pill. Dipin oleh konstruksi slot `bottomNavigationBar` Task 3 (body menyusut oleh tinggi pill) dan QA scroll Task 7.
- AppBar tab di atas mesh: teks judul dan ikon aksi tetap terbaca saat blob peach/mint gelap berada tepat di belakangnya di terang, dan blob emerald di gelap. Dipin oleh test pasangan AppBar Task 1 dan screenshot Task 7.
- Segmented disabled dan selected kosong: segmented mode bendahara yang disabled tidak bisa diketuk, dan segmented periode Beranda saat calendar aktif tidak menampilkan thumb ganda. Dipin oleh widget test Task 2 untuk `enabled:false` dan `selected:null`.

## File Structure

- `lib/theme/app_theme.dart`: token mesh/glass di `Ind`, token `segmentThumbDark`, `AppBarTheme` translusen.
- `lib/theme/glass.dart`: `MeshBackground`, `glassDecoration`. `GlassCard` existing tidak berubah perilakunya di plan ini.
- `lib/widgets/tx_type_selector.dart`: `SsrSegmented<T>`, `TxTypeSelector` di atasnya, penghapusan helper lama setelah call site terakhir migrasi.
- `lib/screens/shell/main_shell.dart`: mesh membungkus scaffold, pill tab bar dengan tombol + di dalamnya.
- Tab shell: `lib/screens/beranda/beranda_screen.dart`, `lib/screens/transaksi/transactions_screen.dart`, `lib/screens/budget/budgets_screen.dart`, `lib/screens/laporan/reports_screen.dart` (scaffold transparan + override AppBar dihapus).
- Kartu ringkasan: Beranda (registry + tile + hero specular), Budget (kartu tabungan), Laporan (header ringkasan), Dompet + detail dompet (kartu total/ringkasan).
- Call site segmented (inventaris Task 2 dari grep HEAD): Beranda periode, Budget warn, AI Chat provider, Bill Splits, Debts, Recurring Bills, Settings (6), Laporan flow, Invite role, Workspace Detail mode (disabled).
- Docs: `DESIGN.md`, `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`, version lines.
- Test: `test/ios_chrome_test.dart` (grup mesh/kontras, grup segmented).

---

### Task 1: Fondasi token mesh/glass dan tema AppBar

**Files:**
- Modify: `lib/theme/app_theme.dart` (kelas `Ind` sekitar baris 42-69, `AppBarTheme` di kedua tema), `lib/theme/glass.dart`
- Test: `test/ios_chrome_test.dart` (grup baru mesh/glass)

**Interfaces:**
- Consumes: token iOS hibrida existing (`groupedL/D`, `surfaceL/D`, `labelL/D`, `secondaryL/D`, `separatorL/D`, `primaryL/D`, `fillL/D`, `onPrimaryD`).
- Produces (nama persis): `Ind.meshMintL=Color(0x4D9FD8C0)`, `Ind.meshPeachL=Color(0x42F2C894)`, `Ind.meshSkyL=Color(0x38A8C8EC)`, `Ind.meshEmeraldD=Color(0x800E4B44)`, `Ind.meshTealD=Color(0x730A3B35)`, `Ind.meshGoldD=Color(0x1FC9A227)`, `Ind.glassFillL=Color(0x9EFFFFFF)`, `Ind.glassFillSoftL=Color(0x73FFFFFF)`, `Ind.glassFillD=Color(0x14FFFFFF)`, `Ind.glassFillSoftD=Color(0x0AFFFFFF)`, `Ind.glassBorderL=Color(0xA6FFFFFF)`, `Ind.glassBorderD=Color(0x29FFFFFF)`, `Ind.glassBarL=Color(0x8CFFFFFF)`, `Ind.glassBarD=Color(0x73000000)`, `Ind.segmentThumbDark=Color(0xFF48484A)`. Widget `MeshBackground({super.key})` dan fungsi `BoxDecoration glassDecoration(BuildContext context, {double radius = 16})` di `lib/theme/glass.dart`. `AppTheme.light().appBarTheme.backgroundColor == Ind.glassBarL` dan dark sama dengan `Ind.glassBarD` sesudah task ini.

- [ ] **Step 1: Write the failing test**

Tambahkan grup `mesh dan kaca fondasi` ke `test/ios_chrome_test.dart`: assert nilai ARGB kesembilan token di atas persis; assert `AppTheme.light()/dark()` appBarTheme backgroundColor sama dengan `glassBarL/glassBarD`; assert pasangan kontras terburuk berikut terhitung dari komposit yang dibangun test sendiri dari token (blend mesh di atas base, lalu glassFill atau glassBar di atasnya): terang labelL di atas mint terburuk >= 4.5, terang secondaryL di atas mint terburuk >= 4.5, gelap labelD di atas emerald terburuk >= 4.5, gelap secondaryD di atas emerald terburuk >= 4.5, dan pasangan labelL/labelD yang sama di atas komposit glassBar (AppBar dan pill) >= 4.5 di kedua tema. Helper komposit memakai pewarnaan alpha standar per kanal sRGB (samakan metode dengan helper `_blend` yang sudah ada di file test bila tersedia, atau tulis helper lokal di grup ini).

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart`
Expected: FAIL compile (token baru belum ada). Di Termux tanpa flutter, catat deferred CI dan lanjut hanya setelah Step 1 mereferensikan nama baru.

- [ ] **Step 3: Implement token dan widget**

Di `Ind` tambahkan token-token di Interfaces persis nilai ARGB-nya, dikelompokkan komentar mesh/glass. Di `glass.dart` tambahkan `MeshBackground`: widget statis tanpa state berisi `ClipRect` + `Stack` dengan base `DecoratedBox` warna grouped per tema dan tiga blob `Positioned` lingkaran (ukuran 300-420dp, ditempatkan di sudut-sudut sesuai peran token) memakai `RadialGradient` dari warna token blob ke transparan; terang memakai blob L, gelap memakai blob D, dipilih dari `Theme.of(context).brightness`. Tambahkan `glassDecoration`: `BoxDecoration` dengan `LinearGradient` diagonal dari `glassFill` ke `glassFillSoft`, `border: Border.all(color: glassBorder per tema)`, `borderRadius: BorderRadius.circular(radius)`, tanpa shadow. Ubah `AppBarTheme.backgroundColor` kedua tema ke token `glassBar` masing-masing, sisanya (hairline shape, elevation 0, title style) tidak berubah.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart`
Expected: PASS. Lokal: `dart format` kedua file sumber + test (churn di luar hunk direvert), grep `BackdropFilter` di `lib/theme/glass.dart` nol hasil.

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_theme.dart lib/theme/glass.dart test/ios_chrome_test.dart
git commit -m "design: fondasi token mesh dan kaca iOS"
```

### Task 2: Segmented thumb melayang bersama dan migrasi semua call site

**Files:**
- Modify: `lib/widgets/tx_type_selector.dart`, `lib/theme/app_theme.dart` (hanya memakai ulang `Ind.segmentThumbDark` dari Task 1, tanpa edit nilai), call site: `lib/screens/beranda/beranda_screen.dart` (periode, sekitar baris 2247-2324), `lib/screens/budget/budgets_screen.dart` (warn sekitar 1210), `lib/screens/lainnya/ai_chat_screen.dart` (provider sekitar 971), `lib/screens/lainnya/bill_splits_screen.dart` (sekitar 789), `lib/screens/lainnya/debts_screen.dart` (sekitar 737), `lib/screens/lainnya/recurring_bills_screen.dart` (sekitar 549), `lib/screens/lainnya/settings_screen.dart` (6 site sekitar 319, 463, 562, 605, 675, 831), `lib/screens/laporan/reports_screen.dart` (flow sekitar 952), `lib/screens/workspace/invite_screen.dart` (role sekitar 350), `lib/screens/workspace/workspace_detail_screen.dart` (mode sekitar 398)
- Test: `test/ios_chrome_test.dart` (grup segmented diganti/diperluas), test existing yang mengikat segmented (`ls test/*segment* test/*chips*` oleh executor)

**Interfaces:**
- Consumes: token Task 1 (`Ind.fillL/D`, `Ind.surfaceL`, `Ind.segmentThumbDark`, `Ind.separatorL/D`, `Ind.labelL/D`, `Ind.secondaryL/D`), `SsrMotion.fast/curve`.
- Produces: `SsrSegmented<T>({super.key, required List<(T, String)> segments, required T? selected, required ValueChanged<T> onChanged, bool expand = false, bool enabled = true, bool embedded = false})` di `lib/widgets/tx_type_selector.dart`. Perilaku: kontainer `fill` token radius pill padding 2 (dilewati bila `embedded`); tiap segmen adalah `InkWell` tinggi total slot >= 44 dengan label 13/w600 (terpilih label token, lain sekunder token); thumb segmen terpilih adalah `AnimatedContainer` 150ms `SsrMotion.curve` berisi decorator pill warna permukaan terangkat + border separator alpha 0.6 + bayangan `BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.25 : 0.08), blurRadius: 8, offset: Offset(0, 2))`. `expand:true` membungkus tiap segmen dengan `Expanded`; default menyusut mengikuti label. `TxTypeSelector({required String value, required ValueChanged<String> onChanged})` tetap, dibangun dari `SsrSegmented<String>` dengan segmen `in/out/transfer` berlabel `tr('tx_in')/tr('tx_out')/tr('tx_transfer')` persis seperti sebelumnya.

- [ ] **Step 1: Inventaris call site final**

Run: `grep -rn "SegmentedButton" lib/screens lib/widgets`
Tabelkan 15 site di luar `tx_type_selector.dart` (Beranda 1, Budget 1, AI Chat 1, Bill Splits 1, Debts 1, Recurring 1, Settings 6, Laporan 1, Invite 1, Workspace Detail 1) dengan tipe nilai, label yang dipakai, selected sekarang, handler, dan mode layoutnya (expand bila duduk dalam kartu/lebar terbatas, intrinsic bila dalam scroll horizontal atau chip sebaris). Tabel ini menjadi acceptance migrasi Step 4.

- [ ] **Step 2: Write the failing test**

Ganti grup segmented lama di `test/ios_chrome_test.dart` dengan test perilaku berikut (nama dan assertion persis): (a) tap segmen kedua menembakkan callback dengan nilai segmen itu satu kali; (b) tap segmen yang sudah terpilih tidak menembakkan callback; (c) `selected: null` tidak menggambar thumb (tidak ada dekorasi segmen berwarna permukaan terangkat, diuji via tidak adanya `AnimatedContainer` dengan warna thumb di tree atau nilai decoration segmen terpilih kosong); (d) `enabled: false` tap tidak menembakkan callback; (e) tinggi hasil pump `TxTypeSelector` >= 44; (f) `TxTypeSelector` tap label Keluar (`tr('tx_out')`) menembakkan `'out'`.

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/ios_chrome_test.dart`
Expected: FAIL compile (`SsrSegmented` belum ada).

- [ ] **Step 4: Implement widget dan migrasi call site**

Implementasikan `SsrSegmented<T>` sesuai Interfaces, lalu migrasikan tiap site dari tabel Step 1 memakai mode dari tabel itu, dengan pemetaan nilai/label/handler 1:1. Khusus Beranda: pertahankan struktur satu kontainer luar berisi `SsrSegmented<String>` intrinsic `embedded:true` untuk day/week/month/year dengan `selected: null` saat calendar aktif, DAN pill calendar terpisah existing yang selalu menembakkan `onCalendarTap` (kode pill-nya dipertahankan, hanya sumber warna thumb/FG-nya dialihkan dari resolve `segStyle` lama ke token `Ind.surfaceL`/`Ind.segmentThumbDark`/label per tema, tanpa mengubah perilaku re-tap). Jurnal khusus Workspace Detail: site modenya memakai `enabled` mengikuti kondisi disabled existing di file itu (inventaris Step 1 mencatat kondisi persisnya; jangan mengubah kapan dia disabled). Setelah semua site migrasi, hapus `ssrSegmentedStyle` dan `ssrSegmentedContainer` dari `tx_type_selector.dart` bila grep membuktikan nol pemakai tersisa di `lib/`; bila masih ada pemakai sah yang belum termigrasi, task ini belum selesai.

- [ ] **Step 5: Run test to verify it passes**

Run: `flutter test test/ios_chrome_test.dart` dan test existing segmented/chips yang ditemukan Step 1.
Expected: PASS; grep `SegmentedButton` di `lib/screens lib/widgets` nol hasil sesudah migrasi. Lokal: `dart format` semua file disentuh dengan churn di luar hunk direvert.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/tx_type_selector.dart lib/screens/beranda/beranda_screen.dart lib/screens/budget/budgets_screen.dart lib/screens/lainnya/ai_chat_screen.dart lib/screens/lainnya/bill_splits_screen.dart lib/screens/lainnya/debts_screen.dart lib/screens/lainnya/recurring_bills_screen.dart lib/screens/lainnya/settings_screen.dart lib/screens/laporan/reports_screen.dart lib/screens/workspace/invite_screen.dart lib/screens/workspace/workspace_detail_screen.dart test/ios_chrome_test.dart
git commit -m "design: segmented thumb melayang bersama di semua call site"
```

### Task 3: Shell mesh, tab pill kaca, dan scaffold tab transparan

**Files:**
- Modify: `lib/screens/shell/main_shell.dart` (build sekitar 387-469, `_DockedNav` 676-739, `_NavBtn` 742-790), `lib/screens/beranda/beranda_screen.dart` (Scaffold ~1512, AppBar ~1515), `lib/screens/transaksi/transactions_screen.dart` (Scaffold/AppBar ~597), `lib/screens/budget/budgets_screen.dart` (tiga Scaffold/AppBar ~335-357), `lib/screens/laporan/reports_screen.dart` (Scaffold/AppBar ~1252)
- Test: `test/ios_chrome_test.dart` hanya bila assertion tema AppBar dari Task 1 perlu diperluas; verifikasi utama task ini grep + QA device Task 7

**Interfaces:**
- Consumes: `MeshBackground` dan token `glassBar/glassBorder` Task 1.
- Produces: struktur shell baru (privat di `main_shell.dart`): `Stack` berisi `MeshBackground` membungkus `Scaffold(backgroundColor: transparent, body: Column[OfflineBar, IndexedStack], bottomNavigationBar: pill)`. Pill adalah widget privat baru (nama mengikuti pola file, misalnya `_GlassTabPill`) dengan slot tab memakai `_NavBtn` yang diperbarui: `InkWell` mengisi `SizedBox` tinggi 60 penuh, ikon 24, label 10 (terpilih w600 primer, lain w500 sekunder), ripple di atas `Material` pill. Tombol + adalah lingkaran 48 primer di slot tengah selebar 56, memanggil `_openQuickActions` yang sama. `BerandaScreen` menerima callback yang sama persis seperti sekarang (`onCatat/onBudget/onLaporan/onProfil/onMangAi`).

- [ ] **Step 1: Inventaris override latar tab dan aksi AppBar**

Run: `grep -n "backgroundColor" lib/screens/beranda/beranda_screen.dart lib/screens/transaksi/transactions_screen.dart lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart` dan baca blok `Scaffold`/`AppBar` tiap file. Catat di report: (a) properti `backgroundColor` Scaffold per tab (Beranda `DribTokens.bgOf(context)` ~1513, Transaksi ~597, Budget tiga cabang ~335/345/355, Laporan ~1252); (b) override `AppBar.backgroundColor` per tab (Beranda `scaffoldBackgroundColor` ~1517, Transaksi/Budget/Laporan `Colors.transparent`); (c) daftar aksi AppBar Beranda dengan lebar targetnya untuk verifikasi 360dp (leading avatar, chat, gear, mask).

- [ ] **Step 2: Implementasikan mesh dan pill di shell**

Di `MainShell.build`: bungkus `Scaffold` existing dengan `Stack` berisi `MeshBackground` dan scaffold dengan `backgroundColor: Colors.transparent`. Hapus `Positioned` tombol + lama dari body `Stack`. Ganti `_DockedNav` menjadi pill: `SafeArea(top: false)` berisi `Padding(EdgeInsets.fromLTRB(16, 0, 16, 12))` lalu `Container` dekorasi kaca (gradasi `glassBar` tidak dipakai langsung sebagai warna solid: pakai `BoxDecoration` berisi `LinearGradient` dari `Ind.glassBarL/D` ke `Ind.glassFillSoftL/D` versi bar, radius pill, border `glassBorder`, satu `boxShadow` hero token) dengan `Material` transparan di dalamnya sebagai alas ripple, `SizedBox(height: 60)`, `Row` berisi tombol Beranda, Transaksi, slot tengah 56 berisi lingkaran + 48, Budget, Laporan. Urutan indeks dan semua pemanggilan `_select`/`_openQuickActions` tidak berubah. Glyph plus memakai `DuoIcon(AppIcons.add, size: 24)` dengan warna glyph per tema existing (putih terang, `Ind.onPrimaryD` gelap). `_OfflineBar`, `maskAmounts` builder, `IndexedStack`, dan seluruh fungsi non-visual shell tidak disentuh di luar region build dan widget nav.

- [ ] **Step 3: Transparankan scaffold empat tab dan normalisasi AppBar**

Di Beranda/Transaksi/Budget/Laporan: ubah `backgroundColor` Scaffold menjadi `Colors.transparent` dan hapus properti `backgroundColor` eksplisit dari widget `AppBar` tab tersebut agar `AppBarTheme` glassBar yang berlaku. Jangan sentuh `backgroundColor` widget lain (kartu, sheet, dialog) di file-file itu. Untuk Beranda, verifikasi lebar aksi AppBar dari inventaris Step 1: total lebar leading + tiga aksi harus < 360 dengan target masing-masing >= 44; bila perhitungan menunjukkan overflow, rapatkan hanya padding/spacing di antara aksi (target tetap >= 44) dan catat hitungannya di report; bila tidak overflow, tidak ada perubahan pada blok aksi.

- [ ] **Step 4: Verify**

Bacalah ulang blok `Scaffold` dan `AppBar` dari hasil edit pada keempat file tab, lalu jalankan: `grep -n "Positioned(" lib/screens/shell/main_shell.dart` untuk memastikan `Positioned` tombol + lama tidak tersisa (Positioned lain yang memang sudah ada sebelum task ini tidak dihitung), dan `grep -n "_DockedNav" lib/screens/shell/main_shell.dart` harus nol hasil. `dart format` parse-check keempat file tab plus main_shell.
Expected: keempat tab transparan di atas mesh, pill adalah satu-satunya bar bawah, tidak ada perubahan callback tab, dan hitungan lebar aksi AppBar Beranda dari Step 1 tercatat di report.

- [ ] **Step 5: Commit**

```bash
git add lib/screens/shell/main_shell.dart lib/screens/beranda/beranda_screen.dart lib/screens/transaksi/transaksi_screen.dart lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart
git commit -m "design: shell mesh dan tab pill kaca dengan tombol tambah menyatu"
```
Catatan executor: path transaksi yang benar adalah `lib/screens/transaksi/transactions_screen.dart`; jangan buat file baru dengan nama salah.

### Task 4: Permukaan kaca Beranda (hero specular, registry, dan tile)

**Files:**
- Modify: `lib/widgets/section_card.dart` (parameter dekorasi opsional), `lib/widgets/labeled_section_card.dart` (teruskan parameter yang sama), `lib/screens/beranda/beranda_screen.dart` (hero, kartu registry, tile pintasan)
- Test: `test/ios_chrome_test.dart` hanya bila assertion dekorasi sectionCard existing perlu diperluas untuk parameter baru

**Interfaces:**
- Consumes: `glassDecoration` Task 1, registry `kDashboardDefault` di `lib/services/dashboard_cards.dart`.
- Produces: parameter opsional `BoxDecoration? decoration` pada `SectionCard` dan `LabeledSectionCard` (termasuk varian `GlassLabeledCard` bila file itu membungkus `SectionCard`): bila diisi, dipakai menggantikan hasil `sectionCardDecoration` persis; bila null, perilaku existing byte-identical.

- [ ] **Step 1: Inventaris kartu Beranda**

Run: `grep -n "kDashboardDefault\|_periodBarsCard\|_heroGradient\|_HomeMenuRow\|DribCard(\|SectionCard(" lib/screens/beranda/beranda_screen.dart | head -60`
Petakan tiap id registry (`budget, fitur, utang, allowance, networth, streak, health, pace, nudge, insight, dream, level, calm, reminder`) ke widget pembangunnya di file Beranda, dan pisahkan yang bukan registry: hero saldo, kartu grafik periode, tile pintasan 4 menu, teks sapaan. Tabel ini masuk report dan menjadi acceptance task.

- [ ] **Step 2: Implementasikan parameter dekorasi**

Tambahkan `decoration` opsional ke `SectionCard` (dipakai sebelum fallback `sectionCardDecoration`) dan teruskan dari `LabeledSectionCard`/`GlassLabeledCard` bila konstruktornya membungkus `SectionCard`; bila varian kaca memakai container sendiri, tambahkan parameter yang sama di sana dengan semantik sama. Nol perubahan default.

- [ ] **Step 3: Terapkan kaca pada hero dan kartu registry**

Hero: pertahankan `_heroGradient(cardTheme)` dan semua isi dalamnya; dekorasi hero menjadi gradient existing ditambah `border: Border.all(color: glassBorder per tema)` dan bayangan hero token existing tetap satu-satunya shadow (bila dekorasi hero saat ini tidak berbentuk satu `BoxDecoration`, tambahkan border pada dekorasi yang sudah ada tanpa mengubah isian gradient). Kartu registry dan tile pintasan: ganti dekorasi permukaan akarnya menjadi `glassDecoration(context)` (radius mengikuti kartu asalnya) tanpa mengubah padding, margin, isi, urutan, visibilitas dari prefs, callback, atau mode Susun. `_periodBarsCard` tidak disentuh sama sekali (pengecualian solid tercatat di report).

- [ ] **Step 4: Verify**

Run: `grep -n "glassDecoration" lib/screens/beranda/beranda_screen.dart` dan baca ulang tabel Step 1 untuk memastikan tiap id registry yang ter-render saat ini berdekorasi kaca dan hero hanya berubah di bordernya. `dart format` parse-check ketiga file.
Expected: semua id registry yang punya widget pembangun memakai kaca, `_periodBarsCard` nol hunk, hero nol perubahan isi gradient.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/section_card.dart lib/widgets/labeled_section_card.dart lib/screens/beranda/beranda_screen.dart
git commit -m "design: kartu kaca Beranda dan highlight specular hero"
```

### Task 5: Kartu ringkasan kaca Budget, Laporan, dan Dompet

**Files:**
- Modify: `lib/screens/budget/budgets_screen.dart` (kartu tabungan), `lib/screens/laporan/reports_screen.dart` (header ringkasan), `lib/screens/dompet/wallets_screen.dart` (kartu total), `lib/screens/dompet/wallet_detail_screen.dart` (kartu ringkasan detail)
- Test: test existing budget/laporan/wallet yang ditemukan executor dengan `ls test/*budget* test/*report* test/*wallet*`

**Interfaces:**
- Consumes: `glassDecoration` Task 1, parameter `decoration` Task 4 bila kartu target adalah `SectionCard`/`LabeledSectionCard`.
- Produces: tidak ada API baru.

- [ ] **Step 1: Inventaris kartu target**

Run: `grep -n "SectionCard(\|LabeledSectionCard(\|DribCard(" lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart lib/screens/dompet/wallets_screen.dart lib/screens/dompet/wallet_detail_screen.dart`
Tandai persis: widget kartu tabungan Budget, widget header ringkasan Laporan, widget kartu total Dompet, widget kartu ringkasan di detail dompet (nama, teks/label di dalamnya, dekorasi akarnya saat ini). Bila kartu ringkasan detail dompet ternyata tidak ada sebagai kartu terpisah, catat itu sebagai temuan inventaris dan jangan membuat kartu baru.

- [ ] **Step 2: Terapkan dekorasi kaca per kartu**

Budget tabungan: pertahankan identitas gold lewat tint isian kaca: dekorasi memakai `glassDecoration` yang warnanya ditumpuk tint gold existing dengan alpha rendah, atau bila struktur kartunya sudah memakai permukaan gold solid, pertahankan isian gold-nya dan hanya ganti bordernya ke `glassBorder` per tema; pilih yang pertama hanya bila teks di atasnya tetap lolos pasangan kontras bagian 5 spec (hitung dan catat rasionya). Laporan: header ringkasan memakai `glassDecoration`. Dompet total dan ringkasan detail: memakai `glassDecoration` melalui parameter Task 4 atau container langsung mengikuti struktur existingnya. Isi, angka, label, dan callback semua kartu tidak berubah; kartu budget per kategori, rekap baris, dan daftar dompet tidak disentuh.

- [ ] **Step 3: Verify**

Run: grep `glassDecoration` pada keempat file sesuai tabel Step 1, `dart format` parse-check keempatnya, dan test existing yang ditemukan di Step 1 files.
Expected: tepat kartu-kartu tabel yang berubah dekorasinya, nol perubahan isi dan callback.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/budget/budgets_screen.dart lib/screens/laporan/reports_screen.dart lib/screens/dompet/wallets_screen.dart lib/screens/dompet/wallet_detail_screen.dart
git commit -m "design: kartu ringkasan kaca Budget Laporan Dompet"
```

### Task 6: DESIGN.md material kaca, versi, changelog, dan catatan proyek

**Files:**
- Modify: `DESIGN.md`, `pubspec.yaml`, `lib/utils/app_info.dart`, `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`
- Test: `test/changelog_parse_test.dart` dan test parity strings existing (nama persis dari `ls test/*changelog* test/*string*`)

**Interfaces:**
- Consumes: keadaan kode hasil Task 1-5 di HEAD branch ini.
- Produces: rilis siap push dengan versi `2.86.0+316`.

- [ ] **Step 1: Perbarui DESIGN.md**

Baca DESIGN.md saat ini dari HEAD, lalu tambahkan/ubah hanya bagian materialnya: sub-bagian arah aktif ditambah paragraf bahwa di atas fondasi iOS hibrida ada lapisan glass terukur 2026-12-15 (mesh statis token bagian 5 spec, daftar permukaan kaca tertutup, tanpa `BackdropFilter` di rilis ini dengan alasan performa, override dosis antislop tercatat), tab bar kini pill kaca melayang dengan tombol + di dalamnya, segmented kini thumb melayang bersama. Palet dan aturan lama yang bertentangan (tab bar datar solidar, grabber 36x5 lama bila tertulis, bayangan hero saja) diselaraskan ke kode hasil Task 1-5. Jangan menulis ulang seluruh file di luar bagian yang berubah arah materialnya.

- [ ] **Step 2: Bump versi dan changelog**

Ubah `pubspec.yaml` menjadi `version: 2.86.0+316` dan `AppInfo.version` menjadi string identik. Tambahkan entri teratas mengikuti pola file changelog saat ini (judul versi, isi user-facing berbahasa Indonesia tentang tampilan kaca baru di terang dan gelap, tab bar baru, dan segmented baru; tanpa klaim fitur data baru), dan sesuaikan baris versi terpasangnya mengikuti pola entri di atasnya.

- [ ] **Step 3: Catat proyek dan verify lokal**

Tambahkan entri status di `AGENTS.md` dan baris changelog di `AUDIT.md` bagian 7 mengikuti format entri terakhir tiap file, merujuk spec dan plan glass ini. Verifikasi lokal: `grep "^version:" pubspec.yaml` dan `grep "static const String version" lib/utils/app_info.dart` menunjukkan string identik 2.86.0+316; `git diff --stat` pada task ini hanya berisi file daftar task ini. Audit grep final rilis: `grep -rn "BackdropFilter" lib/` nol hasil kode (komentar penjelas pola boleh ada dan dicatat), `grep -rn "Cupertino" lib/` nol hasil kode baru, dan inventaris site `showDragHandle: false` hanya pada rute transparan ber-grabber kustom sesuai daftar Task 3.

- [ ] **Step 4: Commit**

```bash
git add DESIGN.md pubspec.yaml lib/utils/app_info.dart assets/changelog_id.md AGENTS.md AUDIT.md
git commit -m "design: material kaca di DESIGN.md, versi 2.86.0+316, changelog"
```

### Task 7: Final review gate, merge lokal, push, CI, dan APK

**Files:**
- Tidak ada file baru kecuali commit perbaikan dari loop CI (file mengikuti log CI)

**Interfaces:**
- Consumes: branch `feat/glass-premium` lengkap Task 1-6.
- Produces: `main` lokal berisi merge branch ini, lalu origin main berisi commit yang sama sesudah push atas pilihan finishing owner, dan APK `SSR-SPACE-2.86.0-316-arm64.apk` di `/sdcard/Download/SSR-SPACE/`.

- [ ] **Step 1: Whole-branch final review sebelum merge**

Controller menjalankan final review atas seluruh diff branch (bukan executor task ini): bila ada temuan Critical/Important, satu fix subagent mengerjakan seluruh daftar temuan dalam satu wave, lalu satu scoped re-review. Residual yang masih terbuka dicatat sebagai parked dengan ruling di ledger dan dibawa ke pilihan finishing owner. Langkah merge pada Step 2 tidak dijalankan sebelum gate ini selesai.

- [ ] **Step 2: Merge lokal ke main**

```bash
git checkout main
git pull --ff-only origin main
git merge --ff-only feat/glass-premium
```
Bila fast-forward tidak mungkin karena origin/main bergerak selama pengerjaan, berhenti dan laporkan; jangan memaksa strategi merge lain tanpa ruling baru. Bila checkout utama membawa perubahan lokal tak ter-commit (misalnya catatan docs dari sesi sebelumnya), berkas yang identik dengan versi branch boleh dibuang setelah hash-nya dibuktikan sama persis; selain itu berhenti dan tanyakan.

- [ ] **Step 3: Push dan pantau CI sampai hijau**

```bash
git push origin main
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```
Bila run merah, baca `--log-failed`, perbaiki dalam commit kecil `fix: ...` di main dengan versi tetap 2.86.0+316 (belum ada APK terbit dari run hijau mana pun), push lagi, dan ulangi langkah ini sampai analyze, test, build, dan upload rilis rolling semuanya hijau.

- [ ] **Step 4: Unduh dan verifikasi APK**

```bash
gh release download ci-apk -p "SSR-SPACE-2.86.0-316-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber
ls -l /sdcard/Download/SSR-SPACE/SSR-SPACE-2.86.0-316-arm64.apk
python3 -c "import zipfile; z=zipfile.ZipFile('/sdcard/Download/SSR-SPACE/SSR-SPACE-2.86.0-316-arm64.apk'); print('zip ok', len(z.namelist()), 'entries'); print('bad:', z.testzip())"
```
Expected: file ada, ukuran dilaporkan apa adanya, `testzip()` mengembalikan None. Jangan pernah unduh rilis tanpa pola `-p`.

- [ ] **Step 5: Handoff QA device**

Sampaikan daftar screenshot dari spec bagian 10 butir 5 (Beranda terang/gelap termasuk keempat varian hero, Transaksi dan sheet input, Budget, Laporan, Dompet, Profil/Pengaturan, Lock PIN, skala font 1.3 di Beranda dan Pengaturan) sebagai gate visual owner. Jangan klaim tampilan terverifikasi sebelum screenshot itu diperiksa; temuan dari sana masuk fix wave berikutnya dengan bump patch sesuai aturan proyek.
