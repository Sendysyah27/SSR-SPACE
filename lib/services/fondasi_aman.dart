// Logika murni fondasi aman (P0-1): rute AI tanpa kunci bawaan,
// min-version kill-switch, konfirmasi hapus akun. Tanpa I/O agar
// bisa diuji unit.

/// URL kebijakan privasi publik (hosting pos-ssr.site).
const privacyPolicyUrl = 'https://pos-ssr.site/privacy';

/// Rute AI efektif:
/// - 'zen' hanya bila pengguna memilihnya (kunci Zen milik sendiri).
/// - 'nine' hanya bila pengguna punya kunci 9router SENDIRI tersimpan.
///   Kunci bawaan bersama TIDAK ADA lagi di app (P0-1).
/// - Selain itu 'server': Edge Function mang-ai-chat, JWT pengguna +
///   kuota server-side. Tamu tanpa sesi ditolak jujur oleh jalur server.
String resolveAiRoute({
  required String storedProvider,
  required bool hasOwnNineKey,
}) {
  if (storedProvider == 'zen') return 'zen';
  if (storedProvider == 'nine' && hasOwnNineKey) return 'nine';
  return 'server';
}

/// Kode build dari string versi '2.88.6+326' -> 326. null bila tak ada.
int? parseVersionCode(String version) {
  final i = version.lastIndexOf('+');
  if (i < 0 || i == version.length - 1) return null;
  return int.tryParse(version.substring(i + 1).trim());
}

/// True bila versi app di bawah minimum server. Nilai tak dikenal /
/// minimum kosong = TIDAK diblokir (fail-open).
bool minVersionBlocked({required int? currentCode, required int? minCode}) {
  if (currentCode == null || minCode == null) return false;
  return currentCode < minCode;
}

/// Konfirmasi hapus akun: pengguna mengetik ulang kata HAPUS persis.
bool deleteConfirmValid(String input) => input.trim() == 'HAPUS';

/// Batas satu percobaan chat AI (bukan vision/struk): 60 detik.
/// Coba lagi diam HANYA bila kegagalan pertama cepat (<20 dtk,
/// mis. balasan kosong/upstream sibuk) — kegagalan lambat/timeout
/// tidak diulang diam-diam karena menggandakan tunggu (bukti
/// 2026-12-17: jawaban tampil ±2 menit = retry 60+60 dtk jalur
/// nine). Sesudah itu kartu error + tombol Coba lagi pilihan user.
const aiChatAttemptTimeout = Duration(seconds: 60);
const aiChatMaxAttempts = 2;
const aiChatFastFailSeconds = 20;

/// Murni: boleh coba lagi sesudah kegagalan chat? Hanya kegagalan
/// cepat; kunci ditolak, sesi berakhir, dan kuota habis TIDAK
/// berubah oleh retry.
bool shouldRetryAiChat({
  required String code,
  required String detail,
  required int attempt,
  required int elapsedSeconds,
}) {
  if (attempt >= aiChatMaxAttempts - 1) return false;
  if (elapsedSeconds >= aiChatFastFailSeconds) return false;
  final d = detail.toLowerCase();
  if (code == 'denied' || code == 'quota') return false;
  if (d.contains('kuota') || d.contains('quota_exceeded')) return false;
  if (d.contains('sesi login berakhir')) return false;
  return code == 'timeout' || code == 'server';
}
