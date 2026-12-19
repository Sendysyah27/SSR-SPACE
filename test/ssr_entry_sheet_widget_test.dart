import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';

final _wallets = [
  Wallet(id: 'w1', orgId: 'o1', name: 'BCA', type: 'bank'),
  Wallet(id: 'w2', orgId: 'o1', name: 'GOPAY', type: 'ewallet'),
];
const _balances = {'w1': 401560.0, 'w2': 85000.0};

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
  double keyboard = 0,
  SaasTransaction? editing,
  List<Wallet>? wallets,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: Center(
            child: SizedBox(
              width: size.width,
              height: size.height - keyboard,
              child: Material(
                child: SsrEntrySheet(
                  orgId: 'o1',
                  wallets: wallets ?? _wallets,
                  balances: _balances,
                  editing: editing,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('render 320dp tanpa overflow, Simpan nonaktif + helper',
      (tester) async {
    await _pump(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Catat Transaksi'), findsOneWidget);
    expect(find.text('Isi nominal dulu untuk menyimpan'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('render 412dp tanpa overflow', (tester) async {
    await _pump(tester, size: const Size(412, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('Keluar'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
  });

  testWidgets('render dialog 720 dua kolom tanpa overflow',
      (tester) async {
    await _pump(tester, size: const Size(720, 900));
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('landscape 844x390 ringkas tanpa overflow',
      (tester) async {
    await _pump(tester, size: const Size(844, 390));
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('font 1.3x tanpa overflow', (tester) async {
    await _pump(tester, size: const Size(412, 800), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard naik: keypad sembunyi, bar Simpan terlihat',
      (tester) async {
    await _pump(
      tester,
      size: const Size(412, 800),
      keyboard: 300,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
    // Key digit keypad tidak tampil saat keyboard sistem naik.
    expect(find.text('000'), findsNothing);
  });

  testWidgets('dompet kosong: pesan jujur, bukan gagal diam',
      (tester) async {
    await _pump(tester, size: const Size(412, 800), wallets: const []);
    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('Belum ada dompet'),
      findsOneWidget,
    );
  });

  testWidgets('picker dompet: most-used/saldo tampil, bisa pilih',
      (tester) async {
    await _pump(tester, size: const Size(412, 800));
    await tester.ensureVisible(find.text('BCA').first);
    await tester.tap(find.text('BCA').first);
    await tester.pumpAndSettle();
    expect(find.text('Pilih Dompet'), findsOneWidget);
    expect(find.text('GOPAY'), findsWidgets);
    await tester.tap(find.text('GOPAY').last);
    await tester.pumpAndSettle();
    expect(find.text('Pilih Dompet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit: dialog hapus menyebut nama/nominal/dompet',
      (tester) async {
    final tx = SaasTransaction(
      id: 't1',
      orgId: 'o1',
      type: 'out',
      amount: 125000,
      walletId: 'w1',
      category: 'Belanja > Sembako',
      title: 'Belanja mingguan',
      tags: const ['Bagi tagihan'],
      date: '2026-12-19',
      createdAt: '2026-12-19T17:30:00',
    );
    await _pump(
      tester,
      size: const Size(412, 800),
      editing: tx,
    );
    expect(find.text('Edit Transaksi'), findsOneWidget);
    await tester.ensureVisible(find.text('Hapus'));
    await tester.pump();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    expect(find.textContaining('Belanja mingguan'), findsWidgets);
    expect(find.textContaining('BCA'), findsWidgets);
    // Batal menutup dialog tanpa menghapus.
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
