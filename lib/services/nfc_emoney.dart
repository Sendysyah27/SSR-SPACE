// Wrapper baca e-money: init sekali + baca kartu + simpan prefs.
// Read-only: TIDAK ada code path top-up (updateBalance dilarang).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:prepaid_lib_flutter_null_safety/unik_lib_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/error_reporter.dart';
import 'package:ssr_space/services/nfc_diag.dart';
import 'package:ssr_space/services/nfc_emoney_logic.dart';
import 'package:ssr_space/services/notif_parse.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/utils/ledger_consts.dart';

bool _nfcInitDone = false;

/// Init sekali (MID dev). Return false TANPA exception = warning saja —
/// terbukti spike: baca tetap sukses. Jangan gate baca di return ini.
Future<void> nfcInitOnce() async {
  if (_nfcInitDone) return;
  try {
    await UnikLibFlutter.initUnikLib('1234567abc', 0);
  } catch (e) {
    debugPrint('nfc init: $e');
  }
  _nfcInitDone = true;
}

class NfcCardRead {
  final bool ok;
  final String uid;
  final String number;
  final int? balance;
  final String bank;
  final List<NfcCardEntry> entries;
  final bool timeout;
  final bool nfcError;
  final String error;
  const NfcCardRead({
    required this.ok,
    required this.uid,
    required this.number,
    required this.balance,
    required this.bank,
    required this.entries,
    required this.timeout,
    required this.nfcError,
    required this.error,
  });
}

Future<NfcCardRead> nfcReadCard() async {
  nfcDiag('read-enter');
  await nfcInitOnce();
  nfcDiag('read-init');
  final uid = <String>[''];
  final num = <String>[''];
  final bal = <String>[''];
  final bank = <String>[''];
  var ok = false;
  var timeout = false;
  var nfcErr = false;
  var err = '';
  try {
    ok = await UnikLibFlutter.getCardInfo(
      uid,
      num,
      bal,
      bank,
      startPooling: true,
      callbackTimeout: (bool t) {
        timeout = t;
      },
      errorNfc: (bool e) {
        nfcErr = e;
      },
    );
  } catch (e) {
    err = '$e';
    ErrorReporter.capture(e, StackTrace.current, context: 'nfc_read');
  }
  nfcDiag('read-info ok=$ok to=$timeout err=${err.isNotEmpty}');
  var entries = <NfcCardEntry>[];
  if (ok) {
    try {
      final h = <String>[''];
      final hok = await UnikLibFlutter.getHistory(h);
      if (hok) entries = parseNfcHistory(h[0]);
    } catch (e) {
      debugPrint('nfc history: $e');
    }
  }
  nfcDiag('read-history-done');
  try {
    await UnikLibFlutter.stopReader(
      messageSuccess: ok ? 'Baca kartu berhasil' : '',
      messageError: ok ? '' : 'Baca kartu gagal',
    );
  } catch (e) {
    debugPrint('nfc stop: $e');
  }
  return NfcCardRead(
    ok: ok,
    uid: normalizeNfcUid(uid[0]),
    number: num[0],
    balance: parseNfcBalance(bal[0]),
    bank: nfcBankLabel(bank[0]),
    entries: entries,
    timeout: timeout,
    nfcError: nfcErr,
    error: err,
  );
}

Future<void> nfcStop() async {
  try {
    await UnikLibFlutter.stopReader(messageError: 'Dibatalkan');
  } catch (e) {
    debugPrint('nfc stop: $e');
  }
}

const _kNfcCards = 'nfc_cards';
const _kNfcChecks = 'nfc_history_checks';
const _kNfcAutoRecord = 'nfc_auto_record';

Future<List<NfcCard>> loadNfcCards() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_kNfcCards);
  if (raw == null || raw.isEmpty) return [];
  try {
    final list = jsonDecode(raw) as List;
    final out = <NfcCard>[];
    for (final e in list) {
      final c = NfcCard.tryParse(e);
      if (c != null) out.add(c);
      if (out.length >= maxNfcCards) break;
    }
    return out;
  } catch (_) {
    return [];
  }
}

Future<void> saveNfcCards(List<NfcCard> cards) async {
  final capped = capList(cards, maxNfcCards);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _kNfcCards,
    jsonEncode([for (final c in capped) c.toJson()]),
  );
}

Future<List<NfcCheck>> loadNfcChecks() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_kNfcChecks);
  if (raw == null || raw.isEmpty) return [];
  try {
    final list = jsonDecode(raw) as List;
    final out = <NfcCheck>[];
    for (final e in list) {
      final c = NfcCheck.tryParse(e);
      if (c != null) out.add(c);
      if (out.length >= maxNfcChecks) break;
    }
    return out;
  } catch (_) {
    return [];
  }
}

Future<void> addNfcCheck(NfcCheck check) async {
  final all = await loadNfcChecks();
  all.insert(0, check);
  final capped = capList(all, maxNfcChecks);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _kNfcChecks,
    jsonEncode([for (final c in capped) c.toJson()]),
  );
}

Future<bool> loadNfcAutoRecord() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_kNfcAutoRecord) ?? true;
}

Future<void> saveNfcAutoRecord(bool v) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_kNfcAutoRecord, v);
}

/// Catat selisih NFC sebagai transaksi Penyesuaian + riwayat cek.
/// Error diteruskan ke pemanggil (pemanggil yang memutuskan fallback).
Future<void> recordNfcAdjustment({
  required String orgId,
  required String walletId,
  required ({String type, double amount}) offer,
  required int cardBalance,
  required String bank,
  required String last4,
  required String uid,
}) async {
  final now = DateTime.now();
  await TransactionService().add(
    orgId: orgId,
    type: offer.type,
    amount: offer.amount,
    walletId: walletId,
    category: 'Penyesuaian',
    title: 'Penyesuaian NFC $bank •• $last4',
    tags: const ['Penyesuaian'],
    note: 'Penyesuaian NFC $bank •• $last4',
    date: ymd(now),
  );
  try {
    await addNfcCheck(NfcCheck(
      uid: uid,
      bank: bank,
      balance: cardBalance,
      at: now.toIso8601String(),
    ));
  } catch (e) {
    // best-effort: riwayat cek lokal; transaksi yang sudah masuk adalah kebenaran
    debugPrint('nfc check record: $e');
  }
}

/// Kartu → dompet baru + saldo awal + taut. Gagal tengah = rollback
/// (hapus wallet fresh + buang taut). Saldo 0 = dompet kosong.
Future<String> linkCardAsWallet({
  required String orgId,
  required String bank,
  required String last4,
  required int balance,
  required String uid,
}) async {
  final walletId =
      await WalletService().create(orgId, '$bank •• $last4', 'ewallet');
  try {
    final all = await loadNfcCards();
    all.removeWhere((c) => nfcUidMatches(c.uid, uid));
    all.insert(
      0,
      NfcCard(
        uid: uid,
        bank: bank,
        last4: last4,
        label: '$bank •• $last4',
        walletId: walletId,
        addedAt: DateTime.now().toIso8601String(),
      ),
    );
    await saveNfcCards(all);
    if (balance > 0) {
      final now = DateTime.now();
      await TransactionService().add(
        orgId: orgId,
        type: 'in',
        amount: balance.toDouble(),
        walletId: walletId,
        category: kCategoryOpeningBalance,
        note: 'Saldo awal $bank •• $last4 via NFC',
        date: ymd(now),
      );
      await addNfcCheck(NfcCheck(
        uid: uid,
        bank: bank,
        balance: balance,
        at: now.toIso8601String(),
      ));
    }
    return walletId;
  } catch (e) {
    try {
      await WalletService().deleteWallet(walletId, orgId);
    } catch (_) {}
    final all = await loadNfcCards();
    all.removeWhere((c) => nfcUidMatches(c.uid, uid));
    await saveNfcCards(all);
    rethrow;
  }
}
