import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/voice_ai.dart';

void main() {
  const cats = ['Makanan', 'Transportasi', 'Gaji'];
  const wallets = ['GoPay', 'BCA', 'Kas'];

  test('JSON AI valid lolos validasi keras', () {
    final r = parseVoiceAiJson(
      '{"transcript":"makan siang dua puluh lima ribu pakai GoPay",'
      '"amount":25000,"type":"out","category":"Makanan",'
      '"wallet":"GoPay","title":"makan siang"}',
      categories: cats,
      wallets: wallets,
    )!;
    expect(r.amount, 25000);
    expect(r.type, 'out');
    expect(r.category, 'Makanan');
    expect(r.walletName, 'GoPay');
    expect(r.title, 'makan siang');
  });

  test('JSON dibungkus fence/prosa tetap terbaca, gaji masuk', () {
    final r = parseVoiceAiJson(
      'Berikut hasilnya:\n```json\n{"transcript":"gaji lima juta masuk BCA",'
      '"amount":5000000,"type":"in","category":"Gaji","wallet":"bca",'
      '"title":"gaji"}\n```',
      categories: cats,
      wallets: wallets,
    )!;
    expect(r.amount, 5000000);
    expect(r.type, 'in');
    expect(r.walletName, 'BCA'); // cocok daftar, kapitalisasi daftar
  });

  test('kategori/dompet karangan model jadi null, bukan lolos', () {
    final r = parseVoiceAiJson(
      '{"transcript":"x","amount":10000,"type":"keluar",'
      '"category":"Hiburan","wallet":"OVO","title":"x"}',
      categories: cats,
      wallets: wallets,
    )!;
    expect(r.type, 'out');
    expect(r.category, isNull);
    expect(r.walletName, isNull);
  });

  test('nominal/type rusak ditolak total', () {
    expect(
      parseVoiceAiJson(
        '{"amount":0,"type":"out"}',
        categories: cats,
        wallets: wallets,
      ),
      isNull,
    );
    expect(
      parseVoiceAiJson(
        '{"amount":-5,"type":"out"}',
        categories: cats,
        wallets: wallets,
      ),
      isNull,
    );
    expect(
      parseVoiceAiJson(
        '{"amount":1000,"type":"transfer"}',
        categories: cats,
        wallets: wallets,
      ),
      isNull,
    );
    expect(
      parseVoiceAiJson('bukan json', categories: cats, wallets: wallets),
      isNull,
    );
  });

  test('AI valid menang atas tebakan on-device, sumber ai', () {
    final ai = parseVoiceAiJson(
      '{"transcript":"makan siang 25 ribu","amount":25000,"type":"out",'
      '"category":"Makanan","wallet":"GoPay","title":"makan siang"}',
      categories: cats,
      wallets: wallets,
    );
    final chosen = chooseVoiceResult(
      ai: ai,
      heard: 'Morgan Lewis',
      categories: cats,
      wallets: wallets,
    )!;
    expect(chosen.source, 'ai');
    expect(chosen.q.amount, 25000);
    expect(chosen.q.walletName, 'GoPay');
  });

  test('AI gagal: jatuh ke parse on-device, sumber perangkat', () {
    final chosen = chooseVoiceFallback(
      aiTranscript: '',
      heard: 'makan siang 25 ribu pakai GoPay',
      categories: cats,
      wallets: wallets,
    )!;
    expect(chosen.source, 'device');
    expect(chosen.q.amount, 25000);
    expect(chosen.q.type, 'out');
  });

  test('JSON rusak tapi transkrip AI ada: parse lokal, sumber ai', () {
    final raw = '{"transcript":"gaji 5 juta masuk BCA","amount":';
    final chosen = chooseVoiceFallback(
      aiTranscript: extractVoiceTranscript(raw),
      heard: 'Morgan Lewis',
      categories: cats,
      wallets: wallets,
    )!;
    expect(chosen.source, 'ai');
    expect(chosen.q.amount, 5000000);
    expect(chosen.q.type, 'in');
  });

  test('semua kosong: null, bukan draft karangan', () {
    expect(
      chooseVoiceFallback(
        aiTranscript: '',
        heard: '',
        categories: cats,
        wallets: wallets,
      ),
      isNull,
    );
    expect(extractVoiceTranscript('tanpa field'), '');
  });
}
