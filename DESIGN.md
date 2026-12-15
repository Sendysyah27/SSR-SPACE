# DESIGN.md: SSR SPACE

**Simple. Secure. Reliable. Your Finance Space.**

Aplikasi pencatatan pemasukan dan pengeluaran multi-workspace untuk Indonesia. Dipakai tiap hari, sering malam, satu tangan.

## Arah aktif: iOS Hibrida SSR (2026-12-15)

Satu arah aktif: chrome mengikuti pola iOS, identitas SSR tetap. Spec otoritatif:
`docs/superpowers/specs/2026-12-15-ios-hybrid-design.md` (plan:
`docs/superpowers/plans/2026-12-15-ios-hybrid.md`).

- Latar grup memisahkan kartu permukaan tanpa bayangan; pemisah hairline.
- Warna hanya untuk arti dan identitas: primer SSR untuk aksi, rust untuk
  keluar/destruktif, gold untuk tabungan, warna brand dompet apa adanya.
- Nominal adalah fokus: tabular, selalu lewat `rp()`/`amt()`.
- Radius: kartu grup 16, hero 20, input 10, tile 10, tombol 14, chip 8,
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

## Dials

Dial: ENERGY 1 / RHYTHM 2 / MOTION 1.

Design Read: aplikasi keuangan phone-first untuk pemakai Indonesia, mode
Operate (pengguna menyelesaikan tugas catat, pantau, atur), bahasa visual =
chrome iOS yang tenang dengan identitas buku kas SSR. Dial tetap
ENERGY 1 / RHYTHM 2 / MOTION 1.

## Palette

Token di `Ind` (`lib/theme/app_theme.dart`), kedua tema simetris:

- Terang: grouped `#F2F2F7`, surface `#FFFFFF`, label `#1C1C1E`,
  secondary `#636366`, separator `#C6C6C8`, primary `#0E4B44`,
  fill `Color(0x1F767680)`.
- Gelap: grouped `#000000`, surface `#1C1C1E`, label `#F2F2F7`,
  secondary `#98989D`, separator `#38383A`, primary `#5FCBB0`,
  fill `#2C2C2E`, onPrimary `#000000`.
- Destruktif teks: terang `#B23A2E`, gelap `#E88A79`. System red hanya
  untuk fill grafik non-teks, dilarang untuk teks. Chip danger gelap
  memakai tint `#E88A79` alpha 0.16, bukan warna error tema langsung.
- Warna arti uang tidak berubah: masuk mengikuti primer per tema, keluar
  rust per tema, tabungan gold existing. Warna brand dompet dan warna
  slot kategori tidak berubah — itu identitas data, bukan chrome.
- Semua pasangan teks baru minimal rasio 4.5 (normal) atau 3.0
  (besar/grafis). Angka terukur per pasangan di spec bagian 5.
- Mesh statis (token `Ind`, spec glass bagian 5): terang di atas grouped —
  `meshMintL #9FD8C0` alpha 0.30, `meshPeachL #F2C894` alpha 0.26,
  `meshSkyL #A8C8EC` alpha 0.22. Gelap di atas hitam — `meshEmeraldD
  #0E4B44` alpha 0.40, `meshTealD #0A3B35` alpha 0.45, `meshGoldD #C9A227`
  alpha 0.12.
- Permukaan kaca: isian gradasi `glassFill` (terang putih 0.62 → 0.45;
  gelap putih 0.08 → 0.04), border specular `glassBorder` (terang putih
  0.65; gelap putih 0.16), latar bar `glassBar` (terang putih 0.55; gelap
  hitam 0.45). Nilai token lama tidak berubah.

## Tipografi

- **Plus Jakarta Sans** (`SsrFonts.body`): semua teks UI, bobot 400-700,
  dibundel di `assets/fonts/` (jalan offline). Tidak ada font baru;
  SF Pro tidak dibundel. Anton hanya wordmark brand existing.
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

- Nominal hero Beranda 34/w700 tracking rapat. Uang selalu tabular
  (`FontFeature.tabularFigures()` lewat `rp()`/`amt()`).

## Ikon

- **Coolicons**: ikon aplikasi (aset `assets/icons/coolicons/`, render
  via `CoolSvg`/`DuoIcon`). Aset dan warna identitas tidak berubah;
  radius wadah mengikuti token tile.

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

## Gerak

MOTION 1. Durasi 150/200/250ms `easeOutCubic` (`SsrMotion`), transisi
halaman dan sheet bawaan Flutter. Gerak hanya umpan balik tekan,
buka/tutup sheet, dan ganti konten loading. Tanpa loop tanpa akhir,
tanpa parallax.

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
- Tanpa SF Pro: tipografi tetap Plus Jakarta Sans.
- Ripple Material dipertahankan sebagai umpan balik tekan.
- Large Title tidak sticky: ikut tergulung saat scroll; orientasi
  dijaga tab bar aktif plus AppBar kompak beraksi.
- Hero saldo gradient adalah pengecualian: pilihan Tema Kartu pengguna
  (`cardTheme`) tetap berfungsi persis dengan border specular
  `glassBorder` di atasnya (isi gradient tidak berubah). Di luar daftar
  permukaan kaca tertutup, semua kartu grup lain datar; tidak ada
  gradient chrome baru dari pengecualian ini.
- PIN dots dipertahankan: titik `PinField` existing (terisi = titik
  penuh warna label tema penuh, kosong = transparan dengan cincin separator
  penuh, kolom aktif = primer penuh, error destruktif); logika
  `pinKeyInput`/auto-verify tidak berubah.

## Riwayat arah (non-aktif)

Ledger Premium, revisi Industrial, lalu Paper Ledger silih berganti
menjadi arah aktif sebelum 2026-12-15 dan kini superseded oleh arah di
atas. Riwayat token dan keputusan lama tercatat di `AGENTS.md`/`AUDIT.md`
dan spec historis; palet lama tidak lagi menjadi instruksi aktif.
