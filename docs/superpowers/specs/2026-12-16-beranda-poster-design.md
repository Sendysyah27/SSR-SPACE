# Beranda ala poster Threads (adaptasi SSR)

Status: disetujui user 2026-12-16 (opsi C, antislop during). Tiga keputusan
owner pada seksi terakhir sudah dipilih dan dicatat di spec ini.

Referensi: https://www.threads.com/share/_nm_qP8J7 menjadi postingan @nazrielnr
("fitur foto struk done"). Isi video tidak terbaca dari luar, bukti yang ada
hanya poster frame. File poster disimpan lokal di
`/sdcard/Download/SSR-SPACE/referensi/struk-threads-nazrielnr-portrait.jpg`
dan `struk-threads-nazrielnr-share.jpg`.

Reading this as: aplikasi keuangan phone-first untuk pemakai Indonesia, mode
Operate, bahasa visual iOS Hibrida SSR dengan komposisi Beranda mengikuti
poster, dial ENERGY 1 / RHYTHM 2 / MOTION 1 (dari DESIGN.md, tidak berubah).

## Intent

User meminta Beranda SSR diadaptasi seperti desain pada poster Threads:
nominal total di tengah, dua kartu Masuk/Keluar sejajar, daftar transaksi
per hari dengan net harian, dan baris transaksi berbentuk kartu sendiri
dengan tile ikon kategori, badge brand dompet, nominal bertanda rata kanan,
dan jam di bawah nominal.

## Batas dan konflik yang disetujui sadar

- DESIGN.md aktif adalah iOS Hibrida SSR. Poster memakai kartu gelap
  nyaris hitam di semua permukaan. Adaptasi ini meniru komposisi poster,
  bukan palet mentahnya: warna tetap dari token tema SSR di kedua tema.
  Token gelap SSR (`Ind` grouped hitam, surface `#1C1C1E`) memang sudah
  nyaris sama dengan poster, jadi mode gelap terlihat paling dekat.
- Antislop R-37: direction aktif (DESIGN.md) bertabrakan dengan permintaan
  clone ini pada satu titik, komposisi hero Beranda. Owner sudah memilih
  opsi C setelah konflik itu dinamai di chat. Override dicatat di sini,
  arah lain DESIGN.md tidak berubah.
- Antislop R-30 melarang clone produk lain tanpa diminta. User meminta
  eksplisit, jadi pengecualian berlaku. Identitas SSR (font, token warna,
  ikon SVG existing) tetap dipakai, bukan meniru aset poster.

## Yang terlihat di poster

- Bar atas: pill periode "Semua Periode" dan ikon lonceng ber-badge.
- Label "Total Saldo" di tengah, nominal besar di bawahnya.
- Seksi "Keuangan Anda" + "Detail": dua kartu sejajar, Pemasukan
  `Rp 5.500.000` (ikon hijau) dan Pengeluaran `Rp 1.587.000` (ikon merah).
- Seksi "Transaksi" + pill "Semua": header hari "Hari ini" dengan net
  `- Rp 300.000` rata kanan.
- Baris transaksi kartu sendiri: tile ikon mobil oranye, judul item
  "Bensin Pertamax Fortuner", badge `BCA` biru + kategori "Transportasi",
  nominal `- Rp 300.000` rata kanan, jam `01:20` kecil di bawah nominal.
- Grup "Kemarin" dengan net `+ Rp 4.213.000`, pola baris sama.
- Bottom nav pill gelap lima ikon (tidak diadaptasi, lihat keputusan 7).

## Beranda SSR saat ini

Urutan di `_content` (`lib/screens/beranda/beranda_screen.dart:1861`):
Large Title, kartu sapaan, indikator refresh, nama workspace, pill periode,
hero gradient surplus, kartu batang periode, navigator periode, menu row,
seksi dashboard registry (14 kartu bisa disusun ulang), saran tagihan,
header Transaksi Terakhir, daftar per hari (maks 7 grup, 5 baris per grup)
dalam kartu grup + divider inset.

Fakta pendukung:

- Hero `_surplusCard` (baris 2006): label SURPLUS/DEFISIT rata kiri,
  nominal 34px rata kiri, baris Masuk/Keluar (`_heroFlow`) dengan hairline
  dan bar share 4px, tap membuka sheet rincian per tipe (`_showHeroTxSheet`,
  data query sendiri, bukan halaman pertama).
- Angka hero adalah agregat periode aktif (`figIn`/`figOut`): bulan dari
  RPC `month_mix`, pill rentang lain dari `listRange` dengan fallback lipat
  halaman tampil (`_rangeFigures`, baris 146). Bukan saldo semua waktu.
- `TxRow` bawaan (`lib/widgets/tx_row.dart:17`): judul "Jenis: nominal",
  chip kategori/otomatis/tanpa-dompet/pencatat, subtitle tanggal dan kode.
- `DayHeader` (`lib/widgets/day_header.dart:9`): kanan menampilkan cacah.
- Badge brand siap dipakai: `WalletArt` (`lib/widgets/wallet_art.dart:21`)
  menampilkan monogram warna brand dari `wallet_brand.dart` bila nama
  dompet cocok (daftar 25 keyword menjadi 20 monogram unik, batas kata).
- Ikon kategori siap dipakai: `svgForCategory` dan `metaSlotColor`
  (`lib/services/category_icons.dart:42` dan `:121`).
- Beranda sudah memuat daftar dompet untuk kartu dashboard, tetapi
  hasilnya hanya lokal di `_load` (`_walletSnapshot` baris 166, dipakai
  sekitar baris 673); belum ada field state dompet yang bisa dibaca
  `build`. Rencana ini menambah field state peta id ke nama dompet yang
  diisi dari snapshot yang sama dan dari jalur cache peek, tanpa query
  baru.

## Keputusan desain

1. Komposisi top fold mengikuti poster: label + nominal hero di tengah,
   lalu dua kartu Masuk/Keluar sejajar di bawahnya. Alasan: satu focal
   point nominal di tengah adalah ciri utama poster dan memperjelas
   hierarki Beranda.
2. Permukaan hero tetap gradient Tema Kartu (`cardTheme`) sesuai
   pengecualian DESIGN.md. Alasan: pilihan tema kartu user tetap hidup,
   tidak menjadi kontrol mati.
3. Semantik angka tidak berubah: nominal hero tetap surplus/defisit
   periode aktif, label memakai string existing `beranda_surplus` /
   `beranda_defisit`. Alasan: data existing jujur per periode (bulan dari
   `month_mix`, rentang lain dari `listRange`), tulisan "Total Saldo"
   poster akan mengklaim saldo semua waktu yang tidak dihitung Beranda.
4. Bentuk Masuk/Keluar berubah dari baris `_heroFlow` menjadi dua kartu
   Expanded dengan tile ikon 32, label, dan nominal tabular, memakai warna
   existing `moneyIn`/`moneyOut` di atas gradient. Tap tetap ke
   `_showHeroTxSheet('in'|'out')`, dan tap nominal hero tetap ke Laporan
   lewat `onLaporan` existing. Bar share 4px dan teks `beranda_vs_out`
   tetap di hero. Alasan: kartu sejajar adalah bentuk poster, fungsi tap
   tidak hilang.
5. `TxRow` mendapat varian poster opsional (parameter variant, default
   tampilan lama). Hanya daftar Transaksi Terakhir di Beranda yang
   memakai varian ini pada rilis ini. Alasan: blast radius kecil,
   layar lain tidak berubah tanpa QA terpisah; rollout global keputusan
   fase berikutnya.
6. Di Beranda, tiap transaksi dibungkus kartu sendiri dengan jarak antar
   kartu, bukan kartu grup + divider. Maks 7 grup dan 5 baris per grup
   tetap. Alasan: bentuk poster per baris, batas tampil existing utuh.
7. Bottom nav shell (`MainShell`) tidak diubah. Alasan: destinasi tab SSR
   berbeda dari poster (SSR tidak punya tab scan), mengubah nav berarti
   mengubah semua tab dan berisiko navigasi mati.
8. Isi varian poster baris transaksi:
   - Tile 44 radius tile. Meta kustom user menang bila ada (keputusan
     owner): ikon `svgForMetaIcon(meta.icon)` dan warna
     `metaSlotColor(meta.color)` dengan latar warna itu alpha rendah,
     mengikuti preseden `categories_screen.dart:320`. Tanpa meta:
     pasangan pastel `catPastelFor` (latar + ikon), ikon dari
     `svgForCategory`.
   - Judul: baris pertama catatan yang sudah di-trim bila catatan ada dan
     bukan catatan detail struk (`isReceiptDetailNote`), satu baris
     ellipsis, selain itu kategori, selain itu label jenis transaksi.
     Teks penuh tetap terbaca di sheet detail.
   - Subjudul: badge `WalletArt` 18 hanya bila `brandForWallet` cocok
     dengan nama dompet (gate dulu, baru render badge), lalu teks
     kategori; bila judul sudah kategori, kategori tidak diulang di
     subjudul. Nama dompet diteruskan pemanggil lewat parameter baru
     opsional; tanpa nama atau tanpa brand berarti tanpa badge. Untuk
     transfer, badge memakai dompet sumber (`walletId`), keputusan owner:
     pemanggil selalu meneruskan nama dari `walletId`.
   - Kanan: nominal bertanda lewat `amt()`, tabular, warna arti existing
     (primer untuk masuk, error untuk keluar, `onSurface` tanpa tanda
     untuk transfer), jam `HH:mm` di bawahnya memakai `txTime` existing
     (`lib/utils/datetime.dart:11`) bila terbaca.
   - Chip di bawah subjudul: chip Otomatis bila `sourcePackage` ada.
     Chip kategori bawaan varian default tidak dipakai di varian poster
     karena kategori sudah menjadi teks subjudul. Chip pencatat
     dipertahankan kecil di varian poster (keputusan owner), karena info
     itu hari ini hanya ada di `TxRow` varian default (`actorLabel`) dan
     tidak ada di sheet detail.
   - Swipe edit/hapus Dismissible dan tap detail tidak berubah. Latar
     swipe varian poster dipotong radius kartu (`ClipRRect`) supaya sudut
     kartu tetap rapi.
9. `DayHeader` mendapat parameter net opsional. Bila net terisi, teks kanan
   menjadi nominal net harian bertanda (masuk positif, keluar negatif,
   transfer diabaikan supaya konsisten dengan ringkasan lain), berwarna
   sesuai arti; net nol tampil tanpa tanda dengan warna sekunder. Bila
   kosong, tampilan cacah lama tetap di semua layar lain. Alasan: header
   hari poster berisi net, layar lain tidak ikut berubah.
10. Helper murni baru hanya `dayNet` di `lib/services/tx_day_group.dart`
    (lipat in/out satu bucket). Jam memakai `txTime` existing, tanpa
    helper baru. Alasan: logika baru sekecil mungkin, duplikasi jam
    dihindari.
11. AppBar (avatar profil, chat, settings, mask), kartu sapaan, pill
    periode, kartu batang periode, navigator periode, menu row, seksi
    dashboard registry, dan saran tagihan tidak berubah posisi maupun
    fungsi. Alasan: semua kontrol itu nyata dan dipakai; clone hanya
    menyentuh hero dan daftar transaksi terakhir.
12. Warna, radius, dan spasi hanya dari token existing (`Ind`,
    `DribTokens`, `SsrSpace`, `SsrRadius`, colorScheme). Tanpa shadow,
    glow, atau blur baru. Alasan: dosis antislop R-10 sampai R-13,
    bayangan hero existing dipertahankan apa adanya.
13. Tanpa string baru dan tanpa perubahan data. Alasan: paritas ID/EN
    aman, perilaku simpan dan navigasi tidak menyentuh scope ini.

## Rencana file

| File | Perubahan |
|---|---|
| `lib/widgets/tx_row.dart` | Parameter variant poster + `walletName` opsional, layout tile/judul/badge/nominal/jam, chip minimal di varian, seam `currentUserId` opsional supaya widget bisa dites tanpa init Supabase (saat ini membaca `SupabaseConfig.client` langsung di baris 118) |
| `lib/widgets/day_header.dart` | Parameter net opsional, teks kanan berubah bila terisi |
| `lib/services/tx_day_group.dart` | Helper murni `dayNet` |
| `lib/utils/datetime.dart` | Tanpa perubahan (`txTime` existing dipakai ulang) |
| `lib/screens/beranda/beranda_screen.dart` | Hero tengah + dua kartu Masuk/Keluar, daftar terakhir kartu per baris + `DayHeader` net, field state baru peta id ke nama dompet diisi dari snapshot `_walletSnapshot` dan jalur cache peek saat `_load`, lalu diteruskan ke `TxRow` |
| `test/` | Test unit `dayNet`, widget test varian `TxRow` lewat seam `currentUserId` (judul, badge, nominal, jam, chip otomatis) dan `DayHeader` net; pastikan test lama varian default tetap hijau |
| `DESIGN.md` | Sub-bagian kecil: komposisi Beranda ala poster, varian baris hanya Beranda, pengecualian hero gradient tetap |
| `pubspec.yaml` + `lib/utils/app_info.dart` | Bump sinkron `2.87.0+318` menjadi `2.88.0+319` |
| `assets/changelog_id.md` | Entri versi baru paling atas + versi terpasang |

Tidak disentuh: `MainShell` dan bottom nav, layar Transaksi/Budget/
Laporan/Dompet, semua service data, SQL/migration, dependensi baru.

## Verifikasi

- Lokal Termux (flutter tidak tersedia): `dart --enable-asserts` untuk
  helper murni baru via ekstraksi seperti pola sesi sebelumnya bila
  memungkinkan, grep versi sinkron pubspec/AppInfo/changelog.
- CI wajib hijau: `flutter analyze` 0 issue, seluruh test, build APK.
  Unduh APK pola `-p` ke `/sdcard/Download/SSR-SPACE/`.
- QA device sesudah CI: screenshot terang dan gelap, font Anton + skala
  1.3, nominal besar dan judul panjang (harus ellipsis, tidak overflow),
  mask privacy menyamarkan semua nominal baru, swipe edit/hapus baris
  varian tetap jalan, tap Masuk/Keluar hero tetap membuka sheet rincian,
  header hari tanpa tanggal tidak pecah.
- Gate antislop During: laporan PASS/FAIL per blok di jawaban akhir
  implementasi. Bila server lokal/base64 QA tidak tersedia, bukti
  verifikasi dinyatakan apa adanya per R-35.

## Non-goals

- Clone bottom nav poster atau menambah tab scan.
- Menerapkan varian baris poster ke semua layar dalam rilis ini.
- Mengubah semantik angka hero menjadi saldo semua waktu.
- Menghapus fitur Beranda existing (sapaan, dashboard registry, menu).

## Keputusan owner (2026-12-16, via question tool)

1. Chip pencatat di baris poster Beranda: dipertahankan kecil.
2. Meta kustom kategori user menang atas literal `svgForCategory` bila
   ada.
3. Badge dompet transfer dari dompet sumber (`walletId`).

Ketiganya sudah dilebur ke keputusan desain 8 di atas.

## Sisa setelah spec ini

Spec ini disetujui user 2026-12-16. Plan implementasi ditulis terpisah di
`docs/superpowers/plans/2026-12-16-beranda-poster.md`. Bila user ternyata
bermaksud frame video lain (alur kamera struk), kirim rekaman atau
screenshot frame itu dan spec direvisi sebelum implementasi.
