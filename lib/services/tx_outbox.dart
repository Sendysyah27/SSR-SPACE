import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';

/// P0-2 Offline tulis: outbox persisten untuk catat/edit/hapus transaksi.
///
/// Setiap operasi tulis yang gagal karena jaringan masuk antrean lokal
/// (prefs JSON, pola guest_store) dengan id transaksi uuid dari client.
/// Kolom `transactions.id` adalah uuid PK, jadi insert retry memakai id
/// yang sama: baris yang ternyata sudah masuk server terdeteksi (cek id
/// sebelum insert / konflik PK) dan tidak pernah dobel. Tanpa migration,
/// tanpa dependency baru.
///
/// Operasi yang ditolak server secara permanen (dompet sudah dihapus,
/// RLS bendahara, validasi) TIDAK dibuang diam-diam: ditandai gagal,
/// tetap tampil di UI, user memilih coba lagi atau buang. Data uang
/// tidak lenyap tanpa jejak.
enum TxOpKind { create, update, delete }

class TxOutboxOp {
  final String opId;
  final TxOpKind kind;
  final String orgId;
  final String txId;

  /// Payload insert (create) / update (update) persis seperti dikirim
  /// ke PostgREST. Delete: kosong.
  final Map<String, dynamic> payload;

  /// Baris server sebelum perubahan (update/delete, best-effort dari
  /// cache). Dipakai delta saldo/agregat lokal; null = delta dilewati
  /// dan banner sinkron jadi penanda jujurnya.
  final Map<String, dynamic>? snapshot;
  final int createdAtMs;
  final int attempts;
  final bool failed;
  final String? error;

  const TxOutboxOp({
    required this.opId,
    required this.kind,
    required this.orgId,
    required this.txId,
    required this.payload,
    this.snapshot,
    required this.createdAtMs,
    this.attempts = 0,
    this.failed = false,
    this.error,
  });

  TxOutboxOp copyWith({
    TxOpKind? kind,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? snapshot,
    int? attempts,
    bool? failed,
    String? error,
    bool clearError = false,
  }) =>
      TxOutboxOp(
        opId: opId,
        kind: kind ?? this.kind,
        orgId: orgId,
        txId: txId,
        payload: payload ?? this.payload,
        snapshot: snapshot ?? this.snapshot,
        createdAtMs: createdAtMs,
        attempts: attempts ?? this.attempts,
        failed: failed ?? this.failed,
        error: clearError ? null : (error ?? this.error),
      );

  Map<String, dynamic> toJson() => {
        'op_id': opId,
        'kind': kind.name,
        'org_id': orgId,
        'tx_id': txId,
        'payload': payload,
        'snapshot': snapshot,
        'created_at_ms': createdAtMs,
        'attempts': attempts,
        'failed': failed,
        'error': error,
      };

  static TxOutboxOp? tryFromJson(Map<String, dynamic> m) {
    try {
      final kind = TxOpKind.values.firstWhere(
        (k) => k.name == m['kind'],
        orElse: () => throw ArgumentError('kind'),
      );
      return TxOutboxOp(
        opId: m['op_id'].toString(),
        kind: kind,
        orgId: m['org_id'].toString(),
        txId: m['tx_id'].toString(),
        payload: m['payload'] is Map
            ? Map<String, dynamic>.from(m['payload'] as Map)
            : <String, dynamic>{},
        snapshot: m['snapshot'] is Map
            ? Map<String, dynamic>.from(m['snapshot'] as Map)
            : null,
        createdAtMs: (m['created_at_ms'] as num?)?.toInt() ?? 0,
        attempts: (m['attempts'] as num?)?.toInt() ?? 0,
        failed: m['failed'] == true,
        error: m['error']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Gabungkan operasi baru ke antrean (murni, FIFO per transaksi):
/// - create + update  -> payload create diperbarui (satu operasi)
/// - create + delete  -> keduanya batal, antrean bersih
/// - update + update  -> payload digabung, snapshot asli dipertahankan
/// - update + delete  -> jadi delete
/// - delete + update  -> delete menang (transaksi memang mau hilang)
/// Niat baru user pada operasi gagal menghidupkannya lagi (failed reset).
List<TxOutboxOp> coalesceOps(List<TxOutboxOp> ops, TxOutboxOp next) {
  final i = ops.indexWhere((o) => o.txId == next.txId && o.orgId == next.orgId);
  if (i < 0) return [...ops, next];
  final cur = ops[i];
  final out = [...ops];
  switch ((cur.kind, next.kind)) {
    case (TxOpKind.create, TxOpKind.delete):
      out.removeAt(i);
      return out;
    case (TxOpKind.create, TxOpKind.update):
      out[i] = cur.copyWith(
        payload: {...cur.payload, ...next.payload},
        failed: false,
        attempts: 0,
        clearError: true,
      );
      return out;
    case (TxOpKind.update, TxOpKind.update):
      out[i] = cur.copyWith(
        payload: {...cur.payload, ...next.payload},
        failed: false,
        attempts: 0,
        clearError: true,
      );
      return out;
    case (TxOpKind.update, TxOpKind.delete):
      out[i] = cur.copyWith(
        kind: TxOpKind.delete,
        payload: const {},
        snapshot: cur.snapshot ?? next.snapshot,
        failed: false,
        attempts: 0,
        clearError: true,
      );
      return out;
    case (TxOpKind.delete, TxOpKind.update):
      return out;
    default:
      // create+create / delete+delete / delete+create id sama: yang
      // terakhir menang sebagai operasi tunggal di posisi lama.
      out[i] = next.copyWith(snapshot: next.snapshot ?? cur.snapshot);
      return out;
  }
}

SaasTransaction _txFromPayload(TxOutboxOp op) {
  final p = op.payload;
  return SaasTransaction(
    id: op.txId,
    orgId: op.orgId,
    type: (p['type'] ?? '').toString(),
    amount: (p['amount'] as num?)?.toDouble() ?? 0,
    walletId: p['wallet_id']?.toString(),
    toWalletId: p['to_wallet_id']?.toString(),
    category: p['category']?.toString(),
    note: p['note']?.toString(),
    date: p['date']?.toString(),
    code: p['code']?.toString(),
    createdAt: p['created_at']?.toString(),
    sourcePackage: p['source_package']?.toString(),
    sourceHash: p['source_hash']?.toString(),
    createdBy: p['created_by']?.toString(),
    title: p['title']?.toString(),
    tags: _tagsFromPayload(p['tags']),
    currency: p['currency']?.toString(),
    amountOriginal: (p['amount_original'] as num?)?.toDouble(),
    amountTo: (p['amount_to'] as num?)?.toDouble(),
    fxRate: (p['fx_rate'] as num?)?.toDouble(),
    feeAmount: (p['fee_amount'] as num?)?.toDouble(),
    updatedAt: p['updated_at']?.toString(),
  );
}

List<String>? _tagsFromPayload(dynamic v) {
  if (v is! List) return null;
  final out = [
    for (final t in v)
      if (t != null && t.toString().trim().isNotEmpty) t.toString().trim(),
  ];
  return out.isEmpty ? null : out;
}

SaasTransaction _applyUpdate(SaasTransaction t, Map<String, dynamic> p) {
  return SaasTransaction(
    id: t.id,
    orgId: t.orgId,
    type: p.containsKey('type') ? p['type'].toString() : t.type,
    amount: p.containsKey('amount')
        ? (p['amount'] as num).toDouble()
        : t.amount,
    walletId:
        p.containsKey('wallet_id') ? p['wallet_id']?.toString() : t.walletId,
    toWalletId: p.containsKey('to_wallet_id')
        ? p['to_wallet_id']?.toString()
        : t.toWalletId,
    category:
        p.containsKey('category') ? p['category']?.toString() : t.category,
    note: p.containsKey('note') ? p['note']?.toString() : t.note,
    date: p.containsKey('date') ? p['date']?.toString() : t.date,
    code: t.code,
    createdAt:
        p.containsKey('created_at') ? p['created_at']?.toString() : t.createdAt,
    sourcePackage: t.sourcePackage,
    sourceHash: t.sourceHash,
    createdBy: t.createdBy,
    title: p.containsKey('title') ? p['title']?.toString() : t.title,
    tags: p.containsKey('tags') ? _tagsFromPayload(p['tags']) : t.tags,
    currency:
        p.containsKey('currency') ? p['currency']?.toString() : t.currency,
    amountOriginal: p.containsKey('amount_original')
        ? (p['amount_original'] as num?)?.toDouble()
        : t.amountOriginal,
    amountTo: p.containsKey('amount_to')
        ? (p['amount_to'] as num?)?.toDouble()
        : t.amountTo,
    fxRate:
        p.containsKey('fx_rate') ? (p['fx_rate'] as num?)?.toDouble() : t.fxRate,
    feeAmount: p.containsKey('fee_amount')
        ? (p['fee_amount'] as num?)?.toDouble()
        : t.feeAmount,
    updatedAt:
        p.containsKey('updated_at') ? p['updated_at']?.toString() : t.updatedAt,
  );
}

/// Tempelkan antrean ke daftar server (optimistic UI): create pending
/// tampil, update pending mengubah baris, delete pending menyembunyikan.
/// [month] 'YYYY-MM' membatasi create yang masuk daftar bulan itu;
/// [walletId] membatasi create yang menyentuh dompet itu.
List<SaasTransaction> applyOutboxOverlay(
  List<SaasTransaction> server,
  List<TxOutboxOp> ops, {
  String? month,
  String? walletId,
}) {
  if (ops.isEmpty) return server;
  final byId = {for (final t in server) t.id: t};
  final out = [...server];
  for (final op in ops) {
    switch (op.kind) {
      case TxOpKind.delete:
        out.removeWhere((t) => t.id == op.txId);
      case TxOpKind.update:
        final i = out.indexWhere((t) => t.id == op.txId);
        if (i >= 0) out[i] = _applyUpdate(out[i], op.payload);
      case TxOpKind.create:
        if (byId.containsKey(op.txId)) break; // sudah di server
        final tx = _txFromPayload(op);
        if (month != null && !(tx.date ?? '').startsWith(month)) break;
        if (walletId != null &&
            tx.walletId != walletId &&
            tx.toWalletId != walletId) {
          break;
        }
        out.add(tx);
    }
  }
  out.sort((a, b) {
    final d = (b.date ?? '').compareTo(a.date ?? '');
    if (d != 0) return d;
    final c = (b.createdAt ?? '').compareTo(a.createdAt ?? '');
    if (c != 0) return c;
    return b.id.compareTo(a.id);
  });
  return out;
}

/// Delta saldo per dompet dari antrean (create penuh; update/delete
/// hanya bila snapshot ada). Transfer: -sumber +tujuan.
Map<String, double> pendingWalletDelta(
  List<TxOutboxOp> ops, {
  Map<String, String> walletCurrencies = const {},
}) {
  final delta = <String, double>{};
  void applyRow(Map<String, dynamic> r, double sign) {
    final legs = txWalletLegs(
      type: (r['type'] ?? '').toString(),
      amount: (r['amount'] as num?)?.toDouble() ?? 0,
      walletId: r['wallet_id']?.toString(),
      toWalletId: r['to_wallet_id']?.toString(),
      currency: r['currency']?.toString(),
      amountOriginal: (r['amount_original'] as num?)?.toDouble(),
      amountTo: (r['amount_to'] as num?)?.toDouble(),
      feeAmount: (r['fee_amount'] as num?)?.toDouble(),
      walletCurrencies: walletCurrencies,
    );
    legs.forEach((id, v) => delta[id] = (delta[id] ?? 0) + sign * v);
  }

  for (final op in ops) {
    switch (op.kind) {
      case TxOpKind.create:
        applyRow(op.payload, 1);
      case TxOpKind.delete:
        if (op.snapshot != null) applyRow(op.snapshot!, -1);
      case TxOpKind.update:
        if (op.snapshot != null) {
          applyRow(op.snapshot!, -1);
          applyRow({...op.snapshot!, ...op.payload}, 1);
        }
    }
  }
  return delta;
}

/// Delta agregat bulan (type, kategori, jumlah) untuk monthMix:
/// create menambah, delete snapshot mengurangi, update snapshot
/// mengurangi lama + menambah baru. [totalDelta] = perubahan jumlah tx.
({List<({String type, String category, double sum})> rows, int totalDelta})
    pendingMixDelta(List<TxOutboxOp> ops, String month, {String? walletId}) {
  final rows = <({String type, String category, double sum})>[];
  var totalDelta = 0;
  bool touchesWallet(Map<String, dynamic> r) =>
      walletId == null ||
      walletId.isEmpty ||
      r['wallet_id']?.toString() == walletId ||
      r['to_wallet_id']?.toString() == walletId;
  void addRow(Map<String, dynamic> r, double sign) {
    if (!touchesWallet(r)) return;
    if (!(r['date']?.toString() ?? '').startsWith(month)) return;
    rows.add((
      type: (r['type'] ?? '').toString(),
      category: (r['category'] ?? '').toString(),
      sum: sign * ((r['amount'] as num?)?.toDouble() ?? 0),
    ));
  }

  bool inMonth(Map<String, dynamic> r) =>
      (r['date']?.toString() ?? '').startsWith(month);
  for (final op in ops) {
    switch (op.kind) {
      case TxOpKind.create:
        addRow(op.payload, 1);
        if (inMonth(op.payload) && touchesWallet(op.payload)) totalDelta++;
      case TxOpKind.delete:
        if (op.snapshot != null) {
          addRow(op.snapshot!, -1);
          if (inMonth(op.snapshot!) && touchesWallet(op.snapshot!)) totalDelta--;
        }
      case TxOpKind.update:
        if (op.snapshot != null) {
          addRow(op.snapshot!, -1);
          addRow({...op.snapshot!, ...op.payload}, 1);
        }
    }
  }
  return (rows: rows, totalDelta: totalDelta);
}

enum SyncOutcome { done, retryLater, permanentFail }

/// Klasifikasi error sinkron (murni): jaringan & sesi kedaluwarsa =
/// coba lagi nanti; penolakan server lain = permanen (tandai gagal,
/// jangan retry membabi buta). Error tak dikenal = coba lagi (uang
/// lebih aman menunggu daripada dibuang), backoff membatasi spam.
SyncOutcome classifySyncError(Object e) {
  if (isNetworkError(e)) return SyncOutcome.retryLater;
  if (e is PostgrestException) {
    final code = e.code ?? '';
    if (code == 'PGRST301' || code == '401' || code.startsWith('08')) {
      return SyncOutcome.retryLater;
    }
    return SyncOutcome.permanentFail;
  }
  return SyncOutcome.retryLater;
}

typedef TxOpExecutor = Future<void> Function(TxOutboxOp op);

/// Mesin flush FIFO (murni dari sisi antrean, executor disuntik):
/// operasi gagal permanen ditandai + lanjut ke berikut; error
/// retryLater menghentikan flush (urutan dijaga) untuk dicoba lagi.
/// [onChanged] dipanggil sesudah tiap operasi berubah (persist).
Future<({List<TxOutboxOp> ops, bool stoppedForRetry})> runFlush(
  List<TxOutboxOp> ops,
  TxOpExecutor executor, {
  Future<void> Function(List<TxOutboxOp> ops)? onChanged,
}) async {
  var current = [...ops];
  var stopped = false;
  for (final op in ops) {
    if (op.failed) continue;
    try {
      await executor(op);
      current.removeWhere((o) => o.opId == op.opId);
      await onChanged?.call(current);
    } catch (e) {
      final outcome = classifySyncError(e);
      if (outcome == SyncOutcome.permanentFail) {
        current = [
          for (final o in current)
            if (o.opId == op.opId)
              o.copyWith(
                failed: true,
                attempts: o.attempts + 1,
                error: e.toString(),
              )
            else
              o,
        ];
        await onChanged?.call(current);
      } else {
        current = [
          for (final o in current)
            if (o.opId == op.opId)
              o.copyWith(attempts: o.attempts + 1, error: e.toString())
            else
              o,
        ];
        await onChanged?.call(current);
        stopped = true;
        break;
      }
    }
  }
  return (ops: current, stoppedForRetry: stopped);
}

/// Titipan nilai kolom baru (migration_40) saat server belum punya
/// kolomnya: data inti tetap masuk server (retry tanpa kolom baru),
/// nilai judul/tag/kurs/fee disimpan lokal per id transaksi dan
/// didorong menyusul begitu kolom ada. Tidak ada yang hilang
/// diam-diam; penanda [columnsMissing] bisa dibaca UI/diagnostik.
class TxNewFieldStash {
  static const _key = 'tx_new_fields_stash_v1';
  static const _missingKey = 'tx_new_columns_missing';

  static Future<Map<String, Map<String, dynamic>>> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return {};
      final m = jsonDecode(raw);
      if (m is! Map) return {};
      return {
        for (final e in m.entries)
          if (e.value is Map)
            e.key.toString(): Map<String, dynamic>.from(e.value as Map),
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> _save(Map<String, Map<String, dynamic>> m) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (m.isEmpty) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, jsonEncode(m));
      }
    } catch (e) {
      debugPrint('[tx_stash] tulis titipan gagal: $e');
    }
  }

  static Future<void> stash(String txId, Map<String, dynamic> values) async {
    final v = newTxColumnValues(values);
    if (v.isEmpty) return;
    final m = await _load();
    m[txId] = {...?m[txId], ...v};
    await _save(m);
    await markColumnsMissing(true);
  }

  static Future<bool> columnsMissing() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_missingKey) ?? false;
  }

  static Future<void> markColumnsMissing(bool missing) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_missingKey, missing);
    } catch (_) {}
  }

  /// Dorong titipan ke server. Kolom masih belum ada = titipan
  /// dipertahankan; transaksi sudah terhapus = titipan dibuang
  /// (barisnya memang tidak ada lagi). Best-effort, tidak melempar.
  static Future<void> flushStash() async {
    final m = await _load();
    if (m.isEmpty) return;
    final done = <String>[];
    for (final e in m.entries) {
      try {
        final rows = await SupabaseConfig.client
            .from('transactions')
            .update(e.value)
            .eq('id', e.key)
            .select('id');
        // Kosong = transaksi sudah dihapus; titipan tak relevan lagi.
        done.add(e.key);
        if ((rows as List).isNotEmpty) {
          await markColumnsMissing(false);
        }
      } on PostgrestException catch (err) {
        if (isMissingNewColumnError(err.code, err.message)) {
          await markColumnsMissing(true);
          break;
        }
        debugPrint('[tx_stash] dorong ${e.key} gagal: $err');
      } catch (err) {
        debugPrint('[tx_stash] dorong ${e.key} gagal: $err');
        break;
      }
    }
    if (done.isNotEmpty) {
      for (final id in done) {
        m.remove(id);
      }
      await _save(m);
    }
  }
}

class TxOutbox {
  static const _key = 'tx_outbox_v1';

  /// Naik tiap antrean berubah — banner + chip baris mendengarkan ini.
  static final revision = ValueNotifier<int>(0);

  static List<TxOutboxOp> _cache = const [];
  static bool _loaded = false;
  static bool _flushing = false;
  static Timer? _retryTimer;
  static int _backoffStep = 0;
  static bool _listening = false;

  static List<TxOutboxOp> get cached => _cache;
  static int get pendingCount => _cache.where((o) => !o.failed).length;
  static int get failedCount => _cache.where((o) => o.failed).length;
  static Set<String> get pendingTxIds =>
      {for (final o in _cache) if (!o.failed) o.txId};
  static Set<String> get failedTxIds =>
      {for (final o in _cache) if (o.failed) o.txId};
  static List<TxOutboxOp> opsForOrg(String orgId) =>
      [for (final o in _cache) if (o.orgId == orgId) o];
  static bool hasOpFor(String txId) => _cache.any((o) => o.txId == txId);

  static Future<List<TxOutboxOp>> load() async {
    if (_loaded) return _cache;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        _cache = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((m) => TxOutboxOp.tryFromJson(Map<String, dynamic>.from(m)))
            .whereType<TxOutboxOp>()
            .toList();
      }
    } catch (e) {
      debugPrint('[tx_outbox] baca antrean gagal: $e');
      _cache = const [];
    }
    _loaded = true;
    revision.value++;
    return _cache;
  }

  static Future<void> _save(List<TxOutboxOp> ops) async {
    _cache = ops;
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final o in ops) o.toJson()]),
      );
    } catch (e) {
      // Antrean gagal persisten = data berisiko; jangan diam.
      debugPrint('[tx_outbox] tulis antrean gagal: $e');
    }
  }

  /// Mulai pemantauan: muat antrean, flush, dan flush lagi tiap
  /// koneksi dinyatakan kembali (netOnline pasif dari panggilan nyata).
  static void start() {
    unawaited(load().then((_) => flush()));
    if (_listening) return;
    _listening = true;
    netOnline.addListener(() {
      if (netOnline.value) unawaited(flush());
    });
  }

  static Future<void> enqueue(TxOutboxOp op) async {
    await load();
    await _save(coalesceOps(_cache, op));
    unawaited(flush());
  }

  static TxOutboxOp newOp({
    required TxOpKind kind,
    required String orgId,
    required String txId,
    Map<String, dynamic> payload = const {},
    Map<String, dynamic>? snapshot,
  }) =>
      TxOutboxOp(
        opId: const Uuid().v4(),
        kind: kind,
        orgId: orgId,
        txId: txId,
        payload: payload,
        snapshot: snapshot,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      );

  /// User membuang operasi gagal secara sadar (dari banner/dialog).
  static Future<void> discard(String opId) async {
    await load();
    await _save([for (final o in _cache) if (o.opId != opId) o]);
  }

  /// User minta coba lagi operasi gagal.
  static Future<void> retryFailed() async {
    await load();
    await _save([
      for (final o in _cache)
        o.failed ? o.copyWith(failed: false, attempts: 0, clearError: true) : o,
    ]);
    _backoffStep = 0;
    await flush();
  }

  static void _scheduleRetry() {
    _retryTimer?.cancel();
    const steps = [15, 30, 60, 120, 300];
    final idx = _backoffStep >= steps.length ? steps.length - 1 : _backoffStep;
    final secs = steps[idx];
    if (_backoffStep < steps.length - 1) _backoffStep++;
    _retryTimer = Timer(Duration(seconds: secs), () => unawaited(flush()));
  }

  static Future<void> flush() async {
    if (_flushing) return;
    await load();
    if (pendingCount == 0) {
      await TxNewFieldStash.flushStash();
      return;
    }
    _flushing = true;
    try {
      await TxNewFieldStash.flushStash();
      final result = await runFlush(_cache, _executeOnServer, onChanged: _save);
      if (result.stoppedForRetry) {
        _scheduleRetry();
      } else {
        _backoffStep = 0;
        _retryTimer?.cancel();
      }
    } finally {
      _flushing = false;
    }
  }


  /// Insert toleran kolom baru belum ada: retry tanpa kolom baru,
  /// nilai barunya dititipkan lokal (TxNewFieldStash).
  static Future<void> _insertTx(
    SupabaseClient client,
    String txId,
    Map<String, dynamic> payload,
  ) async {
    try {
      await client.from('transactions').insert({...payload, 'id': txId});
    } on PostgrestException catch (e) {
      if (!isMissingNewColumnError(e.code, e.message)) rethrow;
      await TxNewFieldStash.stash(txId, payload);
      await client
          .from('transactions')
          .insert({...stripNewTxColumns(payload), 'id': txId});
    }
  }

  static Future<dynamic> _updateTx(SupabaseClient client, TxOutboxOp op) async {
    try {
      return await client
          .from('transactions')
          .update(op.payload)
          .eq('id', op.txId)
          .eq('org_id', op.orgId)
          .select('id');
    } on PostgrestException catch (e) {
      if (!isMissingNewColumnError(e.code, e.message)) rethrow;
      await TxNewFieldStash.stash(op.txId, op.payload);
      return client
          .from('transactions')
          .update(stripNewTxColumns(op.payload))
          .eq('id', op.txId)
          .eq('org_id', op.orgId)
          .select('id');
    }
  }

  static Future<void> _executeOnServer(TxOutboxOp op) async {
    final client = SupabaseConfig.client;
    try {
      switch (op.kind) {
        case TxOpKind.create:
          // Idempoten: baris dengan id client ini sudah di server
          // (insert pertama sebenarnya sampai, responsnya hilang).
          final existing = await client
              .from('transactions')
              .select('id,code')
              .eq('id', op.txId)
              .maybeSingle();
          if (existing != null) {
            markOnline();
            return;
          }
          try {
            await _insertTx(client, op.txId, op.payload);
          } on PostgrestException catch (e) {
            if (e.code == '23505') {
              // Konflik unik: id sama (sudah masuk) atau source_hash
              // sama (auto-track sudah tercatat jalur lain) = selesai.
              final byId = await client
                  .from('transactions')
                  .select('id')
                  .eq('id', op.txId)
                  .maybeSingle();
              if (byId != null) {
                markOnline();
                return;
              }
              final hash = op.payload['source_hash']?.toString();
              if (hash != null && hash.isNotEmpty) {
                final byHash = await client
                    .from('transactions')
                    .select('id')
                    .eq('org_id', op.orgId)
                    .eq('source_hash', hash)
                    .maybeSingle();
                if (byHash != null) {
                  markOnline();
                  return;
                }
              }
            }
            rethrow;
          }
          markOnline();
          // Nomor TX menyusul seperti jalur online; gagal = backfill.
          if (op.payload['code'] == null) {
            try {
              final minted = await client.rpc(
                'mint_tx_code',
                params: {'p_org_id': op.orgId},
              );
              await client
                  .from('transactions')
                  .update({'code': minted.toString()})
                  .eq('id', op.txId);
            } catch (e) {
              // best-effort: kode TX menyusul via backfillMissingCodes.
              debugPrint('[tx_outbox] mint code gagal: $e');
            }
          }
        case TxOpKind.update:
          final rows = await _updateTx(client, op);
          markOnline();
          if ((rows as List).isEmpty) {
            // Baris sudah tidak ada di server (dihapus perangkat lain):
            // konflik nyata, tandai gagal agar user yang memutuskan.
            throw const PostgrestException(
              message: 'transaksi tidak ditemukan di server',
              code: 'TX_GONE',
            );
          }
        case TxOpKind.delete:
          await client
              .from('transactions')
              .delete()
              .eq('id', op.txId)
              .eq('org_id', op.orgId);
          markOnline();
      }
    } catch (e) {
      if (isNetworkError(e)) markOffline();
      rethrow;
    }
  }
}
