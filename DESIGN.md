# DESIGN.md: SSR SPACE

**Simple. Secure. Reliable. Your Finance Space.**

Aplikasi pencatatan pemasukan dan pengeluaran multi-workspace untuk Indonesia. Dipakai tiap hari, sering malam, satu tangan.

## Arah aktif: iOS Hibrida SSR (2026-12-15)

Satu arah aktif: chrome mengikuti pola iOS, identitas SSR tetap. Spec otoritatif:
`docs/superpowers/specs/2026-12-15-ios-hybrid-design.md` (plan:
`docs/superpowers/plans/2026-12-15-ios-hybrid.md`).

- Latar grup memisahkan kartu permukaan tanpa bayangan; pemisah hairline.
- Hitam-putih untuk semua aksen (+347): primer ink/putih untuk aksi,
  rust hanya untuk keluar/destruktif, tabungan dan brand grayscale.
- Nominal adalah fokus: tabular bila font terpilih mendukung `tnum`
  (flag `tabularFigures` selalu dipertahankan di gaya uang; kesejajaran
  bergantung font — lihat Tipografi), selalu lewat `rp()`/`amt()`.
- Radius: kartu grup 16, hero 20, input 10 (field sheet input melayang
  tanpa isian — lihat Kontrol), tile 10, tombol 14, chip 8,
  pill 999 hanya untuk status/tag. Bayangan hanya hero melayang, kartu
  saldo gradient, dialog/sheet beralasan, dan pill tab bar melayang.

### Lapisan kaca terukur (2026-12-15)

Di atas fondasi iOS hibrida ada lapisan glass terukur (spec
`docs/superpowers/specs/2026-12-15-glass-premium-design.md`, plan:
`docs/superpowers/plans/2026-12-15-glass-premium.md`): mesh aurora statis
token bagian Palette di belakang shell, dan kaca simulasi translusen
hanya pada daftar permukaan tertutup berikut — AppBar (`glassBar` tema),
pill tab bar, hero saldo (border specular di atas gradient Tema Kartu
existing, isi gradient tidak berubah), kartu ringkasan Beranda dari
registry dashboard + 4 tile pintasan (kartu grafik periode tetap solid),
kartu tabungan Budget, kartu ringkasan Laporan, kartu total Dompet,
kartu ringkasan detail dompet, dan
kontainer segmented bersama (token `fill`). Di luar daftar ini semua
kartu, baris, form, sheet, PIN, dan bubble chat tetap solid. Rilis ini
tanpa `BackdropFilter`: blur real-time diabaikan karena biaya GPU di HP
kelas bawah, dan latar di belakang kaca memang mesh statis sehingga
translusensi warna setara visualnya; blur asli hanya follow-up terbatas
tab bar bila bukti performa mendukung. Override dosis antislop R-10/R-13
(kaca/glow) tercatat di spec bagian 3 dan hanya berlaku pada daftar
tertutup ini.

### Premium Input & Voice (2026-12-15, 2.87.0)

Di atas fondasi itu (spec
`docs/superpowers/specs/2026-12-15-premium-input-voice-design.md`, plan:
`docs/superpowers/plans/2026-12-15-premium-input-voice.md`): set ikon SVG
premium garapan mendahului Coolicons pada pemetaan ikon utama lewat
dispatcher `SsrIcon`; field sheet input (catat + Ollo) melayang tanpa
isian kotak dengan garis bawah hairline; font aplikasi dapat dipilih
pengguna di Pengaturan (Sistem/Plus Jakarta Sans/Fraunces/Anton, default
Plus Jakarta Sans) sebagai perilaku tema untuk semua slot teks; dan
Asisten Suara menampilkan caption live interim/final tanpa gerbang
offline pasif, dengan stop yang menunggu hasil final. Token palet dan
radius lain tidak berubah; warna uang tidak berubah.

### Beranda ala poster (2026-12-16)

Komposisi Beranda mengikuti poster Threads yang dipilih owner (spec
`docs/superpowers/specs/2026-12-16-beranda-poster-design.md`): nominal
surplus periode di tengah hero gradient Tema Kartu, kartu Masuk/Keluar
sejajar dengan tile ikon tint (tap tetap ke sheet rincian), daftar
Transaksi Terakhir per baris kartu sendiri dengan varian poster `TxRow`
(tile kategori, badge brand dompet, nominal rata kanan, jam) dan header
hari berisi net harian. Token, radius, dan warna uang tidak berubah;
varian poster hanya di Beranda pada rilis ini, layar lain memakai baris
default. Bottom nav shell dan seksi Beranda lain tidak berubah.

### Kartu debit + clay hitam-putih (2026-12-18, +345)

Permukaan uang utama hitam-putih mengikuti tema (perintah owner,
gelap DAN terang): kartu surplus Beranda adalah kartu debit datar
(gelap hitam/teks putih, terang putih/teks hitam, serif Fraunces,
maskot kucing clay, gelombang halus, nol hijau), daftar Dompet
tumpukan kartu vertikal overlap dengan logo brand monokrom di
lingkaran pojok kanan atas, ikon app kucing clay lingkaran latar
hitam, dan 10 ikon kategori clay hitam-putih varian per tema di
semua permukaan kategori. Warna arti uang di luar permukaan ini
tidak berubah.

### Clay nav/quick/reports/saving (2026-12-18, +346)

Bottom nav, Aksi Cepat, Insight/transfer Laporan, dan ilustrasi
Saving goals memakai ikon clay hitam-putih generate (192px, jar
384px) dengan cacheWidth; tab aktif pill ink hitam/putih, quick di
tile abu/charcoal, Saving goals tema monokrom lokal, grafik Laporan
tangga abu. Nominal arti uang tidak berubah.

### Monokrom total (2026-12-18, +347)

Seluruh aksen aplikasi hitam-putih mengikuti tema, tanpa kecuali
layar/menu/sheet/dialog: primer terang ink #111111 (onPrimary putih),
primer gelap putih (onPrimary hitam), semua slot ColorScheme abu
murni (container M3 ungu dilarang bocor ke FAB/chip/kalender),
mesh aurora abu, grafik/progres/switch/chip/badge/snackbar abu,
ilustrasi empty-state clay/grayscale transparan, logo brand
dirender grayscale. Nominal masuk = primer hitam-putih; satu-satunya
warna tersisa merah/rust semantik untuk keluar + destruktif.
E-Money NFC: hero kartu clay + animasi scan (ring denyut, float,
garis sapu; sukses ring solid + centang; reduce-motion diam).

### Widget Ledger Editorial (2026-12-18, +349)

Tiga widget homescreen 3x2 (Hari Ini/Budget/Saldo) memakai style C
Ledger Editorial pilihan owner dari mockup FigCraft: permukaan datar
radius 24 (terang putih/teks hitam, gelap #111111/teks putih mengikuti
tema app), wordmark + tanggal, medallion kucing clay yang sama,
hairline, metrik besar kiri, kolom metrik kanan dipisah garis
vertikal, chart keluar 7 hari tangga abu (bar tertinggi ink), aksi
− Keluar primer invers / + Masuk / NFC. Nol hijau/emas; merah tidak
dipakai di widget. Picker membedakan ketiganya lewat label +
previewLayout. Hotfix +350: hairline/divider/spacer wajib elemen whitelist RemoteViews (LinearLayout), bukan View polos; metrik tanpa autoSize, ukuran diatur provider dari panjang string.

## Dials

Dial: ENERGY 1 / RHYTHM 2 / MOTION 1.

Design Read: aplikasi keuangan phone-first untuk pemakai Indonesia, mode
Operate (pengguna menyelesaikan tugas catat, pantau, atur), bahasa visual =
chrome iOS yang tenang dengan identitas buku kas SSR. Dial tetap
ENERGY 1 / RHYTHM 2 / MOTION 1.

## Palette

Token di `Ind` (`lib/theme/app_theme.dart`), kedua tema simetris:

- Terang: grouped `#F2F2F7`, surface `#FFFFFF`, label `#1C1C1E`,
  secondary `#636366`, separator `#C6C6C8`, primary `#111111`,
  fill `Color(0x1F767680)`.
- Gelap: grouped `#000000`, surface `#1C1C1E`, label `#F2F2F7`,
  secondary `#98989D`, separator `#38383A`, primary `#FFFFFF`,
  fill `#2C2C2E`, onPrimary `#000000`.
- Destruktif teks: terang `#B23A2E`, gelap `#E88A79`. System red hanya
  untuk fill grafik non-teks, dilarang untuk teks. Chip danger gelap
  memakai tint `#E88A79` alpha 0.16, bukan warna error tema langsung.
- Warna arti uang tidak berubah: masuk mengikuti primer hitam-putih per tema, keluar
  rust per tema, tabungan abu. Logo brand dirender grayscale dan
  slot kategori tangga abu (+347 monokrom total).
- Semua pasangan teks baru minimal rasio 4.5 (normal) atau 3.0
  (besar/grafis). Angka terukur per pasangan di spec bagian 5.
- Mesh statis (token `Ind`, spec glass bagian 5): terang di atas grouped —
  `meshMintL #C4C4C4` alpha 0.30, `meshPeachL #CFCFCF` alpha 0.26,
  `meshSkyL #C3C3C3` alpha 0.22. Gelap di atas hitam — `meshEmeraldD
  #383838` alpha 0.40, `meshTealD #2C2C2C` alpha 0.45, `meshGoldD #A0A0A0`
  alpha 0.12.
- Permukaan kaca: isian gradasi `glassFill` (terang putih 0.62 → 0.45;
  gelap putih 0.08 → 0.04), border specular `glassBorder` (terang putih
  0.65; gelap putih 0.16), latar bar `glassBar` (terang putih 0.55; gelap
  hitam 0.45). Nilai token lama tidak berubah.

## Tipografi

- **Font aplikasi dapat dipilih pengguna** (Pengaturan → Font aplikasi,
  prefs `app_font_family`, default `pjs`): `system` = font platform,
  `pjs` = Plus Jakarta Sans, `fraunces` = Fraunces, `anton` = Anton.
  Opsi bundel (`pjs`/`fraunces`/`anton`) ada di `assets/fonts/` (jalan
  offline); `system` adalah font platform (resolusi `null`, tidak
  dibundel). Validasi fail-safe ke `pjs` untuk nilai rusak. Pilihan
  berlaku untuk semua slot teks tema
  (termasuk numerik/uang dan `displaySmall`); `SsrFonts.body` tetap
  konstanta kompatibilitas `'PlusJakartaSans'` dan nilai efektifnya
  resolusi notifier `appFontFamily`. `FontFeature.tabularFigures()` pada
  gaya uang dipertahankan apa pun fontnya — tetapi kesejajaran tabular
  hanya terjamin bila font terpilih mendukung fitur `tnum`; font tanpa
  `tnum` turun ke angka proporsional sebagai konsekuensi pilihan
  pengguna yang terlihat di pratinjau kartu font. SF Pro tidak dibundel.
- Skala (Large Title sampai Caption):

| Slot / peran | Ukuran/bobot | Pemakaian |
|---|---|---|
| Large Title | 32, w700, letterSpacing -0.4 | Judul 4 tab akar |
| `displaySmall` | 32, w700, letterSpacing -0.5 | Nominal hero besar |
| `titleLarge` | 22, w600, letterSpacing -0.3 | AppBar dan judul layar |
| `titleMedium` | 17, w600 | Headline, judul seksi kartu |
| `titleSmall` | 15, w600 | Subhead |
| `bodyLarge` | 16, w400, height 1.45 | Body utama |
| `bodyMedium` | 14, w400, height 1.4 | Body padat (daftar) |
| `bodySmall` (Caption) | 13, w400, warna secondary | Footnote, subjudul baris, header seksi grup |
| `labelLarge` | 14, w600 | Label tombol kecil |

- Nominal hero Beranda 34/w700 tracking rapat. Uang selalu memakai
  `FontFeature.tabularFigures()` lewat `rp()`/`amt()` — flag fitur
  dipertahankan di semua pilihan font, tetapi kesejajaran tabular hanya
  bila font terpilih mendukung `tnum` (font tanpa `tnum` turun ke angka
  proporsional sebagai konsekuensi pilihan pengguna).

## Ikon

- **Dispatcher `SsrIcon`** (`lib/theme/app_icons.dart`): ikon yang
  dirender dari `IconData` generik lewat dispatcher ini — bila
  `fontFamily` ikon adalah keluarga PhosphorDuotone ia mendelegasikan
  ke `DuoIcon` (jalur SVG yang sama, jadi pemanggilan `DuoIcon` langsung
  dengan `AppIcons` tetap sah), selain itu ia menggambar `Icon` Material
  polos. Jangan render `Icon(AppIcons...)` langsung di call site
  (glyph font mati di katalog SVG); satu-satunya `Icon(...)` internal
  yang sah adalah fallback font di dalam `DuoIcon` sendiri.
- **Precedence pemetaan**: aset SVG premium garapan
  (`assets/icons/premium/`, grid 24, stroke 1.8, ujung membulat,
  `currentColor` semantik) didahulukan untuk daftar ikon utama tertutup
  (navigasi/aksi: home, transactions, budget, reports, add, scan, voice,
  chat, settings, eye/eyeOff, search, close, check, trash, lock,
  calendar, wallet, chevronLeft/Right terpisah, arrowDown/Up, docOcr,
  backspace, camera — spec premium bagian 5); ikon lain tetap memakai
  Coolicons (`assets/icons/coolicons/`) persis. Mikrofon memakai aset
  `voice` yang sama di semua permukaan. Aset dan warna identitas tidak
  berubah; radius wadah mengikuti token tile.

## Motif

Grup iOS: kartu inset radius 16 di atas latar grup, tanpa bayangan,
pemisah hairline 0.5 separator dengan indent 16 di antara baris (tidak
ada hairline setelah baris terakhir). Label seksi adalah header footnote
13 secondary di luar kartu, bukan isi kartu. Satu-satunya dekorasi yang
berulang.

Sheet mengikuti chrome yang sama: radius atas 20, isi dibungkus kartu
grup bila cocok. Satu grabber per route: route opak memakai handle tema
opak (`showDragHandle: true` dari tema), route transparan dengan wadah
kustom mematikan handle tema (`showDragHandle: false`) dan menggambar
grabber kustomnya sendiri di dalam wadah. Dialog radius 14.

## Kontrol

- Segmented iOS (`SsrSegmented` bersama): kontainer token `fill` radius
  pill dengan padding dalam 2; segmen terpilih adalah thumb melayang
  terangkat (border separator tipis + bayangan lembut satu level pada
  thumb saja, warna beranimasi 150ms), teks terpilih w600 label, tidak
  terpilih secondary; target sentuh minimum 44. `TxTypeSelector` tetap
  API publik di atas widget ini.
- Switch mengikuti tema: track terpilih primer, thumb terpilih putih,
  outline track transparan. Tanpa widget switch custom.
- Tombol primer solid radius 14 tanpa gradient/glow; tombol ikon 44x44
  dengan tooltip/semantics existing.
- Input melayang (hanya sheet input `TxInputSheet` + sheet Ollo): tanpa
  isian kotak — teks langsung di atas permukaan sheet, garis bawah
  hairline separator tak terlihat saat diam, primer 1.5 saat fokus,
  destruktif saat error (teks error existing tetap di bawah field).
  Label statis kecil 11–12 secondary di atas nilai hanya pada field
  berlabel/hint pendek existing (memakai ulang kunci string hint itu);
  field berhint kalimat panjang cukup bergaya garis bawah. Tinggi sentuh
  minimum 44. Field Pengaturan/auth/form lain tidak berubah. Tile Aksi
  Cepat pada sheet yang sama ikut tanpa latar kotak: ikon premium +
  label langsung di permukaan sheet, warna aksi hanya pada glyph, tetap
  dapat diketuk 48+ dengan ripple.
- Suara live (Asisten Suara): caption interim tampil secondary miring,
  kata final label w600 — area keterangan ber tinggi minimum cadangan
  (anti layout jump) di bawah orb, plus satu baris pratinjau uraian
  ketik-cepat (nominal/kategori/dompet terdeteksi, atau "terdengar:
  <teks>"). Tidak ada gerbang offline pasif di kedua jalur suara
  (recognizer yang memvonis kegagalan jaringan); stop menunggu hasil
  final sesaat (grace 1200ms) sebelum parse, teks partial tetap dipakai
  bila final tak datang. Jalur mikrofon sheet input: partial/final tetap
  menimpa field ketik-cepat (tanpa gaya interim di dalam satu
  controller — keterbatasan sadar), pesan error membedakan kemungkinan
  jaringan lewat flag saat itu juga. Layar error menampilkan satu baris
  diagnostik kecil: kode error recognizer asli, fase gagal
  (init/izin/start/dengar/stop), dan percobaan locale yang dipakai.
  Native: `stop` hanya memanggil `stopListening()`; `destroy()` hanya
  terjadi saat `start` berikutnya menggantikan recognizer lama (bukan
  saat hasil final/error diterima) — sama dengan komentar kode pada
  blok injeksi suara di `.github/workflows/apk.yml`.

## Gerak

MOTION 1, anti-slop (P1-4). Satu token `SsrMotion`: press 120 /
micro 160 / standard 240 / sheet 320 / screen 400ms, keluar 70%
masuk; kurva enter `easeOutCubic`, exit `easeInCubic`, move
`easeInOutCubic`; spring hanya lepas-gestur. Gerak hanya yang
menjelaskan: umpan balik tekan (skala 0,97), ganti tab/segmen
(indikator meluncur), sheet, angka berubah (count-up tabular, mati
saat disamarkan), item masuk (stagger 28ms maks 6), sukses simpan
(centang stroke, tak pernah memblokir). Maks 1 animasi dominan per
layar; tanpa loop dekoratif, partikel, confetti, parallax, bounce;
hanya transform+opacity; semua durasi lewat `SsrMotion.dur`
(reduce-motion = instan). Haptic: selection tab/segmen, light
tombol utama/FAB, medium sukses/hapus, heavy destruktif final.

## Navigasi

- Tab bar pill kaca melayang 4 tab (Beranda, Transaksi, Budget, Laporan):
  margin horizontal 16, margin bawah 12 + safe area, tinggi isi 60,
  radius pill penuh, latar `glassBar` + border `glassBorder`, satu
  bayangan melayang shell; ikon 24, label 10 (w500 tidak terpilih, w600
  terpilih), slot ketuk mengisi tinggi pill. Ia menempati slot
  `bottomNavigationBar` sehingga tinggi pill mengurangi area body secara
  struktural — konten terakhir tidak tertutup.
- Profil adalah route (bukan tab), dibuka dari avatar Beranda.
- Tombol + adalah lingkaran 48 primer solid di dalam pill (slot tengah
  kelima, bukan tab) membuka sheet Aksi Cepat; karena di dalam bar, ia
  tidak lagi melayang di atas konten yang di-scroll.
- Large Title hanya di 4 tab akar sebagai item pertama scroll view —
  judul AppBar kompak keempat tab dikosongkan, semua aksi AppBar tetap
  muncul tepat satu kali. Halaman push mempertahankan judul AppBar
  kompaknya.

## Batas sadar (pengecualian yang disetujui)

- Tanpa blur asli di rilis kaca v1: kaca disimulasi translusensi warna
  di atas mesh statis (performa HP kelas bawah); tidak ada
  `BackdropFilter`. Tidak ada `CupertinoApp`.
- Tanpa SF Pro: font bawaan tetap Plus Jakarta Sans; pilihan font
  pengguna (Sistem/PJS/Fraunces/Anton) adalah perilaku tema yang dapat
  dipilih, bukan font baru di luar bundel.
- Ripple Material dipertahankan sebagai umpan balik tekan.
- Large Title tidak sticky: ikut tergulung saat scroll; orientasi
  dijaga tab bar aktif plus AppBar kompak beraksi.
- Hero saldo gradient adalah pengecualian: pilihan Tema Kartu pengguna
  (`cardTheme`) tetap berfungsi persis dengan border specular
  `glassBorder` di atasnya (isi gradient tidak berubah). Di luar daftar
  permukaan kaca tertutup, semua kartu grup lain datar; tidak ada
  gradient chrome baru dari pengecualian ini.
- PIN dots dipertahankan: titik `PinField` existing (terisi = titik
  warna label tema penuh, kosong = transparan dengan cincin separator
  penuh, kolom aktif = primer penuh, error destruktif); logika
  `pinKeyInput`/auto-verify tidak berubah.

## Riwayat arah (non-aktif)

Ledger Premium, revisi Industrial, lalu Paper Ledger silih berganti
menjadi arah aktif sebelum 2026-12-15 dan kini superseded oleh arah di
atas. Riwayat token dan keputusan lama tercatat di `AGENTS.md`/`AUDIT.md`
dan spec historis; palet lama tidak lagi menjadi instruksi aktif.
