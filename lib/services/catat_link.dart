import 'package:shared_preferences/shared_preferences.dart';

/// Deep-link widget Catat Cepat (+352): asisten suara + scan struk.
///
/// Skema custom `ssrspace`, host `voice-record` (langsung mode rekam
/// asisten suara existing) dan `receipt-scan` (langsung alur scan struk
/// existing). Konsumsi hanya bila sesi siap; selain itu antre di prefs
/// agar dibuka lagi saat kondisi siap (sesudah unlock). Pola mengikuti
/// `nfc_scan_link.dart`.

/// Skema + host deep-link (exact, sinkron dengan intent-filter native).
const catatScheme = 'ssrspace';
const voiceRecordHost = 'voice-record';
const receiptScanHost = 'receipt-scan';

/// +355: host tombol Keluar/Masuk/NFC widget Hari Ini/Budget/Saldo,
/// ikut pindah ke CatatActivity (overlay tanpa PIN, pola +353).
const catatQuickEntryHost = 'quick-entry';
const catatNfcHost = 'nfc-scan';

/// Aksi catat cepat yang dikenal. Nilai out/in/transfer sengaja sama
/// dengan initialType showSsrEntrySheet existing.
const catatActionVoice = 'voice';
const catatActionScan = 'scan';
const catatActionOut = 'out';
const catatActionIn = 'in';
const catatActionTransfer = 'transfer';
const catatActionNfc = 'nfc';

/// Prefs key antrean satu-slot, format `{"action":"voice","at":<ms>}`.
const pendingCatatKey = 'pending_catat_action';

/// Kedaluwarsa antrean: tap kemarin jangan dibuka sekarang.
const catatTtl = Duration(minutes: 30);

/// Aksi dari link kita (skema + host exact; query diabaikan), selain
/// itu null.
String? parseCatatLink(Uri? uri) {
  if (uri == null || uri.scheme != catatScheme) return null;
  if (uri.host == voiceRecordHost) return catatActionVoice;
  if (uri.host == receiptScanHost) return catatActionScan;
  if (uri.host == catatNfcHost) return catatActionNfc;
  if (uri.host == catatQuickEntryHost) {
    // Sama seperti parseQuickLink: tipe asing/absen -> out.
    final t = uri.queryParameters['type'];
    if (t == catatActionIn) return catatActionIn;
    if (t == catatActionTransfer) return catatActionTransfer;
    return catatActionOut;
  }
  return null;
}

/// Antre aksi untuk dibuka nanti (timpa slot lama, satu-slot).
Future<void> queuePendingCatat(String action) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    pendingCatatKey,
    '{"action":"$action","at":${DateTime.now().millisecondsSinceEpoch}}',
  );
}

/// Ambil antrean sekali pakai: baca + hapus.
/// Aksi hanya bila ada, dikenal, dan umur 0..30 menit inklusif;
/// kosong, rusak, basi, atau umur negatif ikut dibuang → null
/// (fail-soft, tak throw pada path baca data).
Future<String?> takePendingCatat() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(pendingCatatKey);
  await prefs.remove(pendingCatatKey);
  if (raw == null || raw.isEmpty) return null;
  final action =
      RegExp(r'"action"\s*:\s*"([a-z]+)"').firstMatch(raw)?.group(1);
  const known = {
    catatActionVoice,
    catatActionScan,
    catatActionOut,
    catatActionIn,
    catatActionTransfer,
    catatActionNfc,
  };
  if (!known.contains(action)) return null;
  final atMs = int.tryParse(
    RegExp(r'"at"\s*:\s*(\d+)').firstMatch(raw)?.group(1) ?? '',
  );
  if (atMs == null) return null;
  final ageMs = DateTime.now().millisecondsSinceEpoch - atMs;
  if (ageMs < 0 || ageMs > catatTtl.inMilliseconds) return null;
  return action;
}

/// Rute awal CatatActivity (+353, diperluas +355): activity
/// translucent task terpisah yang membuka layout catat melayang di
/// atas launcher TANPA PIN dan tanpa mendarat di Beranda. Hanya rute
/// catat exact ini yang boleh melewati gerbang PIN; rute lain
/// (termasuk '/') tetap alur splash -> lock.
const catatRouteVoice = '/catat-voice';
const catatRouteScan = '/catat-scan';
const catatRouteOut = '/catat-out';
const catatRouteIn = '/catat-in';
const catatRouteTransfer = '/catat-transfer';
const catatRouteNfc = '/catat-nfc';

/// Aksi dari rute awal CatatActivity; selain rute catat exact -> null
/// (fail-closed: app utama tetap minta PIN).
String? catatActionFromRoute(String? route) {
  switch (route) {
    case catatRouteVoice:
      return catatActionVoice;
    case catatRouteScan:
      return catatActionScan;
    case catatRouteOut:
      return catatActionOut;
    case catatRouteIn:
      return catatActionIn;
    case catatRouteTransfer:
      return catatActionTransfer;
    case catatRouteNfc:
      return catatActionNfc;
    default:
      return null;
  }
}
