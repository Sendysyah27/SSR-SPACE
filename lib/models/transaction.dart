import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Transaksi satu baris. Field fondasi entry sheet (migration_40)
/// semua nullable + parse toleran: baris lama/server pra-migrasi
/// menghasilkan null, bukan crash. Semantik: lihat tx_entry_logic.
class SaasTransaction {
  final String id;
  final String orgId;
  final String type;
  final double amount;
  final String? walletId;
  final String? toWalletId;
  final String? category;
  final String? note;
  final String? date;
  final String? code;
  final String? createdAt;
  final String? sourcePackage;
  final String? sourceHash;
  final String? createdBy;

  /// Judul terpisah dari catatan (dulu dibakar ke depan note).
  final String? title;

  /// Tag terpisah (dulu dibakar `[Tag]` ke note).
  final List<String>? tags;

  /// Mata uang asal yang diketik user (sisi asal untuk transfer).
  final String? currency;

  /// Nominal dalam [currency].
  final double? amountOriginal;

  /// Nominal diterima dompet tujuan transfer (mata uang tujuan).
  /// Null = tujuan menerima [amount].
  final double? amountTo;

  /// IDR per 1 unit [currency] saat simpan.
  final double? fxRate;

  /// Biaya admin dalam mata uang dompet asal (asal keluar +fee).
  final double? feeAmount;

  /// Terakhir diubah (trigger server; null di data lama).
  final String? updatedAt;

  SaasTransaction({
    required this.id,
    required this.orgId,
    required this.type,
    required this.amount,
    this.walletId,
    this.toWalletId,
    this.category,
    this.note,
    this.date,
    this.code,
    this.createdAt,
    this.sourcePackage,
    this.sourceHash,
    this.createdBy,
    this.title,
    this.tags,
    this.currency,
    this.amountOriginal,
    this.amountTo,
    this.fxRate,
    this.feeAmount,
    this.updatedAt,
  });

  factory SaasTransaction.fromMap(Map<String, dynamic> m) => SaasTransaction(
        id: _req(m, 'id'),
        orgId: _req(m, 'org_id'),
        type: (m['type'] ?? '').toString(),
        amount: (m['amount'] as num).toDouble(),
        walletId: m['wallet_id']?.toString(),
        toWalletId: m['to_wallet_id']?.toString(),
        category: m['category']?.toString(),
        note: m['note']?.toString(),
        date: m['date']?.toString(),
        code: m['code']?.toString(),
        createdAt: m['created_at']?.toString(),
        sourcePackage: m['source_package']?.toString(),
        sourceHash: m['source_hash']?.toString(),
        createdBy: m['created_by']?.toString(),
        title: _str(m['title']),
        tags: _tags(m['tags']),
        currency: _str(m['currency'])?.toUpperCase(),
        amountOriginal: _num(m['amount_original']),
        amountTo: _num(m['amount_to']),
        fxRate: _num(m['fx_rate']),
        feeAmount: _num(m['fee_amount']),
        updatedAt: _str(m['updated_at']),
      );

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  /// Angka toleran: num, atau string numerik (numeric Postgres
  /// kadang datang sebagai string). Rusak/absen -> null.
  static double? _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  /// Tag toleran: array JSON (text[] PostgREST), string JSON array,
  /// atau literal array Postgres `{a,b}`. Rusak/absen -> null.
  static List<String>? _tags(dynamic v) {
    List<dynamic>? raw;
    if (v is List) {
      raw = v;
    } else if (v is String && v.trim().isNotEmpty) {
      final s = v.trim();
      if (s.startsWith('[')) {
        try {
          final decoded = jsonDecode(s);
          if (decoded is List) raw = decoded;
        } catch (_) {}
      } else if (s.startsWith('{') && s.endsWith('}')) {
        raw = s.substring(1, s.length - 1).split(',');
      }
    }
    if (raw == null) return null;
    final out = [
      for (final t in raw)
        if (t != null && t.toString().trim().isNotEmpty) t.toString().trim(),
    ];
    return out.isEmpty ? null : out;
  }

  /// Field wajib: field hilang -> ArgumentError eksplisit
  /// (bukan string "null" yang lolos diam-diam).
  static String _req(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v == null) {
      throw ArgumentError('SaasTransaction.fromMap: field wajib "$key" hilang');
    }
    return v.toString();
  }

  /// Varian defensif [fromMap]: baris rusak -> null (di-skip pemanggil)
  /// alih-alih menumbangkan seluruh list. Hanya untuk mapping list;
  /// get satuan tetap pakai [fromMap] agar error ketahuan.
  static SaasTransaction? tryFromMap(Map<String, dynamic> m) {
    try {
      return SaasTransaction.fromMap(m);
    } catch (e) {
      debugPrint('[SaasTransaction] skip baris rusak: $e');
      return null;
    }
  }

  /// Kebalikan fromMap (cache offline/guest). Field baru HANYA ikut
  /// bila non-null: payload yang diteruskan ke server pra-migrasi
  /// tidak membawa kolom yang belum ada.
  Map<String, dynamic> toMap() => {
        'id': id,
        'org_id': orgId,
        'type': type,
        'amount': amount,
        'wallet_id': walletId,
        'to_wallet_id': toWalletId,
        'category': category,
        'note': note,
        'date': date,
        'code': code,
        'created_at': createdAt,
        'source_package': sourcePackage,
        'source_hash': sourceHash,
        'created_by': createdBy,
        if (title != null) 'title': title,
        if (tags != null) 'tags': tags,
        if (currency != null) 'currency': currency,
        if (amountOriginal != null) 'amount_original': amountOriginal,
        if (amountTo != null) 'amount_to': amountTo,
        if (fxRate != null) 'fx_rate': fxRate,
        if (feeAmount != null) 'fee_amount': feeAmount,
        if (updatedAt != null) 'updated_at': updatedAt,
      };
}
