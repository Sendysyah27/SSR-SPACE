// Baca saldo e-money: parse murni hasil getCardInfo/getHistory.
// Tanpa import Flutter — cek lokal via dart --enable-asserts.
import 'dart:convert';

int? _toInt(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) return parseNfcBalance(v);
  return null;
}

/// UID baku (+357): trim, uppercase, buang spasi/titik-dua/strip.
/// Kartu yang sama bisa terbaca beda kapital/pemisah antar bank;
/// format baku membuat tautan wallet selalu ketemu.
String normalizeNfcUid(String uid) =>
    uid.trim().toUpperCase().replaceAll(RegExp(r'[\s:\-]'), '');

/// Cocok UID dua sisi ternormalisasi: kartu lama tersimpan format
/// lama tetap ketemu walau format baca sekarang beda.
bool nfcUidMatches(String a, String b) {
  final na = normalizeNfcUid(a);
  return na.isNotEmpty && na == normalizeNfcUid(b);
}

/// 4 digit terakhir nomor kartu (+357): digit saja yang dihitung,
/// nomor berformat spasi/strip aman. Kurang dari 4 digit -> ''.
String nfcLast4(String number) {
  final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 4 ? digits.substring(digits.length - 4) : '';
}

enum NfcEntryDir { credit, debit, unknown }

NfcEntryDir nfcDirOf(String type) => switch (type) {
      '1' => NfcEntryDir.credit,
      '2001' => NfcEntryDir.debit,
      _ => NfcEntryDir.unknown,
    };

/// Saldo toleran format (+357): "45500", "45.500", "45,500",
/// "Rp45.500", "45.500,00", "45500.0" -> 45500. Kosong, sampah,
/// negatif, atau desimal bukan-nol -> null (jangan tebak saldo).
int? parseNfcBalance(String raw) {
  var s = raw.trim();
  if (s.toLowerCase().startsWith('rp')) s = s.substring(2).trim();
  s = s.replaceAll(' ', '');
  if (s.isEmpty || s.startsWith('-') || s.startsWith('+')) return null;
  if (!RegExp(r'^[0-9.,]+$').hasMatch(s)) return null;
  int? finish(String intPart, String? frac) {
    if (frac != null && frac.split('').any((c) => c != '0')) return null;
    return int.tryParse(intPart);
  }

  var m = RegExp(r'^(\d+)$').firstMatch(s);
  if (m != null) return int.tryParse(m.group(1)!);
  m = RegExp(r'^(\d{1,3}(?:\.\d{3})+)(?:,(\d+))?$').firstMatch(s);
  if (m != null) return finish(m.group(1)!.replaceAll('.', ''), m.group(2));
  m = RegExp(r'^(\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$').firstMatch(s);
  if (m != null) return finish(m.group(1)!.replaceAll(',', ''), m.group(2));
  m = RegExp(r'^(\d+)[.,](\d+)$').firstMatch(s);
  if (m != null) return finish(m.group(1)!, m.group(2));
  return null;
}

/// Label bank kanonis (+357): normalisasi teks yang diterima dari
/// library ke label baku kartu e-money Indonesia. Urutan penting:
/// produk spesifik (Flazz/Brizzi/TapCash/Nobu) sebelum generik
/// e-money. Tak dikenal -> uppercase apa adanya, kosong -> UNKNOWN.
String nfcBankLabel(String bank) {
  final b = bank.trim().toUpperCase();
  if (b.isEmpty) return 'UNKNOWN';
  final flat = b.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (flat.contains('FLAZZ') || flat.contains('BCA')) return 'BCA FLAZZ';
  if (flat.contains('BRIZZI') || flat.contains('BRI')) return 'BRI BRIZZI';
  if (flat.contains('TAPCASH') || flat.contains('BNI')) return 'BNI TAPCASH';
  if (flat.contains('JAKCARD') ||
      flat.contains('JAKLINGKO') ||
      flat.contains('DKI')) {
    return 'JAKCARD';
  }
  if (flat.contains('MEGACASH') || flat.contains('MEGA')) return 'MEGACASH';
  if (flat.contains('NOBU')) return 'NOBU';
  if (flat.contains('KMT') || flat.contains('COMMUTER')) return 'KMT';
  if (flat.contains('MANDIRI') || flat.contains('EMONEY')) return 'MANDIRI';
  return b;
}

String maskCardNumber(String number) {
  final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '-';
  if (digits.length < 8) return number.trim();
  return '${digits.substring(0, 4)} •••• ${nfcLast4(number)}';
}

class NfcCardEntry {
  final int amount;
  final int balance;
  final int counter;
  final String date;
  final String tid;
  final String type;
  final NfcEntryDir dir;
  const NfcCardEntry({
    required this.amount,
    required this.balance,
    required this.counter,
    required this.date,
    required this.tid,
    required this.type,
    required this.dir,
  });
}

List<NfcCardEntry> parseNfcHistory(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    final out = <NfcCardEntry>[];
    for (final e in decoded) {
      if (e is! Map) continue;
      final amount = _toInt(e['amount']);
      final balance = _toInt(e['balance']);
      final counter = _toInt(e['counter']);
      final date = e['date']?.toString() ?? '';
      final tid = e['tid']?.toString() ?? '';
      final type = e['type']?.toString() ?? '';
      if (amount == null || balance == null || counter == null) continue;
      if (amount < 0 || balance < 0 || counter < 0) continue;
      out.add(NfcCardEntry(
        amount: amount,
        balance: balance,
        counter: counter,
        date: date,
        tid: tid,
        type: type,
        dir: nfcDirOf(type),
      ));
    }
    out.sort((a, b) => b.counter.compareTo(a.counter));
    return out;
  } catch (_) {
    return [];
  }
}

class NfcCard {
  final String uid;
  final String bank;
  final String last4;
  final String label;
  final String? walletId;
  final String addedAt;
  const NfcCard({
    required this.uid,
    required this.bank,
    required this.last4,
    required this.label,
    required this.walletId,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
        'uid': normalizeNfcUid(uid),
        'bank': nfcBankLabel(bank),
        'last4': last4,
        'label': label,
        'walletId': walletId,
        'addedAt': addedAt,
      };

  static NfcCard? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final uid = normalizeNfcUid(raw['uid']?.toString() ?? '');
    if (uid.isEmpty) return null;
    return NfcCard(
      uid: uid,
      bank: nfcBankLabel(raw['bank']?.toString() ?? ''),
      last4: raw['last4']?.toString() ?? '',
      label: raw['label']?.toString() ?? uid,
      walletId: raw['walletId']?.toString(),
      addedAt: raw['addedAt']?.toString() ?? '',
    );
  }
}

class NfcCheck {
  final String uid;
  final String bank;
  final int balance;
  final String at;
  const NfcCheck({
    required this.uid,
    required this.bank,
    required this.balance,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
        'uid': normalizeNfcUid(uid),
        'bank': nfcBankLabel(bank),
        'balance': balance,
        'at': at,
      };

  static NfcCheck? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final uid = normalizeNfcUid(raw['uid']?.toString() ?? '');
    final balance = _toInt(raw['balance']);
    final at = raw['at']?.toString() ?? '';
    if (uid.isEmpty ||
        balance == null ||
        balance < 0 ||
        DateTime.tryParse(at) == null) {
      return null;
    }
    return NfcCheck(
      uid: uid,
      bank: nfcBankLabel(raw['bank']?.toString() ?? ''),
      balance: balance,
      at: at,
    );
  }
}

const maxNfcCards = 20;
const maxNfcChecks = 50;

List<T> capList<T>(List<T> all, int max) =>
    all.length <= max ? List<T>.of(all) : all.sublist(0, max);

/// Selisih kartu vs buku: null bila cocok. card>book = in (top-up luar
/// buku), card<book = out (belanja luar buku). Negatif = invalid → null.
({String type, double amount})? nfcAdjustmentFor({
  required double book,
  required int card,
}) {
  if (book < 0 || card < 0) return null;
  final diff = card - book;
  if (diff == 0) return null;
  if (diff > 0) return (type: 'in', amount: diff);
  return (type: 'out', amount: -diff);
}

/// Wallet awal terpilih di sheet hasil scan NFC (+357): tautan kartu
/// yang sudah tersimpan dipertahankan selama wallet-nya masih ada di
/// daftar; selain itu null (No wallet). Tanpa ini dropdown mulai dari
/// null dan Save menimpa tautan jadi unlink diam-diam.
String? resolveInitialNfcWalletId(
  String? linkedWalletId,
  Iterable<String> walletIds,
) {
  if (linkedWalletId == null) return null;
  return walletIds.contains(linkedWalletId) ? linkedWalletId : null;
}
