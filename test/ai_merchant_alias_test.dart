import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';

MerchantAlias mk(String key, {String? category, String? wallet, int count = 1}) =>
    MerchantAlias(
      key: key,
      category: category,
      wallet: wallet,
      count: count,
      lastUsed: '2026-10-21T00:00:00.000',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalizeMerchantKey', () {
    test('buang stopword + tanda baca', () {
      expect(normalizeMerchantKey('Beli Kopi di KopKen!'), 'kopi kopken');
    });
    test('kosong -> kosong', () {
      expect(normalizeMerchantKey(''), '');
      expect(normalizeMerchantKey('beli di'), '');
    });
    test('transfer via DANA', () {
      expect(normalizeMerchantKey('TRANSFER via DANA'), 'transfer dana');
    });
    test('P2-11 buang digit run panjang (>=7)', () {
      expect(normalizeMerchantKey('transfer 1234567890'), 'transfer');
      expect(
        RegExp(r'\d{7,}').hasMatch(normalizeMerchantKey('topup 9876543210')),
        isFalse,
      );
    });
    test('P2-11 nominal pendek tetap utuh', () {
      expect(normalizeMerchantKey('kopi 25000'), 'kopi 25000');
    });
    test('P2-11 mask PII kartu/rekening tidak bocor penuh', () {
      final k = normalizeMerchantKey('rekening 1234567890');
      expect(k.contains('1234567890'), isFalse);
      expect(k.contains('7890'), isTrue);
    });
  });

  group('trigramSimilarity', () {
    test('string sama -> 1.0', () {
      expect(trigramSimilarity('kopken', 'kopken'), 1.0);
    });
    test('tak terkait -> di bawah ambang', () {
      expect(trigramSimilarity('kopken', 'starbucks'),
          lessThan(aliasTrigramThreshold));
    });
    test('awalan sama panjang -> di atas ambang', () {
      expect(trigramSimilarity('kopi kenangan', 'kopi kenangan jiwa'),
          greaterThanOrEqualTo(aliasTrigramThreshold));
    });
  });

  group('findAliasFor', () {
    test('teks mengandung kunci alias -> hit', () {
      final aliases = [mk('kopken', category: 'Minuman', count: 3)];
      final hit = findAliasFor('kopi di kopken tadi', aliases);
      expect(hit, isNotNull);
      expect(hit!.key, 'kopken');
    });
    test('teks tak terkait -> null', () {
      final aliases = [mk('kopken', category: 'Minuman', count: 3)];
      expect(findAliasFor('bayar listrik pln', aliases), isNull);
    });
    test('count tertinggi menang', () {
      final aliases = [
        mk('kopi', category: 'Makanan', count: 1),
        mk('kopi kenangan', category: 'Minuman', count: 5),
      ];
      final hit = findAliasFor('kopi kenangan', aliases);
      expect(hit!.category, 'Minuman');
    });
  });

  group('store + skenario belajar', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('upsert dua kali teks mirip -> 1 alias count 2', () async {
      await upsertMerchantAlias(
          sourceText: 'Kopi KopKen', category: 'Minuman', wallet: 'Kas');
      await upsertMerchantAlias(
          sourceText: 'kopi di kopken', category: 'Minuman', wallet: 'Kas');
      final all = await loadMerchantAliases();
      expect(all.length, 1);
      expect(all.first.count, 2);
      expect(all.first.category, 'Minuman');
    });

    test('koreksi kategori merchant X -> hint pencatatan berikutnya', () async {
      // Simulasi hasil koreksi: user mengubah kategori merchant kopken
      // menjadi Minuman (nilai final yang dipelajari).
      await upsertMerchantAlias(
          sourceText: 'kopken', category: 'Minuman', wallet: 'DANA');
      final aliases = await loadMerchantAliases();
      final hit = findAliasFor('kopken', aliases);
      expect(hit, isNotNull);
      final block = aliasHintBlock(hit!);
      expect(block, contains('Minuman'));
      expect(block, contains('DANA'));
    });
  });
  group('Fase 1 +368 scan/suara/hapus', () {
    const cats = ['Belanja', 'Minuman', 'Transportasi'];
    const wallets = ['DANA', 'Kas', 'BCA'];

    test('applyAliasHint: merchant cocok mengisi kosong', () {
      final aliases = [mk('indomaret', category: 'Belanja', wallet: 'DANA', count: 4)];
      final filled = applyAliasHint(
        text: 'Indomaret',
        aliases: aliases,
        categories: cats,
        wallets: wallets,
      );
      expect(filled.category, 'Belanja');
      expect(filled.wallet, 'DANA');
    });

    test('applyAliasHint: pilihan eksplisit tidak ditimpa', () {
      final aliases = [mk('indomaret', category: 'Belanja', wallet: 'DANA')];
      final filled = applyAliasHint(
        text: 'indomaret',
        aliases: aliases,
        categories: cats,
        wallets: wallets,
        category: 'Minuman',
        wallet: 'Kas',
      );
      expect(filled.category, 'Minuman');
      expect(filled.wallet, 'Kas');
    });

    test('applyAliasHint: tak cocok / kategori alias tak dikenal -> kosong', () {
      final aliases = [mk('indomaret', category: 'Hiburan', wallet: 'OVO')];
      final filled = applyAliasHint(
        text: 'indomaret',
        aliases: aliases,
        categories: cats,
        wallets: wallets,
      );
      expect(filled.category, isNull);
      expect(filled.wallet, isNull);
      final none = applyAliasHint(
        text: 'bayar listrik',
        aliases: aliases,
        categories: cats,
        wallets: wallets,
      );
      expect(none.category, isNull);
      expect(none.wallet, isNull);
    });

    test('aliasCategoryFor: format Induk > Sub diambil induknya', () {
      final a = mk('kopken', category: 'Minuman > Kopi');
      expect(aliasCategoryFor(a, cats), 'Minuman');
    });

    test('merchantAliasHintLines: tersering dulu + cap', () {
      final aliases = [
        mk('a', category: 'Belanja', count: 1),
        mk('b', category: 'Minuman', wallet: 'Kas', count: 9),
        mk('c', category: 'Belanja', count: 5),
      ];
      final lines = merchantAliasHintLines(aliases, cap: 2);
      expect(lines.length, 2);
      expect(lines.first, contains('"b"'));
      expect(lines.first, contains('dompet Kas'));
    });

    test('removeMerchantAlias: terhapus lokal, tak dipakai lagi', () async {
      SharedPreferences.setMockInitialValues({});
      await upsertMerchantAlias(
          sourceText: 'indomaret', category: 'Belanja', wallet: 'DANA');
      expect((await loadMerchantAliases()).length, 1);
      await removeMerchantAlias('indomaret');
      final after = await loadMerchantAliases();
      expect(after, isEmpty);
      expect(findAliasFor('indomaret', after), isNull);
    });
  });
}
