import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

// Perbaikan performa unlock -> Beranda (2.88.23+343): vonis HP Sendy
// 18 Des 2026 "setelah masukin pin loading masuk ke beranda lama,
// lemot". Akar dari kode: (1) SsrTabStack membangun 4 tab sekaligus
// sehingga query Transaksi/Budget/Laporan (Laporan saja 12 RPC
// monthMix) berebut dengan Beranda; (2) Beranda menunggu 12 query
// sekaligus sebelum tampil; (3) sinkron cloud/outbox/rescan jalan
// di initState shell; (4) PBKDF2 100k Dart murni memblokir UI.

class _Probe extends StatefulWidget {
  final String id;
  final List<String> built;
  const _Probe(this.id, this.built);
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.built.add(widget.id);
  }

  @override
  Widget build(BuildContext context) => Text(widget.id);
}

void main() {
  String read(String path) => File(path).readAsStringSync();

  testWidgets('tab belum aktif tidak dibangun sampai pertama dipilih',
      (tester) async {
    final built = <String>[];
    Widget app(int index) => MaterialApp(
          home: SsrTabStack(
            index: index,
            direction: 1,
            children: [
              _Probe('a', built),
              _Probe('b', built),
              _Probe('c', built),
            ],
          ),
        );
    await tester.pumpWidget(app(0));
    expect(built, ['a']);
    await tester.pumpWidget(app(2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(built, ['a', 'c']);
    // Balik ke tab lama: state dipertahankan, tak dibangun ulang.
    await tester.pumpWidget(app(0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(built, ['a', 'c']);
  });

  test('Beranda dua fase: inti tampil dulu, berat menyusul', () {
    final src = read('lib/screens/beranda/beranda_screen.dart');
    expect(src.contains('final coreFuts = await Future.wait(['), isTrue);
    expect(src.contains('final heavyFuts = await Future.wait(['), isTrue);
    // Fase 1 mematikan skeleton sebelum fase 2 dimulai.
    final coreAt = src.indexOf('DIAG Beranda _load core done');
    final heavyAt = src.indexOf('final heavyFuts');
    expect(coreAt, greaterThan(0));
    expect(heavyAt, greaterThan(coreAt));
    // Hist 12 bulan + listMonth penuh ada di fase berat, bukan inti.
    final heavyBlock = src.substring(heavyAt, src.indexOf('final futs ='));
    expect(heavyBlock.contains('limit: 500'), isTrue);
    expect(heavyBlock.contains('listMonth(orgId, month)'), isTrue);
  });

  test('sinkron latar shell ditunda sesudah Beranda tampil', () {
    final src = read('lib/screens/shell/main_shell.dart');
    expect(src.contains('_deferredStart = Timer('), isTrue);
    expect(src.contains('Duration(milliseconds: 700)'), isTrue);
    // Start sync hanya di dalam timer tertunda, bukan initState langsung.
    expect(src.indexOf('EntitySync.start();'),
        greaterThan(src.indexOf('_deferredStart = Timer(')));
    expect(src.indexOf('TxOutbox.start();'),
        greaterThan(src.indexOf('_deferredStart = Timer(')));
    expect(src.contains('_deferredStart?.cancel();'), isTrue);
  });

  test('PBKDF2 PIN di isolate, iterasi + perilaku tetap', () {
    final src = read('lib/services/session_service.dart');
    expect(src.contains('compute(_derivePinIsolate'), isTrue);
    expect(src.contains('const _pinKdfIterations = 100000;'), isTrue);
    expect(src.contains("const _pinKdfPbkdf2 = 'pbkdf2-sha256:100000';"),
        isTrue);
    final lock = read('lib/screens/auth/lock_screen.dart');
    expect(lock.contains('widget.session.verifyPin(pinC.text)'), isTrue);
    expect(lock.contains('cacheWidth: 176'), isTrue);
  });
}
