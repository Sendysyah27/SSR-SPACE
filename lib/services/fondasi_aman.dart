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

/// Model Mang AI jalur SERVER: SAMA dengan model default jalur
/// kunci manual 9router. Kunci dipegang server (Edge Function
/// secret), pengguna tidak perlu kunci apa pun; tempel kunci
/// manual tetap jadi pilihan override.
/// +373: ganti dari sb/google/gemini-3.5-flash-lite (SandBase)
/// ke MiMo v2.6 Flash free — kredit SandBase habis, model sb/*
/// ditolak 401/403. MiMo free vision+audio+video, konteks 1M
/// (metadata katalog 9router 30 Des 2026).
const serverMangAiModel = 'ocz/mimo-v2.6-flash-free';

/// Pesan error AI bahasa manusia (Indonesia). Teks mentah
/// upstream (mis. "free usage limit") TIDAK PERNAH tampil ke
/// pengguna. Murni.
String humanAiError(String detail) {
  final d = detail.trim();
  final low = d.toLowerCase();
  if (low.contains('kuota mang ai') || low.contains('kuota ai bulan ini')) {
    return d; // pesan server sudah utuh (angka + tanggal reset)
  }
  if (low.contains('free usage') ||
      low.contains('usage limit') ||
      low.contains('rate limit') ||
      low.contains('rate_limited') ||
      low.contains('too many requests') ||
      low.contains('429')) {
    return 'Mang AI lagi ramai, batas pemakaian sesaat tercapai. '
        'Tunggu sebentar, lalu coba lagi.';
  }
  if (low.contains('quota') || low.contains('kuota')) {
    return 'Kuota Mang AI bulan ini sudah habis. Kuota baru mulai '
        'tanggal 1 bulan depan; naik ke Pro untuk kuota '
        '1.000 panggilan/bulan.';
  }
  if (d.isEmpty) return 'Mang AI sedang tidak bisa menjawab. Coba lagi sebentar.';
  // Pesan server berbahasa Indonesia diteruskan apa adanya;
  // teks teknis Inggris diganti pesan jujur generik.
  final teknis = RegExp(
      r'error|exception|failed|timeout|gateway|upstream|invalid|denied|unauthorized|forbidden|not found|internal');
  if (teknis.hasMatch(low)) {
    return 'Mang AI server sedang tidak bisa menjawab. Coba lagi sebentar.';
  }
  return d;
}

/// Model cadangan 9router (+373, katalog free 9router 30 Des
/// 2026): semuanya mendukung vision (scan struk aman); MiMo v2.5
/// juga audio. Menggantikan cadangan sb/* lama yang mati
/// bersama kredit SandBase. Alias lama `fastest` = combo
/// reasoning: kosong/timeout untuk chat pendek.
const nineFallbackModels = <String>[
  'ocz/mimo-v2.5-free',
  'ocz/muse-spark-1.3-contributor-free',
  'tokenharbor/deepseek-v4.1-flash:free',
];

/// Model suara cadangan (+373): hanya model audio-input.
/// Utama = model terpilih (default MiMo v2.6), cadangan MiMo
/// v2.5; sesudah itu pemanggil jatuh ke on-device.
const nineVoiceFallbackModel = 'ocz/mimo-v2.5-free';

/// Murni: rantai model suara — model terpilih dulu, lalu
/// cadangan audio tanpa duplikat.
List<String> nineVoiceModelChain(String primary) {
  final chain = <String>[];
  for (final m in [primary.trim(), nineVoiceFallbackModel]) {
    if (m.isNotEmpty && !chain.contains(m)) chain.add(m);
  }
  return chain;
}

/// Anggaran total chat teks 9router: maks ~75 dtk lalu error jujur.
/// Satu percobaan maks 25 dtk (model sehat menjawab 2-5 dtk);
/// gagal cepat langsung pindah model cadangan, bukan menunggu.
const nineChatBudgetSeconds = 75;
const nineChatAttemptSeconds = 25;

/// Murni: rantai model yang dicoba berurutan — model terpilih
/// (default hasil migrasi / pilihan manual) dulu, lalu cadangan
/// benchmark tanpa duplikat.
List<String> nineModelChain(String primary) {
  final chain = <String>[];
  for (final m in [primary.trim(), ...nineFallbackModels]) {
    if (m.isNotEmpty && !chain.contains(m)) chain.add(m);
  }
  return chain;
}

/// Murni: timeout (detik) untuk percobaan berikutnya chat teks,
/// atau null bila anggaran total habis / rantai selesai. Sisa
/// anggaran di bawah 5 dtk dianggap habis (tak cukup untuk jawab).
int? nineNextAttemptSeconds({
  required int elapsedSeconds,
  required int attemptIndex,
  required int chainLength,
  int budgetSeconds = nineChatBudgetSeconds,
}) {
  if (attemptIndex >= chainLength) return null;
  final remaining = budgetSeconds - elapsedSeconds;
  if (remaining < 5) return null;
  return remaining < nineChatAttemptSeconds
      ? remaining
      : nineChatAttemptSeconds;
}
