import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';

/// Mode tamu (P0-3 Pintu masuk): coba dulu tanpa daftar. Data guest
/// HANYA di perangkat ini (prefs JSON), tidak menyentuh Supabase/RLS.
/// Saat guest mendaftar lewat banner, data ditawarkan pindah ke akun
/// (lihat migrasi di MainShell); tanpa persetujuan, data guest tidak
/// pernah tampil di akun mana pun.
const guestOrgId = 'guest-local';
const _kGuestMode = 'guest_mode';
const _kGuestTx = 'guest_tx_v1';
const _kGuestWallets = 'guest_wallets_v1';
const _kMigrationPending = 'guest_migration_pending';
const _kMigratedIds = 'guest_migrated_ids';

Future<bool> guestModeActive() async =>
    (await SharedPreferences.getInstance()).getBool(_kGuestMode) ?? false;

Future<void> setGuestMode(bool v) async =>
    (await SharedPreferences.getInstance()).setBool(_kGuestMode, v);

/// Penanda: login berikutnya datang dari banner guest, jadi migrasi
/// boleh ditawarkan. Login biasa (orang lain di HP sama) tidak memicu
/// tawaran dan tidak melihat data guest.
Future<bool> guestMigrationPending() async =>
    (await SharedPreferences.getInstance()).getBool(_kMigrationPending) ??
    false;

Future<void> setGuestMigrationPending(bool v) async =>
    (await SharedPreferences.getInstance()).setBool(_kMigrationPending, v);

class GuestStore {
  final SharedPreferences prefs;
  GuestStore(this.prefs);

  static Future<GuestStore> open() async =>
      GuestStore(await SharedPreferences.getInstance());

  List<Wallet> wallets() {
    final raw = prefs.getString(_kGuestWallets);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((m) => Wallet.fromMap(Map<String, dynamic>.from(m)))
            .toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }
    return [
      Wallet(id: 'guest-kas', orgId: guestOrgId, name: 'Kas', type: 'cash'),
    ];
  }

  Future<void> _saveWallets(List<Wallet> ws) => prefs.setString(
        _kGuestWallets,
        jsonEncode([
          for (final w in ws)
            {
              'id': w.id,
              'org_id': guestOrgId,
              'name': w.name,
              'type': w.type,
              'currency': w.currency,
            },
        ]),
      );

  Future<Wallet> addWallet(String name, String type,
      {String currency = 'IDR'}) async {
    final w = Wallet(
      id: const Uuid().v4(),
      orgId: guestOrgId,
      name: name.trim(),
      type: type,
      currency: currency.toUpperCase(),
    );
    await _saveWallets([...wallets(), w]);
    return w;
  }

  List<SaasTransaction> transactions() {
    final raw = prefs.getString(_kGuestTx);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((m) => SaasTransaction.tryFromMap(Map<String, dynamic>.from(m)))
          .whereType<SaasTransaction>()
          .toList();
      list.sort((a, b) {
        final d = (b.date ?? '').compareTo(a.date ?? '');
        if (d != 0) return d;
        return (b.createdAt ?? '').compareTo(a.createdAt ?? '');
      });
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveTx(List<SaasTransaction> txs) => prefs.setString(
        _kGuestTx,
        jsonEncode([for (final t in txs) t.toMap()]),
      );

  Future<String> add({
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
  }) async {
    final id = const Uuid().v4();
    final tx = SaasTransaction(
      id: id,
      orgId: guestOrgId,
      type: type,
      amount: amount,
      walletId: walletId,
      toWalletId: toWalletId,
      category: category,
      note: note,
      date: date,
      createdAt: createdAt ?? DateTime.now().toIso8601String(),
      title: title,
      tags: sanitizeTags(tags),
      currency: currency?.toUpperCase(),
      amountOriginal: amountOriginal,
      amountTo: amountTo,
      fxRate: fxRate,
      feeAmount: feeAmount,
    );
    await _saveTx([tx, ...transactions()]);
    return id;
  }

  Future<void> update({
    required String id,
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
    final txs = transactions();
    final i = txs.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final old = txs[i];
    // Null = pertahankan nilai lama; kosongkan eksplisit lewat
    // clearNewFields (nama kolom), sama seperti jalur server.
    T? keep<T>(T? v, T? oldV, String key) =>
        clearNewFields.contains(key) ? null : (v ?? oldV);
    txs[i] = SaasTransaction(
      id: id,
      orgId: guestOrgId,
      type: type,
      amount: amount,
      walletId: walletId,
      toWalletId: toWalletId,
      category: category,
      note: note,
      date: date ?? old.date,
      createdAt: createdAt ?? old.createdAt,
      title: keep(title, old.title, 'title'),
      tags: keep(sanitizeTags(tags), old.tags, 'tags'),
      currency: keep(currency?.toUpperCase(), old.currency, 'currency'),
      amountOriginal:
          keep(amountOriginal, old.amountOriginal, 'amount_original'),
      amountTo: keep(amountTo, old.amountTo, 'amount_to'),
      fxRate: keep(fxRate, old.fxRate, 'fx_rate'),
      feeAmount: keep(feeAmount, old.feeAmount, 'fee_amount'),
      updatedAt: DateTime.now().toIso8601String(),
    );
    await _saveTx(txs);
  }

  Future<void> delete(String id) async =>
      _saveTx(transactions().where((t) => t.id != id).toList());

  /// Saldo per dompet guest (kaki bersama txWalletLegs: fee +
  /// nominal terima beda mata uang ikut dihitung).
  Map<String, double> balances() {
    final ws = wallets();
    final out = <String, double>{for (final w in ws) w.id: 0};
    final currencies = {for (final w in ws) w.id: w.currency};
    for (final t in transactions()) {
      final legs = txWalletLegs(
        type: t.type,
        amount: t.amount,
        walletId: t.walletId,
        toWalletId: t.toWalletId,
        currency: t.currency,
        amountOriginal: t.amountOriginal,
        amountTo: t.amountTo,
        feeAmount: t.feeAmount,
        walletCurrencies: currencies,
      );
      legs.forEach((id, v) => out[id] = (out[id] ?? 0) + v);
    }
    return out;
  }

  double get totalBalance =>
      balances().values.fold(0.0, (a, b) => a + b);

  /// Id guest yang sudah pernah dipindah (anti-dobel bila migrasi
  /// terputus di tengah lalu diulang).
  Set<String> migratedIds() =>
      (prefs.getStringList(_kMigratedIds) ?? const []).toSet();

  Future<void> markMigrated(String id) async {
    final ids = migratedIds()..add(id);
    await prefs.setStringList(_kMigratedIds, ids.toList());
  }

  /// Transaksi guest yang belum dipindah ke akun.
  List<SaasTransaction> pendingMigration() {
    final done = migratedIds();
    return transactions().where((t) => !done.contains(t.id)).toList();
  }

  /// Bersihkan data guest sesudah migrasi tuntas + matikan mode tamu.
  Future<void> clearAfterMigration() async {
    await prefs.remove(_kGuestTx);
    await prefs.remove(_kGuestWallets);
    await prefs.remove(_kMigratedIds);
    await prefs.setBool(_kGuestMode, false);
    await prefs.setBool(_kMigrationPending, false);
  }
}
