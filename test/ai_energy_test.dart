import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/widgets/ai_energy.dart';

/// Motion AI Energy +337: edge glow hanya saat AI bekerja,
/// halo mengikuti amplitudo, morph status mengganti isi.
void main() {
  test('edge glow hanya aktif saat AI bekerja', () {
    expect(aiEdgeGlowActive(), isFalse);
    expect(aiEdgeGlowActive(listening: true), isTrue);
    expect(aiEdgeGlowActive(processing: true), isTrue);
    expect(aiEdgeGlowActive(sending: true), isTrue);
  });

  test('alpha halo mengikuti amplitudo dan dibatasi', () {
    expect(aiEnergyHaloAlpha(0), 0);
    expect(aiEnergyHaloAlpha(1), closeTo(0.55, 0.001));
    expect(aiEnergyHaloAlpha(2), closeTo(0.55, 0.001));
    expect(aiEnergyHaloAlpha(-1), 0);
  });

  testWidgets('edge glow tampil saat aktif, memudar saat idle',
      (tester) async {
    Widget app(bool active) => MaterialApp(
          home: Stack(children: [AiEdgeGlow(active: active)]),
        );
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(milliseconds: 350));
    final on = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: find.byType(AiEdgeGlow),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(on.opacity, 1);
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(milliseconds: 300));
    final off = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: find.byType(AiEdgeGlow),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(off.opacity, 0);
  });

  testWidgets('status morph mengganti isi mengikuti statusKey',
      (tester) async {
    Widget app(String s) => MaterialApp(
          home: AiStatusMorph(statusKey: s, child: Text(s)),
        );
    await tester.pumpWidget(app('mendengar'));
    expect(find.text('mendengar'), findsOneWidget);
    await tester.pumpWidget(app('memproses'));
    await tester.pumpAndSettle();
    expect(find.text('memproses'), findsOneWidget);
    expect(find.text('mendengar'), findsNothing);
  });

  testWidgets('reduce-motion: headline tampil langsung', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: AiHeadlineReveal(text: 'Mendengarkan...'),
        ),
      ),
    );
    expect(find.text('Mendengarkan...'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNothing);
  });
}
