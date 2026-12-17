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
  String? createdBy,
  String? walletId = 'w1',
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
    createdBy: createdBy,
    walletId: walletId,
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
    await _pumpRow(
      tester,
      TxRow(tx: _tx(walletId: null), poster: true, currentUserId: 'me'),
    );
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

  testWidgets('poster: logo tile sama dengan dompet tidak dobel', (tester) async {
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(note: 'Otomatis dari myBCA', category: 'Lainnya'),
        poster: true,
        walletName: 'BCA',
        currentUserId: 'me',
      ),
    );
    expect(
      find.byWidgetPredicate((w) => w is BrandIcon && w.id == 'bca'),
      findsOneWidget,
    );
  });

  testWidgets('poster: badge dompet beda brand tetap tampil', (tester) async {
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(note: 'Belanja Indomaret', category: 'Belanja'),
        poster: true,
        walletName: 'BCA',
        currentUserId: 'me',
      ),
    );
    expect(
      find.byWidgetPredicate((w) => w is BrandIcon && w.id == 'indomaret'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is BrandIcon && w.id == 'bca'),
      findsOneWidget,
    );
  });

  testWidgets('poster: chip Kamu tidak tampil, anggota lain tampil',
      (tester) async {
    await _pumpRow(
      tester,
      TxRow(tx: _tx(createdBy: 'me'), poster: true, currentUserId: 'me'),
    );
    expect(find.text(tr('sp_by_you')), findsNothing);
    await _pumpRow(
      tester,
      TxRow(
        tx: _tx(createdBy: 'anggota-lain-1234'),
        poster: true,
        currentUserId: 'me',
      ),
    );
    expect(find.textContaining('Anggota'), findsWidgets);
  });

  testWidgets('default: tile selalu ada, alignment judul konsisten',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              TxRow(
                tx: _tx(note: 'Otomatis dari myBCA', category: 'Lainnya'),
                currentUserId: 'me',
              ),
              TxRow(
                tx: _tx(note: 'Belanja sayur', category: 'Belanja'),
                currentUserId: 'me',
              ),
              TxRow(
                tx: _tx(note: null, category: null),
                currentUserId: 'me',
              ),
            ],
          ),
        ),
      ),
    );
    final titles = find.textContaining(tr('tx_out'));
    expect(titles, findsNWidgets(3));
    final dx = [
      for (var i = 0; i < 3; i++) tester.getTopLeft(titles.at(i)).dx,
    ];
    expect(dx[1], dx[0]);
    expect(dx[2], dx[0]);
  });
}
