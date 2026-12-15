import 'package:flutter/material.dart';

/// Tipografi nominal tunggal yang besar. Family font tidak ditetapkan
/// di sini: mewarisi keluarga font tema (pilihan Pengaturan).
///
/// Tanpa warna eksplisit: mewarisi warna teks theme (ink light,
/// inkDark dark) kecuali pemanggil copyWith warna sendiri.
class SsrType {
  /// Nominal hero di kartu gelap Beranda.
  static const heroMoney = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Nominal besar di atas kertas (selisih Laporan, pusat donut).
  static const moneyLarge = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Nominal budget per kategori ("Rp x dari Rp y").
  static const moneyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
