# Rombakan UI/UX iOS Hibrida SSR, Dua Tema (2026-12-15)

Status: disetujui owner 2026-12-15 setelah builder check. Keputusan owner: hibrida SSR-iOS, eksekusi big bang satu rilis, hero saldo tetap gradient, palet kedua campuran terpetakan. Rincian amendemen builder-check di bagian 16.
Target rilis: satu rilis big bang, versi naik sekali ke 2.85.0+315 (pubspec + AppInfo + changelog, dikonfirmasi plan).
Branch usul implementasi: `feat/ios-hybrid`, commit lokal per area, satu kali push ke main di akhir.

## 1. Intent dan alasan

Owner meminta rombakan total design UI/UX di kedua tema (terang dan gelap) ala iOS style, lalu memilih arah hibrida SSR-iOS dan eksekusi big bang.

Arah aktif proyek sekarang bertumpuk dan saling menggantikan di atas kertas: revisi Industrial iOS (2026-10-14, `DESIGN.md:47`, chrome netral `#F2F2F7`/`#000` + aksen biru iOS, warna uang tetap) lalu Paper Ledger 2026-11-21 (`DESIGN.md:7`, kertas hangat `#F5F4EF`/`#0C0D0B`, primer emerald), tetapi Paper Ledger baru tahap 1, token + Beranda (`DESIGN.md:19`). Layar lain masih memakai komponen lama. Spec ini menetapkan satu arah aktif pengganti dan menyelesaikan konflik itu: chrome mengikuti pola iOS, identitas SSR (emerald, rust, gold, merk dompet, ikon Coolicons, Plus Jakarta Sans) tetap.

Catatan antislop R-30: meniru Apple hanya dilarang bila tidak diminta owner. Di sini owner meminta eksplisit, jadi pengecualian berlaku dan dicatat. Teknik yang dipakai tetap wajib lulus purpose test R-31, alasan satu baris ditulis di spec ini.

Design Read: aplikasi keuangan phone-first untuk pemakai Indonesia, mode Operate (pengguna menyelesaikan tugas catat, pantau, atur), bahasa visual = chrome iOS yang tenang dengan identitas buku kas SSR. Dial tetap ENERGY 1 / RHYTHM 2 / MOTION 1.

## 2. Goals, non-goals, anti-goals

Goals:

1. Kedua tema (terang, gelap) terasa satu sistem iOS hibrida di semua 47 layar, bukan hanya token.
2. Struktur iOS yang terlihat: latar grup + kartu inset datar, hairline separator, Large Title di tab akar, tab bar datar translusen semu, segmented control kontainer abu + thumb permukaan, switch gaya iOS, sheet dengan grabber, baris setinggi minimal 44.
3. Identitas SSR utuh: primer emerald, warna arti uang, monogram brand dompet, ikon Coolicons, font Plus Jakarta Sans, nominal tabular.
4. Semua pasangan teks lolos WCAG AA di kedua tema (angka di bagian 5).
5. Nol perubahan perilaku produk: data, service, auth, Supabase, SQL, navigasi tujuan, dan logika input tidak disentuh.

Non-goals:

1. Bukan Cupertino literal: tidak ada CupertinoApp, CupertinoPageRoute, atau penggantian widget Material per widget. Alasan: churn dan risiko perilaku Android terbesar, diciutkan di pendekatan yang ditolak.
2. Bukan iOS HIG murni: systemBlue tidak menjadi primer, kertas dan emerald tidak dibuang dari identitas.
3. Tidak ada dep pub baru, migration baru, atau perubahan copy/strings. Kunci i18n yang ada dipakai ulang termasuk label Mang AI yang berpindah tempat.
4. Tidak ada perubahan ikon launcher, aset splash, atau ilustrasi. Aset Coolicons yang ada dipakai ulang.
5. Tidak ada perubahan struktur informasi: tab tetap Beranda, Transaksi, Budget, Laporan, Profil tetap route dari avatar, tombol + tetap membuka sheet Aksi Cepat yang sama.

Anti-goals (hasil gagal meski kode selesai):

1. Terlihat seperti clone iPhone polos tanpa identitas SSR (swap logo, hilang karakter).
2. Satu tema bagus, tema lain pecah kontras atau permukaan menyatu tak terbaca.
3. Layout overflow di lebar 360dp atau font scale 1.3, terutama TxRow, NavTile, grouped section baru.
4. Ada AppBar action yang hilang atau dobel setelah header diganti Large Title.
5. Logika TxInputSheet, PIN pad, scan, atau voice berubah perilaku karena chrome disentuh terlalu dalam.

## 3. Constraints

1. Stack tetap Flutter MaterialApp + `AppTheme.light()` / `AppTheme.dark()` di `lib/main.dart:239`, mode gelap/terang mengikuti `themeEffective` yang ada. Widget Cupertino satuan tidak dilarang bila plan membuktikannya aman, tetapi bukan strategi utama spec ini.
2. SF Pro tidak boleh dibundel (proprietary Apple). Font tetap Plus Jakarta Sans dari `assets/fonts/` (jalan offline, dirancang untuk teks Indonesia). Hierarki ala iOS dicapai lewat skala dan bobot, bukan font SF.
3. Tidak ada BackdropFilter blur real-time. Keputusan lama di `lib/theme/glass.dart:6` menghapus blur demi performa GPU di HP kelas bawah. Tab bar translusen disimulasikan dengan warna solid alpha + hairline atas. Ini satu-satunya elemen semu kaca (dosis R-10: maksimal 1 sampai 2 elemen).
4. Ripple Material dan tombol back Android tetap. Hibrida sadar platform: bentuk dan bahasa visual iOS, affordance sentuh Android dipertahankan. Dicatat sebagai batas sadar, bukan kekurangan yang disembunyikan.
5. `flutter` tidak terpasang di Termux. Verifikasi lokal terbatas pada `dart` untuk logika murni. Bukti utama = CI (analyze wajib 0, test, build APK) + screenshot device user. CI proyek fatal bahkan untuk issue info 1 baris, jadi big bang wajib dipecah menjadi commit lokal kecil per area di branch untuk isolasi error, meski rilisnya satu kali.
6. Aturan proyek: tiap push naikkan version di `pubspec.yaml` dan `AppInfo.version` secara identik, tambah entri `assets/changelog_id.md`; docs dicatat lokal dan digabung ke commit berikutnya, tidak commit docs sendirian.
7. API widget bersama lama dipertahankan 1:1 bila memungkinkan, supaya perubahan fondasi menyebar tanpa edit besar per pemanggil. Pengecualian hanya bila spec menyebutkannya.

## 4. Pendekatan dan keputusan owner

### 4.1 Makna ala iOS (dipilih owner: hibrida SSR-iOS)

1. Hibrida SSR-iOS (DIPILIH): chrome iOS (grouped inset list, Large Title, tab bar datar, segmented iOS, sheet grabber) dengan primer emerald SSR dan warna arti uang tetap. Tradeoff: bukan iOS persis, tetapi identitas utuh dan transisi dari Paper Ledger tahap 1 mulus.
2. iOS HIG murni (ditolak): systemBlue `#007AFF`/`#0A84FF` sebagai primer, latar grup Apple persis. Tradeoff: paling iOS, tetapi emerald identitas dan semua penyesuaian AA untuk emerald hilang, warna aksi bertabrakan dengan warna masuk.
3. Cupertino literal (ditolak): ganti Material ke Cupertino satu per satu. Tradeoff: paling persis iOS di permukaan, tetapi risiko perilaku Android (back, text field, dialog, menu, date picker), churn 47 layar, dan perawatan ganda paling tinggi.

### 4.2 Cara bangun (dipilih owner: big bang, menimpa rekomendasi)

1. Fondasi bertahap per rilis (rekomendasi agent, DITOLAK owner): fondasi + pilot Beranda dirilis dulu, layar menyusul per batch dengan screenshot gate. Lebih aman, tetapi owner ingin semua berubah dalam satu rilis.
2. Big bang satu rilis (DIPILIH owner): semua layar selesai, satu kali push, satu versi. Risiko diterima owner secara eksplisit: CI merah sulit diisolasi, kesalahan arah baru ketahuan di screenshot akhir, rollback semua atau tidak sama sekali.
3. Token saja (ditolak sebagai scope akhir): hanya nilai token diganti, layout layar tidak disentuh. Dianggap setengah rombakan. Hanya layak sebagai langkah internal pertama di dalam big bang.

Interpretasi big bang yang mengikat spec ini: satu rilis dan satu bump versi, tanpa rilis antara. Di dalam pengerjaan, commit lokal per area di branch `feat/ios-hybrid` tetap wajib (fondasi, shell, Beranda, tab, auth, workspace, hub, sheets) agar error CI lokal dan review diff bisa diisolasi sebelum push. Checkpoint screenshot Beranda di tengah pengerjaan bersifat opsional bila owner tersedia, bukan gate rilis.

Risiko yang diterima dan mitigasinya:

1. CI merah berantai karena lint info fatal. Mitigasi: commit kecil per area, `dart format` tiap file disentuh, grep audit sebelum push, push hanya saat branch lokal bersih secara logika yang bisa dicek `dart`.
2. `lib/widgets/tx_input_sheet.dart` (1989 baris) regresi diam-diam. Mitigasi: hanya chrome yang disentuh (permukaan sheet, segmented, baris tanggal, tombol, key numpad), nol ubah resolver, validasi, prefill OCR/voice/quick, dan fokus numpad.
3. Label seksi pindah ke luar kartu (`LabeledSectionCard`) mengubah tinggi konten dan berisiko overflow 360dp. Mitigasi: header seksi 13sp satu baris dengan ellipsis, jarak keluar dihitung dalam inventory pemanggil di plan, QA device mencakup font scale 1.3.
4. Kesalahan arah baru terlihat di akhir. Mitigasi: urutan kerja internal menempatkan Beranda + shell + Settings sebagai pola acuan visual pertama, dan daftar QA screenshot light+dark disiapkan di plan agar pemeriksaan akhir cepat.

## 5. Token desain kedua tema

Field `Ind` di `lib/theme/app_theme.dart:42` dipertahankan sebagai kelas token (nama kelas tetap `Ind` untuk membatasi churn import), field diganti nama dan nilai sebagai berikut. Rename field wajib karena nama lama (`blue` untuk emerald, `scaffold` untuk kertas) aktif menyesatkan dan sudah menjadi sumber konflik doktrin di `DESIGN.md`.

Rename mapping (compile error akan menangkap semua pemakai bila ada yang terlewat):

| Field lama | Field baru | Terang baru | Gelap baru | Alasan satu baris |
|---|---|---|---|---|
| `scaffoldL` | `groupedL` | `#F2F2F7` | n/a | Latar grup iOS memisahkan permukaan kartu tanpa bayangan (hierarki R-31) |
| `scaffoldD` | `groupedD` | n/a | `#000000` | Grup iOS gelap, hitam pekat hemat layar HP dan pisah jelas dari kartu `#1C1C1E` |
| `card2L` | `surfaceL` | `#FFFFFF` | n/a | Permukaan kartu di atas grup |
| `surfaceD` | `surfaceD` (tetap) | n/a | `#1C1C1E` | Permukaan kartu gelap iOS |
| `ink` | `labelL` | `#1C1C1E` | n/a | Teks utama terang |
| `inkD` | `labelD` | n/a | `#F2F2F7` | Teks utama gelap |
| `secondaryL` | `secondaryL` (tetap) | `#636366` | n/a | Sekunder terang, naik dari `#565A52` agar AA di atas grup (5.37) |
| `secondaryD` | `secondaryD` (tetap) | n/a | `#98989D` | Sekunder gelap iOS (7.31 di hitam, 5.93 di permukaan) |
| `lineL` | `separatorL` | `#C6C6C8` | n/a | Hairline terang iOS |
| `lineD` | `separatorD` | n/a | `#38383A` | Hairline gelap iOS |
| `blue` | `primaryL` | `#0E4B44` (nilai tetap) | n/a | Primer emerald SSR, bukan biru |
| `blueD` | `primaryD` | n/a | `#5FCBB0` (nilai tetap) | Primer gelap terang di atas hitam (10.66) |

Token tambahan baru di `Ind` atau setara:

1. `fillL = Color(0x1F767680)` dan `fillD = Color(0xFF2C2C2E)`: isian input, search, dan kontainer segmented iOS. Alasan: permukaan inset terbaca tanpa border (hierarki isian vs kartu).
2. `onPrimaryD = Color(0xFF000000)`: teks tombol primer gelap di atas `primaryD`.
3. Token destruktif memakai peran teks rust yang sudah lolos AA: terang `AppColors.rust` `#B23A2E` (5.94 di putih), gelap `#E88A79` (6.76 di permukaan, 8.34 di hitam). System red `#FF3B30` hanya 3.55 di putih dan DILARANG untuk teks (R-25). Boleh untuk fill grafik besar non-teks bila sudah ada di token grafik. Chip danger memakai tint per tema agar tidak rusak oleh token error gelap: terang tetap teks `#B23A2E` di atas `chipWarnBg` `#F6E4E1` (4.83), gelap teks `#E88A79` di atas tint baru `chipWarnBgDark` = `#E88A79` dengan alpha 0.16 di atas permukaan kartu (efektif `#3D2E2D` di atas `surfaceD`, rasio 5.13; di atas grup hitam blend lebih gelap sehingga rasio lebih tinggi). Token chip danger tidak boleh membaca `scheme.error` langsung.
4. Warna arti uang tidak berubah: masuk mengikuti primer per tema, keluar token rust terang/gelap di atas, tabungan gold existing (`AppColors.gold`, `goldSoft`, chip surplus existing). Pasangan chip existing yang tercatat lolos AA di `DESIGN.md:52` dipertahankan.
5. Warna brand dompet di `wallet_brand.dart` dan warna slot kategori di meta kategori tidak berubah. Warna ini adalah data identitas, bukan chrome.
6. Palet kedua di luar `Ind` (keputusan owner: campuran terpetakan). Aturan per grup:
   - `AppColors.emeraldBright` `#45B79B` dipensiunkan. Pemakai teks aksen gelapnya dimigrasi ke `primaryD` (`budgets_screen.dart:521` adalah pola yang harus berubah dengan pasangan terang `primaryL`).
   - Token teks `successText` dan `errorText` dipensiunkan sebagai token teks. Peran teks sukses mengikuti primer per tema, peran teks destruktif mengikuti token butir 3 per tema. Fill non-teks `success` `#1E7A5F` dan `error` `#C0503F` boleh dipertahankan hanya untuk grafik/ikon besar (ambang grafis 3.0 di permukaan tempatnya), bukan untuk teks.
   - `DribTokens.blueLight` `#E7ECE6` dipensiunkan. Pemakainya dimigrasi ke token fill/permukaan per tema (inventaris pemakai wajib di plan).
   - Fill identitas `purple`/`pink` beserta bg pastelnya dan fill `accentOrange` dipertahankan sebagai pengecualian identitas (monogram dompet, avatar org, badge laporan, badge kecil). Pengecualian ini hanya untuk fill dan glyph, bukan untuk teks biasa. Semua pemakaian teks di atas tint grup ini wajib diaudit plan per pemakaian: pasangan terukur hari ini gagal di teks pink di atas `pinkBg` (3.72), teks `purple` di atas `purpleBg` (4.38), dan `accentOrangeText` `#D97316` di atas `accentOrangeBg` (2.81). Plan wajib membuat varian teks yang lebih gelap sehue untuk pasangan yang dipakai sebagai teks sampai mencapai minimal 4.5 di atas bg aktualnya, tanpa mengubah fill identitas. Glyph putih di atas fill jenuh adalah grafis dengan ambang 3.0 (putih di `purple` 5.76, di `pink` 4.77, keduanya lolos).
   - Komentar token di `dribbble_tokens.dart` ditulis ulang agar pengecualian di atas tercatat sebagai keputusan, bukan sisa tak sengaja.

Mirror di `DribTokens` (`lib/theme/dribbble_tokens.dart:17`): `bg` mengikuti `groupedL`, `card` tetap putih, `bgOf` gelap `#000000`, `cardOf` gelap `#1C1C1E`, `navy`/`label` terang `#1C1C1E`, `textSecondary` mengikuti `secondaryL`, `border` mengikuti `separatorL`, `primary` tetap `#0E4B44`, `primaryStrong` tetap `#0A3B35`. Akses `bgOf`/`cardOf`/`inkOf`/`secondaryOf`/`borderOf`/`primaryOf` dipertahankan 1:1.

Bukti kontras (dihitung dari hex di atas, rasio luminance relatif):

| Pasangan | Rasio | Status AA normal 4.5 |
|---|---|---|
| Label terang di putih | 17.01 | Lolos |
| Label terang di grup `#F2F2F7` | 15.25 | Lolos |
| Sekunder terang `#636366` di putih | 5.99 | Lolos |
| Sekunder terang di grup | 5.37 | Lolos |
| Primer emerald di putih | 9.96 | Lolos |
| Putih di primer emerald (tombol) | 9.96 | Lolos |
| Emerald di grup terang | 8.93 | Lolos |
| Label gelap `#F2F2F7` di permukaan | 15.25 | Lolos |
| Label gelap di hitam | 18.82 | Lolos |
| Sekunder gelap di hitam | 7.31 | Lolos |
| Sekunder gelap di permukaan | 5.93 | Lolos |
| Primer gelap `#5FCBB0` di hitam | 10.66 | Lolos |
| Primer gelap di permukaan | 8.63 | Lolos |
| Hitam di primer gelap (tombol gelap) | 10.66 | Lolos |
| Rust teks terang di putih | 5.94 | Lolos |
| Rust teks gelap `#E88A79` di permukaan | 6.76 | Lolos |
| Teks chip danger gelap `#E88A79` di tint alpha 16% atas permukaan | 5.13 | Lolos |
| Teks chip danger terang `#B23A2E` di `#F6E4E1` | 4.83 | Lolos |

Pasangan teks lain yang muncul di chrome baru (chip status, badge, grafik) wajib dihitung ulang di plan bila tokennya berubah, dan tidak boleh turun di bawah 4.5 untuk teks normal atau 3.0 untuk teks besar/grafik.

## 6. Tipografi, radius, gerak

Font family tetap `PlusJakartaSans` untuk semua teks UI (`SsrFonts` di `lib/theme/app_theme.dart:98`), Anton hanya wordmark brand existing, PhosphorFill hanya intro existing. Tidak ada font baru.

Skala diperbarui per slot `TextTheme` yang ada supaya pemakai lama ikut berubah tanpa edit per layar:

| Slot / peran | Ukuran/bobot baru | Pemakaian |
|---|---|---|
| Large Title | 32, w700, letterSpacing -0.4 | Tab akar dan judul layar utama, tab baru di `SsrLargeTitleBar` |
| `displaySmall` | 32, w700, letterSpacing -0.5 | Nominal hero besar dan display existing |
| `titleLarge` | 22, w600, letterSpacing -0.3 | AppBar dan judul layar, nilai AppBar existing dipertahankan |
| `titleMedium` | 17, w600 | Headline iOS, judul seksi kartu dan baris penting |
| `titleSmall` (baru didefinisikan) | 15, w600 | Subhead |
| `bodyLarge` | 16, w400, height 1.45 | Body utama (ukuran tetap, height dirapikan) |
| `bodyMedium` | 14, w400, height 1.4 | Body padat existing, ukuran tetap agar daftar padat tidak pecah |
| `bodySmall` | 13, w400, warna `secondaryL/D` | Footnote, subjudul baris dan header seksi grup |
| `labelLarge` | 14, w600 | Label tombol kecil existing; tombol primer tetap 15/w600 di temanya |

Uang selalu `FontFeature.tabularFigures()` lewat `rp()`/`amt()`. Nominal hero Beranda 34/w700 tracking rapat mengikuti pola Paper Ledger tahap 1 (`DESIGN.md:15`), sisanya token `money*` existing dipertahankan ukurannya.

Radius di `SsrRadius`: `card` 20 menjadi 16 (kartu grup), `hero` 24 menjadi 20, `input` 14 menjadi 10, `tile` 14 menjadi 10, `button` 14 tetap, `chip` 8 tetap, `pill` 999 tetap hanya untuk status/tag dan tab terpilih bila perlu. Satu set radius konsisten (R-11): pill tidak dipakai untuk kartu, input, atau sheet.

Gerak tetap MOTION 1: durasi existing 150/200/250ms dengan `easeOutCubic` di `SsrMotion`. Transisi halaman dan sheet memakai bawaan Flutter. Tidak ada animasi loop baru. Tujuan gerak hanya umpan balik tekan, buka/tutup sheet, dan ganti konten loading (R-19).

## 7. Tema komponen global (AppTheme light/dark)

Perubahan di `AppTheme.light()` dan `AppTheme.dark()` di `lib/theme/app_theme.dart:107`, simetris di kedua tema kecuali nilai token bagian 5:

1. `ColorScheme`: primary/onPrimary/surface/onSurface/outline mengikuti token baru, error mengikuti token destruktif per tema (bukan `AppColors.rust` yang sama untuk gelap). Surface container bawaan Material tidak boleh bocor sebagai warna kartu baru; kartu memakai token permukaan eksplisit lewat widget bersama.
2. `scaffoldBackgroundColor`: grup per tema.
3. `AppBarTheme`: background grup, foreground label, elevation 0, centerTitle false, title 22/w600. Tambahkan `shape` garis bawah hairline separator selebar penuh, karena AppBar subhalaman iOS dibatasi hairline dari tepi ke tepi. Tinggi standar dipertahankan.
4. Tombol: `ElevatedButton` filled primer onPrimary, radius 14, tinggi minimal 48, teks 15/w600 (existing dipertahankan). `OutlinedButton` border separator, foreground label. `TextButton` foreground primer per tema. Tidak ada gradient dan tidak ada glow pada tombol (R-13).
5. Input: filled `fillL/fillD`, radius 10, tanpa border existing, border fokus primer 1.5 sampai 2, hint dan label floating memakai sekunder, contentPadding existing. Cursor mengikuti scheme primary. Ini meniru field inset iOS dan juga membuat field di dalam kartu grup tetap terbaca karena fill berbeda dari permukaan kartu.
6. `SwitchTheme`: track terpilih warna primer, thumb terpilih putih, outline track transparan di semua state (`trackOutlineColor`), track tidak terpilih fill sekunder alpha di atas permukaan. Tanpa widget switch custom pada rilis ini (keputusan builder di bagian 12). Bentuk switch Material3 (track kapsul, thumb lingkaran) cukup dekat ke iOS untuk chrome hibrida.
7. `SliderTheme` (hanya sedikit pemakai): thumb primer, track aktif primer, track tidak aktif fill/separator, overlay primer alpha rendah.
8. `BottomSheetTheme`: background permukaan, shape sudut atas radius 20, `showDragHandle: true`, drag handle warna sekunder alpha. Sheet kustom ber-background transparan wajib menggambar grabber sendiri yang setara (sudah ada pola di `_QaSheet`).
9. `DialogTheme`: background permukaan, shape radius 14, judul dan isi mengikuti text theme. Aksi destruktif di call site memakai token destruktif bagian 5.
10. `SnackBarTheme`: floating, radius 14, terang background label `#1C1C1E` teks putih, gelap background `#F2F2F7` teks hitam, margin standar.
11. `DividerTheme`: thickness 0.5 logically, warna separator per tema, space 1. Hairline dalam baris grup memakai Divider dengan indent bagian 8, bukan Container height 1 manual.
12. `ListTileTheme`: minTileHeight 44 (dari 52) supaya baris iOS rapat konsisten. Baris dua baris tetap tumbuh mengikuti konten.
13. `ProgressIndicatorTheme`: warna primer per tema (existing).
14. `SearchBarTheme` dan `DropdownMenuTheme` bila API Flutter saat ini mendukung tanpa pertaruhan: background fill, elevation 0, radius 10 untuk search; menu dropdown background permukaan radius 14. Bagian plan wajib memverifikasi API versi Flutter CI sebelum menulis field ini memakai docs, bukan menebak.
15. `ChipTheme`/`SegmentedButtonTheme` global hanya bila tidak bertabrakan dengan style eksplisit call site. Sumber kebenaran segmented tetap fungsi `ssrSegmentedStyle` bagian 8 karena 8 file memakainya secara eksplisit.

## 8. Widget bersama: kontrak baru

Prinsip: ubah internal widget bersama dulu, API tetap, perilaku dan callback tetap. File lama yang disebut adalah titik ubah, bukan file baru. Satu-satunya widget terstruktur baru yang diizinkan spec ini adalah header Large Title dan tombol back iOS, itu pun ditempatkan di file widget bersama yang sudah ada agar daftar file tidak meledak.

### 8.1 Kartu grup dan seksi

1. `sectionCardDecoration` di `lib/widgets/section_card.dart:34` menjadi dekorasi kartu grup: warna permukaan, radius 16, TANPA bayangan, tanpa border bawaan (kontras permukaan vs grup sudah cukup di kedua tema). Parameter `color`/`borderColor` call site dipertahankan. Satu-satunya shadow yang tersisa di sistem: hero melayang dan tombol + shell. Alasan: elevasi hanya penanda konten melayang, bukan penanda semua kartu (R-12).
2. `SectionCard` memakai dekorasi yang sama, nol ubah API.
3. `LabeledSectionCard` dan `GlassLabeledCard` di `lib/widgets/labeled_section_card.dart:11`: label PINDAH ke luar kartu, menjadi header seksi di atas kartu dengan gaya footnote 13 sekunder, padding kiri 4 mengikuti tepi kartu grup iOS, ikon opsional existing tetap di kiri label ukuran 14 primer. Jarak header ke kartu 8. Isi dibungkus kartu grup datar radius 16. API (label/icon/children/margin/color/borderColor) tetap 1:1. Alasan: di iOS, label seksi adalah penjelas kelompok, bukan isi kartu (hierarki).
4. Separator antar baris: bila `children` lebih dari satu dan berisi baris, plan menginventarisir semua call site `LabeledSectionCard`/`GlassLabeledCard` lalu memilih mekanisme (interleave Divider indent 16 di dalam widget, atau wrapper baris eksplisit di call site). Kebutuhan hasil yang mengikat: hairline 0.5 separator dengan indent 16 di kiri dan kanan di antara baris, tidak ada hairline setelah baris terakhir, tidak ada hairline untuk konten tunggal. Mekanisme adalah keputusan builder bagian 12, hasil visualnya bukan.
5. `DribCard` di `lib/widgets/drib_card.dart:21` menjadi datar: permukaan `cardOf` mengikuti token baru, radius `cardRadius` yang diselaraskan ke 16 di token, bayangan dihapus. Padding default existing (20/18) dipertahankan pada rilis ini agar hero dan blok konten padat tidak meluap; kepadatan baris diatur oleh pemakai baris, bukan oleh kartu konten.
6. `GlassCard`/`GlassPanel`/`GlassChip`/`glassSliverDecoration` di `lib/theme/glass.dart:9`: API tetap termasuk parameter `blur`/`opacity` yang sudah diabaikan. Isi visual diganti permukaan solid mengikuti `DribTokens.cardOf(context)` + border hairline separator, tanpa gradient putih dan tanpa bayangan kartu. Alasan: efek kaca blur sudah dihapus demi performa, gradient putih artifisial di terang membuat kartu kotor; permukaan solid adalah bahasa grup iOS. Pemakai existing (23 file sebutan Glass) ikut berubah tanpa edit API.
7. Pengecualian kartu saldo gradient (keputusan owner: tetap gradient). Kartu saldo dan permukaan nominal bergradient memakai pilihan Tema Kartu pengguna yang ada (`cardTheme` di `lib/services/app_settings.dart:72`, pemetaan Beranda `_heroGradient` di `lib/screens/beranda/beranda_screen.dart:212`). Gradient variabel pengguna (navy/ocean/midnight/steel) dipertahankan persis sebagai fitur, dengan radius mengikuti token hero 20 dan satu level bayangan hero. Alasan: kartu saldo adalah kartu gaya Wallet yang memang berwarna di iOS, dan menghapusnya berarti menghapus setting pengguna. Pengecualian ini sempit: hanya permukaan yang hari ini memakai gradient Tema Kartu (hero Beranda, input nominal, total dompet, detail workspace). Semua kartu grup lain tetap datar, dan tidak ada gradient chrome baru yang boleh lahir dari pengecualian ini.

### 8.2 Baris dan navigasi

1. `NavTile` di `lib/widgets/nav_tile.dart:9`: judul 16/w400 label (dari 13/w600), subjudul 13/w400 sekunder (dari 11), ikon tile 32x32 radius 8 dengan latar primer alpha (terang alpha 0.12, gelap alpha 0.18 mengikuti `primaryOf`), glyph Coolicons 18 primer, chevron 14 sekunder. Chip status existing tetap di trailing sebelum chevron. Tap target baris minimal 48 dengan subjudul, 44 tanpa subjudul mengikuti `ListTile`. Alasan: baris menu iOS dibaca dari judul regular besar, warna hanya pada tile ikon sebagai kode kelompok.
2. `WalletRow`: monogram brand tetap memakai warna brand existing, tile memakai radius 10. Baris menjadi baris grup datar bila berada di dalam kartu grup pemanggilnya; bila pemanggil lama membungkus tiap baris dengan kartu sendiri, bungkus itu dicabut di batch dompet dan diganti satu kartu grup berisi semua baris dengan separator. Chevron hanya bila baris benar-benar push ke halaman detail (WalletRow ke detail dompet: ya).
3. `BankTrackRow`: baris pengaturan pelacakan memakai pola baris grup yang sama, switch sebagai trailing, tidak ada chevron karena tidak ada navigasi. Dropdown dompet dan field kategori di dalam baris mempertahankan fungsi dan state existing, hanya chrome inputnya mengikuti tema bagian 7.
4. `TxRow`: menjadi baris datar untuk ditempatkan di dalam kartu grup pemanggil. Bagian dalam dipertahankan: badge kategori/wallet existing, judul, subjudul tanggal/waktu/kode (helper waktu existing), nominal tabular dengan warna peran uang existing, chip status existing. Tidak ada chevron penutup di TxRow karena aksi ketuk membuka sheet detail/input, bukan push halaman, dan trailing sudah ditempati nominal. Pemanggil yang sebelumnya mengandalkan kartu per baris (lewat `DribCard` pembungkus) wajib membungkus daftar dalam kartu grup per hari/seksi di batchnya masing-masing, terhubung dengan `tx_day_slivers` dan `DecoratedSliver` yang dekorasinya mengikuti `sectionCardDecoration` baru. Latar baris datar selalu grup atau permukaan kartu grup, tidak pernah langsung di atas gambar/gradient.
5. `DayHeader`: menjadi header seksi tanggal di luar kartu grup, gaya footnote 13 sekunder dengan nominal ringkasan hari existing tetap terbaca. Tidak ada kartu di header hari.
6. `Wave`/`WalletArt`/badge kategori SVG Coolicons: aset dan warna identitas tidak berubah, hanya radius wadah diselaraskan ke token radius tile di batch sentuhannya.

### 8.3 Kontrol

1. Segmented: fungsi `ssrSegmentedStyle` di `lib/widgets/tx_type_selector.dart:7` ditulis ulang menjadi segmented iOS. Kontainer memakai `fillL/fillD`, segmen terpilih memakai permukaan terangkat (putih di terang, `#48484A` di gelap), segmen tidak terpilih transparan sehingga kontainer terlihat, teks terpilih label w600, teks tidak terpilih sekunder, border antar segmen transparan. Batas ukuran teks existing 13/w600 dipertahankan agar 3 segmen (Masuk/Keluar/Transfer) dan segmented periode tidak meluap di 360dp. `TxTypeSelector` (Masuk/Keluar/Transfer) mempertahankan API dan nilai string existing.
   Risiko bentuk: `SegmentedButton` Material menggambar sambungan segmen dengan caranya sendiri. Plan wajib membuktikan melalui widget test yang me-render `TxTypeSelector` bahwa tidak ada border ganda atau sudut pecah. Bila bukti gagal, fallback yang diizinkan spec: implementasikan widget segmented kustom di file yang sama (`tx_type_selector.dart`) dengan API publik yang sama persis (satu fungsi style dipertahankan sebagai adapter atau diganti pemanggilnya secara mekanis), animasi thumb 150ms mengikuti `SsrMotion`. Keputusan fallback adalah keputusan builder dengan bukti widget test, bukan selera.
2. `PrimaryButton` di `lib/widgets/primary_button.dart:4`: API dan state loading tetap. Chrome mengikuti tema tombol bagian 7 (primer solid, radius 14, tanpa bayangan). Menghapus `shadowColor`/elevation lokal bila ada agar satu sumber di tema.
3. Tombol ikon AppBar dan tombol ikon melayang: target sentuh 44x44, tooltip/semantics existing dipertahankan (batch a11y 2026-10-05 tidak boleh mundur). Ikon memakai Coolicons existing, warna primer untuk aksi, sekunder untuk tidak aktif.
4. `StatusChip`: pill dipertahankan khusus status (pengecualian radius yang beralasan: status adalah tag, bukan kontrol). Warna dan teks mengikuti token status existing per tema, wajib lolos AA di atas permukaan kartu baru. Plan menghitung ulang pasangan yang berubah karena latar kartu berubah.
5. `CategoryChips`: tidak terpilih = fill grup dengan teks label, terpilih = primer solid teks onPrimary. Radius pill dipertahankan sebagai chips filter (role-nya tag filter, bukan tombol). Perilaku pilih existing tetap.
6. `MonthPicker`, pemilih tanggal/bulan bawaan, dan dropdown: chrome mengikuti tema input dan menu bagian 7. Dialog pemilih bawaan Flutter tidak diganti implementasinya.
7. Pin dan numpad: `PinField` kotak 40x48 existing dipertahankan ukurannya, border empty menjadi separator penuh (bukan alpha tipis yang nyaris hilang), terisi primer alpha rendah, terpilih/aktif primer, error destruktif. Kunci `PinPad`/`TxNumpad`/`NumpadKey` menjadi rounded rect fill `fillL/fillD` radius 12 tanpa bayangan, teks 17. Logika `pinKeyInput`, auto-verify, nol di depan, dan guard sekali-tembak tidak disentuh sama sekali.
8. `skeletons.dart`: warna skeleton mengikuti fill grup dan permukaan melalui scheme, tanpa perubahan struktur loading tiap layar. `success_lottie.dart` tidak berubah asetnya.
9. `state_views.dart`: `EmptyView` ikon wadah lingkaran fill dengan glyph sekunder, judul `titleMedium`, subjudul `bodySmall`, aksi Full PrimaryButton existing. Ilustrasi SVG existing tetap dipakai bila pemanggil mengisinya. `LoadingView` spinner primer + label. `ErrorView` (bila ada di file yang sama) pola sama dengan aksi retry existing. Isi teks dan callback tiap state tidak berubah, hanya wadah.

### 8.4 Header Large Title dan tombol back

1. Widget baru di file bersama yang sudah ada (usul: plan boleh menempatkan di `lib/widgets/section_card.dart` dengan nama `SsrLargeTitleBar`): baris judul besar 32/w700 label, padding horizontal 20, actions opsional di kanan berupa tombol ikon 44. Large Title HANYA dipakai di 4 tab akar (Beranda, Transaksi, Budget, Laporan) dengan teks judul tab yang sudah ada (kunci strings existing, diinventarisir plan). Pemakaian pada tab tidak mengirim actions: semua aksi tetap di AppBar kompak (butir 2). Widget diletakkan sebagai item pertama di dalam scroll view konten tab akar sehingga ikut tergulung saat scroll (Large Title tidak sticky). Khusus Beranda, widget berada di branch konten `_body()` (bukan di luar `AnimatedSwitcher`): branch loading dan error tidak membawa Large Title karena state view masing-masing sudah membawa judul dan ajakannya sendiri. Penyederhanaan disengaja: Large Title iOS yang mengecil menjadi nav bar saat scroll membutuhkan sliver header di tiap tab (47 layar tidak layak pada rilis ini), dan orientasi saat judul besar tergulung dijaga oleh tab bar aktif plus AppBar kompak beraksi. Alasan ini wajib tertulis di kode sebagai komentar singkat dan di handoff.
2. AppBar kompak semua layar: mengikuti tema bagian 7. Pada 4 tab akar, teks judul AppBar kompak DIKOSONGKAN (tidak ada widget title) agar tidak dobel dengan Large Title di posisi scroll atas; AppBar kompak tab akar hanya membawa aksi globalnya (avatar profil, mask, gear pada Beranda; aksi existing lain pada tab lain). Plan wajib menginventarisir AppBar tiap tab akar sebelum rombakan: setiap aksi existing muncul tepat satu kali setelah rombakan, tidak hilang, tidak dobel (R-26), dan teks Large Title memakai string judul tab existing yang sama dengan teks AppBar yang dikosongkan itu. Orientasi tab aktif dijaga tab bar. Pada halaman push (semua layar selain 4 tab akar termasuk detail dompet), AppBar kompak mempertahankan teks judulnya seperti existing.
3. Tombol back iOS: plan menambahkan helper widget `SsrBackButton` (usul ditempatkan di `nav_tile.dart` atau file bersama yang paling relevan menurut plan) berisi `IconButton` chevron kiri 22px warna primer-per-tema dengan tooltip dari string back existing bila ada, atau semantics label existing. Halaman push (route bukan tab) memakai tombol ini sebagai leading AppBar. Inventaris halaman push memakai grep `AppBar(` di plan. Layar yang tidak memakai AppBar bawaan (splash, lock, onboarding penuh, pemindai kamera) tidak dipaksa memakai tombol back baru.

### 8.5 Sheets dan dialog

1. Semua `showModalBottomSheet` kustom memakai chrome yang sama: radius atas 20, grabber 36x5 radius penuh warna sekunder alpha (pola `_QaSheet` di `lib/screens/shell/main_shell.dart:578` menjadi acuan), background permukaan atau grup mengikuti isi (lihat per sheet di bawah), safe area existing dipertahankan.
2. `TxInputSheet`: background sheet grup, isi dibungkus kartu grup permukaan, segmented iOS, baris tanggal/jam dan dompet sebagai baris grup dengan nilai sekunder rata kanan, numpad keys bagian 8.3, tombol simpan `PrimaryButton` penuh. Kolom ketik cepat, voice, OCR banner asal-struk, subkategori lipat, dan validasi per field dipertahankan persis. Ini file terbesar dan paling berisiko, jadi perubahan dibatasi chrome dan dilarang menyentuh fungsi resolver/prefill/simpan.
3. `TxDetailSheet`, `ReceiptResultSheet`, `ScanDraft`, `QrisPaymentSheet`, `OcrScanSheet`, `VoiceDraftSheet`, `OlloEntrySheet`, `InputModeSheet`, `ScanErrorSheet`: chrome sheet dan baris grup yang sama, isi dan alur masing-masing tetap. `ScanOverlay` kamera tetap gelap penuh di area kamera (pengecualian beralasan: overlay kamera harus kontras di atas feed kamera, bukan chrome aplikasi).
4. Dialog PIN dan dialog konfirmasi: mengikuti `DialogTheme` radius 14. `PinField` dan `PinPad` di dalamnya mengikuti bagian 8.3.

## 9. Shell dan navigasi

Di `lib/screens/shell/main_shell.dart:384`:

1. `_DockedNav` dan `BottomAppBar` notch dihapus. Diganti tab bar datar: kontainer permukaan dengan alpha 0.94 di atas grup (simulasi translusen tanpa blur, alasan performa bagian 3), hairline atas separator 0.5, tinggi item 49 ditambah safe area bawah, 4 tujuan tetap (Beranda, Transaksi, Budget, Laporan), ikon 24, label 10 w500 tidak terpilih dan w600 terpilih, warna terpilih primer per tema, tidak terpilih sekunder. Tidak ada indikator pill di belakang tab terpilih (gaya iOS, beda dari Material NavigationBar).
2. Tombol + tengah: FAB `centerDocked` dengan gradient, border 5px warna latar, dan glow dihapus. Diganti tombol lingkaran flat diameter 48 (target sentuh melebihi 44) warna primer solid glyph plus putih 24, terangkat 12 di atas tab bar memakai `Stack`/`Positioned` dalam shell, satu-satunya bayangan melayang di shell (R-12). Perilaku persis sama: memanggil `_openQuickActions`. Semantics/tooltip memakai string judul sheet Aksi Cepat existing. Tab tujuan tidak berubah saat tombol ditekan (tidak ada tab kelima palsu).
3. Pill Mang AI melayang di kanan bawah (kode di `main_shell.dart:419`) dihapus. Penggantinya: item Chat AI tetap ada di sheet Aksi Cepat (existing) dan tombol ikon chat ditambahkan ke aksi AppBar Beranda (perilaku membuka `AiChatScreen` yang sama dengan `_openMangAi`). Alasan: pill melayang menutupi konten daftar dan adalah satu-satunya elemen melayang kedua selain tombol + (melanggar dosis satu aksen melayang). Bila inventaris plan menemukan pill adalah satu-satunya pintu masuk Mang AI dari tab lain, plan wajib mencatatnya sebagai keputusan owner-facing di handoff, tetapi spec ini tetap memutuskan penghapusan karena sheet + selalu tersedia dari semua tab.
4. `_QaSheet`: chrome mengikuti bagian 8.5. Lima item tetap dalam satu baris ikon + label (pola yang sudah dipelajari pengguna dipertahankan), tile ikon menjadi kotak radius 16 fill warna aksi alpha dengan glyph warna aksi yang lolos AA per tema, animasi stagger existing dipertahankan (satu controller, sekali jalan, bukan loop). Warna aksi per item existing dipertahankan sebagai kode fungsi.
5. Jalur non-visual shell tidak berubah sama sekali: `_tabLoaded/_tabDirty/_tabTtl`, `_reloadTab`, `_reloadAll`, realtime, lifecycle, relock PIN, consumo share/quick-entry, offline bar, dan detail sheet sesudah unlock. Diff shell wajib menunjukkan nol perubahan pada fungsi-fungsi itu kecuali `_DockedNav`, `_NavBtn`, FAB, pill, dan builder sheet.
6. Strip offline tetap di atas konten dengan warna error alpha rendah yang diselaraskan ke token destruktif, tombol muat ulang existing tetap.

## 10. Penerapan per area layar (47 layar)

Urutan kerja internal big bang (bukan rilis bertahap): fondasi token/tema/widget bersama, shell, Beranda sebagai pola acuan, tab utama lain, auth, workspace, hub Lainnya, sheets dan widget premium, lalu sapuan hardcoded. Inventory lengkap agar tidak ada layar terlewat:

1. Fondasi dan shell+pilot: `DESIGN.md` ditulis ulang di bagian arah aktif (lihat bagian 13), `lib/theme/app_theme.dart`, `lib/theme/tokens.dart`, `lib/theme/dribbble_tokens.dart`, `lib/theme/glass.dart`, `lib/theme/app_typography.dart` (hanya bila plan menemukan token tipografi terpisah yang perlu disejajarkan), widget `section_card`, `labeled_section_card`, `drib_card`, `nav_tile`, `primary_button`, `tx_type_selector`, `state_views`, `status_chip`, `bank_track_row`, `wallet_row`, `wallet_art`, `tx_row`, `category_chips`, `month_picker`, `day_header`, `mask_toggle`, `skeletons`, `pin_field`, `pin_pad`, `numpad_key`, `tx_numpad`, `pin_dialog`, `tx_day_slivers`, `lib/screens/shell/main_shell.dart`, `lib/screens/beranda/beranda_screen.dart`.
2. Tab utama: `lib/screens/transaksi/transactions_screen.dart`, `lib/screens/budget/budgets_screen.dart`, `lib/screens/laporan/reports_screen.dart`, `lib/screens/dompet/wallets_screen.dart`, `lib/screens/dompet/wallet_detail_screen.dart`.
3. Auth (8): `auth_screen`, `feature_intro_screen`, `intro_consent_screen`, `lock_screen`, `onboarding_screen`, `set_password_screen`, `splash_screen`, `theme_step_screen` di `lib/screens/auth/`.
4. Workspace (5): `family_screen`, `invite_screen`, `org_switcher_screen`, `space_activity_screen`, `workspace_detail_screen` di `lib/screens/workspace/`.
5. Hub Lainnya (27): `other_screen` (hub Profil), `settings_screen`, `settings_search`, dan 24 layar pendukungnya di `lib/screens/lainnya/` (`ai_assistant_settings_screen`, `ai_chat_screen`, `ai_draft_screen`, `ai_scan_settings_screen`, `announcements_screen`, `arcade_screen`, `backup_screen`, `bill_splits_screen`, `billing_screen`, `categories_screen`, `debts_screen`, `goals_screen`, `help_screen`, `import_preview_screen`, `net_worth_screen`, `nfc_cards_screen`, `notif_settings_screen`, `recurring_bills_screen`, `roadmap_screen`, `save30_screen`, `scan_draft_list_screen`, `subscriptions_screen`, `track_wizard_screen`, `update_log_screen`).
6. Sheets dan premium: `lib/widgets/tx_input_sheet.dart`, `lib/widgets/tx_detail_sheet.dart`, `lib/widgets/receipt_result_sheet.dart`, `lib/widgets/qris_payment_sheet.dart`, `lib/widgets/scan_overlay.dart`, `lib/widgets/scan_error_sheet.dart`, `lib/widgets/input_mode_sheet.dart`, folder `lib/widgets/entry/` dan `lib/widgets/premium/` (plan menginventarisir isi folder ini dari kode, bukan daftar spec).

Catatan per area:

1. Beranda (pola acuan): Large Title + AppBar kompak per bagian 8.4. Hero saldo adalah pengecualian gradient bagian 8.1 butir 7: kartu gradient Tema Kartu radius 20 di atas grup, struktur dalamnya (label, nominal 34 tabular, hairline Masuk/Keluar, chip SURPLUS) dipertahankan persis, teks di atas gradient tetap memakai peran onGradient existing. Pill periode Day/Week/Month/Year dan segmented periode lain memakai segmented iOS. Menu pintasan 4 ikon dan grid deep-link menjadi tile permukaan grup radius 16 dengan ikon tile tint, bukan kartu pastel terpisah. Kartu dashboard (budget traffic-light, allowance, net worth ringkas, utang ringkas, streak/health, recurring, save30 teaser) menjadi kartu grup datar dengan baris/judul existing, warna ring/bars mempertahankan peran semantik existing. Quick action bar melayang bawaan Beranda diintegrasikan sebagai baris grup di dalam konten agar tidak ada elemen melayang kedua selain tombol + shell. State, urutan kartu dari dashboard order prefs, mode Susun, dan semua callback tidak berubah.
2. Transaksi: search bar gaya iOS (fill, radius 10, ikon cari sekunder), chips filter existing, daftar menjadi grup per hari di atas grup dengan `TxRow` datar dan separator inset, strip ringkasan menjadi kartu grup. Mode baca virtualisasi `CustomScrollView` dipertahankan jalurnya.
3. Budget: kartu budget permukaan grup radius 16, ring/bar mengikuti peran warna existing (boros destruktif, waspada gold, aman masuk/primer), kartu tabungan mempertahankan aksen gold existing. Dialog edit dan PIN mengikuti dialog tema.
4. Laporan: kartu ringkasan dan rekap menjadi grup, grafik `fl_chart` memakai token peran baru per tema (grid hairline separator alpha, teks sumbu sekunder), donut mempertahankan peran masuk/belanja/tabungan. Urutan seksi reorderable dan filter per dompet tidak berubah perilaku.
5. Dompet: daftar dompet menjadi satu kartu grup berisi `WalletRow` dengan separator, total aset menjadi kartu grup di seksi berlabel, strip saldo tabungan memakai gold existing. Detail dompet adalah halaman push sehingga memakai AppBar kompak dengan judul nama dompet existing (tanpa Large Title, sesuai batas 4 tab akar bagian 8.4), ringkasan grup, transaksi sebagai grup per hari yang sama dengan Transaksi.
6. Auth: splash mempertahankan wordmark brand (Anton) sebagai pengecualian momen brand, chrome di belakangnya memakai token grup. Intro dan onboarding: judul besar rata kiri, poin fitur sebagai baris grup atau daftar polos tanpa kartu bertumpuk, tombol primer penuh. Auth: form grup dengan input inset dan tombol primer, pemilih workspace sebagai baris grup chevron. Lock: judul headline, `PinField` + `PinPad` gaya baru, tidak ada tombol buka (auto-verify existing tetap). Theme step: pilihan tema sebagai kartu grup yang dapat diketuk dengan keadaan terpilih primer (border atau check semantics existing), bukan segmented. Set password: form grup yang sama dengan auth.
7. Workspace: baris anggota, peran, aktivitas, dan zona bahaya sebagai grup. Zona bahaya memakai teks destruktif token bagian 5, bukan merah sistem. Pengaturan mode Bendahara dan dialog PIN/ketik nama mengikuti tema dialog.
8. Hub Lainnya/Profil dan Settings: pola `LabeledSectionCard` baru + `NavTile` baru adalah perubahan terbesar, karena 27 layar menarik manfaatnya dari fondasi. Switch baris mengikuti tema switch global. Pilihan segmented di settings mengikuti segmented iOS. Slider mengikuti tema slider. Pengaturan tema kartu (gradient variants di `DribTokens`) dipertahankan sebagai fitur pengguna: gradient kartu saldo/inpu nominal tetap dapat dipilih, isinya menyesuaikan token di ujungnya. AI chat: bubble pengguna primer emerald solid, bubble asisten permukaan grup dengan hairline, composer input fill radius besar yang menampung tombol kirim existing. Halaman billing memakai kartu grup dan chip plan existing tanpa mengubah harga/logika.
9. Arcade, Goals, Save30, Subscriptions, Debts, Bill Splits, Recurring, NFC, Backup, Import, Announcements, Roadmap, Help, Update Log, Family, Space Activity: tidak ada pola khusus baru selain fondasi di atas dan Large Title hanya bila halaman adalah tab akar (none of these are tab roots, mereka push dari hub, jadi AppBar kompak + konten grup). Badge, ring, grafik, dan kartu ringkasan khusus masing-masing mempertahankan warna peran existing.
10. Semua layar: nested header, jarak tepi konten 20 pada tab akar dan 16 pada kartu grup mengikuti pola existing terdekat, tanpa mengubah struktur scroll (ListView vs CustomScrollView vs Column) kecuali penempatan `SsrLargeTitleBar` sebagai item pertama scroll tab akar.

Sapuan hardcoded: `Color(0x...)` sekarang 182 kejadian di 32 file `lib/` dan `Colors.` 180 kejadian di 55 file (hasil recon 2026-12-15). Pada file yang disentuh batchnya, warna chrome hardcoded wajib diganti token spec ini. Pengecualian yang sah dan tidak disapu: token di folder `lib/theme/`, warna brand dompet (`wallet_brand.dart`), warna slot kategori, warna aksi sheet Aksi Cepat yang dipertahankan sebagai kode fungsi, isi gradient varian kartu pilihan pengguna, dan overlay kamera. Plan melaporkan hasil grep sebelum dan sesudah per area, bukan mengklaim nol membabi buta.

## 11. Aksesibilitas dan keadaan

1. Target sentuh semua kontrol minimal 44x44 logical, baris list minimal 44, tombol ikon 44 dengan tooltip/semantics yang sudah ada dipertahankan atau ditambah dari kunci string existing bila belum ada.
2. Kontras teks AA per tabel bagian 5 di kedua tema (R-34: kedua mode wajib utuh, bukan hanya terang).
3. Keadaan kosong, loading, error di semua layar data mengikuti `state_views` baru (R-27). Teks penyebab dan aksi berikutnya existing dipertahankan per layar.
4. Font scale pengguna (0.85 sampai 1.3, diterapkan di builder `main.dart`) tetap menjadi pengali. Large Title dan judul baris memakai ellipsis 1 sampai 2 baris seperti pola beranda existing agar scale 1.3 tidak memecah baris nominal dan judul. QA device wajib mencakup scale 1.3 di Beranda, Transaksi, dan Settings.
5. Fokus dan tekan: ripple Material dipertahankan (batas hibrida bagian 3). Fokus keyboard untuk field memakai border fokus input bagian 7. Tidak ada `outline: none` tanpa pengganti.
6. Gerakan hanya transisi sekali jalan MOTION 1. Tidak ada animasi tak berujung baru.

## 12. Keputusan yang diserahkan ke builder (minor, tidak mengubah hasil)

Builder boleh menetapkan tanpa bertanya ke owner, asal dicatat di plan dan handoff:

1. Mekanisme separator baris di `LabeledSectionCard` (interleave otomatis vs wrapper baris eksplisit) setelah inventaris call site, dengan hasil visual bagian 8.1 yang mengikat.
2. Penempatan file/widget `SsrLargeTitleBar` dan `SsrBackButton` di antara file widget bersama yang sudah ada, dan nama persisnya mengikuti konvensi file tujuan.
3. Fallback segmented kustom di `tx_type_selector.dart` bila bukti widget test `SegmentedButton` gagal (bagian 8.3), termasuk cara mempertahankan `ssrSegmentedStyle` untuk call site lain.
4. Nilai indent separator untuk baris berikon (patokan: sejajar teks setelah tile ikon, indent mengikuti 16 + lebar tile + jarak tile ke teks) dihitung di plan dari konstanta tile yang dipilih, bukan angka tebakan.
5. Kedalaman styling dropdown menu dan search bar mengikuti dukungan API Flutter versi CI yang dibuktikan lewat docs/compile, bukan tebakan API.
6. Penyesuaian radius `DribTokens.cardRadius` dan konstanta turunan (`GlassRadius`) agar tidak ada dua sumber radius yang bertabrakan; sumber tunggal yang menang untuk kartu grup adalah `SsrRadius.card`.
7. Penyesuaian test widget yang mengikat pixel/style lama (hanya assertion gaya, bukan logika), dan penambahan widget test chrome bila plan menilai perlu (segmented terpilih bukan primer, token tema terang/gelap berbeda). Test logika murni existing tidak boleh dilemahkan.
8. Urutan commit lokal di dalam branch dan pesan commit per area mengikuti konvensi `feat:`/`fix:`/`design:` proyek.
9. Nilai shade varian teks untuk pasangan teks palet identitas yang gagal di bagian 5 butir 6: builder menghitung dan memilih shade gelap sehue per pasangan aktual (bg dan tema terkonfirmasi dari call site), dengan acceptance rasio minimal 4.5 yang dibuktikan angka di plan/handoff. Fill identitas tidak boleh diubah builder bersamaan.
10. Token chip danger gelap di bagian 5 butir 3 adalah keputusan desain yang sudah ditetapkan (alpha 0.16). Builder hanya memilih bentuk konstanta Dart (warna beralpha atau helper tint di atas permukaan), bukan memilih nilai baru.

Hal yang TIDAK boleh diputus builder sendiri: palet dan peran warna, penghapusan pill Mang AI, penghapusan notch/FAB gradient, font family, struktur navigasi/tujuan tab, isi dan alur sheets, dan batas chrome-only `TxInputSheet`. Bila implementasi menemukan salah satu hal ini mustahil tanpa mengubahnya, builder berhenti dan bertanya ke owner sebelum melanggar.

## 13. Perubahan DESIGN.md dan docs

Di commit implementasi (bukan di spec ini), `DESIGN.md` ditulis ulang sebagai berikut:

1. Bagian arah aktif diganti satu arah: iOS Hibrida SSR 2026-12-15, merujuk spec ini.
2. Palette, tipografi, ikon, motif, gerak, dan navigasi ditulis mengikuti bagian 5 sampai 9 spec ini, termasuk batas sadar (tanpa blur asli, tanpa SF Pro, ripple Material dipertahankan, Large Title tidak sticky).
3. Lapisan lama (Paper Ledger, Industrial, Ledger Premium) dipadatkan menjadi satu sub-bagian riwayat singkat 3 sampai 5 baris agar file tidak lagi memuat tiga palet yang bertabrakan, atau dihapus seluruhnya bila plan menilai riwayat sudah aman di AGENTS/AUDIT.
4. Dial dinyatakan eksplisit: ENERGY 1 / RHYTHM 2 / MOTION 1 dan Design Read satu baris mengikuti bagian 1.

Docs proyek mengikuti aturan yang sudah ada: catat hasil di `AGENTS.md` dan changelog `AUDIT.md` secara lokal, commit docs digabung ke push big bang, tidak commit docs sendirian. Spec ini sendiri disimpan lokal dan ikut dalam commit yang sama dengan implementasinya, sesuai aturan docs proyek (menimpa instruksi umum skill untuk commit spec tersendiri).

## 14. Verifikasi dan kriteria selesai

Verifikasi per commit lokal sebisa mungkin di Termux (`dart format --set-exit-if-changed` pada file disentuh, grep audit warna/shadow/Cupertino baru), dan bukti penuh di CI karena `flutter` tidak ada lokal:

1. `flutter analyze` nol issue (fatal untuk info).
2. `flutter test` seluruh suite hijau; test yang diubah hanya assertion gaya.
3. Build APK release sukses melalui workflow yang ada.
4. Grep audit sebelum push: `BoxShadow` hanya muncul di token hero melayang, kartu saldo gradient pengecualian, dan dekorasi dialog/sheet yang beralasan, `BackdropFilter` nol, `Cupertino` nol kecuali bila plan membuktikan satu widget satuan aman dan mencatatnya, `Color(0x` di luar allowlist bagian 10 nol pada file yang disentuh.
5. Unduh APK arm64 dengan pola `-p "SSR-SPACE-2.85.0-315-arm64.apk"` ke `/sdcard/Download/SSR-SPACE/` (jangan unduh rilis tanpa pola).

QA device oleh owner setelah APK terpasang (daftar ini masuk handoff rilis):

1. Beranda terang dan gelap: Large Title, hero gradient keempat varian Tema Kartu, pill periode, grup kartu, tab bar datar, tombol +.
2. Transaksi: search, chips, grup per hari, TxRow, buka detail.
3. Input transaksi: sheet grup, segmented Masuk/Keluar/Transfer, numpad, tanggal/jam, simpan dan validasi.
4. Budget: ring, kartu tabungan gold, edit budget + PIN.
5. Laporan: grafik dan rekap, segmented periode.
6. Dompet dan detail dompet: baris grup, monogram, grup transaksi.
7. Profil (hub Lainnya) dan Settings terang/gelap: seksi berlabel di luar kartu, NavTile, switch, segmented, slider.
8. Lock screen: PinField + PinPad, salah PIN, auto-verify benar.
9. Auth flow bila memungkinkan: splash, intro, login form grup.
10. Font scale 1.3 di Beranda dan Settings.
11. Mang AI: pintu dari sheet + dan dari ikon chat Beranda, bubble pengguna emerald.
12. Tidak ada overflow, teks terpotong, atau permukaan menyatu tak terbaca di dua tema.

Delivery Gate antislop (DURING) dijalankan pada handoff dengan bukti per baris: kontras terhitung, target sentuh, keadaan kosong/loading/error, dosis glass/shadow/glow/radius, tidak ada kontrol mati, tidak ada klaim palsu baru, alasan R-31 untuk tiap teknik baru (grup, hairline, tab bar semu kaca, segmented kontainer, tombol + flat), dan kedua tema diverifikasi.

Kriteria selesai rilis: CI hijau penuh pada push big bang, satu versi 2.85.0+315 dengan changelog, APK arm64 di folder Download lokal owner dengan nama berpola versi, screenshot QA device di atas sudah diperiksa owner dan fix wave bila ada diterbitkan sebagai bump patch terpisah mengikuti aturan proyek. Bila screenshot menunjukkan arah visual keliru total, rollback adalah revert rilis big bang lalu kembali ke fondasi bertahap, karena big bang memang tidak menyediakan rilis antara.

## 15. Di luar scope (follow-up yang tidak berubah)

1. Ikon launcher dan splash art bawaan CI (backlog lama Batch 30), domain App Links, `hasPin` dari secure storage, dan backlog P2/P3 audit lama: tidak disentuh rilis ini.
2. Large Title sticky yang mengecil saat scroll: follow-up terpisah bila Beranda terasa kurang iOS setelah rilis ini.
3. Switch kustom penuh ala iOS (thumb dengan bayangan dan animasi spring): follow-up bila screenshot menunjukkan switch tema Material tidak cukup meyakinkan.
4. Glass blur asli untuk tab bar: follow-up hanya bila ada bukti performa aman di perangkat target.

## 16. Log amendemen builder-check (2026-12-15)

Builder-check (subagent fresh, read-only) menemukan 4 hal penting. Sortirnya:

1. Hero gradient vs datar (terbukti di kode: `_heroGradient` Beranda, `cardTheme` di `app_settings.dart:72`, dipakai juga di input nominal, total dompet, detail workspace). Keputusan owner: tetap gradient sebagai pengecualian sempit kartu saldo (bagian 8.1 butir 7). Dihapus dari plan: opsi menghapus setting Tema Kartu dan opsi hero datar yang meninggalkan kontrol menyesatkan.
2. Cakupan Large Title dan judul AppBar kompak (terbukti: keempat tab ber-AppBar dengan judul yang sama). Keputusan desain: Large Title hanya 4 tab akar, judul teks AppBar kompak 4 tab dikosongkan (aksi tetap), detail dompet kembali ke AppBar kompak berjudul, Large Title Beranda di branch konten `_body()` (bagian 8.4). Pertajaman penempatan Beranda ini dicatat di sini agar tidak dikira sama dengan usulan fixed di luar switcher pada diskusi approval: branch loading/error tidak membawa Large Title.
3. Chip danger gelap rusak oleh token error gelap baru (terbukti: pasangan lama 4.83 menjadi 2.05 bila teks membaca `scheme.error` baru). Keputusan desain: token tint khusus `chipWarnBgDark` alpha 0.16 dengan rasio terhitung 5.13 (bagian 5 butir 3), chip dilarang membaca `scheme.error` langsung untuk teks danger.
4. Palet kedua di luar `Ind` (terbukti: `emeraldBright` sebagai teks aksen gelap, `errorText` gelap yang sudah gagal hari ini, plus pasangan teks pink/orange yang terhitung gagal di bagian 5 butir 6). Keputusan owner: campuran terpetakan (bagian 5 butir 6). Dihapus dari plan: daftar pengecualian AA resmi dan migrasi total yang menghapus identitas monogram.
