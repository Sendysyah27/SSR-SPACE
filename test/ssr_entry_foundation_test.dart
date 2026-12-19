import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/backup_json.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/currency.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/tx_outbox.dart';
import 'package:ssr_space/utils/currency.dart' as util_currency;

void main() {
  group('model field baru toleran', () {
    test('baris lama tanpa field baru -> null semua', () {
      final t = SaasTransaction.fromMap({
        'id': 'a',
        'org_id': 'o',
        'type': 'out',
        'amount': 1000,
      });
      expect(t.title, isNull);
      expect(t.tags, isNull);
      expect(t.currency, isNull);
      expect(t.amountOriginal, isNull);
      expect(t.amountTo, isNull);
      expect(t.fxRate, isNull);
      expect(t.feeAmount, isNull);
      expect(t.updatedAt, isNull);
      // toMap tidak mengirim kolom baru yang null.
      expect(t.toMap().containsKey('title'), isFalse);
      expect(t.toMap().containsKey('tags'), isFalse);
    });

    test('baris baru parse + round-trip', () {
      final t = SaasTransaction.fromMap({
        'id': 'a',
        'org_id': 'o',
        'type': 'transfer',
        'amount': 160000,
        'title': 'Kirim ibu',
        'tags': ['Reimburse'],
        'currency': 'usd',
        'amount_original': '10',
        'amount_to': 155000,
        'fx_rate': 16000,
        'fee_amount': 2500,
        'updated_at': '2026-12-19T10:00:00Z',
      });
      expect(t.title, 'Kirim ibu');
      expect(t.tags, ['Reimburse']);
      expect(t.currency, 'USD');
      expect(t.amountOriginal, 10);
      expect(t.amountTo, 155000);
      final back = SaasTransaction.fromMap(t.toMap());
      expect(back.title, t.title);
      expect(back.tags, t.tags);
      expect(back.feeAmount, 2500);
    });

    test('tags literal Postgres + JSON string tetap terbaca', () {
      SaasTransaction parse(dynamic tags) => SaasTransaction.fromMap({
            'id': 'a',
            'org_id': 'o',
            'type': 'out',
            'amount': 1,
            'tags': tags,
          });
      expect(parse('{Reimburse,CC/Paylater}').tags,
          ['Reimburse', 'CC/Paylater']);
      expect(parse('["Split Bill"]').tags, ['Split Bill']);
      expect(parse('rusak').tags, isNull);
    });
  });

  group('parse judul/tag format lama', () {
    test('judul + tag + catatan', () {
      final p = parseLegacyNote('Makan tim · [Reimburse] · bon di dompet');
      expect(p.title, 'Makan tim');
      expect(p.tags, ['Reimburse']);
      expect(p.note, 'bon di dompet');
    });

    test('tag ganda dua bahasa + tanpa catatan', () {
      final p = parseLegacyNote('Patungan · [Bagi tagihan][CC/Paylater]');
      expect(p.title, 'Patungan');
      expect(p.tags, ['Bagi tagihan', 'CC/Paylater']);
      expect(p.note, isNull);
      final en = parseLegacyNote('[Split Bill] · dinner');
      expect(en.title, isNull);
      expect(en.tags, ['Split Bill']);
      expect(en.note, 'dinner');
    });

    test('catatan biasa tidak diurai (tidak yakin)', () {
      final p = parseLegacyNote('beli kopi · di stasiun');
      expect(p.title, isNull);
      expect(p.tags, isEmpty);
      expect(p.note, 'beli kopi · di stasiun');
      final q = parseLegacyNote('catatan [penting] sekali');
      expect(q.tags, isEmpty);
      expect(q.note, 'catatan [penting] sekali');
      // Dua segmen sebelum tag = ambigu, jangan tebak judul.
      final r = parseLegacyNote('a · b · [Reimburse] · c');
      expect(r.title, isNull);
      expect(r.tags, isEmpty);
    });
  });

  group('konversi ketat + GBP/AUD', () {
    // 1 IDR = rates[code] unit asing.
    final rates = {'USD': 0.0000625, 'GBP': 0.00005, 'AUD': 0.0001};

    test('daftar picker = daftar refresh (8 mata uang)', () {
      expect(
        kCurrencySymbols.keys.toSet(),
        util_currency.supportedCurrencies.map((c) => c.code).toSet(),
      );
      expect(kCurrencySymbols.containsKey('GBP'), isTrue);
      expect(kCurrencySymbols.containsKey('AUD'), isTrue);
    });

    test('konversi antar mata uang + fxRate IDR per unit', () {
      expect(convertCurrencyStrict(10, 'USD', 'IDR', rates), 160000);
      expect(convertCurrencyStrict(160000, 'IDR', 'GBP', rates), 8);
      expect(fxRateIdrPerUnit('USD', rates), 16000);
      expect(fxRateIdrPerUnit('IDR', rates), 1);
    });

    test('kurs hilang = null eksplisit, bukan IDR diam-diam', () {
      expect(convertCurrencyStrict(10, 'EUR', 'IDR', rates), isNull);
      expect(fxRateIdrPerUnit('EUR', rates), isNull);
      CurrencyService.rates = rates;
      expect(CurrencyService.toIdrStrict(10, 'EUR'), isNull);
      expect(CurrencyService.hasRate('GBP'), isTrue);
      expect(CurrencyService.hasRate('EUR'), isFalse);
    });

    test('edit tanpa sentuh nominal tidak menggeser nominal', () {
      final v = resolveEditedAmountIdr(
        originalAmountIdr: 123456.78,
        displayed: 7.71,
        currency: 'USD',
        rates: rates,
        amountTouched: false,
      );
      expect(v, 123456.78);
      final touched = resolveEditedAmountIdr(
        originalAmountIdr: 123456.78,
        displayed: 10,
        currency: 'USD',
        rates: rates,
        amountTouched: true,
      );
      expect(touched, 160000);
    });
  });

  group('kaki saldo fee + beda mata uang', () {
    test('transfer IDR: asal keluar nominal+fee, tujuan terima utuh', () {
      final legs = txWalletLegs(
        type: 'transfer',
        amount: 100000,
        walletId: 'a',
        toWalletId: 'b',
        feeAmount: 2500,
      );
      expect(legs['a'], -102500);
      expect(legs['b'], 100000);
    });

    test('transfer IDR -> USD: tujuan terima amountTo eksplisit', () {
      final legs = txWalletLegs(
        type: 'transfer',
        amount: 160000,
        walletId: 'idr',
        toWalletId: 'usd',
        currency: 'IDR',
        amountOriginal: 160000,
        amountTo: 9.5,
        feeAmount: 2500,
        walletCurrencies: {'idr': 'IDR', 'usd': 'USD'},
      );
      expect(legs['idr'], -162500);
      expect(legs['usd'], 9.5);
    });

    test('transfer USD -> IDR: asal keluar nominal USD + fee USD', () {
      final legs = txWalletLegs(
        type: 'transfer',
        amount: 160000,
        walletId: 'usd',
        toWalletId: 'idr',
        currency: 'USD',
        amountOriginal: 10,
        amountTo: 155000,
        feeAmount: 0.5,
        walletCurrencies: {'idr': 'IDR', 'usd': 'USD'},
      );
      expect(legs['usd'], -10.5);
      expect(legs['idr'], 155000);
    });

    test('expense mata uang asing dari dompet IDR debit amount IDR', () {
      final legs = txWalletLegs(
        type: 'out',
        amount: 160000,
        walletId: 'idr',
        currency: 'USD',
        amountOriginal: 10,
        walletCurrencies: {'idr': 'IDR'},
      );
      expect(legs['idr'], -160000);
    });

    test('delta outbox pending ikut fee + amountTo', () {
      final op = TxOutbox.newOp(
        kind: TxOpKind.create,
        orgId: 'o',
        txId: 't1',
        payload: {
          'type': 'transfer',
          'amount': 100000,
          'wallet_id': 'a',
          'to_wallet_id': 'b',
          'fee_amount': 2500,
          'amount_to': 6.0,
        },
      );
      final delta = pendingWalletDelta([op]);
      expect(delta['a'], -102500);
      expect(delta['b'], 6.0);
    });

    test('overlay outbox membawa field baru', () {
      final op = TxOutbox.newOp(
        kind: TxOpKind.create,
        orgId: 'o',
        txId: 't1',
        payload: {
          'type': 'out',
          'amount': 5000,
          'date': '2026-12-19',
          'title': 'Kopi',
          'tags': ['Reimburse'],
          'fee_amount': 500,
        },
      );
      final tx = applyOutboxOverlay(const [], [op]).single;
      expect(tx.title, 'Kopi');
      expect(tx.tags, ['Reimburse']);
      expect(tx.feeAmount, 500);
    });
  });

  group('payload + edit ganti tipe (service level)', () {
    test('insert hanya kirim field baru bila non-null', () {
      final plain = txInsertPayload(orgId: 'o', type: 'out', amount: 1);
      for (final k in kTxNewColumns) {
        expect(plain.containsKey(k), isFalse, reason: k);
      }
      final full = txInsertPayload(
        orgId: 'o',
        type: 'transfer',
        amount: 160000,
        title: ' Kirim ',
        tags: ['Reimburse', 'reimburse', ''],
        currency: 'usd',
        amountOriginal: 10,
        amountTo: 155000,
        fxRate: 16000,
        feeAmount: 2500,
        category: 'Transfer',
      );
      expect(full['title'], 'Kirim');
      expect(full['tags'], ['Reimburse']);
      expect(full['currency'], 'USD');
      expect(full['category'], 'Transfer');
    });

    test('update ganti tipe out->transfer + kosongkan field lama', () {
      final p = txUpdatePayload(
        type: 'transfer',
        amount: 100000,
        walletId: 'a',
        toWalletId: 'b',
        category: 'Antar dompet',
        clearNewFields: {'title', 'tags', 'fee_amount'},
      );
      expect(p['type'], 'transfer');
      expect(p['to_wallet_id'], 'b');
      expect(p['category'], 'Antar dompet');
      expect(p.containsKey('title'), isTrue);
      expect(p['title'], isNull);
      expect(p['fee_amount'], isNull);
      // Tanpa clear + null = key diomit (kolom tak diubah).
      expect(p.containsKey('currency'), isFalse);
    });

    test('strip kolom baru + deteksi error kolom belum ada', () {
      final stripped = stripNewTxColumns({
        'amount': 1,
        'title': 'x',
        'tags': ['a'],
        'fee_amount': 2,
      });
      expect(stripped, {'amount': 1});
      expect(
        isMissingNewColumnError(
            'PGRST204', "Could not find the 'title' column"),
        isTrue,
      );
      expect(
        isMissingNewColumnError('42703', 'column transactions.fee_amount'),
        isTrue,
      );
      expect(isMissingNewColumnError('42501', 'title'), isFalse);
      expect(
        isMissingNewColumnError('PGRST204', "Could not find 'lain' column"),
        isFalse,
      );
    });
  });

  group('subkategori', () {
    test('anak bawaan per kategori', () {
      expect(subcategoriesFor('Makanan'), contains('Jajan'));
      expect(subcategoriesFor('Tidak dikenal'), isEmpty);
    });

    test('sub yatim + data semu lama tampil apa adanya', () {
      expect(subcategoryOptions('Belanja', current: 'Gaji'),
          contains('Gaji'));
      expect(resolveCategoryValue('', 'Jajan'), 'Jajan');
      expect(resolveCategoryValue('Belanja', 'Gaji'), 'Belanja > Gaji');
      expect(resolveCategoryValue(null, null), isNull);
      expect(parseCategory('Belanja > Gaji').sub, 'Gaji');
    });
  });

  group('backup format 2/3', () {
    Map<String, dynamic> sample(int format) => {
          'app': 'ssr-space',
          'format': format,
          'org': {'id': 'o1', 'name': 'Rumah'},
          'wallets': [
            {'id': 'w1', 'name': 'Kas', 'type': 'cash', 'currency': 'IDR'},
            {'id': 'w2', 'name': 'Wise', 'type': 'bank', 'currency': 'USD'},
          ],
          'transactions': [
            {
              'id': 't1',
              'type': 'transfer',
              'amount': 160000,
              'wallet_id': 'w1',
              'to_wallet_id': 'w2',
              'category': 'Transfer',
              'note': 'catatan',
              'date': '2026-12-19',
              'title': 'Kirim',
              'tags': ['Reimburse'],
              'currency': 'IDR',
              'amount_original': 160000,
              'amount_to': 9.5,
              'fx_rate': 1,
              'fee_amount': 2500,
            },
          ],
          'budgets': [],
        };

    test('format 3 restore bawa field baru + mata uang dompet', () {
      final p = parseBackup(sample(3));
      expect(p.format, 3);
      final plan = planRestore(
        backupWallets: p.wallets,
        backupTxs: p.txs,
        liveWallets: [
          {'id': 'live-kas', 'name': 'Kas'},
        ],
      );
      expect(plan.missingWallets.keys, ['Wise']);
      expect(plan.missingWalletCurrencies['Wise'], 'USD');
      final row = plan.ready.single;
      expect(row['title'], 'Kirim');
      expect(row['tags'], ['Reimburse']);
      expect(row['amount_to'], 9.5);
      expect(row['fee_amount'], 2500);
    });

    test('format 2 lama tetap bisa di-restore', () {
      final p = parseBackup(sample(2));
      expect(p.format, 2);
      final plan = planRestore(
        backupWallets: p.wallets,
        backupTxs: p.txs,
        liveWallets: const [],
      );
      expect(plan.ready.length, 1);
      expect(plan.missingWalletCurrencies['Kas'], 'IDR');
    });

    test('ekspor menulis format 3', () {
      final b = buildBackup(
        orgId: 'o',
        orgName: 'R',
        wallets: const [],
        txs: const [],
        budgets: const [],
      );
      expect(b['format'], 3);
      expect(jsonEncode(b), contains('"format":3'));
    });
  });

  group('guest: edit ganti tipe + saldo fee/beda mata uang', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('add transfer fee, edit jadi out, saldo ikut', () async {
      final store = await GuestStore.open();
      final kas = store.wallets().first;
      final wise = await store.addWallet('Wise', 'bank', currency: 'USD');
      expect(wise.currency, 'USD');
      final id = await store.add(
        type: 'transfer',
        amount: 160000,
        walletId: kas.id,
        toWalletId: wise.id,
        title: 'Kirim',
        tags: ['Reimburse'],
        currency: 'IDR',
        amountOriginal: 160000,
        amountTo: 9.5,
        feeAmount: 2500,
        date: '2026-12-19',
      );
      var bal = store.balances();
      expect(bal[kas.id], -162500);
      expect(bal[wise.id], 9.5);
      // Edit ganti tipe transfer -> out: tujuan lepas, fee tetap.
      await store.update(
        id: id,
        type: 'out',
        amount: 160000,
        walletId: kas.id,
        feeAmount: 2500,
        clearNewFields: {'amount_to'},
      );
      final tx = store.transactions().single;
      expect(tx.type, 'out');
      expect(tx.amountTo, isNull);
      expect(tx.title, 'Kirim');
      bal = store.balances();
      expect(bal[kas.id], -162500);
      expect(bal[wise.id], 0);
    });
  });
}
