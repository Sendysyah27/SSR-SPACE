# Beranda Poster Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Beranda SSR tampil ala poster Threads (hero tengah,
dua kartu Masuk/Keluar, daftar transaksi kartu per baris gaya poster,
net harian) tanpa mengubah data, npm, atau perilaku di luar visual.

**Architecture:** Visual-only di atas fondasi existing. Helper murni
`dayNet` mengisi `DayHeader` opsional; `TxRow` mendapat varian poster
opt-in (default lama utuh) yang hanya dipakai daftar Beranda; hero
`_surplusCard` disusun ulang di dalam permukaan gradient `cardTheme`
existing. Beranda meneruskan nama dompet dari snapshot wallet yang sudah
dimuat ke field state baru.

**Tech Stack:** Flutter/Dart existing, `flutter_svg`, token `Ind` +
`DribTokens` + colorScheme, Supabase (tidak disentuh).

**Spec:** `docs/superpowers/specs/2026-12-16-beranda-poster-design.md`

## Global Constraints

- Tanpa migration SQL, tanpa dependensi baru, tanpa string baru (copy
  existing saja, paritas ID/EN tidak berubah).
- Semua nominal lewat `amt()` (mask privacy wajib), tabular figures
  dipertahankan. Dilarang `rp()` telanjang untuk nominal user.
- Warna hanya token existing (`Ind`, `DribTokens`, `SsrRadius`,
  `SsrSpace`, `GlassSpace`, colorScheme, `metaSlotColor`). Tanpa shadow,
  glow, blur, atau gradient baru. Radius kartu grup `SsrRadius.card`.
- `TxRow` varian default dan semua layar selain Beranda: pixel dan
  perilaku identik. Swipe edit/hapus dan tap detail tidak berubah.
- `flutter` tidak ada di Termux: analyze/test hanya berjalan di CI.
  Satu-satunya verifikasi lokal adalah logika murni via `dart` standalone
  (pola ekstraksi sesi sebelumnya) plus grep. Jangan klaim test widget
  lulus lokal.
- Commit dan push hanya setelah user eksplisit menyetujui (Task 7 gate).
  Plan ini sengaja memakai satu commit penutup, bukan commit per task.
- Versi: `2.87.0+318` menjadi `2.88.0+319` sinkron di `pubspec.yaml`
  dan `lib/utils/app_info.dart`, entri baru di `assets/changelog_id.md`.
- Tanpa em dash pada teks baru (antislop R-02). Komentar kode singkat
  hanya yang menambah makna (antislop-code).

## Review Focus

1. Catatan transaksi panjang (struk multi-baris) menjadi judul baris
   poster: harus satu baris ellipsis, tidak mendorong nominal keluar
   kartu. Dipin di Task 3 (widget test judul panjang).
2. Mask privacy menyala: nominal baru (net `DayHeader`, nominal baris
   poster) ikut tersamar via `amt()`, bukan angka asli. Dipin di
   Task 2 (net tersamar) dan Task 3 (nominal baris tersamar).
3. Transaksi transfer dalam grup hari: `dayNet` mengabaikannya, nominal
   baris transfer tanpa tanda, badge dari dompet sumber. Dipin di
   Task 1 (unit transfer) dan Task 3 (widget transfer).
4. Cache Beranda tampil duluan sebelum snapshot wallet selesai: badge
   brand absen sesaat, muncul setelah apply, tanpa crash lookup null.
   Dipin di Task 5 (field default map kosong + lookup aman, inspeksi
   kode) dan QA device Task 7.
5. Kategori null, catatan null, meta kosong: judul fallback label jenis,
   tile pastel default, subjudul aman tanpa badge/kategori ganda.
   Dipin di Task 3 (widget test judul fallback).

---

### Task 1: Helper murni `dayNet`

**Files:**
- Modify: `lib/services/tx_day_group.dart`
- Test: `test/tx_day_group_test.dart` (perpanjang file existing)

**Interfaces:**
- Consumes: `SaasTransaction.type` (`in|out|transfer`) dan `.amount`
  dari `lib/models/transaction.dart`.
- Produces: `double dayNet(List<SaasTransaction> items)` di
  `tx_day_group.dart`. `in` menambah, `out` mengurangi, `transfer`
  diabaikan, list kosong = 0.

- [ ] **Step 1: Write the failing test**

Tambahkan ke `test/tx_day_group_test.dart` mengikuti pola konstruksi
transaksi minimal yang sudah ada di file itu:

```dart
test('dayNet: in minus out, transfer diabaikan', () {
  final items = [
    _tx('in', 5000000),
    _tx('out', 300000),
    _tx('transfer', 1000000),
    _tx('out', 48000),
  ];
  expect(dayNet(items), 4652000);
});
test('dayNet: kosong = 0, semua keluar = negatif', () {
  expect(dayNet(const []), 0);
  expect(dayNet([_tx('out', 1000)]), -1000);
});
```

- [ ] **Step 2: Run test to verify it fails**

Lokal Termux tidak bisa `flutter test`. Verifikasi merah lokal: ekstrak
isi test ke script `dart` sementara di luar repo dengan stub `dayNet`
belum ada, atau cukup catat bahwa compile error `dayNet tidak terdefinisi`
terlihat di CI run pertama bila langkah ini dilewati. Cara repo yang
diterima: tulis script dart sementara berisi salinan persis fungsi yang
akan dibuat plus empat assert di atas, jalankan
`dart --enable-asserts <script>`; hasil hijau di script ini adalah bukti
logika, bukan bukti file repo.

- [ ] **Step 3: Implement `dayNet`**

Di akhir `tx_day_group.dart`, setelah `groupDayBuckets`:

```dart
/// Net satu hari: masuk positif, keluar negatif, transfer diabaikan.
double dayNet(List<SaasTransaction> items) {
  var net = 0.0;
  for (final t in items) {
    if (t.type == 'in') net += t.amount;
    if (t.type == 'out') net -= t.amount;
  }
  return net;
}
```

- [ ] **Step 4: Run test to verify it passes**

Script dart sementara yang sama diperbarui memakai salinan fungsi baru,
`dart --enable-asserts` harus PASS 2 test. Test file repo diverifikasi
penuh oleh CI di Task 7.

- [ ] **Step 5: (tanpa commit dulu, lihat Global Constraints)**

### Task 2: `DayHeader` net opsional

**Files:**
- Modify: `lib/widgets/day_header.dart`
- Create: `test/day_header_test.dart`

**Interfaces:**
- Consumes: `dayNet` tidak langsung (pemanggil menghitung), `amt()` dari
  `lib/utils/mask.dart`, token `DribTokens`, `GlassSpace`.
- Produces: `DayHeader({required String dateKey, required int count,
  double? net})`. `net == null` = teks cacah existing persis. `net > 0`
  = `+` + `amt(net)` warna `scheme.primary`. `net < 0` = U+2212 + `amt`
  nilai absolut, warna `scheme.error`. `net == 0` = `amt(0)` tanpa tanda,
  warna secondary existing.

- [ ] **Step 1: Write the failing test**

Ikuti pola pump `test/ios_chrome_test.dart` (setUpAll strings sama persis
dengan file itu, MaterialApp + tema app):

```dart
testWidgets('DayHeader net: negatif bertanda dan tersamar saat mask on',
    (tester) async {
  await _pump(tester, const DayHeader(dateKey: '2026-12-16', count: 3, net: -300000));
  expect(find.textContaining('300.000'), findsOneWidget);
  maskAmounts.value = true;
  await tester.pump();
  expect(find.textContaining('300.000'), findsNothing);
  maskAmounts.value = false;
});
testWidgets('DayHeader tanpa net tetap tampilkan cacah', (tester) async {
  await _pump(tester, const DayHeader(dateKey: '2026-12-16', count: 3));
  // teks kanan = tr('day_count') dengan n=3, bukan nominal
  expect(find.textContaining('3'), findsWidgets);
});
```

Pastikan `maskAmounts` dikembalikan ke false di akhir test (tearDown)
supaya tidak bocor ke test lain dalam file yang sama.

- [ ] **Step 2: Run test to verify it fails**

Tidak bisa lokal (flutter tidak ada). Bukti merah = CI pada Task 7 bila
Task 2 dikerjakan tanpa implementasi; dalam alur normal task ini langsung
dilanjutkan Step 3 lalu semua test diverifikasi CI sekali jalan.

- [ ] **Step 3: Implement parameter net di `DayHeader`**

Ubah konstruktor dan teks kanan `build`: hitung label kanan dan warnanya
dari `net` bila tidak null, selain itu jalur cacah existing tanpa diubah.
Urutan gaya: judul kiri tetap, kanan tabular seperti sekarang. Tambah
import `mask.dart` untuk `amt()`.

- [ ] **Step 4: Run test to verify it passes**

CI Task 7. Lokal hanya `dart analyze` tidak tersedia untuk file Flutter;
grep memastikan tidak ada `rp(` baru di file ini.

- [ ] **Step 5: (tanpa commit dulu)**

### Task 3: Varian poster `TxRow`

**Files:**
- Modify: `lib/widgets/tx_row.dart`
- Create: `test/tx_row_poster_test.dart`

**Interfaces:**
- Consumes (sudah ada, jangan buat ulang): `txTime` (`datetime.dart:11`),
  `amt()` (`mask.dart`), `categoryMeta` + `CatMeta`
  (`lib/services/category_meta.dart:45,81`), `svgForMetaIcon`
  (`category_icons.dart:90`), `svgForCategory` (`category_icons.dart:42`),
  `metaSlotColor` (`category_icons.dart:121`), `catPastelFor`
  (`category_icons.dart:154`), `WalletArt` (`lib/widgets/wallet_art.dart:21`),
  `brandForWallet` (`wallet_brand.dart:38`, untuk gate badge),
  `isReceiptDetailNote` (sudah di-import `tx_row.dart:15`),
  `actorLabel` (`space_logic.dart:24`, sudah dipakai `_chips`).
- Produces: konstruktor baru
  `TxRow({required tx, onTap, selected, onDelete, onEdit,
  bool poster = false, String? walletName, String? currentUserId})`.
  `myId` menjadi `currentUserId ?? SupabaseConfig...` existing, supaya
  test tidak perlu init Supabase. Varian default: tidak berubah sama
  sekali selain jalur `myId` itu.

- [ ] **Step 1: Write the failing test**

Pola pump sama seperti Task 2. Transaksi contoh memakai nominal dan
catatan ala poster:

```dart
// tx out 300000, category 'Transportasi', note 'Bensin Pertamax Fortuner',
// createdAt ISO dengan jam 01:20, walletName 'BCA', currentUserId 'me'
expect(find.text('Bensin Pertamax Fortuner'), findsOneWidget);
expect(find.text('BCA'), findsOneWidget); // monogram WalletArt
expect(find.textContaining('300.000'), findsOneWidget);
expect(find.textContaining('Transportasi'), findsOneWidget);
// judul panjang dari catatan 80 karakter: pump selesai tanpa exception,
// nominal tetap ditemukan
// mask on: '300.000' tidak ditemukan
// kategori null + catatan null: judul = label jenis (tr tx_out), pump aman
// transfer: nominal tanpa tanda minus di depan Rp, badge tetap dari walletName
```

- [ ] **Step 2: Run test to verify it fails**

CI-only, sama seperti Task 2. Jangan tulis klaim lulus lokal di mana pun.

- [ ] **Step 3: Implement varian poster**

Di dalam `build` existing, cabangkan di dalam builder
`ValueListenableBuilder(uiListStyle)` yang sudah ada, setelah flag
`compact` dihitung: `poster ? _posterBody(context, compact) : existing`.
Langkah implementasi:

1. Tambah parameter `poster`, `walletName`, `currentUserId`; ubah
   perhitungan `myId` di baris 118 menjadi seam di Interfaces.
2. Layout `_posterBody`: `Row` dengan tile 44 (radius `SsrRadius.tile`),
   jarak 12, `Expanded` kolom (judul `titleSmall` w600 satu baris
   ellipsis, subjudul, chip kecil), kolom kanan (nominal `_signedAmount`
   existing gaya 15 w600 tabular warna `_amountColor`, jam `txTime`
   `bodySmall` secondary bila tidak kosong). Padding dalam mengikuti
   pola varian default (`GlassSpace.md` horizontal, `GlassSpace.sm`
   vertikal), `uiListStyle` compact tetap dihormati untuk padding vertikal.
3. Tile: meta dari `categoryMeta.value[tx.category]`; bila ada, ikon
   `svgForMetaIcon(meta.icon)` warna `metaSlotColor(context, meta.color)`
   latar warna sama alpha 0.14. Bila tidak ada, `catPastelFor(tx.category)`
   untuk latar dan warna ikon `svgForCategory`. Render SVG dengan
   `errorBuilder` jatuh ke `DuoIcon(iconForCategory(...))` warna sama.
   Tambah import `flutter_svg` dan `category_icons.dart`,
   `category_meta.dart`, `wallet_art.dart`, `wallet_brand.dart` bila belum ada.
4. Judul: `_posterTitle` = baris pertama `tx.note` ter-trim bila note
   tidak kosong dan bukan `isReceiptDetailNote(note)`; selain itu
   `tx.category` bila tidak kosong; selain itu `_kindLabel` existing.
5. Subjudul: bila `walletName` tidak null dan `brandForWallet(walletName)`
   tidak null, render `WalletArt('cash', name: walletName, size: 18)`.
   Teks kategori menyusul bila kategori tidak kosong dan berbeda dari
   judul. Bila subjudul kosong, jangan render barisnya.
6. Chip varian poster: Otomatis bila `sourcePackage != null`, pencatat
   bila `actorLabel` memberi label (logika yang sama dengan `_chips`
   sekarang, termasuk syarat jumlah chip di varian default diterjemahkan
   menjadi: di poster tampilkan pencatat selalu bila ada). Refactorkan
   `_chips(myId)` menjadi `_chips(myId, {bool poster = false})` dengan
   cabang poster berisi hanya otomatis + pencatat.
7. Latar swipe varian poster: bungkus `background` dan
   `secondaryBackground` existing dengan `ClipRRect` radius
   `SsrRadius.card` hanya bila `poster` true; varian default tidak berubah.

- [ ] **Step 4: Run test to verify it passes**

CI Task 7. Lokal: grep memastikan file tidak menambah `rp(` dan konstruktor
lama tanpa parameter baru tetap valid di semua pemanggil existing
(`grep -rn "TxRow(" lib`).

- [ ] **Step 5: (tanpa commit dulu)**

### Task 4: Hero Beranda tengah + dua kartu

**Files:**
- Modify: `lib/screens/beranda/beranda_screen.dart` (`_surplusCard`
  sekitar baris 2006, `_heroFlow` sekitar 2162)

**Interfaces:**
- Consumes: `moneyIn`/`moneyOut` const existing di `_surplusCard`,
  `_showHeroTxSheet('in'|'out')`, `widget.onLaporan`, `cardTheme`,
  `SsrRadius.hero`, `DribTokens.onNavy`.
- Produces: tidak ada API baru. `_heroFlow` lama dihapus, diganti method
  baru `_heroFlowCard` dengan signature sama seperti `_heroFlow`
  (label, value, icon, tint, onTap) tetapi merender kartu mini.

- [ ] **Step 1: Tulis verifikasi gagalnya lebih dulu (inspeksi)**

Tidak ada widget test terisolasi untuk `_surplusCard` (method state).
Verifikasi Task 4 adalah: (a) grep membuktikan tap lama tetap ada setelah
ubahan (`onLaporan`, `_showHeroTxSheet` dua kali), (b) CI analyze hijau
di Task 7, (c) QA screenshot device di Task 7. Tuliskan tiga hal ini di
laporan akhir, jangan klaim test lulus.

- [ ] **Step 2: Susun ulang isi `_surplusCard`**

1. Bagian atas menjadi tengah: label SURPLUS/DEFISIT, nominal 34px, teks
   `beranda_diff`, label periode, semua `textAlign: center` dalam
   `Column(crossAxisAlignment: stretch)` dengan teks tengah. Tap nominal
   ke `onLaporan` dipertahankan persis (GestureDetector existing).
2. Ganti baris dua `_heroFlow` + pemisah vertikal menjadi `Row` dua
   `Expanded` kartu mini: kontainer warna putih alpha 0.08 (aman di semua
   varian gradient existing yang gelap), radius `SsrRadius.card`, padding
   12, isi kolom rata kiri: tile ikon 32 (latar warna tint alpha 0.18,
   `DuoIcon` 16 warna tint), label, nominal 15 w700 tabular ellipsis.
   Tap masing-masing ke `_showHeroTxSheet` sesuai tipe (GestureDetector
   opaque seperti `_heroFlow` lama).
3. Bar share 4px dan teks `beranda_vs_out` tidak berubah posisinya
   relatif terhadap kartu baru.
4. Hapus `_heroFlow` bila tidak dipakai lagi (hindari unused warning
   yang membuat CI analyze merah).

- [ ] **Step 3: Verifikasi lokal**

`grep -n "_heroFlow\|onLaporan\|_showHeroTxSheet" beranda_screen.dart`
memastikan method lama hilang bersih dan tiga tap tetap ada.

- [ ] **Step 4: (tanpa commit dulu)**

### Task 5: Daftar terakhir Beranda gaya poster

**Files:**
- Modify: `lib/screens/beranda/beranda_screen.dart` (field state dekat
  `figIn` sekitar baris 247, apply hasil `_load` sekitar baris 769,
  loop grup di `_content` sekitar baris 1976)

**Interfaces:**
- Consumes: `dayNet` (Task 1), `DayHeader.net` (Task 2), `TxRow(poster:)`
  (Task 3), `snap.ws` dari `futs[3]` (`_walletSnapshot`, `List<Wallet>`
  dengan `id` + `name`).
- Produces: field state `Map<String, String> walletNameById`
  (default `const {}`).

- [ ] **Step 1: Verifikasi gagalnya lebih dulu (inspeksi)**

Buktikan dengan grep sebelum ubah: `walletNameById` belum ada, dan loop
grup masih memakai `DayHeader` tanpa net serta satu `DribCard` per grup.
Hasil grep dicatat di laporan, bukan klaim test.

- [ ] **Step 2: Tambah field state dan isi dari snapshot**

1. Deklarasikan `walletNameById` di kelompok field state dekat `figIn`.
2. Di blok apply hasil `_load` tempat `snap` dibaca (sekitar baris 769),
   bila `snap != null` set `walletNameById =
   {for (final w in snap.ws) w.id: w.name}` di dalam `setState` apply yang
   sama. Jalur cache tampil duluan (setState sekitar baris 630) tidak
   menyentuh field ini: peta lama/kosong tetap aman dipakai.

- [ ] **Step 3: Ganti loop grup di `_content`**

Untuk tiap bucket (batas `take(7)` dan `take(5)` utuh):

1. `DayHeader(dateKey: b.key, count: b.items.length, net: dayNet(b.items))`.
2. Tiap item dibungkus `DribCard(padding: EdgeInsets.zero)` sendiri
   (pola existing baris 1978) berisi
   `TxRow(tx: item, poster: true, walletName: walletNameById[item.walletId],
   onTap: () => _openTxDetail(item))`.
   Jarak antar kartu `SsrSpace.sm`, tanpa `Divider` inset di blok ini.
   Transfer otomatis memakai `walletId` (dompet sumber) sesuai keputusan
   owner. `currentUserId` tidak diteruskan (jalur Supabase existing).

- [ ] **Step 4: Verifikasi lokal**

`grep -n "walletNameById\|dayNet\|poster: true" beranda_screen.dart`
menunjukkan satu field, satu assignment, satu pemakaian di loop.
Pastikan import `tx_day_group.dart` sudah ada (dipakai `groupDayBuckets`),
tambah hanya bila grep import membuktikan belum ada.

- [ ] **Step 5: (tanpa commit dulu)**

### Task 6: DESIGN.md, versi, changelog, catatan lokal

**Files:**
- Modify: `DESIGN.md`, `pubspec.yaml`, `lib/utils/app_info.dart`,
  `assets/changelog_id.md`, `AGENTS.md`, `AUDIT.md`
- Test: `test/changelog_parse_test.dart` dan `test/strings_parity_test.dart`
  existing (berjalan di CI, tidak diubah isinya)

**Interfaces:**
- Consumes: perubahan Task 1 sampai 5.
- Produces: versi `2.88.0+319` sinkron tiga tempat (pubspec, AppInfo,
  changelog) dan catatan arah baru.

- [ ] **Step 1: DESIGN.md**

Tambah sub-bagian pendek "Beranda ala poster (2026-12-16)" setelah
sub-bagian Premium Input & Voice: komposisi hero tengah + dua kartu,
varian baris poster hanya daftar Beranda, net harian opsional, nav shell
tidak berubah, hero gradient tetap pengecualian aktif. Tanpa mengubah
token atau dial.

- [ ] **Step 2: Bump versi + changelog**

`pubspec.yaml` version dan `AppInfo.version` menjadi `2.88.0+319`.
Baca kepala `assets/changelog_id.md` pada saat eksekusi dan ikuti format
existing: seksi "Yang baru di 2.88.0" paling atas mengisi "Versi
terpasang". Isi changelog hanya perilaku tampak user (hero Beranda baru,
baris transaksi Beranda baru), tanpa klaim teknis berlebih.

- [ ] **Step 3: Catatan lokal AGENTS.md + AUDIT.md**

Tulis baris fitur/versi di AGENTS.md dan entri AUDIT.md bagian 7 sesuai
pola entri sebelumnya. Catatan docs tetap lokal pada rilis ini sesuai
aturan repo (ikut commit pembungkus di Task 7, bukan commit docs sendiri).

- [ ] **Step 4: Verifikasi lokal**

`grep -n "2.88.0" pubspec.yaml lib/utils/app_info.dart assets/changelog_id.md`
harus menunjukkan ketiga file. Tidak ada string baru: `git diff` pada
`lib/utils/strings.dart` harus kosong.

### Task 7: Gate commit, CI, APK, QA device

Gate: kerjakan hanya setelah user eksplisit meminta commit/push pada
sesi ini. Tanpa izin ini task berhenti di laporan perubahan lokal.

- [ ] **Step 1: Review diff**

`git status` dan `git diff --stat`. Pastikan hanya file pada plan ini
yang berubah (spec dan plan ikut commit pembungkus), tanpa file asing.

- [ ] **Step 2: Commit + push + pantau CI**

```bash
git add -A && git commit -m "feat: Beranda ala poster Threads (hero tengah, kartu Masuk/Keluar, baris poster)" && git push origin main
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```

Bila CI merah: baca log baris pertama yang gagal, perbaiki di file yang
disebut log, commit fix terpisah, push ulang. Ulangi sampai hijau penuh
(analyze + test + build + upload rilis rolling).

- [ ] **Step 3: Unduh APK berpola**

```bash
gh release download ci-apk -p "SSR-SPACE-2.88.0-319-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber
```

Wajib pola `-p` persis seperti di atas. Verifikasi ukuran file dan zip
utuh, lalu sebutkan path APK di jawaban akhir.

- [ ] **Step 4: QA device + gate antislop**

Screenshot terang dan gelap, font Anton skala 1.3, judul baris panjang,
mask privacy menyala, badge transfer, swipe edit/hapus, tap kartu
Masuk/Keluar hero. Laporkan gate antislop During per blok (Hard Gate,
Purpose-Gate, Liveliness, Craftsmanship) dengan bukti per baris sesuai
skill. Yang belum terbukti device ditulis apa adanya.
