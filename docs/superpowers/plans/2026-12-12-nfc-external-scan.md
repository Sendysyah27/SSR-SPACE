# NFC External Scan + Auto-Record Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tempel kartu e-money dari luar app (NFC HP nyala) → app terbuka ke menu E-Money NFC dengan scanning otomatis; saldo kartu tertaut yang beda dari buku langsung tercatat sebagai Penyesuaian (default ON, toggle bisa matikan); tombol widget homescreen "Cek NFC" sebagai jalur cadangan.

**Architecture:** Trampoline native `NfcTapActivity` (TECH_DISCOVERED) dan tombol widget sama-sama melempar deep-link `ssrspace://nfc-scan`; `ShareIntake` yang sudah ada (stash dingin di splash → consume di MainShell, gate PIN, `_busy` serial) menampung host baru itu dan membuka `NfcCardsScreen(autoScan:true)`; layar itu menjalankan flow baca existing, dan cabang selisih mencatat langsung via fungsi service baru bila toggle ON. Saldo hanya pernah dipercaya dari baca hardware (`nfcReadCard`), tidak pernah dari intent/link.

**Tech Stack:** Flutter/Dart (service murni + SharedPreferences), Java native inject CI (`apk.yml`), flutter_nfc_kit + prepaid_lib existing, Supabase via service existing.

**Spec:** `docs/superpowers/specs/2026-12-12-nfc-external-scan-design.md`

## Global Constraints

- Tanpa migration SQL, tanpa dep pub baru, `android/` tidak di-commit (native via inject CI `apk.yml`).
- Read-only kartu tetap: TIDAK ada code path top-up (`nfc_emoney.dart:1-2`).
- MethodChannel refresh widget TETAP DISABLED (pasca-FC 2.13.1, `today_widget.dart:75-82`); tak ada channel baru.
- Saldo tidak pernah dipercaya dari intent/link/extras apa pun; trampoline membuang semua extras.
- Bump version `2.84.0+313`: `pubspec.yaml` (`version: 2.83.1+312` → naik) dan `lib/utils/app_info.dart:3` (`AppInfo.version`) identik + entri `assets/changelog_id.md`.
- Strings baru ID+EN sekaligus (parity test existing), pola `{m}` existing (`nfc_diff`).
- Catch best-effort wajib komentar `// best-effort:` + `debugPrint` (aturan repo §7.10); error yang memengaruhi user tidak di-swallow.
- `flutter` tidak ada di Termux: analyze/test = CI (AGENTS §6). Tak ada klaim hijau sebelum CI run hijau dibaca outputnya.
- Keputusan terkunci: auto-record default **ON semua jalur**; false-wake Mifare lain **diterima v1**.

## Review Focus

1. **Intent TECH_DISCOVERED palsu dari app lain** → harapan: app membuka menu NFC lalu baca gagal (`nfc_read_fail`), TIDAK ada transaksi tercatat. Di-pin di Task 5 (assert source trampoline tak membaca Tag/balance) + Task 4 (auto-record hanya sesudah `read.ok` + kartu tertaut + `adj != null`).
2. **Pengiriman ganda** (intent + widget + resume berurutan untuk satu tempelan) → harapan: satu navigasi, satu scan, satu catatan selisih (pembukuan kedua = cocok → no-op). Di-pin di Task 1 (take-once), Task 2 (`_busy`), Task 4 (`scanning` + `_autoScanDone`).
3. **Tap hangat saat app terkunci PIN** → harapan: antrean tak macet; sesudah unlock menu NFC terbuka sendiri (bukan menunggu background→foreground berikutnya). Di-pin di Task 2 (hook `_checkRelock`) + spike device spec §7 butir 3.
4. **Auto-record gagal di tengah** (jaringan/server) → harapan: fallback sheet tawar existing, tak ada selisih yang hilang diam-diam; khusus `SpaceException` → snackbar `e.message`, tanpa sheet. Di-pin di Task 4 (cabang catch eksplisit).
5. **Antrean basi / jam mundur** → harapan: pending >30 menit atau umur negatif dibuang diam-diam, tidak ada scan kejutan keesokan hari. Di-pin di Task 1 (test TTL + negatif).

---

### Task 1: Deep-link murni `nfc-scan` + antrean pending

**Files:**
- Create: `lib/services/nfc_scan_link.dart`
- Test: `test/nfc_scan_link_test.dart`

**Interfaces:**
- Consumes: pola `lib/services/quick_link.dart` (format prefs + take-once), `SharedPreferences.setMockInitialValues` di test.
- Produces:
  - `const String nfcScanScheme = 'ssrspace'` dan `const String nfcScanHost = 'nfc-scan'`
  - `const String pendingNfcScanKey = 'pending_nfc_scan'`
  - `const Duration nfcScanTtl = Duration(minutes: 30)`
  - `bool isNfcScanLink(Uri? uri)` — true hanya bila `scheme == ssrspace && host == nfc-scan` (query apa pun diabaikan)
  - `Future<void> queuePendingNfcScan()` — tulis `{"at":<ms epoch>}`, satu slot timpa lama
  - `Future<bool> takePendingNfcScan()` — baca+hapus; true bila ada, umur `0..30mnt` inklusif; kosong/rusak/basi/negatif → false (kunci ikut dibuang)

- [ ] **Step 1: Write the failing test** — mirror `test/quick_link_test.dart`, kasus: parse exact (`ssrspace://nfc-scan` true; `ssrspace://nfc-scan?x=1` true; `https://nfc-scan` false; `ssrspace://quick-entry` false; `null` false); queue→take true lalu take kedua false; pending basi (31 mnt lalu, tulis raw `{"at":...}` ke `pendingNfcScanKey`) → false + kunci hilang; pending segar (29 mnt) → true; pending rusak (`'rusak{'`) → false + kunci hilang; umur negatif (5 mnt di masa depan) → false.

```dart
test('pending basi dibuang', () async {
  final prefs = await SharedPreferences.getInstance();
  final stale = DateTime.now()
      .subtract(const Duration(minutes: 31))
      .millisecondsSinceEpoch;
  await prefs.setString(pendingNfcScanKey, '{"at":$stale}');
  expect(await takePendingNfcScan(), isFalse);
  expect(prefs.getString(pendingNfcScanKey), isNull);
});
```

- [ ] **Step 2: Run test to verify it fails** — Run: `flutter test test/nfc_scan_link_test.dart` (di CI; Termux lokal tanpa flutter = batas sadar AGENTS §6). Expected: FAIL compile (`nfc_scan_link.dart` belum ada).
- [ ] **Step 3: Implement `lib/services/nfc_scan_link.dart`** — tanpa import Flutter selain `shared_preferences`; regex ambil angka `at` pola `quick_link.dart:53-62`, tapi umur `< 0` → stale (jangan tiru celah quick_link). Tak pernah throw ke pemanggil: pemanggil membungkus try/catch bila perlu — fungsi ini sendiri fail-soft mengembalikan false pada path baca.
- [ ] **Step 4: Run test to verify it passes** — Run: `flutter test test/nfc_scan_link_test.dart` (CI Task 6). Expected: PASS semua kasus Step 1.
- [ ] **Step 5: Commit**

```bash
git add lib/services/nfc_scan_link.dart test/nfc_scan_link_test.dart
git commit -m "feat: deep-link nfc-scan + antrean pending 30 mnt (murni)"
```

### Task 2: Wiring ShareIntake + hook unlock MainShell

**Files:**
- Modify: `lib/services/share_intake.dart:134-145` (stashCold), `:199-231` (handleLink), `:281-334` (consumeAll), tambah `_openNfc` di dekat `_openQuick:352`
- Modify: `lib/screens/shell/main_shell.dart:192-207` (`_checkRelock`)
- Test: regresi `test/quick_link_test.dart`, suite intake existing (CI Task 6); tak ada unit baru (UI/context-bound, pola Task quick/share existing)

**Interfaces:**
- Consumes (Task 1): `isNfcScanLink`, `queuePendingNfcScan`, `takePendingNfcScan`.
- Produces: perilaku — cold link `nfc-scan` terantre; hangat: langsung buka bila siap; `NfcCardsScreen(autoScan: true)` dibuka dari `_openNfc`.

- [ ] **Step 1: `stashCold()`** — sesudah cabang quick (`:138-143`), bila `isNfcScanLink(uri)` → `queuePendingNfcScan()` (try/catch kosong pola existing).
- [ ] **Step 2: `handleLink()` cabang nfc (sebelum parseQuickLink)** — bila `isNfcScanLink(uri)`: terkunci → antre + snackbar `wg_locked_queued` (reuse); `await _ready() && !_busy` → `await _openNfc(context)`; selain itu antre + snackbar sama. Return sesudah cabang ini.
- [ ] **Step 3: `consumeAll()` blok nfc antara quick dan share** — tiru blok quick (`:291-307`): `takePendingNfcScan()`; `!context.mounted` → return saved (pending sudah terambil: antre ulang via `queuePendingNfcScan()`); `!_busy` → `_openNfc`; opened → `saved=true`; kalah `_busy` → antre ulang. TIDAK mengubah gate `:285-286`, return `:306`, maupun blok share.
- [ ] **Step 4: `_openNfc(context)`** — `_busy=true` sinkron di awal (guard pola `_openQuick:353`), `Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NfcCardsScreen(autoScan: true)))`, return true sesudah pop; false hanya bila `!context.mounted` di awal atau push throw; `finally _busy=false`.
- [ ] **Step 5: `_checkRelock` sesudah pop (main_shell.dart:201-207)** — setelah `await Navigator...push(LockScreen)` dan `session.touch()`, tambah `unawaited(_checkDetailThenQuick());` (fix macet-ketika-terkunci Review Focus 3).
- [ ] **Step 6: Import** — `share_intake.dart` tambah import `nfc_scan_link.dart` + `nfc_cards_screen.dart` (cek tak ada siklus: layar NFC tak mengimpor share_intake — builder-check verified).
- [ ] **Step 7: Commit**

```bash
git add lib/services/share_intake.dart lib/screens/shell/main_shell.dart
git commit -m "feat: ShareIntake konsumsi nfc-scan + re-consume sesudah unlock"
```

### Task 3: Pref auto-record + ekstraksi `recordNfcAdjustment`

**Files:**
- Modify: `lib/services/nfc_emoney.dart` (helper prefs + fungsi baru, sesudah `addNfcCheck:167`)
- Modify: `lib/screens/lainnya/nfc_cards_screen.dart:617-642` (`_AdjustSheetState._record` → panggil fungsi service)

**Interfaces:**
- Consumes: `TransactionService().add`, `addNfcCheck`, `ymd()` (`notif_parse.dart`), `kCategoryOpeningBalance` tidak dipakai di sini — kategori persis `'Penyesuaian'`.
- Produces (Task 4 memakai):
  - `Future<bool> loadNfcAutoRecord()` — absent → **true**; nilai tersimpan boolean prefs.
  - `Future<void> saveNfcAutoRecord(bool v)`
  - `Future<void> recordNfcAdjustment({required String orgId, required String walletId, required ({String type, double amount}) offer, required int cardBalance, required String bank, required String last4, required String uid})` — `add(type: offer.type, amount: offer.amount, walletId, category: 'Penyesuaian', note: 'Penyesuaian NFC {bank} •• {last4}', date: ymd(now))` lalu `addNfcCheck(NfcCheck(uid, bank, cardBalance, nowIso))`; throw diteruskan ke pemanggil (pemanggil yang memutuskan fallback).

- [ ] **Step 1: Tambah helper + fungsi** persis signature di atas. Kunci prefs: `nfc_auto_record` (const privat `_kNfcAutoRecord` pola `_kNfcCards:119`).
- [ ] **Step 2: Refaktor `_AdjustSheet._record`** — ganti badan add+note dengan panggil `recordNfcAdjustment(...)` (argumen dari field widget existing); perilaku luar identik **ditambah** `addNfcCheck` (disengaja, spec §5).
- [ ] **Step 3: Commit**

```bash
git add lib/services/nfc_emoney.dart lib/screens/lainnya/nfc_cards_screen.dart
git commit -m "feat: pref auto-record NFC + recordNfcAdjustment bersama"
```

### Task 4: Layar NFC — autoScan, auto-record, toggle, strings

**Files:**
- Modify: `lib/screens/lainnya/nfc_cards_screen.dart` (constructor `:25`, `_load:46`, `_scanLinked:129`, `_ResultSheet/_BalanceHead:418-464`, `_ScanCard:299`)
- Modify: `lib/utils/strings.dart` (sesudah blok NFC taut dompet `:2240-2246`)

**Interfaces:**
- Consumes (Task 2): `NfcCardsScreen(autoScan: ...)`.
- Consumes (Task 3): `loadNfcAutoRecord`, `saveNfcAutoRecord`, `recordNfcAdjustment`; `refreshBudgetWidgetSnapshot` dari `today_widget.dart` (pola pemanggilan `tx_input_sheet.dart:1031`).
- Produces: `_ResultSheet({..., String? autoRecordedNote})` opsional, ditampilkan `_BalanceHead` di bawah bank bila ada.

- [ ] **Step 1: Strings** — tambah 3 kunci persis spec §6: `nfc_auto_record`, `nfc_auto_record_sub`, `nfc_auto_recorded` (ID+EN; `{m}` di yang terakhir).
- [ ] **Step 2: Constructor** — `const NfcCardsScreen({super.key, this.autoScan = false});` + field `final bool autoScan;`
- [ ] **Step 3: State** — `bool autoRecord = true; bool _autoScanDone = false;` `_load()` baca `loadNfcAutoRecord()`; sesudah setState load, bila `widget.autoScan && !_autoScanDone`: set `_autoScanDone = true` sinkron, lalu `WidgetsBinding.instance.addPostFrameCallback` → bila `mounted && nfcAv == NFCAvailability.available` panggil `_scan()`.
- [ ] **Step 4: Toggle UI** — widget `_AutoRecordTile({required bool value, required ValueChanged<bool> onChanged})` (SwitchListTile pola settings existing) dimuat di kartu pindai sesudah tombol Stop: title `nfc_auto_record`, subtitle `nfc_auto_record_sub`; onChanged → setState + `saveNfcAutoRecord(v)` (gagal simpan: `// best-effort:` + debugPrint, state UI tetap berubah).
- [ ] **Step 5: Cabang auto di `_scanLinked`** — sesudah `adj != null` (`:156`): bila `autoRecord`:
  - coba `await recordNfcAdjustment(orgId: orgId, walletId: wid, offer: adj, cardBalance: read.balance!, bank: read.bank, last4: _last4(read.number), uid: read.uid)`;
  - sukses → `unawaited(refreshBudgetWidgetSnapshot(orgId).catchError((_) {}))` (fail-silent pola existing, komentar best-effort bila ditambah catch lokal) lalu `_showResult(read, wid: wid, matched: false, autoRecordedNote: tr('nfc_auto_recorded').replaceFirst('{m}', amt(adj.amount)))`;
  - `on SpaceException catch (e)` → snackbar `Text(e.message)` + `_showResult(..., matched: false)` tanpa catatan;
  - `catch (_)` lain → fallback persis hari ini: tampilkan `_AdjustSheet`.
  Bila `!autoRecord` → `_AdjustSheet` seperti hari ini.
- [ ] **Step 5b: `_showResult`/`_ResultSheet`** — teruskan `autoRecordedNote` opsional ke `_BalanceHead`; tampilkan `Text(autoRecordedNote)` bila non-null sesudah baris bank (di samping catatan `matched` existing, keduanya tak pernah bersamaan).
- [ ] **Step 6: Commit**

```bash
git add lib/screens/lainnya/nfc_cards_screen.dart lib/utils/strings.dart
git commit -m "feat: NFC auto-scan saat dibuka dari luar + saldo auto-record"
```

### Task 5: Native CI — trampoline, tech-filter, filter VIEW, tombol widget

**Files:**
- Modify: `.github/workflows/apk.yml` — template `wg_layout` + `prov_tpl` + template/patch TodayWidgetProvider (step widget lama `:526+` & Fase 2 `:762+`), insert filter VIEW di blok manifest Fase 2 (`:1080-1089`), assert manifest/provider/layout (`:1106-1157`), step baru sesudah step Fase 2.

**Interfaces:**
- Consumes: deep-link `ssrspace://nfc-scan` (Task 1), package dotted pola `dotted` existing.
- Produces (identitas yang di-assert): activity `.NfcTapActivity`, `res/xml/nfc_tech_filter.xml`, meta-data `android.nfc.action.TECH_DISCOVERED`, tombol `wg_btn_nfc` requestCode 3 di ketiga provider.

- [ ] **Step 1: Tombol widget di template existing** — `wg_layout`: tambah baris kedua `<Button android:id="@+id/wg_btn_nfc" ... android:text="Cek NFC" />` (lebar match_parent). Di **setiap** tempat template me-wire `wg_btn_out` (grep `wg_btn_out` di apk.yml — `prov_tpl` + jalur TodayWidgetProvider), tambah blok tiruan requestCode **3**: `Intent(VIEW, Uri.parse("ssrspace://nfc-scan"))`, `setPackage`, `FLAG_UPDATE_CURRENT|FLAG_IMMUTABLE`, try/catch sendiri, `setOnClickPendingIntent(R.id.wg_btn_nfc, ...)`. Bila `minHeight` info widget membuat baris kedua terpotong, naikkan `minHeight` di `info_tpl` (builder call, sebutkan di commit).
- [ ] **Step 2: Filter VIEW MainActivity** — tiru blok `filt_qe` (`:1081-1087`) dengan guard terpisah `if 'android:host="nfc-scan"' not in s:` (BUKAN guard scheme — guard scheme existing melewatkan host kedua), data `scheme=ssrspace host=nfc-scan`, insert sebelum `</activity>` pertama.
- [ ] **Step 3: Step baru trampoline** (run python, pola step widget): resolve `dotted` sama; tulis `res/xml/nfc_tech_filter.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<resources xmlns:xliff="urn:oasis:names:tc:xliff:document:1.2">
    <tech-list><tech>android.nfc.tech.NfcF</tech></tech-list>
    <tech-list><tech>android.nfc.tech.IsoDep</tech></tech-list>
    <tech-list><tech>android.nfc.tech.MifareClassic</tech></tech-list>
</resources>
```

  Tulis `NfcTapActivity.java`:

```java
package __PKG__;
import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.nfc.NfcAdapter;
import android.os.Bundle;
public class NfcTapActivity extends Activity {
    private boolean fired = false;
    @Override protected void onResume() {
        super.onResume();
        if (fired) return;
        fired = true;
        try {
            Intent i = getIntent();
            if (i != null && NfcAdapter.ACTION_TECH_DISCOVERED.equals(i.getAction())) {
                Intent view = new Intent(Intent.ACTION_VIEW,
                        Uri.parse("ssrspace://nfc-scan"));
                view.setPackage(getPackageName());
                view.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                        | Intent.FLAG_ACTIVITY_CLEAR_TOP
                        | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                startActivity(view);
            }
        } catch (Throwable ignored) {
        }
        finish();
    }
}
```

  Insert manifest sebelum `</application>` (guard `'.NfcTapActivity' not in s`):
  `<activity android:name=".NfcTapActivity" android:exported="true" android:excludeFromRecents="true" android:noHistory="true" android:theme="@android:style/Theme.NoDisplay">` + intent-filter `TECH_DISCOVERED`+DEFAULT + meta-data `android:name="android.nfc.action.TECH_DISCOVERED" android:resource="@xml/nfc_tech_filter"`.
- [ ] **Step 4: Asserts** — needle manifest: `.NfcTapActivity`, `android.nfc.action.TECH_DISCOVERED`, `@xml/nfc_tech_filter`, `android:host="nfc-scan"`, `Theme.NoDisplay`; file: java+xml ada; tech-filter memuat 3 string tech di atas; source trampoline memuat `ssrspace://nfc-scan` dan **tidak** memuat `getParcelableExtra`/`EXTRA_TAG`/`getTag` (Review Focus 1); tiap provider source memuat `wg_btn_nfc` + `ssrspace://nfc-scan`; tiap layout memuat `wg_btn_nfc`; hitungan `<uses-permission` tak berubah (pola assert existing).
- [ ] **Step 5: Validate YAML lokal** — `python3 -c "import yaml,sys; yaml.safe_load(open('.github/workflows/apk.yml'))"` (bila pyyaml ada; bila tidak, minimal parse blok python via `python3 -m py_compile` pada ekstrak — catat metode di laporan task).
- [ ] **Step 6: Commit**

```bash
git add .github/workflows/apk.yml
git commit -m "feat: inject NfcTapActivity + tech-filter + tombol Cek NFC widget"
```

### Task 6: Rilis — bump, changelog, docs lokal, CI gate

**Files:**
- Modify: `pubspec.yaml` (`version: 2.83.1+312` → `2.84.0+313`), `lib/utils/app_info.dart:3` (`'2.84.0+313'`)
- Modify: `assets/changelog_id.md` (seksi baru paling atas `## Yang baru di 2.84.0` sesuai format file; sesuaikan "Versi terpasang" bila ada)
- Modify (lokal, gabung commit ini): `AGENTS.md`, `AUDIT.md` (§7)
- Sudah ada dari sesi desain: spec + plan ini (ikut commit)

- [ ] **Step 1: Bump + changelog** — dua string versi identik; changelog menyebut: tempel kartu dari luar app → masuk menu NFC + scanning otomatis, saldo langsung tercatat (toggle di menu NFC), tombol Cek NFC di widget. Mirror format seksi terakhir di file.
- [ ] **Step 2: Catatan lokal** AGENTS.md (satu bullet fitur) + AUDIT.md §7 (satu baris changelog) — JANGAN commit docs sendirian: commit ini sekaligus kode.
- [ ] **Step 3: Gate catch senyap** — `bash tool/check_silent_catch.sh` bila ada; catch baru di Task 2-4 wajib pola repo (`// best-effort:` + debugPrint) kecuali yang memang pola `catch (_) {}` existing di share_intake.
- [ ] **Step 4: Commit + push + pantau CI**

```bash
git add -A
git commit -m "release: 2.84.0+313 NFC tap dari luar app + auto-record"
git push origin main
gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status
```

  Expected: analyze 0 issue, semua test hijau (termasuk `nfc_scan_link_test` baru + regresi quick/share/nfc), build APK lolos dengan assert native Task 5.
- [ ] **Step 5: Bila hijau** — unduh APK berpola ke Download (tanpa `-p` dilarang): `gh release download ci-apk -p "SSR-SPACE-2.84.0-313-arm64.apk" -D /sdcard/Download/SSR-SPACE/ --clobber`; verifikasi byte-size via `ls -l` (utuh, bukan korup-resume; ulangi unduh bila kurang).
- [ ] **Step 6: Serahkan spike device ke user** — checklist spec §7 butir 1-7 (terutama: Mandiri wake dari homescreen, auto-record tercatat, terkunci→unlock, widget, toggle OFF, kartu belum tertaut, false-wake). Klaim fitur selesai hanya sesudah spike 1-4 lolos di device; kegagalan dispatch OEM = jalur widget tetap jalan (laporkan apa adanya, jangan klaim tempel-langsung jalan).

---
