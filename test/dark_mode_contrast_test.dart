import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/widgets/drib_card.dart';
import 'package:ssr_space/widgets/nav_tile.dart';

// Guard dark-mode Profil (audit 1 Des 2026): judul/subjudul NavTile di
// atas DribCard HARUS lolos AA (>= 4,5:1) di light DAN dark. Dulu judul
// hardcode navy #191A16 di atas kartu gelap #161713 = 1,03:1 (hilang).
// Tes ini HANYA bisa jalan di CI — flutter tidak ada di VM.

/// Luminans relatif WCAG 2.x dari satu channel sRGB 0..255.
double _lin(int c) {
  final v = c / 255;
  return v <= 0.03928
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4) as double;
}

double _luminance(Color c) =>
    0.2126 * _lin((c.toARGB32() >> 16) & 0xFF) +
    0.7152 * _lin((c.toARGB32() >> 8) & 0xFF) +
    0.0722 * _lin(c.toARGB32() & 0xFF);

/// Rasio kontras WCAG antara warna teks [fg] dan latar [bg].
double contrast(Color fg, Color bg) {
  final l1 = _luminance(fg);
  final l2 = _luminance(bg);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

Future<void> _pumpNavTile(WidgetTester t, ThemeData theme) async {
  await t.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: DribCard(
          child: NavTile(
            icon: Icons.account_balance_wallet,
            title: 'Dompet',
            subtitle: 'Atur daftar dompet',
            onTap: () {},
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('NavTile di light: judul + subjudul lolos AA di atas kartu', (
    t,
  ) async {
    await _pumpNavTile(t, AppTheme.light());
    final ctx = t.element(find.byType(NavTile));
    final card = DribTokens.cardOf(ctx);
    expect(card, const Color(0xFFFFFFFF));
    final titleStyle = t.widget<Text>(find.text('Dompet')).style!;
    final subStyle = t.widget<Text>(find.text('Atur daftar dompet')).style!;
    // Nilai terang helper = token lama persis (light mode tidak berubah).
    expect(titleStyle.color, DribTokens.navy);
    expect(subStyle.color, DribTokens.textSecondary);
    expect(contrast(titleStyle.color!, card), greaterThanOrEqualTo(4.5));
    expect(contrast(subStyle.color!, card), greaterThanOrEqualTo(4.5));
  });

  testWidgets('NavTile di dark: judul + subjudul lolos AA di atas kartu', (
    t,
  ) async {
    await _pumpNavTile(t, AppTheme.dark());
    final ctx = t.element(find.byType(NavTile));
    final card = DribTokens.cardOf(ctx);
    expect(card, const Color(0xFF1C1C1C));
    final titleStyle = t.widget<Text>(find.text('Dompet')).style!;
    final subStyle = t.widget<Text>(find.text('Atur daftar dompet')).style!;
    // Angka harapan dari token spec (dihitung dari hex): judul 15,25:1,
    // subjudul 5,93:1. Ambang assert longgar (4,5) supaya tes tidak
    // rapuh terhadap pembulatan; angka eksak tercatat di laporan audit.
    expect(titleStyle.color, Ind.labelD);
    expect(subStyle.color, Ind.secondaryD);
    expect(contrast(titleStyle.color!, card), greaterThanOrEqualTo(4.5));
    expect(contrast(subStyle.color!, card), greaterThanOrEqualTo(4.5));
  });

  testWidgets('helper *Of: light = token lama, dark = token Ind.*', (t) async {
    await _pumpNavTile(t, AppTheme.light());
    var ctx = t.element(find.byType(NavTile));
    expect(DribTokens.inkOf(ctx), DribTokens.navy);
    expect(DribTokens.secondaryOf(ctx), DribTokens.textSecondary);
    expect(DribTokens.borderOf(ctx), DribTokens.border);
    expect(DribTokens.primaryOf(ctx), DribTokens.primaryStrong);
    expect(DribTokens.bgOf(ctx), DribTokens.bg);

    await _pumpNavTile(t, AppTheme.dark());
    ctx = t.element(find.byType(NavTile));
    expect(DribTokens.inkOf(ctx), Ind.labelD);
    expect(DribTokens.secondaryOf(ctx), Ind.secondaryD);
    expect(DribTokens.borderOf(ctx), Ind.separatorD);
    expect(DribTokens.primaryOf(ctx), Ind.primaryD);
    expect(DribTokens.bgOf(ctx), Ind.groupedD);
    // Divider dark (separatorD) harus halus di atas kartu gelap, bukan
    // garis terang seperti border lama.
    expect(
      contrast(DribTokens.borderOf(ctx), DribTokens.cardOf(ctx)),
      lessThan(2.0),
    );
    // Ikon aksen dark (primaryD) tetap lolos AA di atas kartu gelap.
    expect(
      contrast(DribTokens.primaryOf(ctx), DribTokens.cardOf(ctx)),
      greaterThanOrEqualTo(4.5),
    );
  });
}
