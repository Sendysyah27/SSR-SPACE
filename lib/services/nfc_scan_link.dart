import 'package:shared_preferences/shared_preferences.dart';

/// Deep-link nfc-scan + antrean satu-slot (tap NFC dari luar app).
///
/// Skema custom `ssrspace`, host `nfc-scan`. Konsumsi hanya bila sesi siap;
/// selain itu antre di prefs agar dibuka lagi saat kondisi siap (jujur,
/// bukan gagal diam-diam). Pola mengikuti `quick_link.dart`.

/// Skema + host deep-link (exact, sinkron dengan intent-filter native).
const nfcScanScheme = 'ssrspace';
const nfcScanHost = 'nfc-scan';

/// Prefs key antrean satu-slot, format `{"at":<ms epoch>}`.
const pendingNfcScanKey = 'pending_nfc_scan';

/// Kedaluwarsa antrean: tap kemarin jangan dibuka sekarang.
const nfcScanTtl = Duration(minutes: 30);

/// True hanya bila link kita (skema + host exact; query diabaikan).
bool isNfcScanLink(Uri? uri) =>
    uri != null && uri.scheme == nfcScanScheme && uri.host == nfcScanHost;

/// Antre tap untuk dibuka nanti (timpa slot lama, satu-slot).
Future<void> queuePendingNfcScan() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    pendingNfcScanKey,
    '{"at":${DateTime.now().millisecondsSinceEpoch}}',
  );
}

/// Ambil antrean sekali pakai: baca + hapus.
/// True hanya bila ada dan umur 0..30 menit inklusif; kosong, rusak,
/// basi, atau umur negatif ikut dibuang → false (fail-soft, tak throw
/// pada path baca data; pemanggil bungkus try/catch bila perlu).
Future<bool> takePendingNfcScan() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(pendingNfcScanKey);
  await prefs.remove(pendingNfcScanKey);
  if (raw == null || raw.isEmpty) return false;
  final atMs = int.tryParse(
    RegExp(r'"at"\s*:\s*(\d+)').firstMatch(raw)?.group(1) ?? '',
  );
  if (atMs == null) return false;
  final ageMs = DateTime.now().millisecondsSinceEpoch - atMs;
  if (ageMs < 0 || ageMs > nfcScanTtl.inMilliseconds) return false;
  return true;
}
