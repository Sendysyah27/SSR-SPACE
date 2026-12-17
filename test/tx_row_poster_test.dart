import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/brand_icon.dart';
import 'package:ssr_space/widgets/tx_row.dart';

Future<void> _pumpRow(WidgetTester tester, TxRow row) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: row),
    ),
  );
}

SaasTransaction _tx({
  String type = 'out',
  double amount = 300000,
  String? category = 'Transportasi',
  String? note = 'Bensin Pertamax Fortuner',
  String? createdAt = '2026-12-16T01:20:00',
}) {
  return SaasTransaction(
    id: 't1',
    orgId: 'o',
    type: type,
    amount: amount,
    category: category,
    note: note,
    createdAt: createdAt,
    date: '2026-12-16',
  );
}

void main() {
  testWidgets('poster: judul catatan, badge BCA, nominal, kategori, jam', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      TxRow(tx: _tx(), poster: true, walletName: 'BCA', currentUserId: 'me'),
    );
    expect(find.text('Bensin Pertamax Fortuner'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is BrandIcon && w.id == 'bca'), findsOneWidget);
    expect(find.textContaining('300.000'), findsOneWidget);
    expect(find.textContaining('Transportasi'), findsOneWidget);
    expect(find.textContaining('01:20'), findsOneWidget);
  });

  testWidgets('poster: judul catatan panjang tidak overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(
          note:
              'Bensin Pertamax Fortuner Sangat Panjang Sekali Untuk Satu Baris Transaksi Ini',
        ),
        poster: true,
        walletName: 'BCA',
        currentUserId: 'me',
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('300.000'), findsOneWidget);
  });

  testWidgets('poster: tanpa catatan dan kategori judul fallback label jenis', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(type: 'out', amount: 5000, category: null, note: null),
        poster: true,
        currentUserId: 'me',
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(tr('tx_out')), findsOneWidget);
  });

  testWidgets('poster: transfer tanpa tanda minus, badge dompet sumber', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(type: 'transfer', amount: 100000, note: 'Pindah dompet'),
        poster: true,
        walletName: 'DANA',
        currentUserId: 'me',
      ),
    );
    expect(find.byWidgetPredicate((w) => w is BrandIcon && w.id == 'dana'), findsOneWidget);
    expect(find.textContaining('100.000'), findsOneWidget);
    expect(find.textContaining('\u2212'), findsNothing);
  });

  testWidgets('poster: nominal tersamar saat mask menyala', (tester) async {
    maskAmounts.value = true;
    addTearDown(() => maskAmounts.value = false);
    await _pumpRow(tester, TxRow(tx: _tx(), poster: true, currentUserId: 'me'));
    expect(find.textContaining('300.000'), findsNothing);
  });

  testWidgets('poster: tx tanpa dompet tetap tampilkan chip peringatan', (
    tester,
  ) async {
    await _pumpRow(tester, TxRow(tx: _tx(), poster: true, currentUserId: 'me'));
    expect(find.text(tr('tx_nowallet')), findsOneWidget);
  });

  testWidgets('varian default tidak berubah: tanpa badge poster', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      TxRow(tx: _tx(), walletName: 'BCA', currentUserId: 'me'),
    );
    expect(find.text('BCA'), findsNothing);
    expect(find.textContaining('300.000'), findsWidgets);
  });
}
