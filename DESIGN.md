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
  saldo gradient, dialog/sheet beralasan, dan tombol + shell.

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
grup bila cocok. Satu grabber per route: route opak memakai handle
tema, route transparan dengan wadah kustom mematikan handle tema
(`showDragHandle: false`) dan menggambar grabber kustomnya sendiri di
dalam wadah. Dialog radius 14.

## Kontrol

- Segmented iOS: kontainer fill, segmen terpilih permukaan terangkat,
  teks terpilih w600 label, tidak terpilih secondary.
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

- Tab bar datar 4 tab (Beranda, Transaksi, Budget, Laporan): kontainer
  permukaan alpha 0.94 di atas grup, hairline atas 0.5, ikon 24,
  label 10 (w500 tidak terpilih, w600 terpilih), warna terpilih primer.
  Tidak ada indikator pill di belakang tab terpilih.
- Profil adalah route (bukan tab), dibuka dari avatar Beranda.
- Tombol + tengah flat diameter 48 (satu-satunya bayangan melayang di
  shell) membuka sheet Aksi Cepat; bukan tab kelima.
- Large Title hanya di 4 tab akar sebagai item pertama scroll view —
  judul AppBar kompak keempat tab dikosongkan, semua aksi AppBar tetap
  muncul tepat satu kali. Halaman push mempertahankan judul AppBar
  kompaknya.

## Batas sadar (pengecualian yang disetujui)

- Tanpa blur asli: translusensi tab bar disimulasi alpha 0.94
  (performa). Tidak ada `CupertinoApp`, tidak ada `BackdropFilter`.
- Tanpa SF Pro: tipografi tetap Plus Jakarta Sans.
- Ripple Material dipertahankan sebagai umpan balik tekan.
- Large Title tidak sticky: ikut tergulung saat scroll; orientasi
  dijaga tab bar aktif plus AppBar kompak beraksi.
- Hero saldo gradient adalah pengecualian: pilihan Tema Kartu pengguna
  (`cardTheme`) tetap berfungsi persis. Semua kartu grup lain datar;
  tidak ada gradient chrome baru dari pengecualian ini.
- PIN dots dipertahankan: titik `PinField` existing (terisi = titik
  penuh warna label tema, kosong = transparan dengan cincin separator
  penuh, kolom aktif = primer penuh, error destruktif); logika
  `pinKeyInput`/auto-verify tidak berubah.

## Riwayat arah (non-aktif)

Ledger Premium, revisi Industrial, lalu Paper Ledger silih berganti
menjadi arah aktif sebelum 2026-12-15 dan kini superseded oleh arah di
atas. Riwayat token dan keputusan lama tercatat di `AGENTS.md`/`AUDIT.md`
dan spec historis; palet lama tidak lagi menjadi instruksi aktif.
