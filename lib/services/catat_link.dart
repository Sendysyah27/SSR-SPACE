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

/// Aksi catat cepat yang dikenal.
const catatActionVoice = 'voice';
const catatActionScan = 'scan';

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
  if (action != catatActionVoice && action != catatActionScan) {
    return null;
  }
  final atMs = int.tryParse(
    RegExp(r'"at"\s*:\s*(\d+)').firstMatch(raw)?.group(1) ?? '',
  );
  if (atMs == null) return null;
  final ageMs = DateTime.now().millisecondsSinceEpoch - atMs;
  if (ageMs < 0 || ageMs > catatTtl.inMilliseconds) return null;
  return action;
}

/// Rute awal CatatActivity (+353): activity translucent task terpisah
/// yang membuka layout catat melayang di atas launcher TANPA PIN dan
/// tanpa mendarat di Beranda. Hanya dua rute ini yang boleh melewati
/// gerbang PIN; rute lain (termasuk '/') tetap alur splash -> lock.
const catatRouteVoice = '/catat-voice';
const catatRouteScan = '/catat-scan';

/// Aksi dari rute awal CatatActivity; selain dua rute exact -> null
/// (fail-closed: app utama tetap minta PIN).
String? catatActionFromRoute(String? route) {
  if (route == catatRouteVoice) return catatActionVoice;
  if (route == catatRouteScan) return catatActionScan;
  return null;
}
