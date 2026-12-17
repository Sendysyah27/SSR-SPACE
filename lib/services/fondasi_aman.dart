/// Logika murni fondasi aman (P0-1): rute AI tanpa kunci bawaan,
/// min-version kill-switch, konfirmasi hapus akun. Tanpa I/O agar
/// bisa diuji unit.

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
