import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';

/// +360: regresi background kucing tidak muncul karena watermark hanya
/// ada di SsrEntrySheet sedangkan sheet utama SSREntrySheet. Tes ini
/// membuktikan widget bersama TxBgWatermark ter-render dengan aset +
/// opacity benar di kedua tema.
void main() {
  Future<void> pump(WidgetTester tester, Brightness brightness) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: const Scaffold(
          body: Stack(children: [TxBgWatermark(), SizedBox.expand()]),
        ),
      ),
    );
  }

  testWidgets('watermark terang: aset light opacity 0.15', (tester) async {
    await pump(tester, Brightness.light);
    final opacity = tester.widget<Opacity>(find.byType(Opacity));
    expect(opacity.opacity, 0.15);
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      'assets/illustrations/tx_bg_logo_light.png',
    );
    expect(find.byType(IgnorePointer), findsWidgets);
  });

  testWidgets('watermark gelap: aset dark opacity 0.17', (tester) async {
    await pump(tester, Brightness.dark);
    final opacity = tester.widget<Opacity>(find.byType(Opacity));
    expect(opacity.opacity, 0.17);
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      'assets/illustrations/tx_bg_logo_dark.png',
    );
  });
}
