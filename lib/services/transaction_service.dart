import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ssr_space/services/month.dart';
import 'package:ssr_space/services/month_figures.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/space_service.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/tx_outbox.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Payload INSERT transaksi. `date` tidak boleh null eksplisit:
/// kolom `date date not null default current_date` hanya apply bila key diomit.
/// `createdAt` opsional (ISO 'YYYY-MM-DDTHH:MM:SS'): diisi hanya bila user
/// memilih jam di sheet input; null berarti kolom diomit (server pakai now()).
Map<String, dynamic> txInsertPayload({
  required String orgId,
  required String type,
  required double amount,
  String? walletId,
  String? toWalletId,
  String? category,
  String? note,
  String? code,
  String? date,
  String? createdAt,
  String? sourcePackage,
  String? sourceHash,
  String? createdBy,
  String? title,
  List<String>? tags,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? fxRate,
  double? feeAmount,
  DateTime? now,
}) {
  final row = <String, dynamic>{
    'org_id': orgId,
    'type': type,
    'amount': amount,
    'wallet_id': walletId,
    'to_wallet_id': toWalletId,
    'category': category,
    'note': note,
    'code': code,
    'date': date ?? _ymd(now ?? DateTime.now()),
    'source_package': sourcePackage,
    'source_hash': sourceHash,
    'created_by': createdBy,
  };
  if (createdAt != null) row['created_at'] = createdAt;
  // Field baru hanya dikirim bila non-null: server pra-migration_40
  // tidak menerima kolom yang belum ada untuk transaksi biasa.
  _putNewFields(row,
      title: title,
      tags: tags,
      currency: currency,
      amountOriginal: amountOriginal,
      amountTo: amountTo,
      fxRate: fxRate,
      feeAmount: feeAmount);
  return row;
}

/// Tulis field baru ke payload. [clear] = nama kolom yang sengaja
/// di-NULL-kan saat edit (mengosongkan judul/tag/fee/dll); tanpa itu
/// null berarti key diomit (kolom server tidak diubah).
void _putNewFields(
  Map<String, dynamic> row, {
  String? title,
  List<String>? tags,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? fxRate,
  double? feeAmount,
  Set<String> clear = const {},
}) {
  void put(String key, dynamic value) {
    if (value != null) {
      row[key] = value;
    } else if (clear.contains(key)) {
      row[key] = null;
    }
  }

  put('title', (title == null || title.trim().isEmpty) ? null : title.trim());
  put('tags', sanitizeTags(tags));
  put('currency',
      (currency == null || currency.trim().isEmpty)
          ? null
          : currency.trim().toUpperCase());
  put('amount_original', amountOriginal);
  put('amount_to', amountTo);
  put('fx_rate', fxRate);
  put('fee_amount', feeAmount);
}

/// Payload UPDATE. `date`/`createdAt` null → key diomit (kolom tidak diubah,
/// bukan di-NULL-kan).
Map<String, dynamic> txUpdatePayload({
  required String type,
  required double amount,
  String? walletId,
  String? toWalletId,
  String? category,
  String? note,
  String? date,
  String? createdAt,
  String? title,
  List<String>? tags,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? fxRate,
  double? feeAmount,
  Set<String> clearNewFields = const {},
}) {
  final row = <String, dynamic>{
    'type': type,
    'amount': amount,
    'wallet_id': walletId,
    'to_wallet_id': toWalletId,
    'category': category,
    'note': note,
  };
  if (date != null) row['date'] = date;
  if (createdAt != null) row['created_at'] = createdAt;
  _putNewFields(row,
      title: title,
      tags: tags,
      currency: currency,
      amountOriginal: amountOriginal,
      amountTo: amountTo,
      fxRate: fxRate,
      feeAmount: feeAmount,
      clear: clearNewFields);
  return row;
}

/// Ukuran halaman riwayat (Batch 2 Sprint). Satu order deterministik
/// (date DESC, created_at DESC) dipakai semua halaman supaya tak loncat.
const txPageSize = 100;

/// Kolom yang dipakai list + detail (TxRow + sheet detail): semua
/// kecuali `source_hash` (hash dedup internal, tak pernah tampil).
/// Daftar eksplisit supaya kolom baru di server tak ikut membebani
/// payload. `id`/`org_id`/`amount` wajib ada — [SaasTransaction.fromMap]
/// melempar bila hilang dan [SaasTransaction.tryFromMap] membuang baris.
const txListColumnsLegacy =
    'id,org_id,type,amount,wallet_id,to_wallet_id,category,note,date,code,'
    'created_at,source_package,created_by';

/// Kolom list sesudah migration_40 (judul/tag/kurs/fee ikut tampil).
const txListColumns =
    '$txListColumnsLegacy,title,tags,currency,amount_original,amount_to,'
    'fx_rate,fee_amount,updated_at';

const _txListColumns = txListColumns;

/// Jalankan query list; server pra-migration_40 (kolom baru belum
/// ada) -> ulangi sekali dengan kolom lama, app tetap jalan.
Future<dynamic> _fetchTxList(
  Future<dynamic> Function(String columns) run,
) async {
  try {
    return await run(_txListColumns);
  } on PostgrestException catch (e) {
    if (!isMissingNewColumnError(e.code, e.message)) rethrow;
    await TxNewFieldStash.markColumnsMissing(true);
    return run(txListColumnsLegacy);
  }
}

/// Kolom agregat listRange: hanya yang dipakai insight/darurat/goal/
/// tabungan (type/category/amount/date) + kolom wajib tryFromMap.
const _txAggColumns = 'id,org_id,type,category,amount,date';

/// True bila kemungkinan masih ada halaman berikut (yang datang penuh).
/// Murni Dart — dasar infinite scroll, bisa di-test tanpa backend.
bool txPageHasMore(int fetched, int limit) => fetched >= limit;

/// Tempel antrean offline org ini ke daftar server (P0-2).
Future<List<SaasTransaction>> _overlay(
  String orgId,
  List<SaasTransaction> server, {
  String? month,
  String? walletId,
}) async {
  await TxOutbox.load();
  return applyOutboxOverlay(
    server,
    TxOutbox.opsForOrg(orgId),
    month: month,
    walletId: walletId,
  );
}

/// Snapshot baris dari cache bulan ini/lalu (best-effort) untuk delta
/// saldo/agregat operasi update/delete offline.
Future<Map<String, dynamic>?> _cachedSnapshot(String orgId, String id) async {
  final now = DateTime.now();
  for (final back in [0, 1]) {
    final d = DateTime(now.year, now.month - back);
    final month =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
    final cached = await readTxCache(orgId, month);
    if (cached == null) continue;
    for (final row in cached) {
      if (row['id']?.toString() == id) return row;
    }
  }
  return null;
}

class TransactionService {
  Future<List<SaasTransaction>> list(String orgId) async {
    try {
      final rows = await SupabaseConfig.client
          .from('transactions')
          .select()
          .eq('org_id', orgId)
          .order('date', ascending: false)
          .order('created_at', ascending: false)
          .limit(100);
      return await _overlay(
        orgId,
        List<Map<String, dynamic>>.from(rows)
            .map(SaasTransaction.tryFromMap)
            .whereType<SaasTransaction>()
            .toList(),
      );
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      final pending = await _overlay(orgId, const []);
      if (pending.isNotEmpty) return pending;
      rethrow;
    }
  }

  Future<List<SaasTransaction>> listMonth(String orgId, String month) async {
    try {
      final rows = await _fetchTxList(
        (cols) => SupabaseConfig.client
            .from('transactions')
            .select(cols)
            .eq('org_id', orgId)
            .gte('date', monthStart(month))
            .lt('date', monthEnd(month))
            .order('date', ascending: false)
            .order('created_at', ascending: false)
            .limit(200),
      );
      markOnline();
      unawaited(writeTxCache(orgId, month, List<dynamic>.from(rows)));
      return await _overlay(
        orgId,
        List<Map<String, dynamic>>.from(rows)
            .map(SaasTransaction.tryFromMap)
            .whereType<SaasTransaction>()
            .toList(),
        month: month,
      );
    } catch (e) {
      // Offline: sodorkan cache terakhir; tanpa cache = lempar asli.
      if (!isNetworkError(e)) rethrow;
      markOffline();
      final cached = await readTxCache(orgId, month);
      if (cached != null) {
        return await _overlay(
          orgId,
          cached
              .map(SaasTransaction.tryFromMap)
              .whereType<SaasTransaction>()
              .toList(),
          month: month,
        );
      }
      // Tanpa cache pun catatan offline bulan ini tetap tampil.
      final pending = await _overlay(orgId, const [], month: month);
      if (pending.isNotEmpty) return pending;
      rethrow;
    }
  }

  /// Semua transaksi yang menyentuh satu dompet (sumber atau tujuan
  /// transfer), terbaru dulu. Dasar layar riwayat per dompet.
  Future<List<SaasTransaction>> listByWallet(
    String orgId,
    String walletId,
  ) async {
    try {
      final rows = await SupabaseConfig.client
          .from('transactions')
          .select()
          .eq('org_id', orgId)
          .or('wallet_id.eq.$walletId,to_wallet_id.eq.$walletId')
          .order('date', ascending: false)
          .order('created_at', ascending: false)
          .limit(200);
      return await _overlay(
        orgId,
        List<Map<String, dynamic>>.from(rows)
            .map(SaasTransaction.tryFromMap)
            .whereType<SaasTransaction>()
            .toList(),
        walletId: walletId,
      );
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      final pending = await _overlay(orgId, const [], walletId: walletId);
      if (pending.isNotEmpty) return pending;
      rethrow;
    }
  }

  /// Satu halaman bulan berjalan (untuk infinite scroll).
  ///
  /// Keyset pagination via [after] (fix #9): offset `.range()` rawan drift —
  /// insert baru saat scroll menggeser baris sehingga duplikat/terlewat.
  /// Kursor = item terakhir halaman sebelumnya; order (date, created_at, id)
  /// DESC dengan id sebagai tiebreaker deterministik.
  /// [type]: bila diisi ('in'/'out'), hanya baris tipe itu — dipakai
  /// sheet rincian hero Beranda supaya tak terbatas 100 baris halaman.
  Future<List<SaasTransaction>> listMonthPage(
    String orgId,
    String month, {
    SaasTransaction? after,
    int limit = txPageSize,
    String? type,
  }) async {
    try {
      final ad = after?.date;
      final ac = after?.createdAt;
      final rows = await _fetchTxList((cols) {
        var q = SupabaseConfig.client
            .from('transactions')
            .select(cols)
            .eq('org_id', orgId)
            .gte('date', monthStart(month))
            .lt('date', monthEnd(month));
        if (type != null && type.isNotEmpty) q = q.eq('type', type);
        if (after != null && ad != null && ac != null) {
          // Baris SETELAH kursor dalam order DESC.
          q = q.or('date.lt.$ad,'
              'and(date.eq.$ad,created_at.lt.$ac),'
              'and(date.eq.$ad,created_at.eq.$ac,id.lt.${after.id})');
        }
        return q
            .order('date', ascending: false)
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .limit(limit);
      });
      markOnline();
      // Cache hanya halaman pertama (tampilan awal offline).
      if (after == null) {
        unawaited(writeTxCache(orgId, month, List<dynamic>.from(rows)));
      }
      final page = List<Map<String, dynamic>>.from(rows)
          .map(SaasTransaction.tryFromMap)
          .whereType<SaasTransaction>()
          .toList();
      if (after != null) return page;
      final merged = await _overlay(orgId, page, month: month);
      if (type == null || type.isEmpty) return merged;
      return [for (final t in merged) if (t.type == type) t];
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      // Offline: halaman lanjutan tak ada → list kosong (hasMore padam
      // di pemanggil bila tanpa cache); halaman pertama pakai cache.
      if (after != null) return [];
      final cached = await readTxCache(orgId, month);
      final base = cached == null
          ? const <SaasTransaction>[]
          : cached
              .map(SaasTransaction.tryFromMap)
              .whereType<SaasTransaction>()
              .toList();
      final merged = await _overlay(orgId, base, month: month);
      if (merged.isNotEmpty) {
        if (type == null || type.isEmpty) return merged;
        return [for (final t in merged) if (t.type == type) t];
      }
      rethrow;
    }
  }

  /// Tanggal-tanggal terbaru saja (kolom date, tanpa nominal).
  /// Dasar streak harian: ringan, tanpa nominal, tanpa upload tambahan.
  Future<List<DateTime>> listDates(String orgId, {int limit = 120}) async {
    final rows = await SupabaseConfig.client
        .from('transactions')
        .select('date')
        .eq('org_id', orgId)
        .order('date', ascending: false)
        .limit(limit);
    return [
      for (final r in List<Map<String, dynamic>>.from(rows))
        DateTime.tryParse((r['date'] ?? '').toString()),
    ].whereType<DateTime>().toList();
  }

  /// Rentang tanggal (untuk insight mingguan). Fail-open di pemanggil:
  /// gagal = kartu sembunyi, bukan error.
  Future<List<SaasTransaction>> listRange(
    String orgId,
    String startYmd,
    String endYmd, {
    int limit = 300,
  }) async {
    final rows = await SupabaseConfig.client
        .from('transactions')
        .select(_txAggColumns)
        .eq('org_id', orgId)
        .gte('date', startYmd)
        .lt('date', endYmd)
        .order('date', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(rows)
        .map(SaasTransaction.tryFromMap).whereType<SaasTransaction>()
        .toList();
  }

  /// Halaman daftar rentang tanggal (kolom list lengkap, untuk Beranda
  /// pill day/week/year/custom + sheet hero). Cermin listMonthPage
  /// dengan batas tanggal, tanpa cache bulan (cache Beranda hanya
  /// keyed-bulan, dipakai jalur month saja).
  Future<List<SaasTransaction>> listRangePage(
    String orgId,
    String startYmd,
    String endYmd, {
    int limit = txPageSize,
    String? type,
  }) async {
    final rows = await _fetchTxList((cols) {
      var q = SupabaseConfig.client
          .from('transactions')
          .select(cols)
          .eq('org_id', orgId)
          .gte('date', startYmd)
          .lt('date', endYmd);
      if (type != null && type.isNotEmpty) q = q.eq('type', type);
      return q
          .order('date', ascending: false)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit);
    });
    return List<Map<String, dynamic>>.from(rows)
        .map(SaasTransaction.tryFromMap)
        .whereType<SaasTransaction>()
        .toList();
  }

  /// Jendela terbaru (untuk auto-gabung transfer): tanpa filter bulan,
  /// dibatasi 100 baris. Dasar `_tryAutoMerge` — bukan untuk UI.
  Future<List<SaasTransaction>> listSince(String orgId, DateTime since) async {
    final rows = await SupabaseConfig.client
        .from('transactions')
        .select()
        .eq('org_id', orgId)
        .gte('created_at', since.toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows)
        .map(SaasTransaction.tryFromMap).whereType<SaasTransaction>()
        .toList();
  }

  /// Agregat sebulan per (jenis, kategori) via RPC month_mix
  /// (migration_18). [walletId] null = semua (transfer ikut bila salah
  /// satu kaki cocok, selaras filterByWallet). Melempar bila RPC tak ada
  /// atau gagal → pemanggil fallback listMonth + mixRowsFromTx.
  /// Agregat server + delta antrean offline bulan ini (P0-2), supaya
  /// hero Beranda ikut menghitung catatan yang belum tersinkron.
  Future<({List<MonthMixRow> rows, int totalN})> _mixAdjusted(
    String orgId,
    String month,
    ({List<MonthMixRow> rows, int totalN}) base, {
    String? walletId,
  }) async {
    await TxOutbox.load();
    final ops = TxOutbox.opsForOrg(orgId);
    if (ops.isEmpty) return base;
    final delta = pendingMixDelta(ops, month, walletId: walletId);
    if (delta.rows.isEmpty && delta.totalDelta == 0) return base;
    return (
      rows: [
        ...base.rows,
        for (final r in delta.rows)
          MonthMixRow(type: r.type, category: r.category, sum: r.sum),
      ],
      totalN: base.totalN + delta.totalDelta,
    );
  }

  Future<({List<MonthMixRow> rows, int totalN})> monthMix(
    String orgId,
    String month, {
    String? walletId,
  }) async {
    try {
      final res = await SupabaseConfig.client.rpc(
        'month_mix',
        params: {
          'p_org_id': orgId,
          'p_month': month,
          if (walletId != null && walletId.isNotEmpty) 'p_wallet': walletId,
        },
      );
      markOnline();
      // NICE-TO-HAVE #N3: validasi tipe sebelum cast — RPC yang me-return
      // null/array tidak lagi TypeError mentah, melainkan fallback cache.
      final m = res is Map ? Map<String, dynamic>.from(res) : null;
      if (m == null) {
        final cached = await readMixCache(orgId, month, walletId);
        if (cached != null) {
          return await _mixAdjusted(orgId, month, _mixFromMap(cached), walletId: walletId);
        }
        throw StateError('month_mix: respons RPC bukan Map');
      }
      unawaited(writeMixCache(orgId, month, walletId, m));
      return await _mixAdjusted(orgId, month, _mixFromMap(m), walletId: walletId);
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      final cached = await readMixCache(orgId, month, walletId);
      if (cached != null) {
        return await _mixAdjusted(orgId, month, _mixFromMap(cached), walletId: walletId);
      }
      // Tanpa cache: agregat dari antrean saja lebih jujur daripada error.
      final only = await _mixAdjusted(
        orgId,
        month,
        (rows: const <MonthMixRow>[], totalN: 0),
        walletId: walletId,
      );
      if (only.rows.isNotEmpty) return only;
      rethrow;
    }
  }

  ({List<MonthMixRow> rows, int totalN}) _mixFromMap(
    Map<String, dynamic> m,
  ) {
    final raw = m['rows'] is List ? (m['rows'] as List) : const [];
    return (
      rows: [
        for (final r in raw)
          if (r is Map) MonthMixRow.fromMap(Map<String, dynamic>.from(r)),
      ],
      totalN: (m['total_n'] as num?)?.toInt() ?? 0,
    );
  }

  /// Satu transaksi by id (untuk sheet koreksi instan). Null bila tak ada.
  Future<SaasTransaction?> getById(String orgId, String id) async {
    await TxOutbox.load();
    SaasTransaction? pending;
    for (final t in applyOutboxOverlay(const [], TxOutbox.opsForOrg(orgId))) {
      if (t.id == id) pending = t;
    }
    try {
      final row = await SupabaseConfig.client
          .from('transactions')
          .select()
          .eq('org_id', orgId)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return pending;
      final server = SaasTransaction.fromMap(Map<String, dynamic>.from(row));
      final merged =
          applyOutboxOverlay([server], TxOutbox.opsForOrg(orgId));
      return merged.isEmpty ? null : merged.first;
    } catch (e) {
      if (!isNetworkError(e) || pending == null) rethrow;
      markOffline();
      return pending;
    }
  }

  Future<String> mintCode(String orgId) async {
    final res = await SupabaseConfig.client.rpc(
      'mint_tx_code',
      params: {'p_org_id': orgId},
    );
    return res.toString();
  }

  /// Insert toleran server pra-migration_40: kolom baru belum ada ->
  /// retry tanpa kolom baru + nilai barunya dititipkan lokal.
  Future<Map<String, dynamic>> _insertRow(
    String clientId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final row = await SupabaseConfig.client
          .from('transactions')
          .insert({...payload, 'id': clientId})
          .select('id')
          .single();
      if (newTxColumnValues(payload).isNotEmpty) {
        await TxNewFieldStash.markColumnsMissing(false);
        unawaited(TxNewFieldStash.flushStash());
      }
      return Map<String, dynamic>.from(row);
    } on PostgrestException catch (e) {
      if (!isMissingNewColumnError(e.code, e.message)) rethrow;
      await TxNewFieldStash.stash(clientId, payload);
      final row = await SupabaseConfig.client
          .from('transactions')
          .insert({...stripNewTxColumns(payload), 'id': clientId})
          .select('id')
          .single();
      return Map<String, dynamic>.from(row);
    }
  }

  /// Insert dulu (code nullable), baru mint + update, supaya nomor TX tidak
  /// terbakar bila insert gagal (duplikat hash, RLS, dll). Celah app-mati
  /// di antaranya ditutup oleh backfillMissingCodes() tiap start.
  Future<String> add({
    required String orgId,
    required String type,
    required double amount,
    String? walletId,
    String? toWalletId,
    String? category,
    String? note,
    String? code,
    String? date,
    String? createdAt,
    String? sourcePackage,
    String? sourceHash,
    String? title,
    List<String>? tags,
    String? currency,
    double? amountOriginal,
    double? amountTo,
    double? fxRate,
    double? feeAmount,
  }) async {
    if (amount <= 0) throw ArgumentError('amount harus > 0');
    if ((feeAmount ?? 0) < 0) throw ArgumentError('feeAmount harus >= 0');
    if (amountTo != null && amountTo <= 0) {
      throw ArgumentError('amountTo harus > 0');
    }
    // Id dari client (uuid): retry sinkron memakai id yang sama,
    // jadi insert yang sebenarnya sampai tidak pernah dobel (P0-2).
    final clientId = const Uuid().v4();
    final payload = txInsertPayload(
      orgId: orgId,
      type: type,
      amount: amount,
      walletId: walletId,
      toWalletId: toWalletId,
      category: category,
      note: note,
      code: code,
      date: date,
      createdAt: createdAt,
      sourcePackage: sourcePackage,
      sourceHash: sourceHash,
      createdBy: SupabaseConfig.client.auth.currentUser?.id,
      title: title,
      tags: tags,
      currency: currency,
      amountOriginal: amountOriginal,
      amountTo: amountTo,
      fxRate: fxRate,
      feeAmount: feeAmount,
    );
    Map<String, dynamic> row;
    try {
      row = await _insertRow(clientId, payload);
    } on PostgrestException catch (e) {
      // Mode bendahara: member ditolak RLS (bukan error teknis).
      if (e.code == '42501') throw SpaceException(tr('sp_only_treasurer'));
      rethrow;
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      // Offline: masuk antrean persisten, tampil optimistic dengan
      // chip menunggu sinkron; sinkron otomatis saat online.
      markOffline();
      payload['created_at'] ??= DateTime.now().toIso8601String();
      await TxOutbox.enqueue(
        TxOutbox.newOp(
          kind: TxOpKind.create,
          orgId: orgId,
          txId: clientId,
          payload: payload,
        ),
      );
      WalletCache.invalidate();
      return clientId;
    }
    final id = row['id'].toString();
    WalletCache.invalidate();
    if (code != null) return id;
    try {
      final minted = await mintCode(orgId);
      await SupabaseConfig.client
          .from('transactions')
          .update({'code': minted})
          .eq('id', id);
    } catch (_) {
      // kode nomor opsional, transaksi tetap tersimpan
    }
    return id;
  }

  /// Backfill kode TX yang kosong (NICE-TO-HAVE #N2).
  /// Menutup celah non-atomik add(): app terbunuh antara insert & mint code
  /// meninggalkan baris permanen tanpa code. Urutan insert-first dipertahankan
  /// (nomor TX tidak terbakar bila insert gagal); yang tertinggal diisi di sini.
  /// Best-effort per baris, cap 100/start agar startup tetap ringan.
  Future<void> backfillMissingCodes(String orgId) async {
    final rows = await SupabaseConfig.client
        .from('transactions')
        .select('id')
        .eq('org_id', orgId)
        .isFilter('code', null)
        .limit(100);
    for (final r in (rows as List)) {
      final id = (r as Map)['id']?.toString();
      if (id == null || id.isEmpty) continue;
      try {
        final minted = await mintCode(orgId);
        await SupabaseConfig.client
            .from('transactions')
            .update({'code': minted})
            .eq('id', id);
      } catch (e) {
        // best-effort: baris ini dilewati, dicoba lagi di start berikutnya
        debugPrint('[backfill] skip $id: $e');
      }
    }
  }

  Future<void> update({
    required String id,
    required String orgId,
    required String type,
    required double amount,
    String? walletId,
    String? toWalletId,
    String? category,
    String? note,
    String? date,
    String? createdAt,
    String? title,
    List<String>? tags,
    String? currency,
    double? amountOriginal,
    double? amountTo,
    double? fxRate,
    double? feeAmount,
    Set<String> clearNewFields = const {},
  }) async {
    if (amount <= 0) throw ArgumentError('amount harus > 0');
    if ((feeAmount ?? 0) < 0) throw ArgumentError('feeAmount harus >= 0');
    if (amountTo != null && amountTo <= 0) {
      throw ArgumentError('amountTo harus > 0');
    }
    final payload = txUpdatePayload(
      type: type,
      amount: amount,
      walletId: walletId,
      toWalletId: toWalletId,
      category: category,
      note: note,
      date: date,
      createdAt: createdAt,
      title: title,
      tags: tags,
      currency: currency,
      amountOriginal: amountOriginal,
      amountTo: amountTo,
      fxRate: fxRate,
      feeAmount: feeAmount,
      clearNewFields: clearNewFields,
    );
    await TxOutbox.load();
    if (TxOutbox.hasOpFor(id)) {
      // Belum tersinkron: gabungkan ke operasi antrean (create pending
      // cukup diperbarui payload-nya, tanpa operasi kedua).
      await TxOutbox.enqueue(
        TxOutbox.newOp(
          kind: TxOpKind.update,
          orgId: orgId,
          txId: id,
          payload: payload,
        ),
      );
      WalletCache.invalidate();
      return;
    }
    try {
      final rows = await _updateRow(id, orgId, payload);
      if ((rows as List).isEmpty) {
        // Dihapus perangkat lain: jangan sukses diam-diam.
        throw const PostgrestException(
          message: 'transaksi tidak ditemukan di server',
          code: 'TX_GONE',
        );
      }
      WalletCache.invalidate();
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw SpaceException(tr('sp_only_treasurer'));
      rethrow;
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      await TxOutbox.enqueue(
        TxOutbox.newOp(
          kind: TxOpKind.update,
          orgId: orgId,
          txId: id,
          payload: payload,
          snapshot: await _cachedSnapshot(orgId, id),
        ),
      );
      WalletCache.invalidate();
    }
  }

  /// Update toleran server pra-migration_40 (retry tanpa kolom baru
  /// + titip lokal). Kembalikan baris yang kena update.
  Future<dynamic> _updateRow(
    String id,
    String orgId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final rows = await SupabaseConfig.client
          .from('transactions')
          .update(payload)
          .eq('id', id)
          .eq('org_id', orgId)
          .select('id');
      if (newTxColumnValues(payload).isNotEmpty) {
        await TxNewFieldStash.markColumnsMissing(false);
        unawaited(TxNewFieldStash.flushStash());
      }
      return rows;
    } on PostgrestException catch (e) {
      if (!isMissingNewColumnError(e.code, e.message)) rethrow;
      await TxNewFieldStash.stash(id, payload);
      return SupabaseConfig.client
          .from('transactions')
          .update(stripNewTxColumns(payload))
          .eq('id', id)
          .eq('org_id', orgId)
          .select('id');
    }
  }

  Future<void> delete(String id, String orgId) async {
    await TxOutbox.load();
    if (TxOutbox.hasOpFor(id)) {
      // Create pending + hapus = batal total; update pending + hapus
      // = antre delete. Coalesce yang memutuskan.
      await TxOutbox.enqueue(
        TxOutbox.newOp(
          kind: TxOpKind.delete,
          orgId: orgId,
          txId: id,
          snapshot: await _cachedSnapshot(orgId, id),
        ),
      );
      WalletCache.invalidate();
      return;
    }
    try {
      await SupabaseConfig.client
          .from('transactions')
          .delete()
          .eq('id', id)
          .eq('org_id', orgId);
      WalletCache.invalidate();
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw SpaceException(tr('sp_only_treasurer'));
      rethrow;
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      markOffline();
      await TxOutbox.enqueue(
        TxOutbox.newOp(
          kind: TxOpKind.delete,
          orgId: orgId,
          txId: id,
          snapshot: await _cachedSnapshot(orgId, id),
        ),
      );
      WalletCache.invalidate();
    }
  }
}
