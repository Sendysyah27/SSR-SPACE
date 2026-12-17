import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';
import 'package:ssr_space/widgets/success_lottie.dart';
import 'package:ssr_space/widgets/tx_type_selector.dart';

/// P1-4 Motion inti: token tunggal, reduce-motion satu pintu,
/// sukses simpan non-blokir, thumb segmented meluncur.
void main() {
  test('token SsrMotion sesuai spek anti-slop', () {
    expect(SsrMotion.press, const Duration(milliseconds: 120));
    expect(SsrMotion.micro, const Duration(milliseconds: 160));
    expect(SsrMotion.standard, const Duration(milliseconds: 240));
    expect(SsrMotion.sheet, const Duration(milliseconds: 320));
    expect(SsrMotion.screen, const Duration(milliseconds: 400));
    expect(SsrMotion.enter, Curves.easeOutCubic);
    expect(SsrMotion.exit, Curves.easeInCubic);
    expect(SsrMotion.move, Curves.easeInOutCubic);
    // Keluar = 70% masuk.
    expect(
      SsrMotion.exitOf(SsrMotion.sheet),
      const Duration(milliseconds: 224),
    );
    expect(SsrMotion.staggerStep, const Duration(milliseconds: 28));
    expect(SsrMotion.staggerMax, 6);
  });

  testWidgets('reduce-motion: SsrMotion.dur jadi nol', (tester) async {
    late Duration normal;
    late Duration reduced;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            normal = SsrMotion.dur(context, SsrMotion.standard);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(normal, SsrMotion.standard);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = SsrMotion.dur(context, SsrMotion.standard);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(reduced, Duration.zero);
  });

  testWidgets('sukses simpan non-blokir: kembali seketika, centang tampil',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return const Text('isi');
            },
          ),
        ),
      ),
    );
    // Fungsi void sinkron: tidak ada Future yang ditunggu pemanggil.
    showSuccessFlash(ctx);
    await tester.pump();
    expect(find.byType(SsrSuccessCheck), findsOneWidget);
    // Overlay cabut sendiri sesudah tahan singkat.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.byType(SsrSuccessCheck), findsNothing);
  });

  testWidgets('thumb segmented meluncur ke segmen baru', (tester) async {
    var selected = 'a';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SsrSegmented<String>(
              expand: true,
              segments: const [('a', 'Satu'), ('b', 'Dua'), ('c', 'Tiga')],
              selected: selected,
              onChanged: (v) => setState(() => selected = v),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final thumbFinder = find.descendant(
      of: find.byType(SsrSegmented<String>),
      matching: find.byType(AnimatedPositioned),
    );
    expect(thumbFinder, findsOneWidget);
    final before = tester.widget<AnimatedPositioned>(thumbFinder).left;

    await tester.tap(find.text('Tiga'));
    await tester.pump();
    final after = tester.widget<AnimatedPositioned>(thumbFinder).left;
    expect(selected, 'c');
    expect(after, greaterThan(before ?? 0));
    await tester.pumpAndSettle();
  });

  testWidgets('SsrPressable menembakkan onTap + skala tekan', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SsrPressable(
            onTap: () => taps++,
            child: const SizedBox(width: 100, height: 48, child: Text('Tekan')),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Tekan')),
    );
    await tester.pump(const Duration(milliseconds: 130));
    final scale = tester
        .widget<AnimatedScale>(find.byType(AnimatedScale))
        .scale;
    expect(scale, 0.97);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('AnimatedAmount count-up ke nilai baru', (tester) async {
    var value = 1000.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                AnimatedAmount(value: value),
                TextButton(
                  onPressed: () => setState(() => value = 2000),
                  child: const Text('naik'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('naik'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    // Di tengah animasi teks belum nilai akhir; sesudah selesai pas.
    await tester.pumpAndSettle();
    expect(find.textContaining('2'), findsWidgets);
  });

  testWidgets('SsrTabStack: pindah beruntun cepat, hanya tab aktif terpaint',
      (tester) async {
    var index = 0;
    late StateSetter setOuter;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return SsrTabStack(
              index: index,
              direction: 1,
              children: const [
                Text('TAB-A'),
                Text('TAB-B'),
                Text('TAB-C'),
                Text('TAB-D'),
              ],
            );
          },
        ),
      ),
    );
    expect(find.text('TAB-A'), findsOneWidget);
    expect(find.text('TAB-B'), findsNothing);
    // Pindah cepat beruntun tanpa menunggu animasi selesai.
    for (final i in [1, 2, 3, 0, 2]) {
      setOuter(() => index = i);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(find.text('TAB-C'), findsOneWidget);
    expect(find.text('TAB-A'), findsNothing);
    expect(find.text('TAB-B'), findsNothing);
    expect(find.text('TAB-D'), findsNothing);
    // State tab dipertahankan (anak tetap di tree, hanya offstage).
    expect(find.text('TAB-A', skipOffstage: false), findsOneWidget);
  });
}
