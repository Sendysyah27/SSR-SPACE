import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/models/wallet.dart';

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

  Future<Wallet> addWallet(String name, String type) async {
    final w = Wallet(
      id: const Uuid().v4(),
      orgId: guestOrgId,
      name: name.trim(),
      type: type,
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
  }) async {
    final txs = transactions();
    final i = txs.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final old = txs[i];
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
    );
    await _saveTx(txs);
  }

  Future<void> delete(String id) async =>
      _saveTx(transactions().where((t) => t.id != id).toList());

  /// Saldo per dompet guest (murni dari daftar lokal).
  Map<String, double> balances() {
    final out = <String, double>{for (final w in wallets()) w.id: 0};
    for (final t in transactions()) {
      if (t.type == 'in' && t.walletId != null) {
        out[t.walletId!] = (out[t.walletId!] ?? 0) + t.amount;
      } else if (t.type == 'out' && t.walletId != null) {
        out[t.walletId!] = (out[t.walletId!] ?? 0) - t.amount;
      } else if (t.type == 'transfer') {
        if (t.walletId != null) {
          out[t.walletId!] = (out[t.walletId!] ?? 0) - t.amount;
        }
        if (t.toWalletId != null) {
          out[t.toWalletId!] = (out[t.toWalletId!] ?? 0) + t.amount;
        }
      }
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
