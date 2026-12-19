import 'dart:async';
import 'dart:math' as math;

// Ketik cepat: "makan siang 35rb" -> transaksi terstruktur.
//
// File SENGAJA tanpa import flutter supaya bisa diverifikasi via `dart`
// murni di Termux. UI (SsrEntrySheet) hanya memanggil parseQuickInput;
// validasi akhir tetap di TransactionService saat simpan.

/// Hasil urai ketik cepat (semua nominal dalam IDR).
class QuickInput {
  final double amount;
  final String type;
  final String? category;
  final String? walletName;
  final String note;
  const QuickInput({
    required this.amount,
    required this.type,
    this.category,
    this.walletName,
    required this.note,
  });
}

final _amtRe = RegExp(
  r'(\d[\d.,]*)\s*(rb|ribu|jt|juta|k(?![a-z]))?',
  caseSensitive: false,
);

double? _amountValue(String num, String? unit) {
  var n = num.replaceAll(' ', '');
  final u = (unit ?? '').toLowerCase();
  double mult = 1;
  if (u == 'jt' || u == 'juta') {
    mult = 1000000;
  } else if (u == 'rb' || u == 'ribu' || u == 'k') {
    mult = 1000;
  }
  final hasDot = n.contains('.');
  final hasComma = n.contains(',');
  String norm;
  if (u.isNotEmpty) {
    norm = n.replaceAll(',', '.');
  } else if (hasDot && hasComma) {
    norm = n.lastIndexOf('.') > n.lastIndexOf(',')
        ? n.replaceAll(',', '')
        : n.replaceAll('.', '').replaceAll(',', '.');
  } else if (hasComma) {
    final parts = n.split(',');
    norm = parts.length == 2 && parts[1].length <= 2
        ? '${parts[0]}.${parts[1]}'
        : n.replaceAll(',', '');
  } else if (hasDot) {
    final parts = n.split('.');
    final thou = parts.length > 1 && parts.skip(1).every((p) => p.length == 3);
    norm = thou ? n.replaceAll('.', '') : n;
  } else {
    norm = n;
  }
  final v = double.tryParse(norm);
  if (v == null || v <= 0) return null;
  return v * mult;
}

bool _word(String t, String w) =>
    RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(t);

const _tfKw = ['transfer', 'tf', 'kirim', 'mutasi'];
const _inKw = [
  'masuk',
  'terima',
  'diterima',
  'menerima',
  'dapat',
  'dapet',
  'gaji',
  'bonus',
  'pemasukan',
  'income',
  'top up',
  'topup',
  'isi saldo',
];

String _quickType(String t) {
  final inHit = _inKw.any((k) => _word(t, k));
  if (inHit) return 'in';
  final tfHit = _tfKw.any((k) => _word(t, k));
  if (tfHit) return 'transfer';
  return 'out';
}

/// Alias kata -> nama kategori kanonis (dipakai bila nama tak disebut
/// langsung; hanya bila target ada di daftar kategori).
const _catAlias = <String, String>{
  'makan': 'Makanan',
  'makanan': 'Makanan',
  'minum': 'Makanan',
  'kuliner': 'Makanan',
  'jajan': 'Makanan',
  'transport': 'Transportasi',
  'transportasi': 'Transportasi',
  'bensin': 'Transportasi',
  'parkir': 'Transportasi',
  'ojek': 'Transportasi',
  'tol': 'Transportasi',
  'belanja': 'Belanja',
  'tagihan': 'Tagihan',
  'listrik': 'Tagihan',
  'air': 'Tagihan',
  'pulsa': 'Pulsa & Internet',
  'internet': 'Pulsa & Internet',
  'wifi': 'Pulsa & Internet',
  'kuota': 'Pulsa & Internet',
  'sehat': 'Kesehatan',
  'kesehatan': 'Kesehatan',
  'obat': 'Kesehatan',
  'dokter': 'Kesehatan',
  'sekolah': 'Pendidikan',
  'pendidikan': 'Pendidikan',
  'kuliah': 'Pendidikan',
  'kursus': 'Pendidikan',
  'buku': 'Pendidikan',
  'hiburan': 'Hiburan',
  'film': 'Hiburan',
  'game': 'Hiburan',
  'musik': 'Hiburan',
  'tabungan': 'Tabungan',
  'menabung': 'Tabungan',
  'nabung': 'Tabungan',
  'saving': 'Tabungan',
  'lainnya': 'Lainnya',
};

String? _matchCat(String t, List<String> cats) {
  final canon = <String, String>{
    for (final c in cats) c.trim().toLowerCase(): c,
  };
  canon.remove('');
  String? bestName;
  var bestLen = 0;
  canon.forEach((low, name) {
    if (t.contains(low) && low.length > bestLen) {
      bestName = name;
      bestLen = low.length;
    }
  });
  if (bestName != null) return bestName;
  for (final e in _catAlias.entries) {
    if (_word(t, e.key)) {
      final hit = canon[e.value.toLowerCase()];
      if (hit != null) return hit;
    }
  }
  return null;
}

String? _matchWallet(String t, List<String> wallets) {
  String? best;
  var bestIdx = 1 << 30;
  var bestLen = 0;
  for (final w in wallets) {
    final low = w.trim().toLowerCase();
    if (low.isEmpty) continue;
    final idx = t.indexOf(low);
    if (idx < 0) continue;
    if (idx < bestIdx || (idx == bestIdx && low.length > bestLen)) {
      best = w;
      bestIdx = idx;
      bestLen = low.length;
    }
  }
  return best;
}

/// Cocokkan nama dompet dari teks bebas ke daftar nama dompet:
/// persis dulu, lalu substring (awal + terpanjang menang).
/// Dipakai ketik-cepat DAN aksi chat AI. Murni agar testable.
String? matchWalletName(String text, List<String> wallets) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return null;
  for (final w in wallets) {
    if (w.trim().toLowerCase() == t) return w;
  }
  // Fragment dari AI (mis. "variance") cocok ke nama dompet
  // ("Variance Plus"): arah sebaliknya dari _matchWallet.
  for (final w in wallets) {
    final low = w.trim().toLowerCase();
    if (low.isNotEmpty && low.contains(t)) return w;
  }
  return _matchWallet(t, wallets);
}

/// Urai teks bebas. Null bila tak ada nominal valid. Tak pernah throw
/// untuk input aneh (kembalikan null).
QuickInput? parseQuickInput(
  String text, {
  required List<String> categories,
  required List<String> wallets,
}) {
  final t = text.toLowerCase();
  RegExpMatch? hit;
  double? amount;
  for (final m in _amtRe.allMatches(t)) {
    final v = _amountValue(m.group(1)!, m.group(2));
    if (v != null) {
      hit = m;
      amount = v;
      break;
    }
  }
  if (hit == null || amount == null) return null;
  final note = text
      .replaceFirst(hit.group(0)!, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return QuickInput(
    amount: amount,
    type: _quickType(t),
    category: _matchCat(t, categories),
    walletName: _matchWallet(t, wallets),
    note: note,
  );
}

/// Normalisasi hasil speech-to-text menjadi teks ketik-cepat:
/// kecil + buang kata "rupiah" + rapatkan spasi. Parser sudah kenal
/// rb/ribu/jt/juta/k sehingga "25 ribu" langsung terurai.
String normalizeSpoken(String raw) => raw
    .toLowerCase()
    .replaceAll('rupiah', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Kunci pesan untuk kode error recognizer (biar UI tak diam saat
/// recognizer mati tanpa hasil): tak-terdengar -> coba lagi,
/// izin -> pengaturan, sisanya -> generik.
String voiceErrorKey(String code) {
  final c = code.toLowerCase();
  if (c.contains('no_match') ||
      c.contains('speech_timeout') ||
      c.contains('no_sound')) {
    return 'vc_hear';
  }
  if (c.contains('permission') || c.contains('not_allowed')) {
    return 'vc_denied';
  }
  if (c.contains('network')) return 'vc_offline';
  return 'vc_error';
}

/// Urutan coba locale dengar: Indonesia DULU (2.88.14+334 — dulu
/// default sistem dulu dan loop berhenti di start pertama yang
/// sukses, sehingga di HP berbahasa Inggris id-ID tak pernah
/// dicoba dan omongan Indonesia ditebak recognizer Inggris).
/// Varian underscore lalu default sistem sebagai cadangan terakhir
/// bila bahasa Indonesia benar-benar tak tersedia di device.
List<String?> voiceLocaleAttempts(String? indonesianLocale) =>
    indonesianLocale == null
    ? [null]
    : [indonesianLocale, indonesianLocale.replaceAll('-', '_'), null];

/// Boleh coba locale berikutnya? Hanya bila recognizer menolak
/// bahasanya (language_not_supported/language_unavailable) SEBELUM
/// ada caption apa pun dan masih ada percobaan tersisa. Error lain
/// (no_match, network, permission, ...) tetap jalur error biasa —
/// mengganti bahasa tak menolong dan bisa mengulang dengar sia-sia.
bool voiceShouldRetryLocale(
  String code, {
  required bool hasCaption,
  required int attempt,
  required int totalAttempts,
}) {
  if (hasCaption || attempt >= totalAttempts - 1) return false;
  final c = code.toLowerCase();
  return c.contains('language_not_supported') ||
      c.contains('language_unavailable') ||
      c.contains('language_not_available');
}

/// Petakan RMS recognizer (dB kasar, kira-kira -2..10) ke level
/// animasi 0..1. Di luar rentang dijepit.
double normalizeVoiceRms(double rms) {
  final v = (rms + 2) / 12;
  if (v.isNaN) return 0;
  return v.clamp(0.0, 1.0);
}

/// Ambang rekaman bisu: peak PCM di bawah ini = tak ada suara
/// tertangkap (mic konflik OEM / senyap). Sama seperti +334.
const voiceSilentPeak = 600;

bool voiceRecordingHasSignal(int peak) => peak > voiceSilentPeak;

/// Keputusan saat recognizer error (fix 2.88.15+335): vonis HP
/// Sendy atas +334 = no_match + waveform datar, mic direbut
/// AudioRecord sehingga recognizer dengar senyap — tapi rekaman
/// justru berisi suaranya. Error recognizer TIDAK boleh dead-end
/// Coba Lagi membuang rekaman: rekaman bersinyal (atau caption
/// sudah ada) -> proses AI/fallback; hanya rekaman bisu tanpa
/// caption yang pantas Coba Lagi.
enum VoiceErrorAction { processRecording, retry }

VoiceErrorAction voiceErrorAction({
  required int recordPeak,
  required bool hasCaption,
}) =>
    (voiceRecordingHasSignal(recordPeak) || hasCaption)
    ? VoiceErrorAction.processRecording
    : VoiceErrorAction.retry;

/// Petakan peak PCM satu buffer AudioRecord (0..32767) ke level
/// animasi 0..1. Skala akar: suara bicara biasa (peak ribuan)
/// sudah menggerakkan gelombang, teriakan mendekati 1. Ini sumber
/// waveform sejak +335 — RMS recognizer terbukti datar saat mic
/// direbut rekaman.
double normalizePcmLevel(int peak) {
  if (peak <= 0) return 0;
  return math.sqrt(peak / 32767).clamp(0.0, 1.0);
}

/// Ambang peak dianggap bicara untuk auto-stop (+336): di atas
/// ambang bisu, cukup rendah untuk suara biasa dekat HP.
const voiceSpeechPeak = 1200;

/// Hening sesudah bicara selama ini -> berhenti + proses otomatis.
const voiceSilenceStopMs = 1600;

/// Batas maks satu rekaman suara transaksi.
const voiceMaxRecordMs = 20000;

/// Pelacak hening mode rekaman-saja (+336): vonis HP atas +335
/// membuktikan AudioRecord + SpeechRecognizer bersamaan di
/// POCO/MIUI membuat dua-duanya bisu, jadi sheet utama kini
/// merekam sendiri dan berhenti otomatis — sesudah bicara
/// terdeteksi lalu hening [voiceSilenceStopMs], atau mentok
/// [voiceMaxRecordMs] apa pun yang terjadi. Murni + teruji unit:
/// beri peak + waktu (ms monotonik), jawab boleh stop atau belum.
class VoiceSilenceTracker {
  VoiceSilenceTracker({
    this.speechPeak = voiceSpeechPeak,
    this.silenceMs = voiceSilenceStopMs,
    this.maxMs = voiceMaxRecordMs,
  });

  final int speechPeak;
  final int silenceMs;
  final int maxMs;

  int? _startMs;
  int? _lastSpeechMs;

  bool get speechSeen => _lastSpeechMs != null;

  void reset() {
    _startMs = null;
    _lastSpeechMs = null;
  }

  /// Catat satu sampel level; true = berhenti sekarang.
  bool add(int peak, int nowMs) {
    _startMs ??= nowMs;
    if (peak > speechPeak) _lastSpeechMs = nowMs;
    if (nowMs - _startMs! >= maxMs) return true;
    final last = _lastSpeechMs;
    return last != null && nowMs - last >= silenceMs;
  }
}

/// Rincian diagnostik mic untuk pesan gagal (bukti, bukan untuk gaya).
String formatMicDiagnostic(String? errorMsg, String? status) =>
    'err:${errorMsg ?? '-'}/st:${status ?? '-'}';

/// Jeda maksimum menunggu hasil final recognizer sesudah stop()
/// (Task 5): 1200 ms di rentang brief 800-1500 — cukup untuk final
/// yang balapan dengan stopListening, tak terasa menggantung sheet.
const voiceStopGrace = Duration(milliseconds: 1200);

/// Keadaan caption suara live: partial (interim) terpisah dari final.
/// Final menimpa interim; partial baru sesudah final = interim baru.
class VoiceCaptionState {
  String interim = '';
  String finalText = '';

  bool get hasFinal => finalText.isNotEmpty;
  String get displayText => hasFinal ? finalText : interim;
  String get latestText => displayText;

  void apply(String words, bool isFinal) {
    if (isFinal) {
      finalText = words;
      interim = words;
    } else {
      // Partial kosong sesudah final (teardown OEM) tak boleh
      // menghapus final yang sudah diterima.
      if (words.trim().isEmpty && hasFinal) return;
      interim = words;
      finalText = '';
    }
  }

  void reset() {
    interim = '';
    finalText = '';
  }
}

/// Stop recognizer lalu tunggu final paling lama [grace] sebelum
/// memakai teks terakhir yang diketahui. Callback final yang tiba
/// selama menunggu tetap masuk lewat [caption] (event loop Dart).
Future<String> waitForVoiceFinal({
  required Future<void> Function() stop,
  required VoiceCaptionState caption,
  Duration grace = voiceStopGrace,
}) async {
  await stop();
  if (caption.hasFinal) return caption.latestText;
  if (grace > Duration.zero) await Future.delayed(grace);
  return caption.latestText;
}
