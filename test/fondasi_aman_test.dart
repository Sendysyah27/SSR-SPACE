import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/fondasi_aman.dart';

void main() {
  group('resolveAiRoute (tanpa kunci bawaan)', () {
    test('default tanpa kunci sendiri -> server', () {
      expect(
        resolveAiRoute(storedProvider: 'nine', hasOwnNineKey: false),
        'server',
      );
      expect(
        resolveAiRoute(storedProvider: '', hasOwnNineKey: false),
        'server',
      );
    });
    test('nine hanya dengan kunci sendiri', () {
      expect(
        resolveAiRoute(storedProvider: 'nine', hasOwnNineKey: true),
        'nine',
      );
    });
    test('zen tetap pilihan pengguna', () {
      expect(
        resolveAiRoute(storedProvider: 'zen', hasOwnNineKey: false),
        'zen',
      );
    });
  });

  group('min-version', () {
    test('parse kode build', () {
      expect(parseVersionCode('2.88.6+326'), 326);
      expect(parseVersionCode('2.88.6'), isNull);
    });
    test('di bawah minimum diblokir, sama/di atas lolos', () {
      expect(minVersionBlocked(currentCode: 325, minCode: 326), isTrue);
      expect(minVersionBlocked(currentCode: 326, minCode: 326), isFalse);
      expect(minVersionBlocked(currentCode: 330, minCode: 326), isFalse);
    });
    test('offline/tak dikenal fail-open', () {
      expect(minVersionBlocked(currentCode: 325, minCode: null), isFalse);
      expect(minVersionBlocked(currentCode: null, minCode: 326), isFalse);
    });
  });

  group('konfirmasi hapus akun', () {
    test('harus ketik HAPUS persis', () {
      expect(deleteConfirmValid('HAPUS'), isTrue);
      expect(deleteConfirmValid(' HAPUS '), isTrue);
      expect(deleteConfirmValid('hapus'), isFalse);
      expect(deleteConfirmValid(''), isFalse);
      expect(deleteConfirmValid('HAPUS AKUN'), isFalse);
    });
  });

  group('timeout chat (hotfix 327)', () {
    test('satu percobaan maks 60 dtk, bukan gantung 2 menit', () {
      expect(aiChatAttemptTimeout.inSeconds, 60);
      expect(aiChatMaxAttempts, 2);
    });
    test('gagal cepat coba lagi sekali, gagal lambat tidak diulang', () {
      expect(
        shouldRetryAiChat(
            code: 'server', detail: '', attempt: 0, elapsedSeconds: 3),
        isTrue,
      );
      expect(
        shouldRetryAiChat(
            code: 'server', detail: '', attempt: 1, elapsedSeconds: 3),
        isFalse,
      );
      // Timeout 60 dtk: JANGAN retry diam (kasus ±2 menit 17 Des).
      expect(
        shouldRetryAiChat(
            code: 'timeout', detail: '', attempt: 0, elapsedSeconds: 60),
        isFalse,
      );
      expect(
        shouldRetryAiChat(
            code: 'server', detail: 'AI_UPSTREAM', attempt: 0,
            elapsedSeconds: 25),
        isFalse,
      );
    });
    test('kuota/sesi/kunci ditolak tidak diulang', () {
      expect(
        shouldRetryAiChat(
            code: 'server',
            detail: 'Kuota AI bulan ini habis',
            attempt: 0,
            elapsedSeconds: 1),
        isFalse,
      );
      expect(
        shouldRetryAiChat(
            code: 'denied', detail: '', attempt: 0, elapsedSeconds: 1),
        isFalse,
      );
      expect(
        shouldRetryAiChat(
            code: 'server',
            detail: 'Sesi login berakhir',
            attempt: 0,
            elapsedSeconds: 1),
        isFalse,
      );
    });
  });

  group('rantai fallback 9router (hotfix 328)', () {
    test('model terpilih dulu, lalu cadangan tanpa duplikat', () {
      expect(nineModelChain('sb/google/gemini-3.5-flash-lite'), [
        'sb/google/gemini-3.5-flash-lite',
        'sb/google/gemini-3.1-flash-lite',
        'sb/openai/gpt-4.1-mini',
        'sb/openai/gpt-4o-mini',
      ]);
      // Pilihan manual = salah satu cadangan: tidak dobel.
      expect(nineModelChain('sb/openai/gpt-4o-mini'), [
        'sb/openai/gpt-4o-mini',
        'sb/google/gemini-3.1-flash-lite',
        'sb/openai/gpt-4.1-mini',
      ]);
      expect(nineModelChain('model-manual').first, 'model-manual');
    });
    test('anggaran total 75 dtk, percobaan maks 25 dtk', () {
      expect(nineChatBudgetSeconds, 75);
      expect(
        nineNextAttemptSeconds(
            elapsedSeconds: 0, attemptIndex: 0, chainLength: 4),
        25,
      );
      // Gagal cepat: sisa anggaran besar, tetap maks 25.
      expect(
        nineNextAttemptSeconds(
            elapsedSeconds: 3, attemptIndex: 1, chainLength: 4),
        25,
      );
      // Mendekati batas: timeout = sisa anggaran.
      expect(
        nineNextAttemptSeconds(
            elapsedSeconds: 60, attemptIndex: 2, chainLength: 4),
        15,
      );
      // Anggaran habis / rantai selesai -> berhenti (error jujur).
      expect(
        nineNextAttemptSeconds(
            elapsedSeconds: 72, attemptIndex: 3, chainLength: 4),
        isNull,
      );
      expect(
        nineNextAttemptSeconds(
            elapsedSeconds: 10, attemptIndex: 4, chainLength: 4),
        isNull,
      );
    });
  });

  test('privacy URL publik https', () {
    expect(privacyPolicyUrl, startsWith('https://pos-ssr.site/'));
  });
}
