# AUDIT — Parser Notifikasi SSR-SPACE Tidak Responsif

| | |
|---|---|
| Repo | `~/workspace/ssr-space-audit` (clone lokal, remote `Sendysyah27/SSR-SPACE`) |
| Versi | `2.83.0+298` (`pubspec.yaml`), HEAD `2417d2a` |
| Tanggal audit | 1 Des 2026, ~21:30 WIB |
| Gejala (laporan Sendy, 1 Des 2026 21:17 WIB) | Notifikasi bank/dompet yang sudah ada di panel notifikasi **baru terbaca/masuk setelah user membuka layar Pengaturan "Pelacakan otomatis"**. Screenshot: `workspace/user/files/Screenshot_2026-12-01-21-17-29-156_com.ssr.space.ssr_space_2_dsv3.jpg` — di layar itu status terlihat: Pelacakan otomatis **Menyala**, Pemantauan latar **Aktif**, Izin baca notifikasi **Aktif**, Service listener **Terhubung**, toggle myBCA / BCA / Livin Mandiri **ON**. |
| Metode | Baca kode sebenarnya di HEAD ini (bukan dari memori). File yang dibaca: `lib/services/notif_track_service.dart` (560 baris), `lib/services/foreground_track.dart` (129), `lib/services/notif_parse.dart` (218), `lib/services/transfer_detect.dart` (86), `lib/screens/lainnya/notif_settings_screen.dart` (816), `lib/screens/shell/main_shell.dart`, `lib/main.dart`, `lib/widgets/bank_track_row.dart`, `lib/services/transaction_service.dart`, `lib/utils/diag_log.dart`, `.github/workflows/apk.yml` (injeksi Manifest + patch plugin), `supabase/migration_squashed.sql` (indeks dedup). |
| Batasan audit | **Tidak ada perubahan kode** (sesuai tugas). Folder `android/` **tidak ada di clone ini** — di-generate CI (`apk.yml`), jadi sisi native diverifikasi dari langkah injeksi Manifest + patch plugin di CI, bukan dari `AndroidManifest.xml` langsung. Source plugin `notification_listener_service: 1.0.0` tidak ada di pub-cache VM ini, jadi perilaku internal plugin (EventChannel, `getActiveNotifications`) dinilai dari pemakaian di Dart + patch CI saja. **Tidak ada tes di HP** (bridge POCO mati; audit ini statis + penalaran alur). |
| Status | Laporan + rencana perbaikan saja. Belum ada satu baris kode pun yang diubah. |

---

## Ringkasan eksekutif

Gejala yang dilaporkan **terbukti benar dari kode, dan bukan salah persepsi**. Ada dua mekanisme yang bekerja bersama sehingga tampak persis seperti yang Sendy lihat:

1. **Jalur live (notifikasi baru) hanya hidup selama proses Dart aplikasi hidup.** Satu-satunya langganan stream notifikasi ada di `MainShell.initState` dan `MainShell.didChangeAppLifecycleState(resumed)`. Kalau proses aplikasi mati (di-swipe, dibunuh OEM/Doze, reboot, atau crash), tidak ada komponen apa pun — foreground service, receiver boot, maupun worker berkala — yang menangkap notifikasi atau menghidupkan kembali langganan itu. Notifikasi yang datang selama proses mati **hilang dari jalur live**.
2. **Satu-satunya pemindai ulang notifikasi yang sudah ada di shade (`refreshActive()` → `getActiveNotifications`) hanya dipanggil dari layar "Pelacakan otomatis".** Layar itu memanggilnya otomatis di `initState` (`_load()` → `unawaited(_scan())`). Jadi membuka layar itulah yang "membangunkan" semua notifikasi tertunda — persis gejala yang dilaporkan.

Bonus yang memperparah kesan "tidak responsif": status **Menyala / Aktif / Terhubung** di layar itu adalah status **sesudah** layar tersebut sendiri menjalankan perbaikan (cek koneksi + rebind + pindai ulang) — bukan bukti bahwa pelacakan hidup terus di latar belakang sebelum layar dibuka. Ada efek pengamat (*observer effect*): membuka layar memperbaiki keadaan, lalu menampilkan keadaan yang sudah diperbaiki.

**Bukan** akar masalah (sudah diperiksa dan disingkirkan): parser nominal/klasifikasi (`notif_parse.dart`), allowlist package myBCA/BCA/Livin (prefix benar), patch BigText CI, dan dedup hash (justru sudah benar dan melindungi dari duplikat saat rescan).

---

## 1. Root cause, peringkat 1–3

### RC-1 (P0) — Rescan notifikasi shade HANYA terjadi saat layar settings dibuka

**Bukti:**

- Satu-satunya pemanggil `refreshActive()` di seluruh `lib/` dan `test/` adalah layar settings:

```dart
// lib/screens/lainnya/notif_settings_screen.dart:85-88
Future<void> _scan() async {
  if (scanning) return;
  setState(() => scanning = true);
  final msg = await NotifTrack.refreshActive();
```

- Dan `_scan()` dipanggil otomatis setiap kali layar dibuka, dari `_load()` yang dipanggil `initState`:

```dart
// lib/screens/lainnya/notif_settings_screen.dart:40-48, 82
@override
void initState() {
  super.initState();
  _load();
}
// ... di akhir _load():
    unawaited(_scan());
```

- `refreshActive()` sendiri adalah satu-satunya jalur yang membaca notifikasi yang **sudah ada** di shade, lewat MethodChannel mentah plugin (`getActiveNotifications`) lalu memutar tiap item lewat `_onEvent` yang sama dengan jalur live:

```dart
// lib/services/notif_track_service.dart:197-232 (ringkas)
static Future<String> refreshActive() async {
  if (!await permissionGranted()) return tr('svc_noperm');
  if (!await isServiceConnected()) {
    await reconnectService();
    for (var i = 0; i < 3; i++) {
      await Future.delayed(const Duration(milliseconds: 700));
      if (await isServiceConnected()) break;
    }
    if (!await isServiceConnected()) return scanErrorStatus('ServiceUnavailable');
  }
  final dynamic raw = await nlsChannel.invokeMethod('getActiveNotifications');
  // ...
  for (final item in raw) {
    if (item is! Map) continue;
    seen++;
    await _onEvent(_eventFromActiveMap(item));
  }
```

**Dampak langsung pada gejala:** notifikasi bank yang masuk saat aplikasi tidak aktif menumpuk di shade tanpa ada yang memproses. Begitu Sendy membuka "Pelacakan otomatis", `_scan()` jalan → `getActiveNotifications` → `_onEvent` per item → transaksi tercatat + muncul di daftar "Terakhir terlihat". Dari sudut Sendy, "notif baru masuk setelah buka pengaturan" — dan memang begitu adanya di kode.

**Batas tambahan dari jalur ini:** `refreshActive()` hanya melihat notifikasi yang **masih ada di shade**. Notifikasi yang sudah di-swipe/dismiss oleh user, atau dihapus otomatis oleh aplikasi bank, **tidak akan pernah** terbaca lewat jalur ini — hilang permanen. Tidak ada antrean persisten di sisi native yang menyimpan event mentah.

### RC-2 (P0) — Jalur live mati bersama proses; tidak ada yang menghidupkannya kembali

**Bukti — langganan stream hanya ada di 2 titik, keduanya butuh UI `MainShell` hidup:**

```dart
// lib/screens/shell/main_shell.dart:57-58 (initState)
NotifTrack.ensureListening(force: true);
unawaited(ForegroundTrack.syncFromPrefs());

// lib/screens/shell/main_shell.dart:140-141 (didChangeAppLifecycleState → resumed)
NotifTrack.ensureListening(force: true);
unawaited(ForegroundTrack.syncFromPrefs());
```

`main.dart` **tidak** memanggil `ensureListening` sama sekali — hanya `ForegroundTrack.initOnce()` (baris 74), yang sekadar mengonfigurasi plugin foreground, bukan memulai service maupun langganan:

```dart
// lib/main.dart:74-75
ForegroundTrack.initOnce();
PinLinkVerify.initOnce();
```

**Bukti — stream yang putus tidak pernah disambung ulang sendiri.** `ensureListening()` memang membatalkan langganan lama lalu berlangganan baru, tapi callback `onError`/`onDone`-nya hanya menurunkan flag — tidak ada retry, timer, atau watchdog:

```dart
// lib/services/notif_track_service.dart:153-178 (ringkas)
static Future<void> ensureListening({bool force = false}) async {
  if (!Platform.isAndroid) return;
  if (_started && !force) return;
  // ...
  _sub = NotificationListenerService.notificationsStream.listen(
    _onEvent,
    onError: (Object err) {
      debugPrint('track stream error: $err');
      _started = false;          // <-- hanya flag; tidak ada yang resubscribe
    },
    onDone: () {
      _started = false;          // <-- sama
    },
  );
  _started = true;
```

Satu-satunya pemulihan koneksi native (`_ensureNativeConnected()` → `reconnectService()`) hanya dipanggil dari dalam `ensureListening()` — jadi juga hanya jalan saat `MainShell` init/resume atau saat `requestPermission()`:

```dart
// lib/services/notif_track_service.dart:183-193
static Future<void> _ensureNativeConnected() async {
  try {
    if (!await permissionGranted()) return;
    if (await isServiceConnected()) return;
    await reconnectService();
  } catch (err) { debugPrint('ensure native: $err'); }
}
```

**Bukti — foreground service yang seharusnya "menjaga proses hidup" itu pasif dan tidak auto-start:**

```dart
// lib/services/foreground_track.dart:28-44
class _PassiveTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    DiagLog.write('DIAG fg onStart');   // cuma log
  }
  @override
  void onRepeatEvent(DateTime timestamp) {
    DiagLog.write('DIAG fg onRepeat');  // cuma log — TIDAK cek listener,
                                         // TIDAK rescan, TIDAK rebind
  }
  // ...
}
```

```dart
// lib/services/foreground_track.dart:66-71
foregroundTaskOptions: ForegroundTaskOptions(
  eventAction: ForegroundTaskEventAction.nothing(),
  autoRunOnBoot: false,          // <-- setelah reboot, service TIDAK nyala sendiri
  autoRunOnMyPackageReplaced: true,
  allowWakeLock: true,
),
```

Dan `ForegroundTrack.start()` hanya dipanggil lewat `syncFromPrefs()`, yang hanya dipanggil dari `MainShell` (init/resume), layar settings (`_setMaster`, baris 102), dan wizard (baris 92). **Tidak ada** `BOOT_COMPLETED` receiver untuk tracking (satu-satunya receiver boot di Manifest yang di-inject CI adalah `ScheduledNotificationBootReceiver` milik `flutter_local_notifications`, untuk pengingat harian — `apk.yml:321-332`), **tidak ada** WorkManager/`AlarmManager`/job berkala untuk tracking (grep `WorkManager|PeriodicWork|AlarmManager` di `lib/` + `apk.yml` = nihil, kecuali receiver pengingat di atas).

**Rantai kegagalan lengkapnya:** HP reboot / app di-swipe / OEM kill → proses Dart mati → stream `notificationsStream` mati (EventChannel tidak punya konsumen) → `NotificationListenerService` native mungkin masih ter-bound di sistem, tapi event-nya tidak ada yang menerima → foreground service juga mati dan `autoRunOnBoot: false` membuatnya tidak bangkit → tidak ada yang memanggil `ensureListening` sampai user membuka aplikasi lagi (itu pun hanya memulihkan notifikasi **baru**; yang lama tetap menunggu `_scan()` di layar settings — kembali ke RC-1). Komentar di `foreground_track.dart:27` sendiri mengakui desain ini: *"Service hanya menjaga proses hidup; event notif tetap di stream plugin."* — artinya kalau prosesnya sudah mati, tidak ada jaring pengaman sama sekali.

**Catatan kejujuran status di layar:** `_load()` (settings, baris 48-83) mengecek `isServiceConnected()` dan `_scan()` menjalankan `reconnectService()` **sebelum** status ditampilkan. Jadi "Service listener: Terhubung" di screenshot adalah hasil perbaikan yang dilakukan layar itu sendiri saat dibuka — bukan bukti service itu terhubung 5 menit sebelumnya saat notifikasi bank masuk. Status "Pemantauan latar: Aktif" pun sama: `ForegroundTrack.isRunning` dibaca setelah `MainShell` resume menjalankan `syncFromPrefs()` (yang men-start service bila gate lolos). **Status-status ini tidak boleh dibaca sebagai "semua baik-baik saja di latar belakang".**

### RC-3 (P1) — Event yang gagal karena dompet belum dipetakan hanya tersimpan di RAM, lalu hilang

**Bukti — gate dompet di `_onEvent` menolak insert, hanya `_remember()`:**

```dart
// lib/services/notif_track_service.dart:446-455
final walletId = await resolveWalletId(orgId, n.appLabel!, prefs);
if (walletId == null) {
  // Guard tanpa-dompet: jangan insert ...
  n.status = tr('st_need_wallet');
  _remember(n);
  return;
}
```

`_remember()` hanya menulis ke `static final List<CapturedNotif> recent` (baris 106, maks 20 item, RAM saja — tidak ada persistensi ke SharedPreferences/SQLite). Begitu proses mati, seluruh jejak event yang berstatus `st_need_wallet` / `st_unread` / `st_nologin` / `st_noorg` **lenyap**, termasuk kemungkinan Simpan manual-nya (`forceSave` butuh objek `CapturedNotif` dari `recent`).

**Kaitan dengan screenshot:** di layar settings, myBCA dan Livin Mandiri tertulis **"Dompet: belum cocok"**, sementara BCA tertulis "Dompet: Blue Bca". Artinya:

- Event **BCA** yang masuk lewat jalur live (saat proses hidup) seharusnya tercatat — bila tidak tercatat juga, penyebabnya RC-1/RC-2 (stream mati), bukan dompet.
- Event **myBCA dan Livin Mandiri** yang masuk lewat jalur live **sengaja ditahan** gate dompet di atas, hanya tampil di "Terakhir terlihat" selama proses hidup, dan hilang bila proses mati sebelum user memetakan dompet + menekan Simpan.

**Cacat tampilan yang memperkeruh (bukan root cause, tapi menyesatkan):** label "belum cocok" di layar dihitung `_autoMatchLabel()` (settings baris ~130-145) yang **hanya** mencocokkan nama dompet persis/mengandung label (`n == target || n.contains(target)`), **tanpa** memakai tabel alias yang dipakai `resolveWalletId()` di jalur live:

```dart
// lib/services/notif_track_service.dart:306-330 (resolveWalletId — jalur live)
final aliases = <String, List<String>>{
  'mybca': ['bca'],
  'livin mandiri': ['mandiri'],
  // ...
};
```

Dompet bernama "Blue Bca" mengandung `bca`, jadi `resolveWalletId('myBCA')` **akan** menemukannya lewat alias — tapi layar tetap menampilkan "Dompet: belum cocok" untuk myBCA karena `_autoMatchLabel` tidak kenal alias. Jadi: (a) tampilan "belum cocok" tidak sama dengan perilaku pencatatan sebenarnya untuk myBCA; (b) untuk Livin Mandiri, bila memang tidak ada dompet bernama mengandung "mandiri", gate dompet benar-benar menahan event-nya. Kedua hal ini harus dibedakan saat tes di HP — jangan jadikan label layar sebagai kebenaran.

---

## 2. Alur seharusnya vs alur yang terjadi sekarang

### Alur seharusnya (desain yang dijanjikan UI: "Transaksi tetap tercatat walau app ditutup")

```
Notifikasi bank masuk (kapan saja, app hidup/mati)
  → NotificationListenerService (native, ter-bound ke sistem)
  → event diteruskan ke Dart (stream) ATAU diantrekan persisten bila Dart mati
  → _onEvent: allowlist → master → toggle app → sesi → org → parse → dompet → insert
  → transaksi tercatat + notif "tersimpan" (AutoSavedNotify)
  → bila dompet belum dipetakan: event disimpan di antrean persisten,
    user memetakan dompet kapan saja → antrean diproses, tanpa buka layar khusus
  → bila proses mati / reboot: service bangkit sendiri (boot receiver /
    autoRunOnBoot) + watchdog berkala memastikan listener tetap ter-bound
```

### Alur yang terjadi sekarang (dari kode HEAD 2417d2a)

```
Notifikasi bank masuk
  ├─ App/proses HIDUP + MainShell pernah init/resume
  │    → stream notificationsStream → _onEvent
  │       ├─ dompet terpetakan + parse OK → insert ✓ (satu-satunya jalur yang jalan)
  │       ├─ dompet belum cocok → status st_need_wallet, RAM recent saja ✗ (RC-3)
  │       ├─ parse gagal / in+out ambigu → st_unread, RAM saja
  │       └─ kuota habis / rate limit → st_*, RAM saja
  ├─ App/proses MATI (swipe / OEM kill / reboot / crash)
  │    → stream mati, TIDAK ADA konsumen event
  │    → foreground service mati, autoRunOnBoot=false, TIDAK ADA yang membangkitkan
  │    → event hilang dari jalur live ✗ (RC-2)
  │    → HANYA selamat bila notifikasi masih nangkring di shade DAN user membuka
  │      layar "Pelacakan otomatis" → _load → _scan → refreshActive
  │      → getActiveNotifications → _onEvent per item ✓ (RC-1)
  │    → bila notifikasi sudah di-swipe dari shade → hilang permanen ✗
  └─ Stream error / onDone saat app hidup
       → _started=false, TIDAK ADA resubscribe sampai MainShell resume berikutnya ✗ (RC-2)
```

### Tabel perbandingan

| Situasi | Seharusnya | Sekarang (kode) |
|---|---|---|
| Notif masuk saat app foreground | Tercatat | Tercatat ✓ |
| Notif masuk saat app background, proses hidup (FGS jalan) | Tercatat | Tercatat ✓ (selama FGS + stream belum mati) |
| Notif masuk saat proses mati, notif masih di shade | Tercatat otomatis saat proses bangkit | **Tidak** — baru tercatat saat buka layar settings (`_scan`) |
| Notif masuk saat proses mati, notif sudah di-swipe | Tercatat (dari antrean native/persisten) | **Hilang permanen** — tidak ada antrean |
| Reboot HP | Service + listener bangkit sendiri | **Tidak** — `autoRunOnBoot: false`, tanpa receiver boot tracking |
| Listener service di-unbind sistem/OEM saat app background | Rebind otomatis berkala | **Tidak** — rebind hanya dari `ensureListening` (butuh MainShell) atau `_scan` (butuh layar settings) |
| Stream error/onDone | Resubscribe otomatis | **Tidak** — hanya flag `_started = false` |
| Dompet belum dipetakan saat notif masuk | Event diantre persisten, bisa disimpan setelah mapping | **Tidak** — RAM `recent` saja, hilang saat proses mati |
| Status "Terhubung/Aktif" di layar | Cerminan kondisi latar belakang | Cerminan kondisi **sesudah** layar memperbaiki sendiri saat dibuka |

---

## 3. Rencana perbaikan konkret per file

Urutan: P0 dulu (memperbaiki gejala yang dilaporkan), lalu P1, lalu P2. **Tidak ada** item "perbaiki parser" generik — tiap item menyebut fungsi yang diubah dan perilaku barunya. Estimasi risiko per item ada di §4.

### P0-1 — Pindahkan rescan shade ke `MainShell` (resume + init), bukan hanya layar settings

- **File:** `lib/screens/shell/main_shell.dart`
- **Fungsi:** `_MainShellState.initState()` (baris ~57) dan `didChangeAppLifecycleState()` (baris ~140).
- **Perubahan:** setelah `NotifTrack.ensureListening(force: true)` + `ForegroundTrack.syncFromPrefs()`, panggil `unawaited(NotifTrack.refreshActive())` dengan throttle (mis. simpan `DateTime` terakhir rescan di `static`/prefs; lewati bila < 60 detik sejak rescan terakhir, supaya resume beruntun tidak memindai shade berkali-kali). Tampilkan hasilnya diam-diam (tanpa dialog; cukup `DiagLog`/status internal) — jangan spam snackbar tiap resume.
- **Efek:** notifikasi yang menumpuk di shade selama proses mati langsung diproses begitu user membuka aplikasi (bukan menunggu buka layar settings). Layar settings tetap memanggil `_scan()` seperti sekarang (tidak diubah) sebagai pemindai manual.
- **Tes terkait:** §5 langkah 4–5.

### P0-2 — Watchdog koneksi listener: resubscribe + rebind berkala, bukan hanya saat resume

- **File:** `lib/services/notif_track_service.dart`
- **Fungsi baru:** `static Future<void> watchdogTick()` + `static Timer? _watchdog`; dipanggil dari `ensureListening()` saat pertama start.
- **Perubahan:**
  1. `Timer.periodic(Duration(minutes: 2), ...)` — hanya saat `track_master` ON dan sesi aktif — yang mengecek `isServiceConnected()`; bila `false` → `reconnectService()` lalu `ensureListening(force: true)`; bila `true` tapi `_started == false` → `ensureListening(force: true)`.
  2. `onError`/`onDone` di `ensureListening()` (baris 164-170): selain `_started = false`, jadwalkan `Future.delayed(Duration(seconds: 5), () => ensureListening(force: true))` dengan guard anti-loop (maks 3 percobaan beruntun, lalu serahkan ke watchdog berkala). Saat ini `onError` hanya `debugPrint` — kegagalan stream tidak terlihat user dan tidak pulih sendiri.
  3. Laporkan kegagalan resubscribe berulang lewat `ErrorReporter.capture(..., context: 'notif_watchdog')` (sudah ada pola di `_onEvent`), bukan `debugPrint` saja — supaya terlihat di tabel `client_errors`.
- **Catatan desain:** watchdog ini hanya hidup selama proses Dart hidup. Ia menambal "stream putus saat app hidup" dan "listener di-unbind diam-diam", tapi **tidak** menggantikan P0-3 (proses mati total). Jangan klaim watchdog menyelesaikan reboot/kill.
- **Efek:** menghilangkan jeda "stream mati diam-diam sampai app di-resume" — penyebab kedua gejala "tidak responsif".

### P0-3 — Bangkitkan pelacakan setelah reboot / proses mati (pilih satu, lalu uji di HP)

Ada dua lapis; kerjakan lapis (a) dulu karena murni Dart, lalu (b) karena butuh verifikasi native.

- **(a) File:** `lib/services/foreground_track.dart` — ubah `ForegroundTaskOptions(autoRunOnBoot: false → true)` (baris 69).
  - **Syarat:** pastikan `RECEIVE_BOOT_COMPLETED` sudah di Manifest (sudah di-inject CI, `apk.yml:312-319`) dan receiver foreground task terdaftar oleh plugin. Uji di HP: reboot → cek notifikasi persisten "SSR SPACE aktif" muncul tanpa membuka app.
  - **Batas sadar:** `autoRunOnBoot` hanya menghidupkan foreground service + `foregroundStartCallback` di isolate background. Callback itu saat ini pasif (hanya log). Tanpa P0-3(b), service yang bangkit **belum** berlangganan stream notifikasi — jadi (a) saja tidak cukup; ia hanya menjaga proses tetap ada supaya (b) bisa bekerja.
- **(b) File:** `lib/services/foreground_track.dart` (`_PassiveTaskHandler.onRepeatEvent`, baris 35-37) + `lib/services/notif_track_service.dart`.
  - **Perubahan:** `onRepeatEvent` tidak lagi sekadar log. Karena handler berjalan di isolate background (tidak bisa menyentuh `static` stream isolate utama), pakai jalur yang sudah ada: `FlutterForegroundTask.initCommunicationPort()` (sudah dipanggil di `initOnce()`) + `sendPort` ke isolate utama → isolate utama menjalankan `ensureListening(force: true)` + `refreshActive()` (throttle seperti P0-1). Bila port belum siap / tidak ada pendengar, fallback: `onRepeatEvent` memanggil MethodChannel `isServiceConnected`/`forceRequestRebind` langsung dari isolate background (perlu spike: MethodChannel di background isolate butuh registrasi plugin yang sama — uji di HP sebelum klaim jalan).
  - **Alternatif bila (b) terbukti tidak bisa di isolate background:** antrean native — perpanjang patch plugin di CI (`apk.yml:36-77`, patch `NotificationListener.java`) supaya `NotificationListener` native menyimpan event mentah (package/title/content/postTime) ke SharedPreferences/file lokal saat Dart tidak tersambung, lalu `refreshActive()` (atau fungsi `flushNativeQueue()` baru di `notif_track_service.dart`) menguras antrean itu saat Dart hidup lagi. Ini perubahan paling kokoh (menyelamatkan notifikasi yang sudah di-swipe dari shade), tapi butuh ubah Java + patch CI + tes device — jadikan P1 bila (b) jalan.
- **Efek:** menutup lubang "proses mati → semua notifikasi hilang sampai user buka app".

### P1-1 — Samakan logika "dompet cocok" antara layar dan jalur live

- **File:** `lib/screens/lainnya/notif_settings_screen.dart` (`_autoMatchLabel`, ~baris 130-145) dan `lib/services/notif_track_service.dart` (`resolveWalletId`, baris ~290-340).
- **Perubahan:** pindahkan tabel alias (`'mybca': ['bca']`, `'livin mandiri': ['mandiri']`, dst.) ke satu tempat (mis. konstanta di `notif_parse.dart` atau helper `matchWalletName(label, wallets)` baru di `notif_track_service.dart`), lalu pakai dari **kedua** tempat: `resolveWalletId()` (jalur live) dan `_autoMatchLabel()` (tampilan). Tampilan "Dompet: belum cocok" harus berarti "jalur live juga tidak akan menemukan dompet" — saat ini tidak begitu untuk myBCA vs dompet "Blue Bca".
- **Efek:** menghilangkan kebingungan "kok tertulis belum cocok tapi kadang tercatat / kadang tidak", dan membuat gate dompet bisa dites dari tampilan layar.

### P1-2 — Antrean persisten untuk event yang ditahan (ganti `recent` RAM-only)

- **File:** `lib/services/notif_track_service.dart` (`_remember()`, `_onEvent()`, `forceSave()`).
- **Perubahan:**
  1. Tambah penyimpanan persisten ringan untuk event tertahan (SharedPreferences JSON, cap 20 item — sama seperti cap `recent` sekarang): simpan `package/title/content/at/appLabel/amount/type/status` tiap kali `_onEvent` menghasilkan status `st_need_wallet`, `st_unread`, `st_nologin`, `st_noorg`, `st_pending_settle`, atau gagal kuota/rate-limit.
  2. `_remember()` tetap isi `recent` (RAM, untuk UI cepat) **plus** tulis antrean persisten untuk status di atas; hapus dari antrean saat `forceSave()` berhasil atau saat `_onEvent` berhasil insert (cocokkan via `notifHash`).
  3. `MainShell.initState`/resume (P0-1) dan layar settings `_load()` memuat antrean persisten ke `recent` bila `recent` kosong — supaya daftar "Terakhir terlihat" + tombol Simpan manual tetap ada walau proses sempat mati.
- **Efek:** event myBCA/Livin yang tertahan gate dompet tidak lagi hilang saat proses mati; user bisa memetakan dompet lalu menekan Simpan — tanpa harus menunggu notifikasi yang sama masuk lagi.
- **Risiko duplikat:** terkendali — `forceSave()` dan `_onEvent` sama-sama mengirim `sourceHash` yang sama; server menolak duplikat via indeks unik `unique_tx_hash ON transactions(org_id, source_hash)` (`migration_squashed.sql:115-116`) → status `st_dup` (kode 23505, `saveErrorStatus`). Jangan "memperbaiki" dengan mematikan dedup.

### P1-3 — Rescan harus idempotent + jujur soal rate limit (jangan asal panggil di tiap resume)

- **File:** `lib/services/notif_track_service.dart` (`refreshActive()`, baris 197-260).
- **Perubahan:**
  1. Throttle di dalam `refreshActive()` sendiri (bukan hanya di pemanggil): simpan `static DateTime? _lastScan`; lewati bila < 60 detik, kembalikan status "baru dipindai".
  2. Bila satu rescan memproses banyak item dan server menolak sebagian dengan `RATE_LIMITED` (trigger `migration_11`: maks 10 auto-insert / 60 detik / org), `refreshActive()` harus mengembalikan status yang menyebut jumlah berhasil vs ditahan — jangan laporkan "ditemukan N" seolah N tercatat. Sisa item yang ditahan tetap bisa masuk lewat rescan berikutnya (hash belum tersimpan → akan dicoba lagi), **bukan** hilang.
  3. Bedakan status "shade kosong" vs "service mati" — sebagian sudah ada (`svc_scan_active_none` vs `svc_scan_unavail`); pastikan `_scan()` di settings menampilkan keduanya berbeda (cek `strings.dart` untuk kunci `svc_*`).
- **Efek:** P0-1 (rescan tiap resume) tidak berubah jadi sumber duplikat/rate-limit/spam.

### P2-1 — Diagnostik yang bisa dibaca di build rilis

- **File:** `lib/utils/diag_log.dart` (baris 3, 14) dan `lib/services/notif_track_service.dart` (`onError`/`onDone`, `refreshActive` catch).
- **Fakta:** `DiagLog.write()` **mati total di build rilis** (`if (kReleaseMode) return;`), dan `onError` stream hanya `debugPrint`. Artinya di APK yang dipakai Sendy, tidak ada jejak lokal sama sekali tentang kapan stream putus / rebind gagal / rescan jalan.
- **Perubahan:** jangan hidupkan `DiagLog` file di rilis (alasan privasi di komentar baris 3 sudah benar). Sebagai gantinya, kirim event ringkas **tanpa isi notifikasi** lewat `ErrorReporter.capture()` yang sudah ada: (a) stream `onError`/`onDone`, (b) `reconnectService()` gagal 3x, (c) `refreshActive()` mengembalikan `ServiceUnavailable`. Sertakan `app_version` saja (sudah otomatis di `ErrorReporter`).
- **Efek:** audit berikutnya tidak lagi menebak dari screenshot — ada data di `client_errors` tentang seberapa sering listener mati di HP user.

### P2-2 — Tes regresi untuk jalur ini (CI)

- **File:** `test/notif_track_test.dart` (sudah ada — periksa isinya dulu) + tambah `test/notif_rescan_test.dart` bila belum ada.
- **Kasus yang wajib ada (logika murni, tanpa perangkat):**
  1. `refreshActive` memanggil `_onEvent` untuk tiap item `getActiveNotifications` (mock MethodChannel `x-slayer/notifications_channel`).
  2. `_eventFromActiveMap` tahan terhadap field hilang (`postTime` 0 → fallback; `haveExtraPicture` tidak diisi native — sudah ditangani, jangan regresi).
  3. Event dengan dompet null → status `st_need_wallet` + masuk antrean persisten (P1-2), bukan hilang.
  4. `classifyNotif` untuk teks myBCA/BCA/Livin asli (tambah teks asli dari screenshot/notifikasi nyata bila ada) — cegah regresi "unreadable" seperti kasus SeaBank dulu.
  5. `pickAutoMerge` tidak menggabungkan kaki yang sama dua kali bila rescan memutar ulang notifikasi yang sama (dedup hash per hari, `notif_parse.dart`).
- **Catatan:** `flutter` tidak ada di VM ini — tes dijalankan di CI seperti biasa (`apk.yml`).

---

## 4. Risiko / regresi yang harus dijaga

| Risiko | Penjelasan | Penjaga |
|---|---|---|
| **Duplikasi transaksi saat rescan** | P0-1 memanggil `refreshActive()` di tiap resume/init. Notifikasi yang masih di shade akan diputar ulang lewat `_onEvent` berkali-kali. | Jangan andalkan "sudah dipindai" dari memori — andalkan dedup yang sudah ada: hash per hari (`notifHash`, `notif_parse.dart`) + indeks unik server `unique_tx_hash ON (org_id, source_hash)` (`migration_squashed.sql:115-116`) + status `st_dup` untuk 23505. Throttle 60 detik (P1-3) sebagai lapis kedua. Uji: 1 notifikasi di shade → buka-tutup app 3x → harus tetap 1 transaksi. |
| **Rate limit server saat rescan massal** | Trigger `migration_11`: maks 10 auto-insert / 60 detik / org. Shade berisi 15 notifikasi bank → sebagian ditolak `RATE_LIMITED`. | Itu perilaku benar, bukan bug. Pastikan status rescan jujur (P1-3 poin 2) dan item tertahan dicoba lagi di rescan berikut (hash belum tersimpan). Jangan naikkan limit / bypass trigger untuk "memperbaiki" ini. |
| **Auto-merge transfer ganda** | `_tryAutoMerge` (baris ~340-370) memakai `listSince(30 mnt)` + `detectTransferPairs` (jendela 10 mnt). Rescan yang memutar ulang kaki IN yang sama bisa memicu merge kedua. | Merge hanya terjadi bila kaki IN baru berhasil insert (dedup mencegah insert kedua) dan `pickAutoMerge` mensyaratkan kedua kaki `source_package != null`. Uji: transfer antar bank → rescan 2x → harus tetap 1 baris `transfer`, bukan 2. |
| **Baterai / Doze** | Watchdog 2 menit + FGS `specialUse` + `allowWakeLock: true` + `autoRunOnBoot: true` menambah beban. POVA 5 (Tecno/HiOS) agresif membunuh background. | Watchdog hanya jalan saat `track_master` ON + sesi aktif; throttle rescan 60 detik; `onRepeatEvent` jangan kerja berat (hanya kirim pesan ke isolate utama). Jangan tambah polling interval < 2 menit. Uji: baterai semalam dengan tracking ON vs OFF; bila OEM tetap membunuh FGS, sampaikan jujur ke user (butuh kunci app di recent + whitelist Phone Master — pola yang sama dengan SenzSpace) — jangan klaim "selalu aktif". |
| **Izin & privasi** | Rebind paksa (`forceRequestRebind`/`reconnectService`) + auto-start boot bisa dianggap agresif oleh sistem/OEM; rescan membaca isi shade. | Jangan ubah apa yang dikirim ke server: tetap hanya nominal/jenis/nama app/hash (bukan isi pesan penuh) — sesuai paragraf pembuka layar settings. Rebind hanya bila `permissionGranted()` true. Jangan minta izin baru tanpa UI yang menjelaskan. |
| **Regresi UI settings** | `_scan()` di `_load()` tetap jalan; P0-1 menambah pemanggil `refreshActive()`. | `scanning` guard di `_scan()` (baris 86) sudah mencegah tumpang tindih dari layar; pastikan pemanggil baru (MainShell) tidak memicu `setState` layar settings. Status `scanStatus` di layar tetap milik layar itu. |
| **Isolate background (P0-3b)** | `onRepeatEvent` berjalan di isolate background; `NotifTrack` static + MethodChannel utama tidak otomatis tersedia di sana. | Spike dulu di HP sebelum klaim jalan. Bila gagal, fallback ke antrean native (P0-3b alternatif). Jangan kirim `CapturedNotif`/isi notifikasi lewat port komunikasi tanpa perlu — cukup sinyal "cek + rescan". |
| **Dompet "Blue Bca" dipakai myBCA** | Alias `'mybca': ['bca']` membuat event myBCA masuk ke dompet "Blue Bca" (dompet BCA biasa) — benar secara nama, tapi bisa salah secara rekening bila user punya 2 rekening BCA. | P1-1 membuat mapping terlihat jujur di layar; dorong user memetakan dompet eksplisit per app (`track_wallet_<Label>`) lewat dropdown — mapping eksplisit selalu diutamakan atas alias (`resolveWalletId` baris ~292). |
| **Saldo Home vs Dompet selisih** | Sudah ada guard tanpa-dompet (jangan insert bila wallet null). | Jangan longgarkan guard itu demi "responsif" — insert tanpa dompet membuat selisih diam-diam (catatan lama AGENTS.md §4.5). `forceSave` memang mengizinkan simpan sadar tanpa dompet — itu keputusan sadar user, bukan jalur otomatis. |

---

## 5. Langkah tes di HP (bahasa sederhana)

> Lakukan sesudah ada APK baru berisi P0-1 + P0-2 (dan P0-3 bila sudah dikerjakan). Jangan tes di APK lama — APK lama tidak punya perbaikan ini, hasilnya akan sama seperti sekarang. Catat jam tiap langkah.

**Siap-siap (sekali saja):**
1. Buka SSR SPACE → Profil → Pelacakan otomatis. Pastikan: Pelacakan otomatis **Menyala**, tiap bank (myBCA, BCA, Livin Mandiri) toggle **ON**, dan tiap bank sudah dipilih dompetnya di dropdown (jangan "Otomatis / ikut" yang belum cocok — pilih dompet beneran, mis. "Blue Bca" untuk BCA). Catat nama dompet tiap bank.
2. Pastikan ada saldo/kuota: di layar yang sama, tidak ada tulisan kuota habis.

**Tes A — notifikasi baru saat app dibuka (jalur live, harusnya sudah jalan):**
3. Buka app SSR SPACE, diam di Beranda 1 menit. Minta seseorang transfer uang ke BCA / myBCA / Livin Mandiri (nominal kecil, mis. Rp10.000). Tunggu notifikasi bank muncul di HP.
4. **Tanpa** membuka layar Pelacakan otomatis, cek tab Transaksi → tarik ke bawah untuk muat ulang. **LULUS bila:** transaksi Rp10.000 sudah ada dengan badge "Otomatis" (maksimal ~1 menit sesudah notifikasi bank muncul).

**Tes B — notifikasi masuk saat app ditutup total (ini inti laporan):**
5. Tutup total SSR SPACE (buka recent apps → geser buang SSR SPACE). Minta transfer lagi Rp10.000 (bank yang sama). Tunggu notifikasi bank muncul.
6. Buka lagi SSR SPACE (cukup buka app biasa, **jangan** buka layar Pelacakan otomatis). Cek tab Transaksi → tarik ke bawah. **LULUS bila:** transaksi Rp10.000 sudah ada. **GAGAL bila:** belum ada, lalu muncul setelah kamu buka Profil → Pelacakan otomatis — berarti bug masih ada, catat jamnya dan kabari.
7. Ulangi langkah 5–6 sekali lagi untuk bank kedua (mis. Livin Mandiri).

**Tes C — sesudah HP di-restart (bila P0-3 sudah dikerjakan):**
8. Restart HP. Jangan buka SSR SPACE dulu. Minta transfer Rp10.000. Tunggu 2 menit, lalu buka SSR SPACE → cek Transaksi. **LULUS bila:** transaksi sudah ada tanpa buka layar Pelacakan otomatis.

**Tes D — tidak ada duplikat:**
9. Di semua tes di atas, tiap transfer Rp10.000 harus muncul **tepat 1 kali** di Transaksi. Bila muncul 2 kali (satu dari jalur live, satu dari rescan), itu regresi duplikat — kabari dengan screenshot + jam.

**Tes E — dompet belum dipetakan (bila P1-2 sudah dikerjakan):**
10. Di layar Pelacakan otomatis, ubah dompet Livin Mandiri jadi "Otomatis / ikut" (hapus mapping). Minta transfer ke Livin Rp10.000. Tutup total app, buka lagi. Cek "Terakhir terlihat" di layar Pelacakan otomatis — **LULUS bila:** notifikasi Livin masih ada di daftar dengan status butuh dompet (tidak hilang). Lalu pilih dompetnya → tekan Simpan → cek Transaksi ada Rp10.000 satu kali.

**Yang dicatat tiap tes:** jam transfer, jam notifikasi bank muncul, jam transaksi muncul di app, bank yang dipakai, dan apakah layar Pelacakan otomatis sempat dibuka (ini penting — kalau sempat dibuka, Tes B/C tidak valid, ulangi).

---

## Lampiran — indeks bukti (file:line)

| Bukti | Lokasi |
|---|---|
| `refreshActive()` hanya dipanggil layar settings | `lib/screens/lainnya/notif_settings_screen.dart:88`; grep `refreshActive` di `lib/`+`test/` = hanya baris itu |
| `_scan()` otomatis di `initState` via `_load()` | `lib/screens/lainnya/notif_settings_screen.dart:40-48, 82-95` |
| `refreshActive()` = `getActiveNotifications` + `_onEvent` per item | `lib/services/notif_track_service.dart:197-260` |
| Langganan stream hanya di `MainShell` init/resume | `lib/screens/shell/main_shell.dart:57-58, 140-141` |
| `main.dart` tidak memanggil `ensureListening` | `lib/main.dart:74` (hanya `ForegroundTrack.initOnce()`) |
| Stream `onError`/`onDone` hanya turunkan flag | `lib/services/notif_track_service.dart:164-170` |
| `_ensureNativeConnected` hanya dari `ensureListening` | `lib/services/notif_track_service.dart:183-193` |
| Foreground handler pasif, `onRepeatEvent` cuma log | `lib/services/foreground_track.dart:28-44` |
| `autoRunOnBoot: false` | `lib/services/foreground_track.dart:69` |
| `syncFromPrefs` hanya dari MainShell/settings/wizard | `lib/screens/shell/main_shell.dart:58,141`; `lib/screens/lainnya/notif_settings_screen.dart:102`; `lib/screens/lainnya/track_wizard_screen.dart:92` |
| Tidak ada WorkManager/AlarmManager/boot receiver tracking | grep `lib/` + `.github/workflows/apk.yml` = nihil (hanya `ScheduledNotificationBootReceiver` pengingat, `apk.yml:321-332`) |
| Gate dompet → `st_need_wallet` + `_remember` (RAM) | `lib/services/notif_track_service.dart:446-455, 106` |
| Alias dompet jalur live vs tampilan layar beda | `lib/services/notif_track_service.dart:306-330` vs `lib/screens/lainnya/notif_settings_screen.dart` (`_autoMatchLabel`) |
| Dedup server (pelindung rescan) | `supabase/migration_squashed.sql:115-116` (`unique_tx_hash`); `lib/services/notif_track_service.dart` (`saveErrorStatus`, 23505 → `st_dup`) |
| Rate limit auto-insert 10/60 dtk | trigger `migration_11` (lihat AGENTS.md §4.9); `saveErrorStatus` |
| `DiagLog` mati di rilis | `lib/utils/diag_log.dart:14` (`if (kReleaseMode) return;`) |
| Manifest di-inject CI, `android/` tidak di repo | `.github/workflows/apk.yml:258-267` (NotificationListenerService), `:274-290` (ForegroundService `specialUse`), `:297-332` (POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, receiver pengingat); patch BigText plugin `:36-77` |
| Parser nominal/klasifikasi + allowlist (diselisik, bukan akar masalah) | `lib/services/notif_parse.dart` (regex `Rp`, `_inKeys`/`_outKeys`, `classifyNotif` ambigu → `null`, `notifHash` per hari, allowlist `watchedApps`) |
| Auto-merge transfer (terkait rescan, bukan akar masalah) | `lib/services/transfer_detect.dart` (jendela 10 mnt, gap terkecil); `lib/services/notif_track_service.dart` (`_tryAutoMerge`) |

## Di luar scope audit ini (dicatat, tidak didalami)

- **Teks profil tidak terlihat di mode gelap** (keluhan kedua Sendy di pesan yang sama): itu masalah tema/warna di layar Profil (`lib/screens/lainnya/other_screen.dart` + `lib/theme/app_theme.dart`), bukan jalur notifikasi. Perlu audit terpisah — jangan dicampur ke perbaikan parser ini.
- **Mockup/wireframe premium FigCraft** (permintaan ketiga Sendy): dikerjakan jalur terpisah oleh parent agent, bukan bagian laporan ini.

---

*Disusun dari kode HEAD `2417d2a` tanpa mengubah kode apa pun. Bila ada perilaku di HP yang bertentangan dengan analisis ini (mis. transaksi tercatat tanpa buka app sama sekali padahal proses mati), kemungkinan penyebabnya di luar kode Flutter: listener native plugin yang masih hidup di proses lain, atau OEM yang tidak membunuh proses — catat jam + screenshot dan audit ulang dengan data `client_errors` (P2-1).*
