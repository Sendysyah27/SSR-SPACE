import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/tokens.dart';

// Fondasi token iOS hibrida (Task 1): nama + nilai persis spec §5.
// Tes ini HANYA bisa jalan di CI — flutter tidak ada di VM Termux.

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
double _contrast(Color fg, Color bg) {
  final l1 = _luminance(fg);
  final l2 = _luminance(bg);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

/// Blend manual [fg] (beralpha) di atas [bg] opaque.
Color _blend(Color fg, Color bg) {
  final a = ((fg.toARGB32() >> 24) & 0xFF) / 255;
  int ch(int shift) =>
      ((((fg.toARGB32() >> shift) & 0xFF) * a) +
              (((bg.toARGB32() >> shift) & 0xFF) * (1 - a)))
          .round();
  return Color.fromARGB(0xFF, ch(16), ch(8), ch(0));
}

void main() {
  test('token Ind kedua tema persis spec', () {
    expect(Ind.groupedL, const Color(0xFFF2F2F7));
    expect(Ind.groupedD, const Color(0xFF000000));
    expect(Ind.surfaceL, const Color(0xFFFFFFFF));
    expect(Ind.surfaceD, const Color(0xFF1C1C1E));
    expect(Ind.labelL, const Color(0xFF1C1C1E));
    expect(Ind.labelD, const Color(0xFFF2F2F7));
    expect(Ind.secondaryL, const Color(0xFF636366));
    expect(Ind.secondaryD, const Color(0xFF98989D));
    expect(Ind.separatorL, const Color(0xFFC6C6C8));
    expect(Ind.separatorD, const Color(0xFF38383A));
    expect(Ind.primaryL, const Color(0xFF0E4B44));
    expect(Ind.primaryD, const Color(0xFF5FCBB0));
    expect(Ind.fillL, const Color(0x1F767680));
    expect(Ind.fillD, const Color(0xFF2C2C2E));
    expect(Ind.onPrimaryD, const Color(0xFF000000));
    expect(AppColors.destructiveTextL, const Color(0xFFB23A2E));
    expect(AppColors.destructiveTextD, const Color(0xFFE88A79));
    expect(AppColors.chipWarnBgDark, const Color(0x29E88A79));
  });

  test('radius persis spec', () {
    expect(SsrRadius.card, 16.0);
    expect(SsrRadius.hero, 20.0);
    expect(SsrRadius.input, 10.0);
    expect(SsrRadius.tile, 10.0);
    expect(SsrRadius.button, 14.0);
    expect(SsrRadius.chip, 8.0);
    expect(SsrRadius.pill, 999.0);
    expect(DribTokens.cardRadius, 16.0);
    expect(GlassRadius.lg, 16.0);
  });

  test('pasangan kunci kedua tema lolos AA (>= 4.5)', () {
    expect(_contrast(Ind.labelL, Ind.surfaceL), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.secondaryL, Ind.groupedL), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.labelD, Ind.surfaceD), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.secondaryD, Ind.groupedD), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.primaryD, Ind.groupedD), greaterThanOrEqualTo(4.5));
    expect(
      _contrast(AppColors.destructiveTextD, Ind.surfaceD),
      greaterThanOrEqualTo(4.5),
    );
    final tint = _blend(AppColors.chipWarnBgDark, Ind.surfaceD);
    expect(tint, const Color(0xFF3D2E2D));
    expect(
      _contrast(AppColors.destructiveTextD, tint),
      greaterThanOrEqualTo(4.5),
    );
  });
}
