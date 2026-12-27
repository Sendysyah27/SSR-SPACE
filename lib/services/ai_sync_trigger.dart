import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ai_prefs_crypto.dart';

// Antrean operasi memori Mang AI yang belum tersinkron antar HP
// (batch +369) + registri pemicu sinkron.
//
// File ini sengaja TIDAK mengimpor ai_memory/ai_persona/
// ai_merchant_alias/ai_memory_sync: mutator di file-file itu mencatat
// operasi + memanggil notifyAiMemoryChanged() di sini, sedangkan
// mesin sinkron (ai_memory_sync) mendaftarkan handler-nya lewat
// registerAiMemorySyncHandler(). Arah dependensi satu arah, tidak ada
// import melingkar.
//
// Antrean penting untuk hapus offline: item yang dihapus saat tak ada
// jaringan tetap tercatat sebagai operasi hapus, lalu sync berikutnya
// mengubahnya jadi tombstone di server SEBELUM menarik data server —
// item tidak bangkit lagi dari salinan HP lain. Operasi terakhir per
// kind+key menang (tambah lagi sesudah hapus = operasi naik).

const aiSyncKindAlias = 'alias';
const aiSyncKindFact = 'fact';
const aiSyncKindSummary = 'summary';
const aiSyncKindProfile = 'profile';

const _kPendingOps = 'ai_memory_pending_ops';

/// Satu operasi memori yang menunggu sinkron: naik (tambah/ubah) atau
/// hapus, untuk satu item [key] pada [kind]
/// (alias/fact/summary/profile; profile key='profile').
/// Untuk fakta/ringkasan key = teks item itu sendiri; untuk alias
/// key = merchant_key ternormalisasi. [at] = waktu operasi di HP ini.
class AiPendingOp {
  final String kind;
  final String key;
  final bool isDelete;
  final DateTime at;

  const AiPendingOp({
    required this.kind,
    required this.key,
    required this.isDelete,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'key': key,
    'del': isDelete,
    'at': at.toUtc().toIso8601String(),
  };

  static AiPendingOp? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = raw['kind']?.toString() ?? '';
    final key = raw['key']?.toString() ?? '';
    final at = DateTime.tryParse(raw['at']?.toString() ?? '');
    if (kind.isEmpty || key.isEmpty || at == null) return null;
    return AiPendingOp(
      kind: kind,
      key: key,
      isDelete: raw['del'] == true,
      at: at,
    );
  }

  bool sameAs(AiPendingOp other) =>
      kind == other.kind &&
      key == other.key &&
      isDelete == other.isDelete &&
      at.isAtSameMomentAs(other.at);
}

/// Serialisasi antrean dalam satu proses: record/clear adalah
/// read-modify-write prefs, dua mutator bersamaan tidak boleh saling
/// menimpa. Rantai future sederhana cukup (operasi prefs cepat).
Future<void> _queueChain = Future<void>.value();

Future<T> _serialized<T>(Future<T> Function() body) {
  final run = _queueChain.then((_) => body());
  // Rantai berikutnya menunggu run selesai, error ditelan di rantai
  // (pemanggil tetap menerima error lewat [run]).
  _queueChain = run.then<void>((_) {}, onError: (_) {});
  return run;
}

Future<List<AiPendingOp>> _loadUnlocked() async {
  try {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString(_kPendingOps);
    if (stored == null || stored.isEmpty) return [];
    // Enkripsi-at-rest sama seperti artefak AI lain (P2-10): antrean
    // memuat teks fakta/ringkasan sebagai key, jadi ikut terenkripsi.
    final raw = await decodeAiStore(stored);
    if (raw == null || raw.isEmpty) return [];
    final d = jsonDecode(raw);
    if (d is! List) return [];
    return [
      for (final e in d)
        if (AiPendingOp.fromJson(e) case final op?) op,
    ];
  } catch (_) {
    // best-effort: antrean tak terbaca dianggap kosong.
    return [];
  }
}

Future<void> _saveUnlocked(List<AiPendingOp> ops) async {
  final p = await SharedPreferences.getInstance();
  if (ops.isEmpty) {
    await p.remove(_kPendingOps);
    return;
  }
  await p.setString(
    _kPendingOps,
    await encodeAiStore(jsonEncode([for (final o in ops) o.toJson()])),
  );
}

/// Baca antrean pending saat ini. Fail-open: rusak/tak terbaca = kosong.
Future<List<AiPendingOp>> loadAiPendingOps() => _serialized(_loadUnlocked);

/// Catat satu operasi; operasi lama untuk kind+key yang sama diganti
/// (terakhir menang). Return operasi yang tercatat (untuk clear
/// persis sesudah flush langsung berhasil). Fail-open senyap.
Future<AiPendingOp> recordAiPendingOp({
  required String kind,
  required String key,
  required bool isDelete,
  DateTime? at,
}) {
  final op = AiPendingOp(
    kind: kind,
    key: key,
    isDelete: isDelete,
    at: (at ?? DateTime.now()).toUtc(),
  );
  return _serialized(() async {
    try {
      final ops = await _loadUnlocked()
        ..removeWhere((o) => o.kind == op.kind && o.key == op.key)
        ..add(op);
      await _saveUnlocked(ops);
    } catch (_) {
      // best-effort: gagal catat antrean = sync berikut tetap
      // menggabungkan daftar lokal (union), hanya hapus offline
      // yang berisiko bangkit lagi.
    }
    return op;
  });
}

/// Hapus dari antrean HANYA operasi yang persis sama dengan snapshot
/// [done] (kind+key+isDelete+waktu). Operasi yang tercatat selama
/// sync berjalan (waktu/jenis beda) tetap antre untuk sync berikutnya.
Future<void> clearAiPendingOps(List<AiPendingOp> done) {
  if (done.isEmpty) return Future<void>.value();
  return _serialized(() async {
    try {
      final ops = await _loadUnlocked()
        ..removeWhere((o) => done.any((d) => d.sameAs(o)));
      await _saveUnlocked(ops);
    } catch (_) {
      // best-effort: antrean tak terbersihkan akan di-flush ulang
      // sync berikut (idempoten).
    }
  });
}

void Function()? _syncHandler;

/// Daftarkan handler sinkron (dipanggil ai_memory_sync saat init).
/// Satu handler saja; pendaftaran baru menggantikan yang lama.
void registerAiMemorySyncHandler(void Function() handler) {
  _syncHandler = handler;
}

/// Beri tahu mesin sinkron bahwa memori lokal berubah. Tanpa handler
/// terdaftar (mis. tes / sebelum init) = no-op. Tak pernah throw.
void notifyAiMemoryChanged() {
  try {
    _syncHandler?.call();
  } catch (_) {
    // best-effort: handler sinkron gagal tidak boleh mengganggu
    // mutator memori yang memicunya.
  }
}
