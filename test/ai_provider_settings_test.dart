import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/widgets/ai_provider_settings.dart';

// Pengaturan 9router/provider hanya di Pengaturan Mang AI
// (2.88.10+330); chat cuma chip label. Tes ini menjaga kontrolnya
// benar-benar ada + bisa dipilih di widget pengaturan.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Secure storage tak ada di test: jawab null (belum ada key).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
  });

  testWidgets('kontrol provider tampil, 9router membuka field key',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AiProviderSettings()),
      ),
    );
    // _load async platform channel: beri waktu nyata lalu pump.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('9router'), findsOneWidget);
    expect(find.text('Server'), findsOneWidget);
    expect(find.text('Zen'), findsOneWidget);
    // Default server: field 9router belum tampil.
    expect(find.text('API key 9router'), findsNothing);
    await tester.tap(find.text('9router'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('API key 9router'), findsOneWidget);
    expect(find.text('Base URL'), findsOneWidget);
    expect(find.text('Model'), findsOneWidget);
  });
}
