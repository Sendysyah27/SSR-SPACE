import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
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
    const raw = '{"transcript":"gaji 5 juta masuk BCA","amount":';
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
  group('Fase 1 +368 alias suara', () {
    const aliasCats = ['Belanja', 'Minuman', 'Makanan'];
    const aliasWallets = ['DANA', 'Kas'];
    final aliases = [
      const MerchantAlias(
        key: 'indomaret',
        category: 'Belanja',
        wallet: 'DANA',
        count: 4,
        lastUsed: '2026-12-27T00:00:00.000',
      ),
    ];

    test('hasil AI kosong kategori/dompet diisi alias merchant', () {
      final ai = parseVoiceAiJson(
        '{"transcript":"belanja di indomaret lima puluh ribu",'
        '"amount":50000,"type":"out","category":null,"wallet":null,'
        '"title":"indomaret"}',
        categories: aliasCats,
        wallets: aliasWallets,
      );
      final chosen = chooseVoiceResult(
        ai: ai,
        heard: '',
        categories: aliasCats,
        wallets: aliasWallets,
        aliases: aliases,
      )!;
      expect(chosen.q.category, 'Belanja');
      expect(chosen.q.walletName, 'DANA');
    });

    test('pilihan eksplisit hasil model tidak ditimpa alias', () {
      final ai = parseVoiceAiJson(
        '{"transcript":"indomaret lima puluh ribu pakai Kas",'
        '"amount":50000,"type":"out","category":"Minuman","wallet":"Kas",'
        '"title":"indomaret"}',
        categories: aliasCats,
        wallets: aliasWallets,
      );
      final chosen = chooseVoiceResult(
        ai: ai,
        heard: '',
        categories: aliasCats,
        wallets: aliasWallets,
        aliases: aliases,
      )!;
      expect(chosen.q.category, 'Minuman');
      expect(chosen.q.walletName, 'Kas');
    });

    test('fallback on-device: alias mengisi yang kosong', () {
      final chosen = chooseVoiceFallback(
        aiTranscript: '',
        heard: 'indomaret 50 ribu',
        categories: aliasCats,
        wallets: aliasWallets,
        aliases: aliases,
      )!;
      expect(chosen.q.amount, 50000);
      expect(chosen.q.walletName, 'DANA');
    });

    test('prompt suara memuat hint kebiasaan, tanpa alias tak berubah', () {
      final withHint = voiceAiPrompt(
        categories: aliasCats,
        wallets: aliasWallets,
        aliasHints: merchantAliasHintLines(aliases),
      );
      expect(withHint, contains('Kebiasaan user'));
      expect(withHint, contains('indomaret'));
      final plain = voiceAiPrompt(categories: aliasCats, wallets: aliasWallets);
      expect(plain, isNot(contains('Kebiasaan user')));
    });
  });
}
