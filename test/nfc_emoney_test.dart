import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/nfc_emoney.dart';
import 'package:ssr_space/services/nfc_emoney_logic.dart';

const _hist = '[{"amount":"9000","balance":"100","counter":"15","date":"2026-8-28 20:24:16","no":"1","tid":"72100851","type":"2001"},{"amount":"100000","balance":"151000","counter":"6","date":"2019-8-4 8:44:40","no":"8","tid":"43061933","type":"1"},{"amount":"x","balance":"0","counter":"99","date":"bad","no":"9","tid":"","type":"2001"}]';

void main() {
  test('saldo valid vs gagal', () {
    expect(parseNfcBalance('100'), 100);
    expect(parseNfcBalance('  45500 '), 45500);
    expect(parseNfcBalance(''), isNull);
    expect(parseNfcBalance('abc'), isNull);
  });

  test('histori sort counter desc + peta tipe + baris rusak dibuang', () {
    final out = parseNfcHistory(_hist);
    expect(out.length, 2);
    expect(out[0].counter, 15);
    expect(out[0].dir, NfcEntryDir.debit);
    expect(out[0].balance, 100);
    expect(out[1].counter, 6);
    expect(out[1].dir, NfcEntryDir.credit);
    expect(parseNfcHistory('bukan json'), isEmpty);
    expect(parseNfcHistory('[]'), isEmpty);
  });

  test('label bank + masker nomor', () {
    expect(nfcBankLabel(' mandiri '), 'MANDIRI');
    expect(nfcBankLabel(''), 'UNKNOWN');
    expect(maskCardNumber('6032986072713976'), '6032 •••• 3976');
    expect(maskCardNumber('123'), '123');
    expect(maskCardNumber(''), '-');
  });

  test('NfcCard round-trip + tolak uid kosong', () {
    const c = NfcCard(
      uid: 'CFEF1CCD',
      bank: 'MANDIRI',
      last4: '3976',
      label: 'Mandiri •• 3976',
      walletId: null,
      addedAt: '2026-09-28T00:00:00.000',
    );
    final back = NfcCard.tryParse(c.toJson())!;
    expect(back.uid, 'CFEF1CCD');
    expect(back.walletId, isNull);
    expect(NfcCard.tryParse({'uid': ''}), isNull);
    expect(NfcCard.tryParse('x'), isNull);
  });

  test('NfcCheck tolak bentuk rusak', () {
    expect(
      NfcCheck.tryParse({
        'uid': 'CFEF1CCD',
        'bank': 'MANDIRI',
        'balance': 100,
        'at': '2026-09-28T00:00:00.000',
      })!.balance,
      100,
    );
    expect(NfcCheck.tryParse({'uid': 'A'}), isNull);
  });

  test('capList memotong di max', () {
    expect(capList([1, 2, 3], 20), [1, 2, 3]);
    expect(capList([for (var i = 0; i < 60; i++) i], 50).length, 50);
  });

  test('histori toleran angka numerik + string', () {
    final out = parseNfcHistory('[{"amount":9000,"balance":100,"counter":15,"date":"d","tid":"t","type":"2001"}]');
    expect(out.length, 1);
    expect(out.first.amount, 9000);
    expect(
      NfcCheck.tryParse({'uid': 'U', 'bank': 'B', 'balance': '250', 'at': '2026-09-28T00:00:00.000'})!.balance,
      250,
    );
  });

  test('prefs kartu + cek round-trip dan cap', () async {
    SharedPreferences.setMockInitialValues({});
    await saveNfcCards([
      const NfcCard(
        uid: 'U1',
        bank: 'MANDIRI',
        last4: '3976',
        label: 'Mandiri •• 3976',
        walletId: null,
        addedAt: '2026-09-28T00:00:00.000',
      ),
    ]);
    final cards = await loadNfcCards();
    expect(cards.length, 1);
    expect(cards.first.last4, '3976');
    await addNfcCheck(const NfcCheck(
      uid: 'U1',
      bank: 'MANDIRI',
      balance: 100,
      at: '2026-09-28T00:00:00.000',
    ));
    final checks = await loadNfcChecks();
    expect(checks.length, 1);
    expect(checks.first.balance, 100);
  });

  test('selisih dua arah + cocok', () {
    expect(nfcAdjustmentFor(book: 9100, card: 100)!.type, 'out');
    expect(nfcAdjustmentFor(book: 9100, card: 100)!.amount, 9000);
    expect(nfcAdjustmentFor(book: 100, card: 50000)!.type, 'in');
    expect(nfcAdjustmentFor(book: 100, card: 50000)!.amount, 49900);
    expect(nfcAdjustmentFor(book: 100, card: 100), isNull);
    expect(nfcAdjustmentFor(book: -1, card: 100), isNull);
  });

  test('wallet awal sheet NFC: tautan valid dipertahankan (+357)', () {
    // Kartu tertaut + wallet masih ada -> terpilih sejak awal,
    // Save meneruskan id yang sama (tautan tidak hilang).
    expect(resolveInitialNfcWalletId('w1', ['w1', 'w2']), 'w1');
    // Tautan ke wallet yang sudah tidak ada -> No wallet (null),
    // bukan nilai di luar items dropdown.
    expect(resolveInitialNfcWalletId('wX', ['w1', 'w2']), isNull);
    // Belum tertaut -> No wallet.
    expect(resolveInitialNfcWalletId(null, ['w1', 'w2']), isNull);
    expect(resolveInitialNfcWalletId('w1', const []), isNull);
  });

  test('label bank kanonis semua kartu e-money Indonesia (+357)', () {
    expect(nfcBankLabel('Mandiri'), 'MANDIRI');
    expect(nfcBankLabel('e-money'), 'MANDIRI');
    expect(nfcBankLabel('MANDIRI E-MONEY'), 'MANDIRI');
    expect(nfcBankLabel('BCA'), 'BCA FLAZZ');
    expect(nfcBankLabel('Flazz'), 'BCA FLAZZ');
    expect(nfcBankLabel('BCA Flazz'), 'BCA FLAZZ');
    expect(nfcBankLabel('BRI'), 'BRI BRIZZI');
    expect(nfcBankLabel('brizzi'), 'BRI BRIZZI');
    expect(nfcBankLabel('BNI'), 'BNI TAPCASH');
    expect(nfcBankLabel('TapCash'), 'BNI TAPCASH');
    expect(nfcBankLabel('JakCard'), 'JAKCARD');
    expect(nfcBankLabel('Bank DKI'), 'JAKCARD');
    expect(nfcBankLabel('JakLingko'), 'JAKCARD');
    expect(nfcBankLabel('MegaCash'), 'MEGACASH');
    expect(nfcBankLabel('Bank Mega'), 'MEGACASH');
    expect(nfcBankLabel('Nobu e-money'), 'NOBU');
    expect(nfcBankLabel('KMT'), 'KMT');
    expect(nfcBankLabel('Commuter'), 'KMT');
    expect(nfcBankLabel('bank asing'), 'BANK ASING');
    expect(nfcBankLabel('  '), 'UNKNOWN');
  });

  test('UID normalisasi + cocok tautan beda format (+357)', () {
    expect(normalizeNfcUid(' cf:ef-1c cd '), 'CFEF1CCD');
    expect(nfcUidMatches('cfef1ccd', 'CF:EF:1C:CD'), isTrue);
    expect(nfcUidMatches('CFEF-1CCD', 'cfef1ccd'), isTrue);
    expect(nfcUidMatches('CFEF1CCD', 'CFEF1CCE'), isFalse);
    expect(nfcUidMatches('', ''), isFalse);
    // Kartu lama format lama termuat ternormalisasi + label kanonis.
    final old = NfcCard.tryParse({
      'uid': 'cf:ef-1c cd',
      'bank': 'mandiri',
      'last4': '3976',
      'label': 'x',
      'walletId': 'w1',
      'addedAt': '',
    })!;
    expect(old.uid, 'CFEF1CCD');
    expect(old.bank, 'MANDIRI');
    expect(nfcUidMatches(old.uid, 'cfef1ccd'), isTrue);
  });

  test('parse saldo toleran format, sampah ditolak (+357)', () {
    expect(parseNfcBalance('45500'), 45500);
    expect(parseNfcBalance('45.500'), 45500);
    expect(parseNfcBalance('45,500'), 45500);
    expect(parseNfcBalance('Rp45.500'), 45500);
    expect(parseNfcBalance('Rp 45.500'), 45500);
    expect(parseNfcBalance('45.500,00'), 45500);
    expect(parseNfcBalance('45500.0'), 45500);
    expect(parseNfcBalance('0'), 0);
    expect(parseNfcBalance('-45500'), isNull);
    expect(parseNfcBalance('45500.50'), isNull);
    expect(parseNfcBalance('45.50.0'), isNull);
    expect(parseNfcBalance('Rp'), isNull);
    expect(parseNfcBalance('45rb'), isNull);
  });

  test('last4 digit saja, nomor berformat aman (+357)', () {
    expect(nfcLast4('6032 9860 7271 3976'), '3976');
    expect(nfcLast4('6032-9860-7271-3976'), '3976');
    expect(nfcLast4('3976'), '3976');
    expect(nfcLast4('123'), '');
    expect(nfcLast4(''), '');
    expect(maskCardNumber('6032 9860 7271 3976'), '6032 •••• 3976');
  });

  test('histori tipe asing unknown + baris negatif dibuang (+357)', () {
    final out = parseNfcHistory(
        '[{"amount":"9.000","balance":"100","counter":"15","date":"d","tid":"t","type":"9999"},'
        '{"amount":-5000,"balance":100,"counter":14,"date":"d","tid":"t","type":"2001"},'
        '{"amount":5000,"balance":-1,"counter":13,"date":"d","tid":"t","type":"1"}]');
    expect(out.length, 1);
    expect(out.first.amount, 9000);
    expect(out.first.dir, NfcEntryDir.unknown);
  });
}
