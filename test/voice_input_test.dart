import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/quick_input_parse.dart';

void main() {
  test('normalisasi ucapan -> teks ketik-cepat', () {
    expect(normalizeSpoken('Makan Siang 25 Ribu'), 'makan siang 25 ribu');
    expect(normalizeSpoken('  gaji   5 JUTA rupiah  '), 'gaji 5 juta');
    expect(normalizeSpoken('Transfer 100RB DANA ke BCA'), 'transfer 100rb dana ke bca');
  });

  test('ucapan "makan siang 25 ribu" terparse penuh', () {
    final q = parseQuickInput(
      normalizeSpoken('Makan Siang 25 Ribu'),
      categories: const ['Makanan'],
      wallets: const [],
    )!;
    expect(q.amount, 25000);
    expect(q.type, 'out');
  });

  test('kosong tetap kosong', () {
    expect(normalizeSpoken('   '), '');
  });

  test('kode error recognizer -> kunci pesan', () {    expect(voiceErrorKey('error_no_match'), 'vc_hear');
    expect(voiceErrorKey('error_speech_timeout'), 'vc_hear');
    expect(voiceErrorKey('error_no_sound'), 'vc_hear');
    expect(voiceErrorKey('error_permission'), 'vc_denied');
    expect(voiceErrorKey('error_insufficient_permissions'), 'vc_denied');
    expect(voiceErrorKey('error_busy'), 'vc_error');
    expect(voiceErrorKey('error_client'), 'vc_error');
    expect(voiceErrorKey(''), 'vc_error');
    expect(voiceErrorKey('network'), 'vc_offline');
    expect(voiceErrorKey('error_network_timeout'), 'vc_offline');
  });

  test('urutan locale: Indonesia dulu, default cadangan terakhir', () {
    expect(voiceLocaleAttempts(null), [null]);
    expect(voiceLocaleAttempts('id-ID'), ['id-ID', 'id_ID', null]);
  });

  test('retry locale hanya bahasa ditolak sebelum ada caption', () {
    expect(
      voiceShouldRetryLocale('language_not_supported',
          hasCaption: false, attempt: 0, totalAttempts: 3),
      isTrue,
    );
    expect(
      voiceShouldRetryLocale('language_unavailable',
          hasCaption: false, attempt: 1, totalAttempts: 3),
      isTrue,
    );
    // Sudah ada caption: jangan ulang dengar.
    expect(
      voiceShouldRetryLocale('language_not_supported',
          hasCaption: true, attempt: 0, totalAttempts: 3),
      isFalse,
    );
    // Percobaan terakhir: tak ada lagi cadangan.
    expect(
      voiceShouldRetryLocale('language_not_supported',
          hasCaption: false, attempt: 2, totalAttempts: 3),
      isFalse,
    );
    // Error lain bukan urusan bahasa.
    expect(
      voiceShouldRetryLocale('no_match',
          hasCaption: false, attempt: 0, totalAttempts: 3),
      isFalse,
    );
    expect(
      voiceShouldRetryLocale('network',
          hasCaption: false, attempt: 0, totalAttempts: 3),
      isFalse,
    );
  });

  test('RMS dipetakan ke level animasi 0..1', () {
    expect(normalizeVoiceRms(-2), 0);
    expect(normalizeVoiceRms(10), 1);
    expect(normalizeVoiceRms(4), closeTo(0.5, 0.001));
    expect(normalizeVoiceRms(-20), 0);
    expect(normalizeVoiceRms(99), 1);
  });

  test('error recognizer + rekaman bersinyal -> proses AI (+335)', () {
    expect(
      voiceErrorAction(recordPeak: 5000, hasCaption: false),
      VoiceErrorAction.processRecording,
    );
    expect(
      voiceErrorAction(recordPeak: voiceSilentPeak + 1, hasCaption: false),
      VoiceErrorAction.processRecording,
    );
    // Caption ada walau rekaman bisu: tetap proses (fallback parse).
    expect(
      voiceErrorAction(recordPeak: 0, hasCaption: true),
      VoiceErrorAction.processRecording,
    );
  });

  test('error recognizer + rekaman bisu tanpa caption -> Coba Lagi', () {
    expect(
      voiceErrorAction(recordPeak: 0, hasCaption: false),
      VoiceErrorAction.retry,
    );
    expect(
      voiceErrorAction(recordPeak: voiceSilentPeak, hasCaption: false),
      VoiceErrorAction.retry,
    );
    expect(voiceRecordingHasSignal(voiceSilentPeak), isFalse);
    expect(voiceRecordingHasSignal(voiceSilentPeak + 1), isTrue);
  });

  test('level PCM rekaman -> waveform 0..1 skala akar', () {
    expect(normalizePcmLevel(0), 0);
    expect(normalizePcmLevel(-100), 0);
    expect(normalizePcmLevel(32767), 1);
    expect(normalizePcmLevel(99999), 1);
    // Suara bicara biasa sudah menggerakkan gelombang nyata.
    expect(normalizePcmLevel(3000), greaterThan(0.25));
    expect(normalizePcmLevel(10000), greaterThan(0.5));
    expect(
      normalizePcmLevel(1000) < normalizePcmLevel(10000),
      isTrue,
    );
  });

  test('format diagnostik mic', () {
    expect(formatMicDiagnostic(null, null), 'err:-/st:-');
    expect(
      formatMicDiagnostic('error_no_match', 'notListening'),
      'err:error_no_match/st:notListening',
    );
  });

  test('auto-stop: belum bicara tidak berhenti karena hening', () {
    final t = VoiceSilenceTracker();
    expect(t.add(0, 0), isFalse);
    expect(t.add(300, 5000), isFalse);
    expect(t.add(0, 10000), isFalse);
    expect(t.speechSeen, isFalse);
  });

  test('auto-stop: bicara lalu hening 1,6 dtk berhenti', () {
    final t = VoiceSilenceTracker();
    expect(t.add(5000, 0), isFalse);
    expect(t.add(4000, 500), isFalse);
    expect(t.speechSeen, isTrue);
    expect(t.add(100, 1500), isFalse);
    expect(t.add(100, 2099), isFalse);
    expect(t.add(100, 2100), isTrue);
  });

  test('auto-stop: bicara lagi menggeser jendela hening', () {
    final t = VoiceSilenceTracker();
    expect(t.add(5000, 0), isFalse);
    expect(t.add(100, 1500), isFalse);
    expect(t.add(6000, 1550), isFalse);
    expect(t.add(100, 3000), isFalse);
    expect(t.add(100, 3150), isTrue);
  });

  test('auto-stop: ambang bicara ketat di atas 1200', () {
    final t = VoiceSilenceTracker();
    expect(t.add(voiceSpeechPeak, 0), isFalse);
    expect(t.speechSeen, isFalse);
    expect(t.add(voiceSpeechPeak + 1, 100), isFalse);
    expect(t.speechSeen, isTrue);
  });

  test('auto-stop: batas maks 20 dtk apa pun yang terjadi', () {
    final bisu = VoiceSilenceTracker();
    expect(bisu.add(0, 0), isFalse);
    expect(bisu.add(0, voiceMaxRecordMs - 1), isFalse);
    expect(bisu.add(0, voiceMaxRecordMs), isTrue);
    final ramai = VoiceSilenceTracker();
    expect(ramai.add(9000, 0), isFalse);
    expect(ramai.add(9000, voiceMaxRecordMs), isTrue);
  });

  test('auto-stop: reset mengosongkan riwayat', () {
    final t = VoiceSilenceTracker();
    t.add(5000, 0);
    t.reset();
    expect(t.speechSeen, isFalse);
    expect(t.add(100, 5000), isFalse);
  });
}
