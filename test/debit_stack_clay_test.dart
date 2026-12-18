import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/services/category_icons.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';
import 'package:ssr_space/widgets/debit_card.dart';
import 'package:ssr_space/widgets/wallet_card_stack.dart';

// Batch +345 (Gas Sendy 18 Des 2026, tema gelap DAN terang):
// Beranda kartu surplus -> kartu debit datar hitam-putih, Dompet ->
// tumpukan kartu vertikal overlap logo monokrom, ikon app kucing clay,
// ikon kategori 10 clay hitam-putih di semua permukaan kategori.
void main() {
  String read(String path) => File(path).readAsStringSync();

  String assetNameOf(Image img) {
    var provider = img.image;
    if (provider is ResizeImage) provider = provider.imageProvider;
    return (provider as AssetImage).assetName;
  }

  bool isGray(Color c) {
    final v = c.toARGB32();
    final r = (v >> 16) & 0xFF;
    final g = (v >> 8) & 0xFF;
    final b = v & 0xFF;
    return r == g && g == b;
  }

  Widget wrap(Widget child, Brightness brightness) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  DebitSurplusCard debitCard() => const DebitSurplusCard(
    surplus: 1250000,
    totalIn: 2000000,
    totalOut: 750000,
    inShare: 0.72,
    label: 'SURPLUS',
    diffLabel: 'Selisih bulan ini',
    periodLabel: 'Desember 2026',
    pctLabel: '+166% dari pengeluaran',
    inLabel: 'Masuk',
    outLabel: 'Keluar',
    holderName: 'SENDY SYAH',
  );

  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    testWidgets('kartu debit surplus ${dark ? 'gelap' : 'terang'}: '
        'isi dinamis + hitam-putih murni', (tester) async {
      maskAmounts.value = false;
      await tester.pumpWidget(wrap(debitCard(), brightness));
      await tester.pump();
      expect(find.text('SSR SPACE'), findsOneWidget);
      expect(find.text('DEBIT'), findsOneWidget);
      expect(find.text('SURPLUS'), findsOneWidget);
      expect(find.text('Selisih bulan ini · Desember 2026'), findsOneWidget);
      expect(find.text('SENDY SYAH'), findsOneWidget);
      expect(find.textContaining('1.250.000'), findsOneWidget);
      expect(find.textContaining('2.000.000'), findsOneWidget);
      expect(find.textContaining('750.000'), findsOneWidget);
      // Semua warna teks + dekorasi kartu grayscale (nol hijau).
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final c = t.style?.color;
        if (c != null) expect(isGray(c), isTrue, reason: 'teks $c');
      }
      final containers = tester.widgetList<Container>(find.byType(Container));
      var sawCardBg = false;
      for (final c in containers) {
        final d = c.decoration;
        if (d is BoxDecoration && d.color != null) {
          expect(isGray(d.color!), isTrue, reason: 'dekorasi ${d.color}');
          if (d.color == (dark ? const Color(0xFF050505) : Colors.white)) {
            sawCardBg = true;
          }
        }
      }
      expect(sawCardBg, isTrue, reason: 'latar kartu ikut tema');
      // Maskot kucing clay + pola gelombang terpasang.
      final assets = tester
          .widgetList<Image>(find.byType(Image))
          .map(assetNameOf)
          .toList();
      expect(assets, contains('assets/illustrations/clay_maskot_kucing.png'));
      expect(assets, contains('assets/illustrations/debit_wave.png'));
    });

    testWidgets('tumpukan dompet ${dark ? 'gelap' : 'terang'}: strip '
        'ketuk + logo monokrom + fallback inisial', (tester) async {
      Wallet? tapped;
      final items = [
        Wallet(id: '1', orgId: 'o', name: 'BCA', type: 'bank'),
        Wallet(id: '2', orgId: 'o', name: 'DANA', type: 'ewallet'),
        Wallet(id: '3', orgId: 'o', name: 'Kas Tunai', type: 'cash'),
      ];
      await tester.pumpWidget(
        wrap(
          WalletCardStack(
            items: items,
            typeLabelOf: (t) => t,
            balanceTextOf: (id) => 'Rp ${id}00.000',
            onTap: (w) => tapped = w,
          ),
          brightness,
        ),
      );
      await tester.pump();
      expect(find.text('BCA'), findsOneWidget);
      expect(find.text('DANA'), findsOneWidget);
      expect(find.text('Kas Tunai'), findsOneWidget);
      // Saldo kartu front (terbawah) terlihat penuh.
      expect(find.text('Rp 300.000'), findsOneWidget);
      // Logo brand dimonokromkan via ColorFiltered; Kas = inisial K.
      expect(find.byType(ColorFiltered), findsNWidgets(2));
      expect(find.text('K'), findsOneWidget);
      // Ketuk strip kartu pertama masuk detail dompet itu
      // (+346: sesudah animasi angkat 150ms).
      await tester.tap(find.text('BCA'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(tapped?.id, '1');
    });

    testWidgets('ikon kategori clay varian ${dark ? 'gelap' : 'terang'}', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const CategoryClayIcon(category: 'Makanan', size: 38), brightness),
      );
      await tester.pump();
      final img = tester.widget<Image>(find.byType(Image));
      expect(
        assetNameOf(img),
        'assets/illustrations/clay_cat_makanan_${dark ? 'dark' : 'light'}.png',
      );
    });
  }

  testWidgets('sembunyi nominal menyamarkan kartu debit', (tester) async {
    maskAmounts.value = true;
    addTearDown(() => maskAmounts.value = false);
    await tester.pumpWidget(wrap(debitCard(), Brightness.dark));
    await tester.pump();
    expect(find.textContaining('1.250.000'), findsNothing);
    expect(find.textContaining('••••••'), findsWidgets);
  });

  test('pemetaan 10 kategori bawaan ke tile clay + fallback custom', () {
    expect(clayKeyForCategory('Makanan'), 'makanan');
    expect(clayKeyForCategory('Transportasi'), 'transportasi');
    expect(clayKeyForCategory('Belanja'), 'belanja');
    expect(clayKeyForCategory('Tagihan'), 'tagihan');
    expect(clayKeyForCategory('Kesehatan'), 'kesehatan');
    expect(clayKeyForCategory('Pendidikan'), 'pendidikan');
    expect(clayKeyForCategory('Hiburan'), 'hiburan');
    expect(clayKeyForCategory('Pulsa & Internet'), 'pulsa');
    expect(clayKeyForCategory('Tabungan'), 'tabungan');
    expect(clayKeyForCategory('Lainnya'), 'lainnya');
    expect(clayKeyForCategory('Kategori Custom Saya'), 'lainnya');
    expect(clayKeyForCategory(null), 'lainnya');
    expect(
      clayAssetForMetaIcon('food', dark: true),
      'assets/illustrations/clay_cat_makanan_dark.png',
    );
    expect(
      clayAssetForMetaIcon('kunci_asing', dark: false),
      'assets/illustrations/clay_cat_lainnya_light.png',
    );
  });

  test('aset clay kategori 20 + gelombang + ikon app ada semua', () {
    for (final key in [
      'makanan',
      'transportasi',
      'belanja',
      'tagihan',
      'kesehatan',
      'pendidikan',
      'hiburan',
      'pulsa',
      'tabungan',
      'lainnya',
    ]) {
      for (final theme in ['light', 'dark']) {
        expect(
          File('assets/illustrations/clay_cat_${key}_$theme.png').existsSync(),
          isTrue,
          reason: 'clay_cat_${key}_$theme.png hilang',
        );
      }
    }
    expect(File('assets/illustrations/debit_wave.png').existsSync(), isTrue);
    for (final p in [
      'assets/icon/launcher/icon-512.png',
      'assets/icon/launcher/ic_launcher_foreground.png',
      'assets/icon/launcher/ic_launcher_monochrome.png',
      'assets/icon/launcher/mdpi/ic_launcher.png',
      'assets/icon/launcher/hdpi/ic_launcher.png',
      'assets/icon/launcher/xhdpi/ic_launcher.png',
      'assets/icon/launcher/xxhdpi/ic_launcher.png',
      'assets/icon/launcher/xxxhdpi/ic_launcher.png',
    ]) {
      expect(File(p).existsSync(), isTrue, reason: '$p hilang');
    }
    expect(
      read('assets/icon/launcher/ic_launcher_background.xml'),
      contains('#000000'),
    );
  });

  test('permukaan +345 nol hijau/aksen lama', () {
    for (final path in [
      'lib/widgets/debit_card.dart',
      'lib/widgets/wallet_card_stack.dart',
      'lib/widgets/category_clay_icon.dart',
      'lib/screens/lainnya/categories_screen.dart',
    ]) {
      final src = read(path);
      for (final banned in [
        '0xFF0E4B44',
        '0xFF5FCBB0',
        'colorScheme.primary',
        'DribTokens.primary',
        'Ind.primary',
        'balanceGradient',
        'svgForCategory',
        'svgForMetaIcon',
      ]) {
        expect(
          src.contains(banned),
          isFalse,
          reason: '$banned masih ada di $path',
        );
      }
    }
  });

  test('clay terpasang di semua permukaan ikon kategori', () {
    for (final path in [
      'lib/widgets/tx_row.dart',
      'lib/widgets/tx_input_sheet.dart',
      'lib/widgets/restyle/transaction_item.dart',
      'lib/widgets/entry/ollo_entry_sheet.dart',
      'lib/widgets/entry/voice_draft_sheet.dart',
      'lib/screens/lainnya/categories_screen.dart',
      'lib/screens/lainnya/goals_screen.dart',
      'lib/screens/budget/budgets_screen.dart',
      'lib/screens/laporan/reports_screen.dart',
    ]) {
      expect(
        read(path).contains('CategoryClayIcon'),
        isTrue,
        reason: 'CategoryClayIcon belum di $path',
      );
    }
    expect(
      read('lib/screens/beranda/beranda_screen.dart')
          .contains('DebitSurplusCard'),
      isTrue,
    );
    expect(
      read('lib/screens/dompet/wallets_screen.dart')
          .contains('WalletCardStack'),
      isTrue,
    );
  });
}
