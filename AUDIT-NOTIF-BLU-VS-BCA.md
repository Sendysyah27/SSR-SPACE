# AUDIT — Parser Notifikasi: Blu vs BCA Mobile Tertukar, Saldo Terbalik

| | |
|---|---|
| Repo | `~/workspace/ssr-space-audit` (clone lokal, remote `Sendysyah27/SSR-SPACE`) |
| Versi | `2.83.0+298` (`pubspec.yaml`), HEAD `2417d2a` |
| Tanggal audit | 1 Des 2026, ~21:30 WIB |
| Gejala (laporan Sendy, 1 Des 2026 21:25 WIB) | **"Perbaikan parser motif blu nca dan BCA mobile masih terlacak sama, kadang saldo terbalik jika ada notif 2 app itu"** — notifikasi dari app Blu (Blu by BCA Digital) dan app BCA Mobile masih terlacak sebagai (dompet) yang sama, dan kadang saldonya TERTUKAR/terbalik kalau ada notifikasi dari kedua app itu. Ini yang paling penting menurut Sendy. |
| Metode | Baca kode sebenarnya di HEAD ini (bukan dari memori). File yang dibaca: `lib/services/notif_parse.dart` (218 baris), `lib/services/notif_track_service.dart` (560), `lib/screens/lainnya/notif_settings_screen.dart` (816), `lib/widgets/bank_track_row.dart`, `lib/services/transfer_detect.dart`, `lib/services/wallet_service.dart`, `lib/services/wallet_brand.dart`, `lib/models/wallet_balance.dart`, `supabase/migration_squashed.sql` (view `wallet_balance`), `test/notif_parse_test.dart`, `test/notif_track_test.dart`, `lib/utils/strings.dart` (`nt_auto_from`), `AGENTS.md` §4.5. Package asli diverifikasi ke Play Store / AppBrain (lihat §6). |
| Batasan audit | **Tidak ada perubahan kode** (sesuai tugas). Folder `android/` tidak ada di clone (di-generate CI). **Tidak ada tes di HP** (bridge POCO mati; audit ini statis + simulasi logika + verifikasi package publik). Package yang dipakai Blu di HP Sendy belum bisa dikonfirmasi langsung — lihat §1.3 soal status kondisional RC-1. |
| Status | Laporan + rencana perbaikan saja. Belum ada satu baris kode pun yang diubah. |

---

## Ringkasan eksekutif

Gejala **terbukti benar dari kode, lewat DUA mekanisme independen yang saling memperkuat**. Keduanya bermuara ke satu tempat yang sama: dompet bernama **"Blue Bca"** (nama dompet di screenshot Sendy 21:17 WIB — baris BCA tertulis "Dompet: Blue Bca").

1. **RC-1 (P0) — Label tertukar di tingkat package: notifikasi Blu dari `com.bca.digital` dilabeli "BCA", bukan "Blu".** Penyebabnya persis hipotesis dari AGENTS.md §4.5: match memakai `package == prefix` ATAU `startsWith(prefix + '.')`, dan entri **BCA (prefix `com.bca`) diperiksa SEBELUM Blu** dalam daftar `watchedApps`. Karena `com.bca.digital` diawali `com.bca.`, ia cocok dengan prefix BCA duluan dan tidak pernah sampai ke entri Blu. Entri Blu untuk `com.bca.digital` adalah **dead code — tidak pernah bisa tercapai**. Simulasi logika yang sama persis membuktikannya (lihat §1.2). Dampaknya bukan cuma label: toggle, dompet, kategori, dan catatan transaksi semuanya ikut jalur BCA.
2. **RC-2 (P0) — Corong dompet: label "BCA", "Blu", DAN "myBCA" semuanya jatuh ke dompet yang sama ("Blue Bca").** `resolveWalletId()` memakai pencocokan `nama_dompet.contains(label)` + tabel alias (`'mybca': ['bca']`, `'blu': ['blu', 'bca digital']`). Dengan dompet bernama "Blue Bca", ketiga label itu cocok ke dompet yang sama. Saldo dompet dihitung view `wallet_balance` (jumlah transaksi per `wallet_id`), jadi **uang Blu + uang BCA Mobile + uang myBCA dijumlah jadi satu** di "Blue Bca", sementara dompet "BCA"/"Blu" terpisah (bila ada) tidak menerima apa-apa — saldonya tampak tertukar. RC-2 ini jalan **tanpa syarat**, tidak tergantung package Blu yang mana.
3. **RC-3 (P1, bahaya laten) — Nominal = angka `Rp` PERTAMA di teks; tidak ada parsing "Saldo".** Tidak ada field saldo yang ditulis ke mana pun — "saldo terbalik" BUKAN saldo yang ditimpa, melainkan transaksi yang masuk dompet yang salah (RC-1 + RC-2). Tapi bila teks notifikasi menaruh angka saldo SEBELUM angka transaksi, angka saldo itulah yang tercatat sebagai transaksi — dan saldo dompet membengkak sebesar angka saldo (lihat §3).

**Kenapa "kadang"?** RC-1 hanya menyala bila notifikasi Blu datang dari package `com.bca.digital` (bila datang dari `com.bcadigital.blu`, labelnya benar "Blu" — tapi tetap jatuh ke dompet yang sama lewat RC-2). RC-2 menyala terus, tapi wujud "terbalik"-nya tergantung dompet apa saja yang ada dan mana yang dibuat duluan. Jadi gejalanya muncul-tenggelam tergantung kombinasi package + nama dompet — persis "kadang saldo terbalik".

**Yang BUKAN penyebab (sudah diperiksa dan disingkirkan):** classifier masuk/keluar (`classifyNotif`), hash dedup (memakai package asli, jadi notif Blu vs BCA tidak pernah bentrok hash-nya), dan brand dompet (`wallet_brand.dart` memakai batas kata regex — "Blue Bca" benar dikenali sebagai Blu di tampilan, tapi itu hanya logo/warna, tidak memengaruhi routing transaksi).

---

## 1. RC-1 (P0) — `com.bca.digital` (Blu) ditelan prefix `com.bca` (BCA)

### 1.1 Verifikasi urutan pengecekan di kode saat ini

Aturan match (AGENTS.md §4.5 + kode) — `WatchedApp.matches`, `lib/services/notif_parse.dart:175-181`:

```dart
bool matches(String package) {
  for (final p in packagePrefixes) {
    final q = p.toLowerCase();
    if (package == q || package.startsWith('$q.')) return true;
  }
  return false;
}
```

`matchWatchedApp` mengiterasi daftar **sesuai urutan tulis** dan mengembalikan cocok pertama (`notif_parse.dart:211-217`):

```dart
String? matchWatchedApp(String package) {
  final p = package.trim().toLowerCase();
  if (p.isEmpty) return null;
  for (final app in watchedApps) {
    if (app.matches(p)) return app.label;   // <-- pertama yang cocok, menang
  }
  return null;
}
```

Urutan daftar `watchedApps` (`notif_parse.dart:186-217`) — yang relevan:

| Urutan | Label | Prefix (`notif_parse.dart`) |
|---|---|---|
| 1 | myBCA | `com.bca.mybca` (`:187`) |
| 2 | **BCA** | `com.bankcentralasia`, `com.bca.main`, **`com.bca`** (`:188`) |
| … | … | … |
| 14 | **Blu** | **`com.bca.digital`**, `id.co.bca.blu`, `com.bcadigital.blu` (`:205`) |

Komentar di `notif_parse.dart:185` sendiri mengakui urutan itu penting — *"Urutan penting: myBCA sebelum BCA"* — tapi perlindungan itu hanya dibuat untuk myBCA. **Tidak ada perlindungan yang sama untuk Blu**, padahal Blu punya prefix `com.bca.digital` yang juga diawali `com.bca.`.

Rantai tabrakannya, langkah demi langkah:

1. Notifikasi Blu datang dengan `packageName = com.bca.digital`.
2. Iterasi 1 — myBCA (`com.bca.mybca`): `com.bca.digital == com.bca.mybca`? Tidak. `startsWith('com.bca.mybca.')`? Tidak. Lolos.
3. Iterasi 2 — BCA (`com.bca`): `com.bca.digital == com.bca`? Tidak. **`com.bca.digital`.startsWith(`com.bca.`)? YA** → cocok → kembalikan label **`'BCA'`**. Berhenti.
4. Iterasi 14 — Blu (`com.bca.digital`): **tidak pernah dicapai**.

Akibatnya entri Blu `com.bca.digital` (`:205`) adalah **dead code**: tidak ada input apa pun yang bisa sampai ke sana, karena semua package yang cocok dengannya sudah ditelan BCA di iterasi 2. Satu-satunya package Blu yang masih lolos dengan benar adalah `com.bcadigital.blu` dan `id.co.bca.blu` (keduanya tidak diawali `com.bca.`).

### 1.2 Bukti simulasi (logika yang sama persis dengan kode)

Simulasi `matches()` + `matchWatchedApp()` di atas daftar `watchedApps` yang sama:

```
com.bca.digital                        -> BCA     <-- Blu dilabeli BCA
com.bcadigital.blu                     -> Blu     (benar)
id.co.bca.blu                          -> Blu     (benar)
com.bca                                -> BCA     (benar — ini BCA Mobile asli)
com.bankcentralasia                    -> BCA     (benar)
com.bca.mybca                          -> myBCA   (benar — diselamatkan urutan)
com.bca.main                           -> BCA
com.bca.mybca.omni.android             -> myBCA   (benar)
```

**Celah tes:** `test/notif_parse_test.dart:160` hanya menguji `matchWatchedApp('com.bcadigital.blu') == 'Blu'`. **Tidak ada satu pun tes untuk `com.bca.digital`** — tabrakan ini tidak pernah diuji, jadi lolos CI tanpa terdeteksi.

### 1.3 Status kondisional — kapan RC-1 menyala di HP Sendy

Package asli yang terverifikasi dari sumber publik:

| App | Package asli (terverifikasi) | Sumber |
|---|---|---|
| BCA Mobile | **`com.bca`** | Play Store: `play.google.com/store/apps/details?id=com.bca` |
| Blu by BCA Digital | **`com.bcadigital.blu`** | AppBrain: `appbrain.com/app/blu-by-bca-digital/com.bcadigital.blu` |
| myBCA | `com.bca.mybca` (dan varian `.omni.android`) | Allowlist repo + tes `:143` |

Package **`com.bca.digital` TIDAK terkonfirmasi** dari sumber publik sebagai package Blu saat ini (AppBrain/Play Store hanya mengenal `com.bcadigital.blu` untuk Blu). Ada dua kemungkinan:

- **(a) `com.bca.digital` memang package yang dipakai Blu di HP Sendy** (mis. package lama / varian build Blu, atau package notifikasi push Blu) → **RC-1 menyala**: semua notifikasi Blu dari package itu dilabeli BCA. Ini konsisten dengan laporan Sendy ("masih terlacak sama").
- **(b) Blu di HP Sendy hanya memakai `com.bcadigital.blu`** → RC-1 **dorman** (label Blu benar), dan gejala sepenuhnya dijelaskan RC-2 (corong dompet).

**Yang belum bisa dipastikan tanpa HP:** package mana yang dipakai Blu di HP Sendy. Cara memastikannya ada di rencana tes §5 (cek App info Blu, atau baca `source_package` transaksi yang sudah tercatat di Supabase — package ASLI tersimpan di sana, lihat §4.2). **Apa pun jawabannya, perbaikannya sama** — prefix `com.bca` yang terlalu lebar harus dipersempit, dan Blu harus dicek sebelum BCA / pencocokan harus mengutamakan prefix terpanjang. Jangan biarkan satu prefix generik menelan satu keluarga package.

### 1.4 Dampak turunan dari label yang salah (bila RC-1 menyala)

Sekali label jadi `'BCA'`, SEMUA jalur hilir memakai label itu (`_onEvent`, `notif_track_service.dart:391-510`):

| Jalur | Yang dipakai | Akibat bila Blu dilabeli BCA |
|---|---|---|
| Toggle on/off | `track_BCA` (`:420`) | Toggle **Blu** di layar settings tidak berpengaruh apa-apa ke notifikasi ini; mematikan **BCA** ikut mematikan Blu. |
| Dompet tujuan | `track_wallet_BCA` (`resolveWalletId`, `:445`) | Notifikasi Blu memakai mapping dompet BCA, bukan Blu. |
| Kategori | `track_cat_BCA` (`:459`) | Kategori BCA menempel ke transaksi Blu. |
| Catatan transaksi | `"Otomatis dari BCA"` (`strings.dart:1784`, `nt_auto_from`) | Jejak forensik: transaksi Blu tercatat dengan catatan "Otomatis dari BCA". |
| Notifikasi "tersimpan" | `AutoSavedNotify.showSaved(app: 'BCA')` | Head-up/overlay bilang BCA padahal uangnya dari Blu. |
| Daftar "Terakhir terlihat" | `appLabel = 'BCA'` | Di layar settings, notifikasi Blu muncul sebagai BCA — user tidak bisa membedakan dari UI (UI tidak menampilkan package, lihat §4.2). |

Yang TIDAK ikut salah: `source_package` yang disimpan ke DB adalah package ASLI (`com.bca.digital`, `transaction_service.dart:341`), dan hash dedup memakai package asli — jadi data forensik untuk membedakan tetap ada di Supabase.

---

## 2. RC-2 (P0) — Corong dompet: BCA + Blu + myBCA → "Blue Bca"

### 2.1 Peta package → dompet saat ini (dengan dompet Sendy "Blue Bca")

| Package notifikasi | Label (`matchWatchedApp`) | Dompet hasil `resolveWalletId` | Keterangan |
|---|---|---|---|
| `com.bca` (BCA Mobile) | BCA | **Blue Bca** | Nama dompet mengandung `bca` |
| `com.bankcentralasia` (BCA Mobile) | BCA | **Blue Bca** | Sama |
| `com.bca.main` | BCA | **Blue Bca** | Sama |
| `com.bca.digital` (Blu) | **BCA (salah, RC-1)** | **Blue Bca** | Salah ganda: label + dompet |
| `com.bcadigital.blu` (Blu) | Blu | **Blue Bca** | Label benar, dompet tetap sama |
| `id.co.bca.blu` (Blu) | Blu | **Blue Bca** | Sama |
| `com.bca.mybca` (myBCA) | myBCA | **Blue Bca** | Via alias `'bca'` |
| `com.mandiri.mobile` (Livin) | Livin Mandiri | *(tidak cocok — `st_need_wallet`)* | Kontrol: Livin tidak kena corong ini |

Simulasi `resolveWalletId` dengan dompet `['Blue Bca']`:

```
label BCA            -> dompet Blue Bca
label Blu            -> dompet Blue Bca
label myBCA          -> dompet Blue Bca
label Livin Mandiri  -> dompet None
```

### 2.2 Bukti kode

`resolveWalletId`, `lib/services/notif_track_service.dart:289-336`:

```dart
// 1) Mapping eksplisit dulu (benar — tapi default-nya tidak ada):
final mapped = prefs.getString(walletPrefKey(label));   // 'track_wallet_BCA' dst.
if (mapped != null && mapped.isNotEmpty) return mapped;

// 2) Auto-match langsung — SUBSTRING, bukan kata utuh:
for (final w in wallets) {
  final n = w.name.toLowerCase();
  if (n == target || n.contains(target)) {   // 'blue bca'.contains('bca') = true
    found = w.id;                            // 'blue bca'.contains('blu') = true
    break;
  }
}

// 3) Alias — memperlebar corong:
final aliases = <String, List<String>>{
  'mybca': ['bca'],              // myBCA -> dompet apa pun yang mengandung 'bca'
  'livin mandiri': ['mandiri'],
  'blu': ['blu', 'bca digital'], // Blu -> dompet 'blu' ATAU 'bca digital'
  ...
};
```

Tiga cacat dalam satu fungsi:

1. **`contains()` tanpa batas kata.** `'blue bca'.contains('bca')` dan `'blue bca'.contains('blu')` keduanya `true`. Satu nama dompet cocok untuk dua label yang berbeda — fungsi ini tidak pernah bisa membedakan BCA dari Blu bila dompetnya bernama "Blue Bca". (Ironis: `wallet_brand.dart` SUDAH memakai regex batas kata `(^|[^a-z])kw([^a-z]|$)` untuk logo brand — pola yang benar ada di repo, tapi tidak dipakai di routing dompet.)
2. **Alias `'mybca': ['bca']` adalah corong ketiga.** myBCA — yang punya rekening sendiri — dilempar ke dompet BCA mana pun yang namanya mengandung 'bca'. Prior audit (AUDIT-NOTIF-PARSER.md §RC-3) sudah mencatat alias ini membuat myBCA masuk ke "Blue Bca"; di sini dampaknya berlipat: tiga app, satu dompet.
3. **Urutan dompet menentukan pemenang.** `WalletService.list()` mengurutkan `created_at` (`wallet_service.dart:32`) dan loop berhenti di cocok pertama (`break`). Bila ada dua dompet yang mengandung 'bca' (mis. "BCA" dan "Blue Bca"), yang dibuat **duluan** yang menang — bukan yang paling tepat. Tidak ada preferensi "nama persis" di atas "mengandung".

Layar settings memakai logika yang SAMA (`_autoMatchLabel`, `notif_settings_screen.dart:135-145` — `n == target || n.contains(target)`, tanpa alias):

```dart
String? _autoMatchLabel(String label) {
  // ... mapping eksplisit dulu, lalu:
  final target = label.toLowerCase();
  for (final w in wallets) {
    final n = w.name.toLowerCase();
    if (n == target || n.contains(target)) return w.name;
  }
  return null;
}
```

Akibatnya di layar Pelacakan otomatis, baris **BCA dan baris Blu menampilkan dompet yang sama: "Blue Bca"** (screenshot Sendy 21:17 WIB sudah membuktikannya untuk baris BCA: "Dompet: Blue Bca"; baris Blu di bawah lipatan memakai rumus yang sama). Tampilan ini sekaligus menutupi masalah: dari UI, semuanya tampak "sudah dipetakan dengan benar".

**Catatan pengecualian:** bila Sendy pernah memilih dompet secara eksplisit di dropdown (pref `track_wallet_BCA` / `track_wallet_Blu`), mapping eksplisit itu MENANG atas auto-match (`:292-293`). Jadi RC-2 hanya menyala untuk label yang masih "Otomatis / ikut". Rencana perbaikan harus memeriksa pref ini dulu (lihat §4.3).

### 2.3 Mekanisme "saldo terbalik" — bagaimana saldo jadi tertukar

**Tidak ada field saldo yang ditulis dari notifikasi.** Tidak ada satu pun baris kode yang mem-parse kata "Saldo" menjadi angka saldo dompet, dan tidak ada kolom saldo yang di-update oleh pipeline notifikasi. Saldo dompet HANYA berasal dari view Supabase `wallet_balance` (`supabase/migration_squashed.sql:251-261`):

```sql
create or replace view public.wallet_balance ... as
select w.org_id, w.id as wallet_id,
  coalesce(sum(case
    when t.type = 'in'       and t.wallet_id = w.id    then  t.amount
    when t.type = 'out'      and t.wallet_id = w.id    then -t.amount
    when t.type = 'transfer' and t.wallet_id = w.id    then -t.amount
    when t.type = 'transfer' and t.to_wallet_id = w.id then  t.amount
    else 0 end), 0)::numeric as balance
from public.wallets w left join public.transactions t ...
```

Jadi rantainya:

```
Notif Blu Rp100.000 masuk ──(RC-1: label BCA)──> wallet_id = "Blue Bca"
Notif BCA Mobile Rp50.000 keluar ──(label BCA)──> wallet_id = "Blue Bca"
Notif myBCA Rp200.000 masuk ──(alias 'bca')──> wallet_id = "Blue Bca"
        ──> wallet_balance("Blue Bca") = +100.000 - 50.000 + 200.000 = Rp250.000
            (campuran 3 rekening berbeda)
Dompet "BCA" / "Blu" terpisah (bila ada) = Rp0 / basi — tidak menerima apa-apa
```

Dari sudut Sendy: "saldo Blu kok isinya uang BCA", "saldo BCA kok berkurang padahal yang kepakai Blu" — **saldo tampak terbalik karena semua transaksi tiga rekening dijumlah ke satu dompet**. Makin sering kedua app mengirim notifikasi, makin besar selisihnya, dan makin "terbalik" kelihatannya.

**Efek samping — auto-merge transfer gagal:** transfer BCA → Blu milik sendiri (keluar dari BCA, masuk ke Blu) seharusnya jadi 1 baris `transfer`. Tapi `detectTransferPairs` mensyaratkan dompet BERBEDA (`transfer_detect.dart:66`: `if (iw.isEmpty || iw == o.walletId) continue;`). Karena kedua kaki jatuh ke dompet "Blue Bca" yang sama, pasangan tidak terbentuk: yang tampil 2 baris (OUT −X dan IN +X) di dompet yang sama — saldonya kebetulan netral (nol), tapi riwayatnya membingungkan dan badge transfer tidak pernah muncul untuk rute BCA↔Blu.

---

## 3. RC-3 (P1, bahaya laten) — Angka `Rp` PERTAMA yang menang, bukan angka transaksi

`parseNotifAmount`, `lib/services/notif_parse.dart:44-48`:

```dart
double? parseNotifAmount(String text) {
  final m = _amountRe.firstMatch(text);   // <-- FIRST match di 'title + content'
  if (m == null) return null;
  return _normalizeAmount(m.group(1)!);
}
```

`CapturedNotif` (`notif_track_service.dart:99-100`) membangun nominal + arah dari `'$title $content'` — gabungan judul + isi, tanpa memisahkan bagian "Saldo". Konsekuensinya:

- Bila format notifikasi menaruh **angka saldo SEBELUM angka transaksi** (mis. judul "Saldo Blu kamu Rp5.000.000" lalu isi "Transfer masuk Rp100.000"), yang tercatat sebagai transaksi adalah **Rp5.000.000** — saldo penuh tercatat sebagai pemasukan/pengeluaran. Saldo dompet lalu membengkak sebesar angka saldo. Ini "saldo terbalik" dalam arti harfiah: **angka saldo yang tercatat sebagai transaksi**.
- Kata kunci `saldo berkurang` (out-key, `notif_parse.dart:93`) dan `isi saldo` (in-key, `:74`) membuat notifikasi info-saldo BISA lolos classifier: notifikasi "Saldo Anda berkurang menjadi RpX" akan diklasifikasi `out` dengan amount = RpX (angka saldo itu sendiri).
- Bukti bahwa parser memang berperilaku begitu: tes `test/notif_parse_test.dart:30` — `parseNotifAmount('Saldo Rp10.000, terima kasih.')` diharapkan `10000`. Parser tidak membedakan "Saldo RpX" dari transaksi RpX.

**Status:** bahaya laten, BUKAN terkonfirmasi sebagai penyebab di HP Sendy — tidak ada satu pun contoh teks notifikasi Blu/BCA asli di repo (tidak ada di `test/` maupun `docs/`) yang bisa membuktikan format teksnya menaruh saldo di depan. Format umum BCA Mobile ("Transfer RpX ... Saldo RpY") dan Blu ("Kamu menerima RpX ... Saldo RpY") menaruh angka transaksi duluan, jadi RC-3 kemungkinan TIDAK menyala untuk kedua app ini — tapi tidak bisa disingkirkan tanpa teks notifikasi asli. Perbaikan RC-1 + RC-2 harus dibarengi pengumpulan teks asli (lihat §5 Tes F).

---

## 4. Alur seharusnya vs alur yang terjadi sekarang

### Seharusnya

```
Notif Blu (package apa pun) ──> label 'Blu' ──> dompet KHUSUS Blu ("Blu" / "Blue Bca")
Notif BCA Mobile ────────────> label 'BCA' ──> dompet KHUSUS BCA ("BCA")
Notif myBCA ─────────────────> label 'myBCA' ─> dompet KHUSUS myBCA
    ──> tiap dompet saldonya = jumlah transaksi rekening itu saja
    ──> transfer BCA -> Blu = 1 baris 'transfer' (dompet beda)
```

### Yang terjadi sekarang (dompet Sendy = "Blue Bca", mapping otomatis)

```
Notif Blu com.bca.digital ──(RC-1)──> label 'BCA' ──┐
Notif Blu com.bcadigital.blu ─────────> label 'Blu' ──┤
Notif BCA Mobile ─────────────────────> label 'BCA' ──┼──> (RC-2) dompet "Blue Bca"
Notif myBCA ──────────────────────────> label 'myBCA' ┘     (satu dompet, tiga rekening)
    ──> saldo "Blue Bca" = campuran ketiganya; dompet BCA/Blu terpisah = kosong/basi
    ──> transfer BCA -> Blu tidak pernah jadi 1 baris 'transfer'
    ──> toggle Blu tidak mengendalikan notif Blu dari com.bca.digital
```

---

## 5. Rencana perbaikan konkret

Urutan: P0 dulu (menghentikan ketertukaran), lalu P1 (membersihkan data lama), lalu P2 (mengeraskan parser).

### P0-1 — Persempit prefix BCA + dahulukan Blu / prefix terpanjang

- **File:** `lib/services/notif_parse.dart` (`watchedApps` `:186-217`, `WatchedApp.matches` `:175-181`, `matchWatchedApp` `:211-217`).
- **Perubahan (pilih SATU; opsi a paling aman):**
  - **(a) Prefix `com.bca` jadi exact-only.** BCA Mobile ASLI package-nya memang `com.bca` persis (Play Store). Ubah entri BCA menjadi `WatchedApp('BCA', ['com.bankcentralasia', 'com.bca.main'])` + pencocokan exact terpisah untuk `'com.bca'`, ATAU tambah flag `exactOnly` pada prefix. Dengan begitu `com.bca.digital` tidak lagi cocok dengan BCA dan jatuh ke Blu. `com.bca.mybca...` tetap aman (myBCA dicek duluan).
  - **(b) Longest-prefix-first.** `matchWatchedApp` tidak lagi mengembalikan cocok pertama, melainkan prefix TERPANJANG yang cocok (`com.bca.digital` 14 karakter mengalahkan `com.bca` 7 karakter). Lebih umum — melindungi dari tabrakan prefix di masa depan (mis. SeaBank vs BKE dulu) — tapi mengubah semantik fungsi untuk semua app; butuh tes regresi penuh `notif_parse_test.dart`.
  - **(c) Pindahkan Blu sebelum BCA** dalam daftar. Paling kecil, tapi rapuh: tabrakan berikutnya tinggal menunggu entri baru yang urutannya salah lagi. Jangan jadikan ini satu-satunya perbaikan.
  - Rekomendasi: **(a) + (b)** — (a) memperbaiki kasus ini, (b) mencegah kelas bug yang sama.
- **Tes wajib (baru, `test/notif_parse_test.dart`):** `expect(matchWatchedApp('com.bca.digital'), 'Blu');` + `expect(matchWatchedApp('com.bca'), 'BCA');` + `expect(matchWatchedApp('com.bca.mybca'), 'myBCA');`. Tes pertama inilah yang selama ini tidak ada dan membuat bug lolos CI.
- **Verifikasi package `com.bca.main`:** tidak terkonfirmasi sebagai package BCA Mobile saat ini (Play Store hanya mengenal `com.bca`). Bila tidak terbukti di HP Sendy, hapus dari allowlist — prefix mengambang adalah calon tabrakan berikutnya.

### P0-2 — Blu HARUS jadi dompet sendiri, terpisah dari BCA

- **File:** `lib/services/notif_track_service.dart` (`resolveWalletId` `:289-336`); `lib/screens/lainnya/notif_settings_screen.dart` (`_autoMatchLabel` `:135-145`).
- **Perubahan:**
  1. **Prioritas nama persis di atas `contains`, untuk SEMUA label sekaligus.** Dua putaran: putaran 1 hanya `n == target` (persis, case-insensitive); putaran 2 baru `contains`. Dengan begitu dompet bernama "BCA" selalu menang untuk label BCA atas "Blue Bca", dan dompet "Blu" menang untuk label Blu. Ini memperbaiki kasus Sendy HANYA bila ia punya dompet bernama persis "BCA"/"Blu" — bila tidak, lanjut ke poin 2.
  2. **Hapus alias `'mybca': ['bca']`.** myBCA tidak boleh dilempar ke dompet BCA. myBCA hanya cocok ke dompet bernama "myBCA"/"My BCA" (persis) atau mapping eksplisit. Ini memutus satu kaki corong.
  3. **Alias `'blu'` jadi `['blu']` saja (hapus `'bca digital'`).** Frasa 'bca digital' terlalu dekat dengan 'bca' — dengan `contains`, dompet "BCA Digital" (bila ada) akan dicocokkan ke Blu maupun BCA. Bila dompetnya memang bernama "Blue Bca", biarkan poin 4 yang menangani.
  4. **Satu dompet = satu label (klaim eksplisit).** Bila satu dompet cocok untuk 2+ label (kasus "Blue Bca" cocok untuk BCA dan Blu), JANGAN diam-diam memilih. Pilihan: (i) dompet itu diklaim oleh label yang nama persisnya cocok / yang mapping eksplisitnya ada, label lain jadi `st_need_wallet` + peringatan di UI; atau (ii) tampilkan badge peringatan di baris settings "Dompet ini dipakai 2 app — pilih dompet berbeda" dan paksa pemetaan eksplisit lewat dropdown. Rekomendasi (ii) untuk layar + (i) untuk jalur live (tahan insert daripada salah dompet — sesuai filosofi guard `st_need_wallet` yang sudah ada).
  5. **Samakan `_autoMatchLabel` dengan `resolveWalletId`** (satu helper bersama, mis. `matchWalletName(label, wallets)` di `notif_track_service.dart`, dipakai kedua tempat). Saat ini layar dan jalur live bisa berbeda pendapat soal "dompet cocok" (temuan yang sama di AUDIT-NOTIF-PARSER.md P1-1) — untuk Blu vs BCA, layar menampilkan "Blue Bca" untuk keduanya seolah-olah benar, padahal jalur live melakukan hal yang sama salahnya. Setelah perbaikan, layar harus menampilkan kebenaran yang sama dengan jalur live.
  6. **Bersihkan memo 60 detik** (`_walletMemo`, `:297-300, :334`): setelah perbaikan, memo lama (label → "Blue Bca") bisa bertahan 60 detik — itu wajar (TTL), tapi pastikan tidak ada memo permanen. Tidak perlu aksi khusus, cukup dicatat.
- **Aturan produk yang dikunci:** Blu adalah bank digital TERPISAH dari BCA (PT Bank Digital BCA, rekening dan saldo sendiri, 20 kantong tabungan dalam 1 rekening). **Blu tidak pernah boleh berbagi dompet dengan BCA Mobile/myBCA.** Dompet yang benar: satu dompet per rekening — "Blu"/"Blue Bca" untuk Blu, "BCA" untuk BCA Mobile, "myBCA" untuk myBCA. Bila Sendy selama ini memakai SATU dompet "Blue Bca" untuk ketiganya, itu justru sumber masalahnya: ia perlu memecahnya jadi 3 dompet (lihat migrasi §5 P1).

### P0-3 — Tampilkan package di "Terakhir terlihat" (diagnostik)

- **File:** `lib/screens/lainnya/notif_settings_screen.dart` (kartu Recent) + `lib/widgets/bank_track_row.dart` (bila relevan).
- **Perubahan:** tampilkan `source_package` (kecil, abu-abu, di bawah judul notifikasi) di daftar Recent. Hari ini UI hanya menampilkan label — label itulah yang salah, jadi user tidak punya cara membedakan notifikasi Blu yang dilabeli BCA. Satu baris ini membuat RC-1 terlihat oleh mata telanjang di HP.
- **Efek:** tes §5 bisa dilakukan tanpa Supabase — cukup lihat Recent.

### P1-1 — Migrasi data lama yang sudah tercampur (wajib, bukan opsional)

Saldo yang sekarang tampil di "Blue Bca" adalah campuran; memperbaiki kode saja TIDAK memperbaiki saldo lama. Langkahnya:

1. **Identifikasi transaksi yang salah dompet — dari Supabase (Dashboard → SQL Editor), pakai `source_package` sebagai kebenaran** (package asli tersimpan apa adanya, `transaction_service.dart:341`):
   ```sql
   -- A. Notifikasi Blu dari com.bca.digital — semuanya dilabeli BCA (RC-1)
   select id, date, type, amount, note, wallet_id, source_package
   from transactions
   where source_package = 'com.bca.digital'
   order by date desc;
   -- B. Transaksi Blu yang labelnya benar tapi dompetnya "Blue Bca" (RC-2)
   --    — bedakan dari transaksi BCA asli via source_package:
   select id, date, type, amount, note, wallet_id, source_package
   from transactions
   where source_package in ('com.bcadigital.blu', 'id.co.bca.blu')
   order by date desc;
   -- C. Transaksi myBCA yang ikut ke "Blue Bca" (alias 'bca'):
   select id, date, type, amount, note, wallet_id, source_package
   from transactions
   where source_package like 'com.bca.mybca%'
   order by date desc;
   ```
   Catatan: `note` berisi "Otomatis dari BCA" untuk kasus A (label salah), dan "Otomatis dari Blu"/"Otomatis dari myBCA" untuk kasus B/C (label benar, dompet salah).
2. **Tanya Sendy dulu: dompet "Blue Bca" itu sebenarnya rekening apa?** Ada 2 kemungkinan, dan migrasi SQL-nya berbeda:
   - **(i) "Blue Bca" adalah dompet Blu** (nama itu merujuk ke Blu) → buat dompet baru "BCA" untuk BCA Mobile, lalu pindahkan transaksi `source_package` BCA (`com.bca`, `com.bankcentralasia`, `com.bca.main`) + myBCA ke dompet masing-masing:
     ```sql
     -- contoh: pindahkan transaksi BCA Mobile keluar dari dompet Blu
     update transactions set wallet_id = '<id dompet BCA baru>'
     where wallet_id = '<id dompet Blue Bca>'
       and source_package in ('com.bca', 'com.bankcentralasia', 'com.bca.main');
     ```
   - **(ii) "Blue Bca" adalah dompet BCA** (nama itu merujuk ke BCA) → buat dompet baru "Blu", lalu pindahkan transaksi `source_package` Blu ke sana:
     ```sql
     update transactions set wallet_id = '<id dompet Blu baru>'
     where wallet_id = '<id dompet Blue Bca>'
       and source_package in ('com.bca.digital', 'com.bcadigital.blu', 'id.co.bca.blu');
     ```
   - **Jangan menebak (i) vs (ii)** — salah pilih = saldo terbalik lagi, kali ini oleh migrasi. Sendy yang memutuskan berdasarkan nama rekening yang ia maksud saat membuat dompet itu.
3. **Perbaiki juga kaki transfer yang gagal merge (RC-2 §2.3):** cari pasangan OUT+IN nominal sama ≤10 menit di dompet "Blue Bca" yang salah satunya `source_package` Blu dan satunya BCA — itu transfer BCA↔Blu yang tampil sebagai 2 baris. Setelah dompet dipisah, pasangan itu bisa digabung manual (ubah OUT jadi `transfer` + `to_wallet_id` dompet tujuan, hapus IN) atau dibiarkan sebagai 2 baris dengan catatan. Jangan auto-merge massal via SQL tanpa daftar pasangan yang ditinjau Sendy.
4. **Jangan andalkan rescan untuk memperbaiki data lama.** Hash dedup (`notifHash` memakai package + isi + hari) berarti notifikasi yang sama tidak akan di-insert ulang — dan memang seharusnya begitu. Data lama hanya bisa dibetulkan via UPDATE SQL di atas atau edit manual di app (ketuk baris → ubah dompet).
5. **Setelah migrasi:** saldo "Blue Bca" berubah (turun/naik) — itu BUKAN bug baru, itu saldo yang benar setelah campuran dibersihkan. Sampaikan ke Sendy sebelum migrasi supaya tidak kaget.

### P1-2 — Mapping eksplisit sebagai default yang didorong UI

- **File:** `lib/screens/lainnya/notif_settings_screen.dart` (`_BankMappingCard`, `:536-574` — baris dibuat per `watchedApps`), `lib/screens/lainnya/track_wizard_screen.dart` (`:67-75, :407`).
- **Perubahan:** di wizard + layar settings, bila auto-match menghasilkan dompet yang sama untuk 2+ label (BCA dan Blu sama-sama "Blue Bca"), tampilkan peringatan merah kecil di kedua baris ("Dompet ini dipakai 2 app") dan dorong pilih dompet berbeda dari dropdown. Mapping eksplisit (`track_wallet_<Label>`) selalu diutamakan atas auto-match (`resolveWalletId` `:292-293` sudah begitu) — UI hanya perlu membuat pengguna MEMILIHNYA.

### P2-1 — Keraskan parsing nominal terhadap angka saldo (RC-3)

- **File:** `lib/services/notif_parse.dart` (`parseNotifAmount` `:44-48`, `_amountRe`).
- **Perubahan:** sebelum mengambil `Rp` pertama, buang segmen yang jelas-jelas angka saldo — mis. hapus pola `saldo[^.]*?Rp[\d.,]+` dari teks (case-insensitive) bila di teks yang sama ada angka `Rp` lain yang dekat dengan kata kunci transaksi (`transfer`, `diterima`, `dibayar`, dst.). Bila SETELAH dibuang tidak ada angka tersisa → `null` (status `st_unread`, user Simpan manual) — lebih baik tidak tercatat daripada tercatat sebesar saldo. Tambahkan tes regresi dengan teks asli Blu/BCA (kumpulkan dulu via Tes F §5).
- **Batas sadar:** jangan over-engineering — format BCA/Blu yang umum menaruh angka transaksi duluan, jadi ini lapis pertahanan, bukan perbaikan utama.

### P2-2 — Tes regresi untuk keluarga BCA (CI)

- **File:** `test/notif_parse_test.dart` + tambah `test/notif_track_test.dart` (kasus `resolveWalletId`).
- **Kasus wajib:** (1) `matchWatchedApp('com.bca.digital') == 'Blu'`; (2) `resolveWalletId` dengan dompet `["BCA", "Blue Bca", "Blu"]` — label BCA → "BCA", label Blu → "Blu" (bukan "Blue Bca" untuk keduanya); (3) label myBCA dengan dompet `["Blue Bca"]` saja → `null` (tidak boleh menumpang dompet BCA); (4) teks notifikasi Blu asli (dari Tes F) — nominal + arah benar, angka saldo tidak ikut.

---

## 6. Risiko / regresi yang harus dijaga

| Risiko | Penjelasan | Penjaga |
|---|---|---|
| **Prefix `com.bca` dipersempit → notifikasi BCA hilang** | Bila ada varian package BCA Mobile lain yang diawali `com.bca.` (mis. `com.bca.mobile`), exact-only akan menolaknya. | Sebelum hapus prefix, cek `pm list packages` di HP Sendy untuk SEMUA package `com.bca.*` yang terinstall; daftarkan yang terbukti BCA secara eksplisit. Jangan berasumsi. |
| **Dompet "Blue Bca" yang selama ini dipakai 3 app tiba-tiba tidak cocok** | P0-2 membuat label yang dulu auto-cocok jadi `st_need_wallet` bila tidak ada nama persis. | Itu perilaku yang diinginkan (tahan daripada salah dompet), TAPI: sampaikan ke Sendy + sertakan langkah pemetaan eksplisit di changelog; wizard harus menawarkan pemetaan saat pertama kali setelah update. Jangan biarkan transaksi berhenti diam-diam tanpa pemberitahuan. |
| **Migrasi SQL salah arah** | Salah pilih (i) vs (ii) di P1-1 = saldo terbalik oleh tangan sendiri. | Minta keputusan Sendy tertulis (dompet "Blue Bca" = rekening apa) SEBELUM menjalankan UPDATE; jalankan SELECT dulu, tunjukkan jumlah baris + total nominal per kelompok, baru UPDATE. |
| **Duplikat saat rescan pasca-perbaikan** | Rescan memutar ulang notifikasi lama; label baru (Blu) + hash lama (package sama) → dedup tetap bekerja karena hash memakai package asli, bukan label. | Tidak ada aksi khusus — tapi uji: 1 notifikasi Blu di shade → rescan 2x → tetap 1 transaksi. |
| **Auto-merge transfer ganda pasca-pisah dompet** | Setelah dompet dipisah, transfer BCA→Blu yang tadinya 2 baris kini memenuhi syarat merge (`dompet beda`). | Merge hanya terjadi untuk transaksi BARU (`_tryAutoMerge` dipanggil saat insert baru). Baris lama tidak disentuh otomatis — perbaiki manual sesuai P1-1 poin 3. |
| **Memo 60 detik** | `_walletMemo` menyimpan hasil resolve lama (label → "Blue Bca") hingga 60 detik sesudah update. | Self-healing (TTL); tidak perlu aksi. Jangan klaim perbaikan "langsung terasa" dalam 60 detik pertama. |

---

## 7. Langkah tes di HP (bahasa sederhana)

> Lakukan sesudah ada APK baru berisi P0-1 + P0-2. Jangan tes di APK lama — APK lama masih mengandung kedua bug ini. Catat jam tiap langkah.

**Siap-siap (sekali saja):**
1. Buka SSR SPACE → Profil → Pelacakan otomatis. Pastikan: Pelacakan otomatis **Menyala**, toggle **BCA** dan **Blu** sama-sama ON.
2. **Pisahkan dompet dulu (ini bagian dari perbaikan):** buat 3 dompet bila belum ada — "BCA" (untuk BCA Mobile), "Blu" (untuk Blu), dan "myBCA" (untuk myBCA). Lalu di layar Pelacakan otomatis, di baris BCA pilih dompet "BCA", di baris Blu pilih dompet "Blu", di baris myBCA pilih dompet "myBCA" (jangan "Otomatis / ikut"). Catat nama dompet tiap baris.
3. Catat saldo ketiga dompet itu SEKARANG (angka awal, sebelum tes).

**Tes A — notifikasi Blu masuk ke dompet Blu (bukan BCA):**
4. Minta seseorang transfer Rp10.000 ke rekening **Blu** kamu (atau transfer dari BCA ke Blu Rp10.000). Tunggu notifikasi Blu muncul di HP.
5. Buka SSR SPACE → tab Transaksi → tarik ke bawah untuk muat ulang. **LULUS bila:** ada transaksi Rp10.000 dengan catatan "Otomatis dari Blu" DAN dompetnya "Blu". **GAGAL bila:** catatannya "Otomatis dari BCA" atau dompetnya "BCA"/"Blue Bca" — kabari dengan screenshot.
6. Cek Dompet → saldo "Blu" bertambah Rp10.000, saldo "BCA" **tidak berubah**.

**Tes B — notifikasi BCA Mobile masuk ke dompet BCA (bukan Blu):**
7. Minta seseorang transfer Rp10.000 ke rekening **BCA** kamu (atau bayar QRIS dari BCA Mobile Rp10.000). Tunggu notifikasi BCA Mobile muncul.
8. Cek tab Transaksi seperti Tes A. **LULUS bila:** ada transaksi Rp10.000 dengan catatan "Otomatis dari BCA" DAN dompetnya "BCA". **GAGAL bila:** dompetnya "Blu"/"Blue Bca".
9. Cek Dompet → saldo "BCA" berubah Rp10.000, saldo "Blu" **tidak berubah** (angka dari Tes A tetap).

**Tes C — kedua app berurutan (ini inti "saldo terbalik"):**
10. Lakukan Tes A lalu Tes B berurutan (atau sebaliknya). Sesudah keduanya, cek Dompet. **LULUS bila:** saldo "Blu" = saldo awal + Rp10.000 (dari Tes A saja), saldo "BCA" = saldo awal ± Rp10.000 (dari Tes B saja), dan keduanya TIDAK saling campur. **GAGAL bila:** salah satu dompet berubah dua kali, atau angkanya tertukar.
11. Ulangi Tes C sekali lagi keesokan harinya (notifikasi di hari beda) untuk memastikan bukan kebetulan.

**Tes D — transfer BCA → Blu jadi 1 baris transfer:**
12. Transfer Rp10.000 dari rekening BCA ke rekening Blu kamu sendiri. Tunggu kedua notifikasi (BCA keluar + Blu masuk).
13. Cek tab Transaksi. **LULUS bila:** muncul 1 baris `transfer` Rp10.000 (BCA → Blu), bukan 2 baris terpisah. (Bila masih 2 baris, catat — itu sisa RC-2 yang belum beres.)

**Tes E — toggle Blu benar-benar mengendalikan Blu:**
14. Di layar Pelacakan otomatis, matikan toggle **Blu** saja (BCA tetap ON). Minta transfer Rp10.000 ke Blu. **LULUS bila:** transaksi Blu TIDAK tercatat otomatis (muncul di "Terakhir terlihat" saja). Nyalakan lagi toggle Blu. (Bila tetap tercatat, berarti notifikasi Blu masih lewat jalur BCA — RC-1 belum beres.)

**Tes F — kumpulkan teks notifikasi asli (untuk RC-3):**
15. Tiap kali notifikasi Blu / BCA Mobile muncul selama tes di atas, screenshot notifikasi itu (buka panel notifikasi, screenshot sebelum di-swipe) dan kirim ke Jhon. Teks asli ini dipakai untuk tes regresi parser — supaya angka "Saldo Rp..." tidak pernah tercatat sebagai transaksi.

**Yang dicatat tiap tes:** jam transfer, jam notifikasi muncul, jam transaksi muncul di app, bank yang dipakai, catatan transaksi ("Otomatis dari ..."), dompet yang tertera, dan saldo ketiga dompet sebelum/sesudah.

---

## Lampiran — indeks bukti (file:line)

| Bukti | Lokasi |
|---|---|
| Aturan match `== prefix` atau `startsWith(prefix + '.')` | `lib/services/notif_parse.dart:175-181` (`WatchedApp.matches`) |
| Urutan daftar: myBCA `:187` → BCA `:188` → … → Blu `:205` | `lib/services/notif_parse.dart:186-217` |
| `matchWatchedApp` kembalikan cocok pertama | `lib/services/notif_parse.dart:211-217` |
| Komentar "Urutan penting: myBCA sebelum BCA" (tanpa perlindungan Blu) | `lib/services/notif_parse.dart:185` |
| Tes hanya `com.bcadigital.blu` → 'Blu', tanpa tes `com.bca.digital` | `test/notif_parse_test.dart:160` (dan `:157` `com.bca` → 'BCA') |
| Package asli BCA Mobile = `com.bca` | Play Store `play.google.com/store/apps/details?id=com.bca` |
| Package asli Blu = `com.bcadigital.blu` | AppBrain `appbrain.com/app/blu-by-bca-digital/com.bcadigital.blu` |
| `resolveWalletId`: mapping eksplisit → `contains()` → alias | `lib/services/notif_track_service.dart:289-336` |
| Alias `'mybca': ['bca']`, `'blu': ['blu', 'bca digital']` | `lib/services/notif_track_service.dart:314-321` |
| `_autoMatchLabel` layar: `contains()` yang sama | `lib/screens/lainnya/notif_settings_screen.dart:135-145` |
| Baris settings dibuat per `watchedApps` (Blu ada barisnya) | `lib/screens/lainnya/notif_settings_screen.dart:574` |
| `resolveWalletId` dipanggil jalur live + `forceSave` | `lib/services/notif_track_service.dart:445, 524` |
| Gate toggle per label `track_<Label>` | `lib/services/notif_track_service.dart:419-424` |
| Catatan transaksi `"Otomatis dari {a}"` | `lib/utils/strings.dart:1784` (`nt_auto_from`) |
| Nominal = `Rp` pertama di `title + content` | `lib/services/notif_parse.dart:44-48` (`parseNotifAmount`); `lib/services/notif_track_service.dart:99-100` |
| Tes `parseNotifAmount('Saldo Rp10.000, terima kasih.') == 10000` | `test/notif_parse_test.dart:30` |
| Saldo dompet = view jumlah transaksi per `wallet_id` | `supabase/migration_squashed.sql:251-261` (`wallet_balance`) |
| Daftar dompet urut `created_at` (pemenang = dibuat duluan) | `lib/services/wallet_service.dart:32` |
| Auto-merge transfer mensyaratkan dompet beda | `lib/services/transfer_detect.dart:66` |
| Brand dompet memakai batas kata (pola yang benar, tidak dipakai routing) | `lib/services/wallet_brand.dart` (`RegExp('(^|[^a-z])kw([^a-z]|$)')`) |
| Audit allowlist 2026-09-26 (tambah `com.bca`, `com.bcadigital.blu`, dst.) | `AUDIT.md:490` |
| Audit parser sebelumnya (RC-1/RC-2/RC-3 umum; alias myBCA→BCA) | `AUDIT-NOTIF-PARSER.md` (§RC-3, P1-1) |

## Di luar scope audit ini (dicatat, tidak didalami)

- **Parser tidak responsif secara umum** (rescan hanya saat buka layar settings, jalur live mati bersama proses): lihat `AUDIT-NOTIF-PARSER.md` — perbaikan di sana dan di sini saling melengkapi (rescan + label benar = notifikasi lama yang tertunda masuk ke dompet yang benar).
- **Teks profil tidak terlihat di mode gelap**: lihat `AUDIT-DARKMODE-PROFIL.md`.
- **Mockup/wireframe premium FigCraft**: dikerjakan jalur terpisah oleh parent agent.

---

*Disusun dari kode HEAD `2417d2a` + verifikasi package publik, tanpa mengubah kode apa pun. Bila di HP ternyata Blu memakai package lain di luar ketiga prefix di allowlist (mis. varian build), audit ulang dengan package tersebut — mekanismenya sama: yang menentukan adalah urutan cek + `contains()` dompet, bukan nama app-nya.*
