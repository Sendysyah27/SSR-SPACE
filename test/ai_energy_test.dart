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

  test('amplitudo gelombang liquid mengikuti level PCM', () {
    expect(aiLiquidWaveAmplitude(0), 5);
    expect(aiLiquidWaveAmplitude(1), 21);
    expect(aiLiquidWaveAmplitude(2), 21);
    expect(aiLiquidWaveAmplitude(-1), 5);
    // Memproses: panel menjepit, gelombang kecil berapa pun level.
    expect(aiLiquidWaveAmplitude(1, processing: true), 4);
    expect(aiLiquidPanelHeightFactor(), 1);
    expect(aiLiquidPanelHeightFactor(processing: true), 0.45);
  });

  test('edge glow +339 ringan: 2 lapis, 1 blur, reduce-motion tenang', () {
    expect(aiEdgeGlowPeakAlpha(), closeTo(0.72, 0.001));
    expect(aiEdgeGlowPeakAlpha(reduced: true), closeTo(0.288, 0.001));
    expect(aiEdgeGlowLayers.length, 2);
    expect(aiEdgeGlowBlurLayers, 1);
  });

  test('fase loop terkuantisasi ~30fps dan waveform memproses bernapas', () {
    // Nilai berdekatan dalam satu langkah = fase sama (repaint hemat).
    expect(aiQuantizedPhase(0.500, 210), aiQuantizedPhase(0.502, 210));
    expect(aiQuantizedPhase(0, 210), 0);
    // Memproses: bar bergerak mengikuti fase, bukan titik flat.
    final a = aiWaveBarLevel(level: 0, index: 3, processing: true, phase: 0);
    final b = aiWaveBarLevel(
        level: 0, index: 3, processing: true, phase: 1.6);
    expect(a, isNot(closeTo(b, 0.01)));
    expect(aiWaveBarLevel(level: 0.8, index: 0), 0.8);
  });

  testWidgets('panel liquid glass tampil dan menjepit saat memproses',
      (tester) async {
    Widget app(bool processing) => MaterialApp(
          home: Align(
            alignment: Alignment.topCenter,
            child: AiLiquidGlassPanel(
              level: 0.8,
              processing: processing,
              active: true,
            ),
          ),
        );
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(milliseconds: 350));
    final tall = tester.getSize(find.byType(AiLiquidGlassPanel)).height;
    expect(tall, closeTo(132, 1));
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(milliseconds: 400));
    final pinched = tester.getSize(find.byType(AiLiquidGlassPanel)).height;
    expect(pinched, closeTo(59.4, 2));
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
