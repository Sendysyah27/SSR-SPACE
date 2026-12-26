// Batch +367: satu panggilan Mang AI = satu catatan kuota.
// Jalur server dicatat Edge Function; klien tidak mencatat lagi.
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/ai_quota.dart';
import 'package:ssr_space/services/ai_server_client.dart';

void main() {
  group('aiClientShouldRecordUsage', () {
    test('jalur server: klien TIDAK mencatat (EF yang mencatat)', () {
      expect(
        aiClientShouldRecordUsage(
          provider: serverProviderName,
          isLocalProvider: false,
        ),
        isFalse,
      );
    });

    test('9router lokal/manual: bebas kuota, klien tidak mencatat', () {
      expect(
        aiClientShouldRecordUsage(
          provider: 'nine-router',
          isLocalProvider: true,
        ),
        isFalse,
      );
    });

    test('zen (tanpa EF): klien yang mencatat', () {
      expect(
        aiClientShouldRecordUsage(
          provider: 'zen-http',
          isLocalProvider: false,
        ),
        isTrue,
      );
    });

    test('provider tak dikenal non-lokal: klien mencatat', () {
      expect(
        aiClientShouldRecordUsage(provider: 'lain', isLocalProvider: false),
        isTrue,
      );
    });
  });
}
