import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_layout.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_state.dart';

void main() {
  group('breakpoint layout SSR Entry Sheet (spek §3)', () {
    test('lebar kecil <360: margin 12, key 44, field bertumpuk', () {
      for (final w in [319.0, 320.0, 359.0]) {
        final l = resolveSsrEntryLayout(width: w, height: 700);
        expect(l.mode, SsrEntryLayoutMode.compact, reason: 'w=$w');
        expect(l.margin, 12);
        expect(l.keyHeight, 44);
        expect(l.stackFields, isTrue);
        expect(l.isDialog, isFalse);
      }
    });

    test('360-599: satu kolom key 48, konten maks 520 di 480+', () {
      final a = resolveSsrEntryLayout(width: 360, height: 800);
      expect(a.mode, SsrEntryLayoutMode.standard);
      expect(a.margin, 16);
      expect(a.keyHeight, 48);
      expect(a.contentMaxWidth, isNull);
      final b = resolveSsrEntryLayout(width: 599, height: 800);
      expect(b.mode, SsrEntryLayoutMode.standard);
      expect(b.contentMaxWidth, 520);
    });

    test('600-719: dialog 560 satu kolom', () {
      for (final w in [600.0, 719.0]) {
        final l = resolveSsrEntryLayout(width: w, height: 900);
        expect(l.mode, SsrEntryLayoutMode.dialogSingle, reason: 'w=$w');
        expect(l.dialogMaxWidth, 560);
        expect(l.twoColumn, isFalse);
      }
    });

    test('>=720: dialog 720 dua kolom key 56', () {
      for (final w in [720.0, 768.0, 1024.0]) {
        final l = resolveSsrEntryLayout(width: w, height: 900);
        expect(l.mode, SsrEntryLayoutMode.dialogTwo, reason: 'w=$w');
        expect(l.dialogMaxWidth, 720);
        expect(l.twoColumn, isTrue);
        expect(l.keyHeight, 56);
      }
    });

    test('tinggi <480: ringkas dua kolom key 40; 480 normal', () {
      final l = resolveSsrEntryLayout(width: 844, height: 479);
      expect(l.mode, SsrEntryLayoutMode.landscape);
      expect(l.twoColumn, isTrue);
      expect(l.compactHeight, isTrue);
      expect(l.keyHeight, 40);
      final n = resolveSsrEntryLayout(width: 844, height: 480);
      expect(n.mode, SsrEntryLayoutMode.dialogTwo);
    });

    test('font besar: key membesar, field bertumpuk', () {
      final l = resolveSsrEntryLayout(
        width: 412,
        height: 800,
        textScale: 1.3,
      );
      expect(l.keyHeight, 52);
      expect(l.stackFields, isTrue);
    });

    test('font nominal menyusut per digit, min 24', () {
      expect(ssrAmountFontSize(40, 6), 40);
      expect(ssrAmountFontSize(40, 10), lessThan(40));
      expect(ssrAmountFontSize(40, 30), 24);
    });
  });

  group('draft form state', () {
    test('encode/decode round-trip', () {
      final s = SsrEntryFormState(
        type: 'transfer',
        category: 'Transfer',
        subcategory: 'Top up',
        tags: ['Reimburse'],
        digits: '125000',
        currency: 'IDR',
        walletId: 'w1',
        toWalletId: 'w2',
        title: 'Judul',
        note: 'Catatan',
        feeDigits: '2500',
      );
      final back = SsrEntryFormState.decodeDraft(s.encodeDraft());
      expect(back, isNotNull);
      expect(back!.type, 'transfer');
      expect(back.digits, '125000');
      expect(back.tags, ['Reimburse']);
      expect(back.feeDigits, '2500');
      expect(back.hasContent, isTrue);
    });

    test('draft rusak/absen -> null', () {
      expect(SsrEntryFormState.decodeDraft(null), isNull);
      expect(SsrEntryFormState.decodeDraft(''), isNull);
      expect(SsrEntryFormState.decodeDraft('{rusak'), isNull);
    });
  });
}
