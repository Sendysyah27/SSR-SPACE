# Desain: NFC dari Luar App (Tap Kartu → Menu NFC + Scanning) + Saldo Aktual Otomatis Tercatat (2026-12-12)

Keputusan user terkunci: **C. Hibrida** —
jalur utama = tempel kartu dari luar app, Android membangunkan app
ke menu E-Money NFC, scanning jalan **otomatis** (tanpa pencet tombol);
jalur cadangan = tombol widget homescreen. Ditambah permintaan user:
**saldo aktual otomatis tercatat** (selisih kartu vs buku langsung jadi
transaksi, tanpa sheet Catat/Lewati).
Keputusan lanjutan terkunci (2026-12-12): auto-record **default ON di
semua jalur** (luar app, widget, manual) — §5; false-wake kartu
Mifare lain **diterima di v1** — §2/§7.

## 0. Fakta pengikat (hasil eksplorasi, jangan dilanggar)

- Fitur NFC hari ini **read-only**: `nfcReadCard()` di
  `lib/services/nfc_emoney.dart:52` (prepaid lib `getCardInfo` +
  `getHistory`); file itu menegaskan TIDAK ada code path top-up.
  Spec ini **tidak** menambah top-up kartu.
- Baca hanya jalan dari layar NFC: `_scan()` dipicu tombol
  (`nfc_cards_screen.dart:80`), status scanning = `_ScanCard`
  LinearProgress + teks (`:328`). Belum ada auto-scan saat layar dibuka.
- Kartu tertaut: `_scanLinked` membandingkan saldo kartu vs buku via
  `nfcAdjustmentFor` (`nfc_emoney_logic.dart:168`, sudah TDD) lalu
  **menawarkan** sheet Catat/Lewati (`_AdjustSheet`, `:592`).
  Catat = `TransactionService().add(type, Penyesuaian, walletId)`.
- Kartu belum tertaut → `_ResultSheet` (taut ke dompet / jadikan dompet
  via `linkCardAsWallet`). Kartu tak terbaca → snackbar `nfc_read_fail`.
- Deep-link dingin/hangat SUDAH ada pola lengkap dan terbukti:
  `ShareIntake.stashCold()` (splash, menitip initial link ke prefs) →
  `consumeAll()` di MainShell bingkai pertama + tiap resume, dengan
  gate terkunci (`isLocked` probe) + `_busy` anti-tumpuk +
  antre-ulang-menangbalapan (`lib/services/share_intake.dart:134,199,281`).
  `handleLink` hangat saat ini hanya kenal host `quick-entry`
  (`quick_link.dart:11`); host asing → `parseQuickLink` null → diam.
- Widget homescreen: 3 provider (Today/Budget/Balance) dari template
  CI `apk.yml` (layout `wg_*` sama untuk ketiganya, tombol
  `wg_btn_out/in` → `ssrspace://quick-entry?type=...` requestCode 1/2).
  Widget **hanya membaca prefs snapshot**; channel refresh Dart→native
  DISABLED pasca-FC 2.13.1 (`today_widget.dart:75`). Provider native
  tidak memegang token dan tak pernah query.
- Android: App Widget dan foreground-service **tidak bisa** reader-mode
  NFC (wajib Activity foreground). Satu-satunya jalur "tempel kartu dari
  luar app" yang sah adalah **tag dispatch sistem**
  (`ACTION_TECH_DISCOVERED`) ke Activity exported, atau tombol widget
  yang melempar deep-link VIEW.
- Saldo dompet = hitungan server dari transaksi (`wallet_balance`);
  "saldo aktual tercatat" hanya bisa lewat transaksi `Penyesuaian`
  seperti pola `_AdjustSheet._record` hari ini. Idempotensi alami:
  sesudah tercatat, `nfcAdjustmentFor` mengembalikan null (buku == kartu),
  baca berikutnya no-op.
- `android/` tidak di-commit — seluruh native via inject CI `apk.yml`,
  pola existing (assert keras di Manifest hasil generate).

## 1. Deep-link baru `ssrspace://nfc-scan` + antrean pending

- File murni baru `lib/services/nfc_scan_link.dart` (tanpa import
  Flutter, mirror `quick_link.dart`):
  - `const nfcScanScheme = 'ssrspace'`, `nfcScanHost = 'nfc-scan'`.
  - `bool isNfcScanLink(Uri? uri)` — hanya scheme+host exact; query
    diabaikan (tak ada payload saldo yang pernah dipercaya dari link).
  - `queuePendingNfcScan()` → prefs `pending_nfc_scan`,
    format `{"at":<ms epoch>}` (satu slot, timpa lama).
  - `takePendingNfcScan()` → baca+hapus sekali-pakai; TTL **30 menit**
    (kartu tak akan masih menempel besok; basi → buang diam-diam;
    umur negatif akibat jam mundur → stale juga). Beda dari
    quick-entry 24 jam karena scan butuh kartu fisik saat itu juga.
- Wiring di `ShareIntake` (satu-satunya titik consume→layar, pola §0):
  - `stashCold()`: initial link host `nfc-scan` → `queuePendingNfcScan()`.
  - `handleLink()`: cabang **sebelum** quick-entry —
    `isNfcScanLink` → terkunci: antre + snackbar `wg_locked_queued`
    (reuse); siap && `!_busy`: `_openNfc()` langsung; selain itu
    antre + snackbar yang sama. Asing tetap diam.
  - `consumeAll()`: urutan **quick → nfc → share** — blok nfc disisipkan
    sesudah blok quick (`:291-307`), sebelum blok share (`:308+`);
    early-return blok share **tetap** (builder-check: tak perlu
    restructure). Gate masuk existing (`isLocked`/`_busy`/ready di
    `:285-286`, sebelum take apa pun) dan return `!mounted` sesudah
    quick (`:306`) dipertahankan persis. Semantik blok nfc:
    ambil→buka; kalah `_busy`/shell mati → antre ulang.
  - `_openNfc(context)`: set `_busy=true` sinkron sebelum push
    (serial dengan quick/share, anti tumpuk route), lalu
    `Navigator.push(NfcCardsScreen(autoScan: true))`.
    Return **false hanya** bila push gagal/context mati; **true
    sesudah pop apa pun alasannya** (termasuk user back tanpa scan —
    layar sudah dibuka = antrean terpakai, sengaja beda dari quick
    yang hangus saat dibatalkan). True = `saved` → pemanggil muat
    ulang tab, lalu blok share berjalan di panggilan yang sama
    (serial, preseden quick→share existing).
- `MainShell` disentuh **satu titik saja**: `_checkRelock()` —
  sesudah LockScreen pop (unlock sukses), panggil
  `unawaited(_checkDetailThenQuick())`. Tanpa ini, tap hangat saat
  app terkunci akan terantre lalu macet sampai resume berikutnya
  (pop LockScreen tidak memicu consume). Konsumsi utama tetap lewat
  `_checkDetailThenQuick()` → `consumeAll()` (bingkai pertama + resume).

## 2. Native: trampoline TECH_DISCOVERED (jalur utama)

Step inject CI baru di `.github/workflows/apk.yml` (sesudah step
widget Fase 2), semua try/catch Throwable + assert keras:

- `res/xml/nfc_tech_filter.xml` — satu `tech-list` **per teknologi**
  (semantik OR; satu set berisi banyak tech = AND dan takkan pernah
  cocok kartu nyata):
  - `android.nfc.tech.NfcF` (Mandiri e-Money = FeliCa)
  - `android.nfc.tech.IsoDep` (Flazz DESFire-class)
  - `android.nfc.tech.MifareClassic` (Flazz/TapCash classic-class)
  Verifikasi docs Android 2026-12: meta-data name yang benar adalah
  `android.nfc.action.TECH_DISCOVERED` (sama dengan action string) —
  BUKAN `...NFCTECH_DISCOVERED`.
- `NfcTapActivity.java` (package dotted yang sama dengan
  MainActivity, pola step widget existing) extends `android.app.Activity`:
  - Picu di `onResume` dengan guard sekali-jalan (pola NoDisplay
    dikenal rapuh di sebagian OEM bila di onCreate — builder call):
    bila action == `ACTION_TECH_DISCOVERED` → bangun
    `Intent(ACTION_VIEW, Uri.parse("ssrspace://nfc-scan"))`,
    `setPackage(package)`, flags `NEW_TASK | CLEAR_TOP | SINGLE_TOP`,
    `startActivity(...)`. **Semua extras intent asli dibuang** —
    trampoline tidak membaca/meneruskan Tag, UID, atau saldo apa pun.
  - `finish()` selalu sesudah upaya picu (lulus/gagal sama saja).
- MainActivity **wajib** dapat intent-filter VIEW sendiri untuk host
  baru: `VIEW + DEFAULT + BROWSABLE`, `scheme=ssrspace host=nfc-scan`
  (insert terpisah dari guard quick-entry existing di `apk.yml:1080`
  yang hanya cek scheme). Tanpa filter ini VIEW dari trampoline dan
  widget mental `ActivityNotFoundException` — builder-check catch.
- Manifest (insert sebelum `</application>`, assert ada):
  activity `.NfcTapActivity`, `exported=true` (wajib — sistem yang
  mengirim), `excludeFromRecents=true`, `noHistory=true`,
  `theme=@android:style/Theme.NoDisplay`, intent-filter
  `android.nfc.action.TECH_DISCOVERED` + DEFAULT, meta-data
  `android.nfc.action.TECH_DISCOVERED` → `@xml/nfc_tech_filter`.
- Keamanan (lensa hardening, dikunci): activity exported bisa
  dipalsu app lain → akibatnya paling parah app membuka layar NFC lalu
  baca hardware gagal (`nfc_read_fail`). **Saldo tidak pernah
  dipercaya dari intent/link** — satu-satunya sumber saldo adalah
  `nfcReadCard()` dari kartu fisik. Auto-record (§5) hanya jalan
  sesudah baca asli sukses DAN kartu terdaftar tertaut.

## 3. Native: tombol widget "Cek NFC" (jalur cadangan)

- Template layout widget (`wg_layout` step Fase 2): tambah Button
  `wg_btn_nfc` teks statis `Cek NFC` di **baris kedua sendiri**
  (builder-check: 3 tombol sebaris terpotong di minWidth 180dp;
  builder memastikan teks tak terpotong di ukuran minimum, boleh
  naikkan `minHeight` info bila perlu). Label native statis ID —
  batas sadar sama seperti `Catat Keluar/Masuk` existing.
- Seluruh patch widget ini di dalam **template step Fase 2 existing**
  (`wg_layout`, `prov_tpl`, template TodayWidgetProvider), bukan
  step post-bedah terpisah.
- Template provider (`prov_tpl` untuk Budget/Balance + template
  TodayWidgetProvider): wiring tombol → PendingIntent VIEW
  `ssrspace://nfc-scan`, `setPackage`, requestCode **3**,
  `FLAG_UPDATE_CURRENT | FLAG_IMMUTABLE`, dalam try/catch sendiri
  (pola `wg_btn_out/in` existing). Tanpa wiring di salah satu
  provider, tombol di widget itu mati — ketiganya wajib dipatch.
- Tap tombol = deep-link §1 (hangat: stream; dingin: initial link).
  Tidak ada MethodChannel baru (tetap DISABLED pasca-FC 2.13.1).

## 4. Layar NFC: auto-scan saat dibuka dari luar

- `NfcCardsScreen({bool autoScan = false})`. Buka manual (hub/grid)
  tetap `false` = perilaku hari ini persis.
- Bila `autoScan`: sesudah `_load()` pertama selesai (kartu/wallets/
  gate NFC terisi), **hanya bila `nfcAv == NFCAvailability.available`**
  → panggil `_scan()` **sekali** (post-frame sesudah setState load).
  `null` (probe gagal) / `disabled` / `not_supported` = jangan scan
  buta — banner existing yang berbicara. Guard `_scan` existing
  (`scanning`) mencegah dobel; guard tambahan `_autoScanDone` di
  state mencegah `_load` ulang memicu scan kedua.
- Animasi scanning = indikator existing (`_ScanCard`: progress +
  `nfc_scanning`). **Tanpa animasi baru di v1** — scope dikunci;
  polish visual = follow-up terpisah bila diminta.
- Gate `disabled`/`not_supported` tetap tampil seperti hari ini
  (autoScan diam di situ; user ikuti langkah banner).

## 5. Saldo aktual otomatis tercatat (dengan pintu keluar)

- Toggle baru `nfc_auto_record` (prefs, **default ON**) — helper
  `loadNfcAutoRecord()`/`saveNfcAutoRecord(bool)` di
  `nfc_emoney.dart` di samping helper prefs NFC existing; absent →
  true. UI: `SwitchListTile`-pola-existing di kartu pindai layar NFC
  (`_AutoRecordTile`), kunci `nfc_auto_record` + sub `nfc_auto_record_sub`.
- Di `_scanLinked`, sesudah `adj != null`:
  - autoRecord ON → catat langsung (lihat di bawah), lalu tampilkan
    `_ResultSheet` dengan catatan `nfc_auto_recorded` ("Selisih {m}
    tercatat otomatis") di bawah saldo. Buku kini == kartu; sheet
    ditutup user seperti hasil baca lain.
  - autoRecord OFF → perilaku hari ini persis (`_AdjustSheet`).
- Ekstraksi inti `_AdjustSheet._record` menjadi fungsi service
  `recordNfcAdjustment({orgId, walletId, offer, cardBalance, bank, last4, uid})`
  di `nfc_emoney.dart`: add transaksi `Penyesuaian` + note existing,
  lalu `addNfcCheck(uid, cardBalance)`. Catatan jujur (builder-check):
  `_AdjustSheet` hari ini **tidak** memanggil `addNfcCheck` — tambahan
  ini disengaja agar riwayat cek lokal ikut tumbuh (cap existing),
  bukan "identik". `_AdjustSheet` memanggil fungsi yang sama.
  Kegagalan di jalur otomatis:
  - `SpaceException` (mode Bendahara) → snackbar pesan exception-nya
    (`e.message`, sudah lokal di `transaction_service`) +
    `_ResultSheet` tanpa catatan otomatis. Tidak fallback ke sheet
    tawar (pasti gagal sama).
  - error lain → fallback `_AdjustSheet` seperti hari ini (user bisa
    coba lagi manual; tidak ada catatan senyap yang hilang).
- Sesudah catat sukses: fire-and-forget
  `refreshBudgetWidgetSnapshot(orgId)` (pola `tx_input_sheet.dart:1031`,
  catchError fail-silent) agar widget saldo homescreen ikut mutakhir
  sebatas snapshot bisa. Tab Beranda dsb. dimuat ulang pemanggil
  (`saved` consumeAll / `_load` layar).
- Yang **tidak** berubah: kartu belum tertaut → `_ResultSheet`
  (belum ada dompet tujuan; auto-create wallet dari tap luar TIDAK
  dilakukan); saldo cocok → `nfc_matched`; saldo tak terbaca →
  sheet saldo `-`; dompet tertaut hilang → taut dibuang + sheet
  hasil ( Jalur existing `:143`).
- Manual tap tombol di layar NFC ikut jalur otomatis yang sama
  (konsisten: "saldo aktual otomatis tercatat" tidak hanya untuk
  jalur luar app).

## 6. Strings baru (ID+EN, parity test existing)

- `nfc_auto_record` — ID "Catat selisih otomatis" / EN "Auto-record difference"
- `nfc_auto_record_sub` — ID "Saldo kartu langsung jadi penyesuaian, tanpa konfirmasi" / EN "Card balance becomes an adjustment right away, no confirmation"
- `nfc_auto_recorded` — ID "Selisih {m} tercatat otomatis" / EN "Difference {m} auto-recorded"
  (pola `{m}` + `replaceFirst` seperti `nfc_diff` existing.)
Reuse: `wg_locked_queued`, `nfc_matched`, `nfc_diff`, `rb_record`,
`rb_skip`, `sp_only_treasurer`, `nfc_read_fail`.

## 7. Bersama

- **Tanpa migration, tanpa dep baru.** NFC lib existing tetap.
- Test TDD (lokal `dart --enable-asserts` untuk yang murni, lalu CI):
  - `test/nfc_scan_link_test.dart` (baru): parse exact match
    (scheme/host/query-asing/null), queue→take sekali, take kedua
    null, TTL basi dibuang (tulis raw prefs timestamp lama, pola
    `quick_link_test`), rusak → null.
  - Regresi: `nfc_emoney_test`, `widget_snapshot_test`,
    quick/share intake existing tetap hijau (perubahan urutan
    `consumeAll` adalah titik risiko utamanya).
- CI bukti native: assert Manifest memuat `.NfcTapActivity` +
  `TECH_DISCOVERED` + meta-data **dan** filter VIEW host `nfc-scan`
  di MainActivity, file java/xml ada, layout memuat `wg_btn_nfc`,
  ketiga provider memuat `nfc-scan` — gagal = merah eksplisit
  (pola step existing). Analyze 0 issue + flutter test.
- **Spike device (user, sesudah APK) — gerbang kejujuran:**
  1. Layar nyala di homescreen, tempel mandiri e-Money → app terbuka
     di menu NFC + scanning mulai sendiri, kartu ditahan sampai saldo tampil.
  2. Kartu tertaut & saldo beda → tanpa ketuk apa pun, Penyesuaian
     tercatat (cek riwayat dompet), sheet hasil berlabel otomatis.
  3. App terkunci PIN (hangat maupun baru bangun) → tempel → unlock →
     menu NFC terbuka + scan (dalam TTL 30 mnt; jalur hangat ditopang
     hook `_checkRelock` §1).
  4. Tombol widget "Cek NFC" → perilaku sama.
  5. Toggle OFF → sheet Catat/Lewati kembali.
  6. Kartu belum tertaut → sheet hasil lama (taut/jadikan dompet).
  7. Tempel kartu Mifare lain (akses/transit) → app mungkin terbuka
     lalu baca gagal. False-wake diterima di v1; laporkan bila mengganggu.
- Risiko jujur:
  - Dispatch TECH_DISCOVERED per-OEM/per-state-layar berbeda
    (MIUI, lockscreen, NFC dibatasi app pembayaran default). Spike
    di atas yang memvonis; jalur widget (§3) adalah cadangan yang
    tidak bergantung padanya.
  - Kartu di luar 3 tech-list (mis. tech tak terduga) tidak
    membangunkan app — tetap bisa via tombol widget / menu dalam app.
  - Android 17 (target SDK >37) mewajibkan permission
    `DISPATCH_NFC_MESSAGE` untuk activity penerima NFC. Target
    sekarang di bawah itu; dicatat sebagai watch-item tiap bump
    targetSdk, bukan scope sekarang.
  - Auto-record default ON mengubah makna tap di workspace bersama:
    anggota lain yang menempel kartu bisa mencatat Penyesuaian atas
    nama dirinya (`created_by` tercatat). Toggle adalah pintu keluar;
    mode Bendahara tetap memblokir di server (`SpaceException`).
- Rilis: fitur perilaku baru → bump `2.84.0+313`
  (`pubspec.yaml` + `AppInfo.version` identik) + entri
  `assets/changelog_id.md`. APK `*-arm64.apk` → `/sdcard/Download/`.
  Catat AGENTS.md + AUDIT.md lokal (ikut commit fitur, bukan docs-only).

## 8. File yang diubah/dibuat (daftar kunci)

- BARU `lib/services/nfc_scan_link.dart` (+ `test/nfc_scan_link_test.dart`)
- `lib/services/share_intake.dart` (stashCold/handleLink/consumeAll/_openNfc)
- `lib/services/nfc_emoney.dart` (pref auto-record + `recordNfcAdjustment`)
- `lib/screens/lainnya/nfc_cards_screen.dart` (autoScan, auto-record, toggle, catatan sheet)
- `lib/screens/shell/main_shell.dart` (satu titik: `_checkRelock` sesudah pop)
- `lib/utils/strings.dart` (3 kunci ID+EN)
- `.github/workflows/apk.yml` (tech-filter XML + NfcTapActivity + manifest activity + filter VIEW `nfc-scan` + tombol widget di template Fase 2)
- `pubspec.yaml`, `lib/utils/app_info.dart`, `assets/changelog_id.md`
- `AGENTS.md`, `AUDIT.md` (catatan lokal)
- TIDAK disentuh: `splash_screen.dart`, RLS/SQL,
  parser NFC (`nfc_emoney_logic.dart`), wallet/transaction service.

## 9. Urutan build (untuk plan)

1. `nfc_scan_link.dart` murni + test (TDD, lokal dulu).
2. `share_intake.dart` konsumsi (stash + handle + consumeAll + _openNfc).
3. `nfc_emoney.dart`: pref auto-record + ekstraksi `recordNfcAdjustment`.
4. `nfc_cards_screen.dart`: autoScan + auto-record + toggle + strings.
5. `apk.yml`: tech-filter + trampoline + tombol widget + asserts.
6. Bump version + changelog + AGENTS/AUDIT lokal.
7. Push → CI hijau → APK arm64 → spike device user (§7).
