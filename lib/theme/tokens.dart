import 'package:flutter/material.dart';

/// Design tokens — Batch 1 Design System 2.61.0+164.
/// Satu sumber kebenaran untuk spacing, radius, durasi, elevasi.
/// Pakai token ini, jangan hardcode angka di widget baru.

class GlassSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

class GlassRadius {
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 16;
  static const double xl = 28;
  static const double full = 999;
}

// Durasi gerak: satu token SsrMotion di app_theme.dart (P1-4).
// GlassDuration dipensiunkan agar tidak ada dua sistem bertabrakan.

class GlassElevation {
  /// Hero / panel terangkat: sedikit lebih dalam.
  static List<BoxShadow> get hero => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: 32,
          offset: const Offset(0, 12),
        ),
      ];

  /// Sheet / dialog: bayangan atas.
  static List<BoxShadow> get sheet => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.32),
          blurRadius: 40,
          offset: const Offset(0, -8),
        ),
      ];
}

