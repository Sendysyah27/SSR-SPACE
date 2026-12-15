# Glass Premium Terukur di Atas iOS Hibrida (2026-12-15)

Status: disetujui owner 2026-12-15 (arah glass terukur premium, spec final, dan plan). Builder check selesai sebelum approval; lima temuannya diputuskan sebagai calls desain di bagian 6.1, 6.2, dan 7 (struktur shell slot bottomNavigationBar, normalisasi AppBar hanya tab akar, kontainer segmented token fill, API segmented nullable/expand/embedded/enabled, aturan registry kartu Beranda).
Target rilis: satu rilis 2.86.0+316 di branch `feat/glass-premium` dari main terbaru, eksekusi SDD seperti rombakan iOS hibrida sebelumnya.

## 1. Intent dan alasan

Berangkat dari screenshot terbaru Beranda build 2.85.0+315 (diambil owner 2026-12-15 12:54, dengan coretan oranye penanda di area atas dan segmented): tampilan datar grouped iOS sudah bersih dan terbaca, tetapi terasa polos tanpa kedalaman material. Owner meminta rombakan lanjutan dengan tampilan glass iOS style yang mewah, lalu memilih opsi glass terukur premium dibanding liquid glass penuh dan glass khusus gelap.

Temuan konkret dari screenshot yang menjadi scope perbaikan, di luar rasa mewah:

1. Thumb segmented terpilih "Minggu" tampak sebagai blok putih bersudut kotak yang bersentuhan dengan segmen tetangga. `SegmentedButton` Material memang menggambar segmen menyatu; bahasa iOS yang sebenarnya adalah thumb melayang dengan celah dari kontainer dan antar segmen.
2. Tombol + melayang di tengah menutupi tile Berulang/Target saat konten di-scroll melewatinya (posisi tombol di atas tab bar).
3. Ikon mata (mask) di pojok kanan atas AppBar Beranda tampak terpotong di tepi gambar. Belum jelas apakah ini overflow layout nyata atau efek crop pada edit screenshot; wajib diverifikasi dari kode dan test layout 360dp pada task Beranda, bukan diasumsikan.

Design Read: aplikasi keuangan phone-first untuk pemakai Indonesia, mode Operate, bahasa visual = iOS hibrida yang sudah dikapalkan (2.85.0+315) ditambah lapisan material kaca terukur. Dial tetap ENERGY 1 / RHYTHM 2 / MOTION 1.

## 2. Goals, non-goals, anti-goals

Goals:

1. Rasa mewah yang terbaca dalam 3 detik dari Beranda: latar mesh aurora halus, permukaan kaca translusen dengan border specular di permukaan kunci (hero, kartu ringkasan utama, AppBar, tab bar), kedalaman halus tanpa mengorbankan keterbacaan angka.
2. Segmented control menjadi thumb melayang betulan di seluruh app melalui satu widget bersama, dengan nilai, label, dan callback setiap call site tidak berubah.
3. Tab bar menjadi pill kaca melayang dengan tombol + menyatu di dalam bar, sehingga tidak lagi menutupi konten yang di-scroll.
4. Seluruh permukaan kaca lolos kontras AA untuk teks di atasnya di kedua tema, termasuk kasus terburuk teks di atas blob mesh paling kuat.
5. Nol perubahan perilaku produk: data, service, auth, Supabase, SQL, tujuan navigasi, dan logika input tidak disentuh. Pengecualian perilaku yang sudah ada dan wajib dipertahankan: jalur re-tap calendar Beranda (hasil fix wave final review 2.85), hero gradient Tema Kartu, PIN dots.

Non-goals:

1. Bukan liquid glass penuh: tidak ada `BackdropFilter` blur real-time di rilis ini, dan tidak semua kartu menjadi kaca. Daftar, baris, form, PIN, sheet, dan bubble chat tetap solid.
2. Bukan arah visual baru yang menggantikan iOS hibrida: token grouped/surface/label/primer, tipografi, ikon Coolicons, dan struktur navigasi 4 tab + Profil route dipertahankan. Spec ini adalah lapisan material di atas fondasi `2026-12-15-ios-hybrid-design.md`, bukan penggantinya.
3. Tidak ada dep pub baru, migration baru, atau perubahan copy/strings. Kunci i18n existing dipakai ulang.
4. Tidak ada perubahan ikon launcher atau aset splash.

Anti-goals (hasil gagal meski kode selesai):

1. Terlihat murahan: mesh ramai, glow di mana-mana, atau kaca buram yang membuat angka keuangan sulit dibaca.
2. Jank saat scroll karena blur real-time di HP kelas bawah (alasan historis blur dihapus pada batch 7 disebut di constraint).
3. Kontras teks di atas kaca turun di bawah AA terutama di tema terang di atas blob pastel dan di tema gelap di atas blob emerald.
4. Segmented baru mengubah nilai/callback call site mana pun, atau jalur re-tap calendar Beranda hilang lagi.
5. Pill tab bar melayang menutupi konten terakhir daftar tanpa inset bawah yang benar, atau tombol + di dalam bar tidak lagi mencapai 44px.

## 3. Constraints

1. Antislop R-10 dan R-13 (dosis kaca dan glow) adalah konflik bernama yang diselesaikan oleh keputusan owner ini: kaca diizinkan HANYA pada daftar permukaan kunci bagian 6, glow hanya dari mesh statis dan bayangan hero/tab bar yang sudah ada. Override ini dicatat di spec dan di `DESIGN.md` hasil implementasi, bukan pengecualian diam-diam. Di luar daftar itu, dosis lama tetap berlaku.
2. Tanpa `BackdropFilter` di rilis ini. Alasan tertulis: biaya GPU blur real-time pada perangkat kelas bawah (preseden penghapusan blur di `lib/theme/glass.dart` batch 7 dan keputusan spec iOS hibrida §3 butir 3). Simulasi kaca memakai warna translusen di atas mesh statis, yang secara visual setara karena latar di belakang permukaan kaca memang gradasi statis, bukan konten bergerak. Blur asli adalah follow-up terpisah bila ada bukti performa aman, terbatas pada tab bar.
3. Mesh adalah latar visual, bukan data: tidak boleh ada teks kecil atau nominal yang duduk langsung di atas blob tanpa permukaan kaca/solid perantara dengan kontras terhitung. Angka selalu di atas kartu solid atau kaca dengan pasangan terhitung di bagian 5.
4. `flutter` tidak terpasang di Termux. Verifikasi lokal = grep, aritmetika kontras via skrip Dart/Python, dan parse `dart format`. Bukti penuh = CI (analyze, test, build) + screenshot device owner terang/gelap.
5. Aturan proyek: satu bump versi untuk rilis ini (`2.86.0+316` di `pubspec.yaml` dan `lib/utils/app_info.dart` identik) plus entri changelog mengikuti pola file yang ada; docs dicatat lokal dan di-commit bergabung dengan push rilis, tidak commit docs sendirian.
6. API widget bersama lama dipertahankan bila memungkinkan. Pengecualian terencana: segmented bermigrasi ke widget bersama baru `SsrSegmented<T>` dengan call site yang sama pada pemetaan nilai/label yang sama. `TxTypeSelector` mempertahankan API publiknya di atas widget baru itu.
7. Hero saldo tetap gradient Tema Kartu (ruling owner rombakan sebelumnya). Perlakuan kaca pada hero dibatasi highlight specular di tepi dan bayangan yang sudah ada; pilihan gradient pengguna tidak diubah isinya.

## 4. Pendekatan dan keputusan owner

### 4.1 Arah material (dipilih owner: glass terukur premium)

1. Glass terukur premium (DIPILIH): mesh gradient statis + kaca simulasi hanya di permukaan kunci bagian 6, tanpa blur real-time. Tradeoff: rasa kaca sedikit kurang dalam daripada blur asli di atas konten bergerak, tetapi latarnya memang statis sehingga selisih visualnya kecil, performa aman, dan kontras terkendali.
2. Liquid glass penuh (ditolak): aurora mesh + blur asli di semua kartu dan tab bar melayang. Tradeoff: paling wow sesaat, tetapi risiko jank scroll di HP kelas bawah, kontras angka di atas bg sibuk, dan tema terang cenderung pucat. Juga melanggar dosis antislop paling jauh.
3. Glass hanya tema gelap (ditolak): gelap showcase penuh, terang flat seperti sekarang. Tradeoff: hemat risiko di terang, tetapi pengalaman berganti tema timpang dan owner membaca SS terang sebagai titik berangkat, jadi terang ikut diperbaiki.

### 4.2 Cara bangun (mengikuti alur rombakan sebelumnya)

Satu branch `feat/glass-premium` dari main terbaru, task per area dengan commit terpisah dan review per task (SDD), satu kali push dan satu versi rilis di akhir. Urutan internal: fondasi token mesh/kaca dan tema AppBar, segmented bersama, shell (mesh layer + tab pill), Beranda dan kartu ringkasan tab, lalu DESIGN.md/versi/changelog dan gate rilis. Screenshot device owner adalah gate visual setelah APK, bukan gate di tengah rilis.

## 5. Token desain

Token baru di kelas `Ind` (`lib/theme/app_theme.dart`) dan cermin seperlunya di `DribTokens`. Nilai blob di bawah adalah warna dasar blob sebelum alpha komposit; implementasi menggambarnya sebagai radial gradient statis di dalam widget `MeshBackground` (bagian 6). Posisi blob: kiri-atas, kanan-atas, kanan-bawah, kiri-bawah sesuai peran warnanya.

Terang (di atas base `groupedL #F2F2F7`):

| Token | Nilai | Peran |
|---|---|---|
| `meshMintL` | `#9FD8C0` alpha 0.30 | Glow kanan atas |
| `meshPeachL` | `#F2C894` alpha 0.26 | Glow kiri atas |
| `meshSkyL` | `#A8C8EC` alpha 0.22 | Glow kanan bawah |

Gelap (di atas base `groupedD #000000`):

| Token | Nilai | Peran |
|---|---|---|
| `meshEmeraldD` | `#0E4B44` alpha 0.40 | Aurora kiri bawah, keluarga primer existing |
| `meshTealD` | `#0A3B35` alpha 0.45 | Aurora kanan atas, keluarga primaryStrong existing |
| `meshGoldD` | `#C9A227` alpha 0.12 | Sentuhan hangat kanan bawah, sangat redup |

Catatan ruling (final review): `meshEmeraldD` alpha 0.40, bukan 0.50 — di 0.40 secondaryD di atas komposit glassFillD+emerald = 4.86 (lolos AA), di 0.50 = 4.46 (gagal); angka terukur yang sama dengan komentar di grup 'mesh dan kaca fondasi' `test/ios_chrome_test.dart`.

Permukaan kaca (dipakai hanya oleh daftar permukaan bagian 6):

| Token | Terang | Gelap | Peran |
|---|---|---|---|
| `glassFillL` | putih alpha 0.62 | putih alpha 0.08 (`glassFillD`) | Isian dasar permukaan kaca di atas mesh |
| `glassFillSoftL` | putih alpha 0.45 | putih alpha 0.04 (`glassFillSoftD`) | Ujung bawah gradasi isian kaca |
| `glassBorderL` | putih alpha 0.65 | putih alpha 0.16 (`glassBorderD`) | Border specular sekeliling permukaan kaca |
| `glassBarL` | putih alpha 0.55 | hitam alpha 0.45 (`glassBarD`) | Latar AppBar dan tab pill di atas mesh |

Kontras wajib dihitung ulang per pasangan teks yang benar-benar duduk di atas kaca, termasuk kasus terburuk: bg efektif terburuk terang = komposit blob terkuat di bawah `glassFillL` (implementer plan menghitung kompositnya dari token di atas, bukan mengasumsikan putih polos), dan gelap = komposit blob emerald terkuat di bawah `glassFillD`. Pasangan teks minimum yang wajib lolos di perhitungan itu: teks label di atas kaca (`Ind.labelL`/`labelD`), teks sekunder (`Ind.secondaryL`/`secondaryD`) hanya untuk teks pendukung 13px ke atas, dan teks onPrimary pada tombol + di atas fill primernya (tidak berubah dari spec iOS hibrida). Bila pasangan sekunder gagal di kasus terburuk, teks sekunder di atas kaca dilarang dan memakai label token, dicatat di plan.

Token lama tidak berubah nilainya: grouped/surface/label/secondary/separator/primary/fill iOS hibrida, warna arti uang, warna brand, dan gradient Tema Kartu. `AppBarTheme` berubah latarnya menjadi `glassBarL/glassBarD` (translusen); di halaman push yang latar scaffold-nya solid, efeknya tampak sebagai tint tipis di atas grouped yang sama, bukan perubahan struktur.

## 6. Permukaan kaca dan mesh

### 6.1 MeshBackground

Widget baru `MeshBackground` di `lib/theme/glass.dart` (file kaca existing): `Positioned.fill` berisi `DecoratedBox` bergradasi linear base per tema ditambah radial blob token bagian 5 pada sudutnya. Tidak ada animasi, tidak ada `BackdropFilter`, tidak ada gambar aset. Widget ini tidak membaca data dan tidak bereaksi apa pun selain tema terang/gelap.

Pemakaian satu-satunya di rilis ini: lapisan paling belakang yang membungkus seluruh `Scaffold` shell, yaitu `Stack` berisi `MeshBackground` dan `Scaffold` transparan di atasnya, sehingga mesh terlihat di belakang konten tab sekaligus di margin luar pill tab bar. Konsekuensinya, `Scaffold` di dalam Beranda, Transaksi, Budget, dan Laporan menetapkan `backgroundColor: Colors.transparent` secara eksplisit, dan AppBar mereka memakai `glassBar` dari tema. Halaman push di luar shell tidak diubah latar scaffold-nya: mereka tetap solid grouped, sehingga kartu kaca di halaman push (Dompet) duduk di atas permukaan solid dan efek kacanya subtil lewat border specular dan gradasi isian.

Pill tab bar menempati slot `bottomNavigationBar` scaffold shell, yang secara struktural mengurangi tinggi body sebesar tinggi pill ditambah margin bawahnya. Karena itu tidak ada padding inset shell tambahan: konten terakhir tiap tab tidak tertutup pill oleh konstruksi slot, bukan oleh angka padding. Padding bawah internal scroll view yang sudah ada (misalnya Beranda 96) tetap dipertahankan apa adanya di dalam area body yang sudah menyusut.

### 6.2 Permukaan kaca yang diizinkan (daftar tertutup)

Implementer hanya boleh menerapkan dekorasi kaca pada permukaan berikut. Di luar daftar ini, kartu dan baris tetap solid seperti rilis iOS hibrida.

1. AppBar melalui `AppBarTheme` (translusen `glassBar`, hairline bawah separator dipertahankan). Normalisasi override latar AppBar HANYA dilakukan pada 4 tab akar shell (Beranda, Transaksi, Budget, Laporan): override `backgroundColor` eksplisit di file-file itu dihapus agar AppBar mereka benar-benar memakai `glassBar` tema di atas mesh, bukan stripe grouped opak (Beranda) atau transparan telanjang tanpa isian kaca (tab lain). Halaman push tidak dinormalisasi: perubahan tema saja yang berlaku di sana, dan override transparan existing dipertahankan karena scaffold solid grouped di belakangnya membuat hasilnya tetap tampak solid merata.
2. Tab bar pill di shell (bagian 6.3).
3. Hero saldo Beranda: gradient Tema Kartu existing TIDAK diganti isinya; ditambah border specular `glassBorder` dan highlight gradasi sangat tipis di tepi atas melalui dekorasi yang sama, radius tetap `SsrRadius.hero`, satu bayangan hero existing tetap satu-satunya bayangan kartu.
4. Kartu ringkasan Beranda: SEMUA kartu yang terdaftar di registry dashboard Beranda (`dashboard_cards.dart`, inventaris id-nya dibuat plan dari kode HEAD, bukan dari daftar nama di spec ini) dan tile pintasan 4 menu memakai dekorasi kaca simulasi (gradasi `glassFill` ke `glassFillSoft`, border `glassBorder`, radius kartu, tanpa bayangan). Satu pengecualian bernama: kartu grafik periode (`_periodBarsCard`) tetap solid karena grafik batang di atas translusen berisiko terbaca kabur. Teks sapaan, nama workspace, dan pemilih periode bukan kartu dan tidak memakai dekorasi kaca. Label kartu dan angka di atasnya memakai pasangan kontras bagian 5.
5. Kartu ringkasan utama tab: kartu tabungan Budget, kartu ringkasan Laporan (header ringkasan, bukan rekap baris), dan kartu total Dompet. Kartu budget per kategori, baris rekap, dan daftar dompet tetap solid.
6. Kontainer segmented bersama baru (bagian 7) memakai token `fill` per tema sebagai kontainernya (bukan `glassBar` putih translusen, yang tak terlihat di atas kartu putih solid tempat sebagian besar segmented duduk). Batas thumb terhadap kontainer di tema terang dihasilkan dari beda terang fill abu versus permukaan terangkat putih, ditambah border separator tipis dan bayangan lembut satu level pada thumb saja.

Widget pembantu: dekorasi kaca bersama disediakan sebagai fungsi `glassDecoration(BuildContext, {BorderRadius? radius})` di `lib/theme/glass.dart` atau sebagai varian dekorasi di `section_card.dart`, dipilih plan dengan satu sumber kebenaran untuk semua call site di atas. `GlassCard` existing TIDAK diubah perilakunya di rilis ini: ia dipakai banyak layar sebagai kartu solid campuran, dan mengubahnya menjadi translusen berisiko di tempat yang tidak terdaftar di sini. Pemakaian `GlassCard` untuk kartu ringkasan yang masuk daftar di atas dimigrasi ke dekorasi bersama oleh tasknya masing-masing.

### 6.3 Tab bar pill kaca

`_DockedNav` dan `_NavBtn` di `main_shell.dart` diganti struktur barunya, dengan pemetaan perilaku persis sama:

1. Kontainer pill melayang: margin horizontal 16, margin bawah 12 ditambah safe area bawah, tinggi isi 60, radius pill penuh, latar `glassBar` + border `glassBorder`, satu bayangan hero token sebagai satu-satunya bayangan melayang shell. Di belakang pill, mesh shell terlihat melalui translusensi.
2. Lima slot dalam satu baris: Beranda, Transaksi, tombol + di tengah, Budget, Laporan. Urutan dan indeks tab tidak berubah (`_select`, `_reloadTab`, TTL, dan seluruh logika non-visual shell tidak disentuh, diverifikasi dari diff).
3. Tombol + adalah lingkaran 48 primer solid di dalam pill (target sentuh 48, glyph plus 24 primer onPrimary), memanggil `_openQuickActions` persis seperti sekarang, tooltip `tr('qa_sheet_title')`. Karena tombol berada di dalam bar, ia tidak lagi melayang di atas konten yang di-scroll (temuan SS nomor 2 hilang oleh konstruksi).
4. Item tab: ikon 24 + label 10 seperti sekarang, area ketuk setiap slot mengisi tinggi pill (perbaikan target sentuh dari final review sebelumnya yang masih ~38px di kode lama harus tuntas di sini: slot InkWell mengisi tinggi kontainer 60, ripple di atas `Material` bar, bukan di bawah dekorasi).
5. Pill Mang AI tetap tidak kembali sebagai elemen melayang. Pintu chat tetap lewat sheet + dan ikon chat AppBar Beranda.

### 6.4 Yang tetap solid (daftar larangan kaca)

Daftar transaksi dan semua `TxRow`, baris dompet dan pengaturan, form dan input (termasuk `TxInputSheet` dan semua sheet lain termasuk `GlassSheetScaffold` isinya), PIN/numpad, bubble chat, grafik dan rekap baris, dialog. Sheet kustom ber-grabber sendiri dari fix wave final review tidak diubah pola grabbernya di rilis ini; kaca pada sheet hanya sebatas kontainer segmented di dalamnya bila ada.

## 7. Segmented thumb melayang bersama

1. Widget baru `SsrSegmented<T>` di `lib/widgets/tx_type_selector.dart`: kontainer token `fill` per tema radius pill dengan padding dalam 2. Thumb terpilih adalah latar pill per segmen (permukaan terang putih / gelap `#48484A` existing) dengan border separator tipis dan bayangan lembut satu level pada thumb saja, yang warnanya beranimasi `SsrMotion` 150ms. Thumb tidak meluncur terukur antar posisi: penyederhanaan sadar terhadap thumb geser iOS asli, dicatat di sini, karena call site Beranda duduk di konteks lebar tak terbatas (scroll horizontal) yang membuat thumb terukur tidak dapat dipakai di semua call site dengan satu widget. Celah antar segmen terlihat karena kontainer fill tampil di antara thumb dan tepi kontainer. Label terpilih w600 label token, label tidak terpilih sekunder. Tinggi target sentuh minimum 44 termasuk padding kontainer, dibuktikan widget test.
2. API: `SsrSegmented<T>({required List<(T, String)> segments, required T? selected, required ValueChanged<T> onChanged, bool expand = false, bool enabled = true, bool embedded = false})`. `selected: null` berarti tidak ada thumb terpilih (keadaan kosong Beranda saat calendar aktif). `expand: true` membuat segmen selebar rata dalam lebar terbatas; default `false` membuat segmen menyusut mengikuti label untuk konteks scroll horizontal. `enabled: false` menonaktifkan semua tap dengan warna label sekunder (dipakai call site disabled existing, misalnya detail workspace). `embedded: true` melewatkan dekorasi dan padding kontainer sendiri untuk penempatan di dalam kontainer Beranda. Nilai, label, dan penyeleksian di semua call site terpetakan 1:1. `TxTypeSelector` dipertahankan sebagai API publik di atas widget baru dengan nilai string `in/out/transfer` persis sama. `ssrSegmentedStyle` dan `ssrSegmentedContainer` lama boleh dipertahankan sebagai kompatibilitas selama migrasi call site, lalu dihapus pada task yang memigrasikan call site terakhirnya bila sudah tidak ada pemakai; plan mencatat pilihan ini dan mode `expand` per call site dari konteks layoutnya.
3. Re-tap segmen aktif tidak menembakkan `onChanged` (perilaku segmented yang benar), KECUALI jalur calendar Beranda: Beranda mempertahankan struktur hasil fix wave final review 2.85, yaitu satu kontainer luar berisi `SsrSegmented` intrinsic ter-embed untuk empat periode (selected null saat calendar aktif) dan pill calendar terpisah yang selalu dapat diketuk di dalam kontainer yang sama, lengkap dengan scroll horizontalnya. Pill calendar memakai warna thumb dan border yang sama dengan thumb segmented agar terbaca satu keluarga. Struktur ini tidak dipaksa masuk ke satu `SsrSegmented` lima segmen.
4. Call site yang dimigrasi: semua `SegmentedButton` yang hari ini memakai `ssrSegmentedStyle`, yaitu `TxTypeSelector` sendiri, Beranda (periode), Budget (warn_pct), Laporan (filter periode), Settings (6 segmented), Bill Splits, Debts, Recurring Bills, Workspace Detail, AI Chat. Inventaris final dibuat plan dari grep `SegmentedButton` di HEAD saat plan ditulis, bukan daftar spec ini, supaya tidak ada yang tertinggal.

## 8. Shell, Beranda, dan temuan SS

1. `MainShell`: `Stack` berisi `MeshBackground` sebagai lapisan paling belakang yang membungkus seluruh `Scaffold` shell yang transparan (body `IndexedStack` tab dan `bottomNavigationBar` pill), sehingga mesh terlihat di belakang konten sekaligus di margin luar pill. Pill menempati slot `bottomNavigationBar` dan tingginya mengurangi area body secara struktural, tanpa padding inset shell tambahan. Logika non-visual shell (reload, TTL, realtime, lifecycle, share intake, relock, offline bar) tidak berubah sebaris pun di luar builder tab bar, konstruksi Beranda, dan lapisan mesh. Offline bar tetap di atas konten dengan warna destruktif alpha existing.
2. Beranda: `Scaffold` transparan di shell, AppBar kompak tetap tanpa teks judul dengan semua aksi tepat satu kali (avatar profil, chat via `onMangAi` dengan fallback push existing, gear settings, mask). Task Beranda wajib membuktikan lebar deretan aksi di 360dp: hitung lebar total leading + aksi dari kode, dan bila ada risiko overflow (ikon terpotong seperti SS), perbaiki dengan mengencangkan hanya spacing/ukuran target yang masih >=44, bukan menghapus aksi. Titik menjadi label penuh dipertahankan, belum ada perubahan pada PIN dots.
3. Kartu ringkasan Beranda mengikuti daftar permukaan kaca bagian 6.2 butir 4. Urutan kartu dari prefs dashboard, mode Susun, kartu tersembunyi, dan semua callback tidak berubah. Hero: lihat bagian 6.2 butir 3.

## 9. File yang akan diubah

Fondasi dan widget bersama:

- `lib/theme/app_theme.dart`: token mesh dan glass `Ind`, `AppBarTheme` translusen, cermin token di `DribTokens` bila perlu oleh plan.
- `lib/theme/glass.dart`: `MeshBackground` dan dekorasi kaca bersama.
- `lib/widgets/tx_type_selector.dart`: `SsrSegmented<T>` dan sisa kompatibilitas.

Shell dan tab:

- `lib/screens/shell/main_shell.dart`: mesh layer, pill tab bar, tombol + dalam bar, bottom inset konten.
- `lib/screens/beranda/beranda_screen.dart`: scaffold transparan, hero specular, kartu ringkasan kaca, tile pintasan kaca, AppBar aksi 360dp, periode bermigrasi dengan calendar pill dipertahankan.
- `lib/screens/transaksi/transactions_screen.dart`, `lib/screens/budget/budgets_screen.dart`, `lib/screens/laporan/reports_screen.dart`: scaffold transparan di shell dan kartu ringkasan kaca sesuai daftar 6.2.
- `lib/screens/dompet/wallets_screen.dart`: kartu total kaca (satu-satunya permukaan kaca di halaman push ini).

Docs dan versi (task penutup implementasi):

- `DESIGN.md`: arah material ditambah satu sub-bagian glass terukur (mesh statis, daftar permukaan kaca tertutup, tanpa blur real-time v1, override dosis antislop tercatat), palet aktif lama tidak berubah.
- `pubspec.yaml` + `lib/utils/app_info.dart`: `2.86.0+316`.
- `assets/changelog_id.md`: entri teratas `Yang baru di 2.86.0` visual-only mengikuti pola file.
- `AGENTS.md` + `AUDIT.md`: catatan lokal mengikuti pola entri terakhir tiap file, ikut commit rilis ini.

Tidak disentuh: semua service, model, Supabase/SQL, native/CI workflow, aset, dan layar selain daftar di atas. Test baru hanya di `test/ios_chrome_test.dart` (kontras kaca terburuk dan perilaku segmented) dan penyesuaian assertion gaya pada test yang sudah ada bila bentuk segmented berubah mengikatnya.

## 10. Verifikasi dan kriteria selesai

1. Perhitungan kontras: pasangan teks di atas kaca dihitung dari token dengan komposit blob terburuk (skrip hitung atau helper luminance di test), semua teks normal >= 4.5 dan grafis >= 3.0 di kedua tema. Hasil angka dicatat di report tiap task yang menyentuh permukaan kaca.
2. Widget test baru: `SsrSegmented` menembakkan callback hanya pada segmen berbeda dan thumb berpindah (assert nilai callback dan posisi/seleksi, bukan piksel), `TxTypeSelector` tetap mengisi nilai yang sama, pill tab bar memiliki lima slot dengan target >= 44 (assert constraints/ukuran slot dari widget tree bila dapat diuji tanpa memompa shell penuh).
3. CI: `flutter analyze` nol issue, `flutter test` hijau penuh, build APK hijau, adalah gate rilis karena flutter tidak ada lokal.
4. Grep audit akhir: `BackdropFilter` tetap nol di `lib/`, `showDragHandle:false` hanya pada rute transparan ber-grabber kustom, tidak ada `Color(0x..)` chrome baru di luar token dan daftar allowlist spec iOS hibrida.
5. Gate visual device oleh owner setelah APK terbit: screenshot terang dan gelap untuk Beranda (termasuk keempat varian hero), Transaksi dan sheet input, Budget, Laporan, Dompet, Profil/Pengaturan, Lock PIN, pada font scale 1.3 untuk Beranda dan Pengaturan. Kriteria lolos: rasa kaca mewah terbaca, tidak ada teks pudar di atas mesh, pill tab bar tidak menutupi konten terakhir, segmented terbaca sebagai thumb melayang, dan tidak ada overflow 360dp.
6. Kriteria selesai rilis: CI hijau pada commit versi 2.86.0+316, APK arm64 bernama `SSR-SPACE-2.86.0-316-arm64.apk` terunduh berpola ke `/sdcard/Download/SSR-SPACE/`, catatan AGENTS/AUDIT lokal diperbarui, dan screenshot QA device sudah diperiksa owner. Temuan visual sesudahnya masuk fix wave dengan bump patch berikutnya sesuai aturan proyek.

## 11. Risiko yang diterima dan mitigasi

1. Mesh terang mencuci permukaan kaca menjadi nyaris tak terlihat. Mitigasi: blob terang dibatasi saturasi dan alpha di bagian 5; bila screenshot pilot terang terlihat pucat, penyesuaian alpha blob adalah satu konstanta per token, bukan redesign.
2. Angka di atas kaca di area blob terkuat turun kontras. Mitigasi: perhitungan kasus terburuk sebelum kode, dan daftar teks di atas kaca hanya yang berukuran judul/angka besar atau label token penuh.
3. Scroll jank. Mitigasi struktural: nol blur, mesh adalah satu `DecoratedBox` statis di belakang konten, permukaan kaca adalah gradasi warna tanpa efek runtime per frame.
4. Migrasi segmented mengubah perilaku call site. Mitigasi: pemetaan nilai/label/callback 1:1 per call site diinventarisir plan, widget test callback per widget bersama, dan jalur calendar Beranda dikecualikan secara eksplisit.
5. Pill melayang menutupi konten tab terakhir. Mitigasi: bottom inset shell dihitung dari tinggi pill + margin + safe area dan diverifikasi screenshot tiap tab.
6. AppBar translusen di halaman push menampakkan scaffold solid di belakangnya secara berbeda dari tab. Mitigasi: scaffold push tetap solid grouped, sehingga AppBar translusen di atasnya tampak solid merata; diverifikasi pada screenshot Profil/Pengaturan dan detail dompet.

## 12. Di luar scope (follow-up yang tidak berubah)

1. Blur asli (`BackdropFilter`) terbatas tab bar/AppBar bila bukti performa device mendukung, follow-up terpisah.
2. Liquid glass penuh lintas semua kartu.
3. Animasi masuk konten, parallax mesh saat scroll, dan semua motion di luar transisi thumb segmented 150ms existing.
4. Perubahan hero gradient Tema Kartu, PIN dots, dan grabber sheet kustom hasil final review 2.85.
