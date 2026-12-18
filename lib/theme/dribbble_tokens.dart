import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Design tokens TAHAP 1 restyle (referensi Dribbble banking).
///
/// SATU-SATUNYA sumber gaya baru. Tahap ini HANYA definisi — layar lama
/// tidak diubah, tidak ada behavior berubah, tidak ada library baru.
///
/// Palet (final, jangan tambah warna di luar ini tanpa revisi desain):
/// - [bg]: latar aplikasi.
/// - [card]: permukaan kartu.
/// - [primary]: emerald utama (aksi, aksen, link).
/// - [navy]/[navyDeep]/[navyBright]: teks gelap + gradient.
/// - [accentOrange]: KHUSUS badge kecil (dilarang untuk tombol/teks besar).
///
/// Ungu/pink HANYA untuk ikon kategori pastel (bukan tombol/teks besar).
abstract final class DribTokens {
  /// Latar aplikasi: grup iOS terang.
  static const Color bg = Color(0xFFF3F3F3);

  /// Permukaan kartu: putih.
  static const Color card = Color(0xFFFFFFFF);

  /// Latar aplikasi sadar-tema: hitam pekat saat mode dark.
  static Color bgOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF000000)
          : bg;

  /// Permukaan kartu sadar-tema: permukaan gelap iOS saat mode dark.
  static Color cardOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1C1C1C)
          : card;

  /// Tinta teks utama sadar-tema: gelap -> Ind.labelD, terang -> navy.
  /// Nilai terang = nilai token spec persis.
  static Color inkOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Ind.labelD : navy;

  /// Teks sekunder sadar-tema: gelap -> Ind.secondaryD, terang -> textSecondary.
  static Color secondaryOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Ind.secondaryD
          : textSecondary;

  /// Border/divider sadar-tema: gelap -> Ind.separatorD, terang -> border.
  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Ind.separatorD : border;

  /// Aksen primer sadar-tema (ikon/teks aksen): gelap -> Ind.primaryD,
  /// terang -> primaryStrong.
  static Color primaryOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Ind.primaryD
          : primaryStrong;

  /// Aksen utama: tombol, aksen, link.
  static const Color primary = Color(0xFF111111);

  /// Tinta teks/ikon.
  static const Color navy = Color(0xFF1C1C1C);

  /// Ujung gelap gradient kartu saldo & input nominal.
  static const Color navyDeep = Color(0xFF111111);

  /// Ujung terang gradient kartu saldo & input nominal.
  static const Color navyBright = Color(0xFF2C2C2C);

  /// Oranye KHUSUS badge kecil.
  static const Color accentOrange = Color(0xFF8E8E8E);

  /// Teks di atas gradient navy.
  static const Color onNavy = Color(0xFFF4F4F4);

  /// Radius kartu.
  static const double cardRadius = 16;

  /// Radius sheet/dialog besar (samakan hero spec: sudut atas sheet 20).
  static const double sheetRadius = 20;

  /// Bayangan kartu: sangat halus (hitam 7%, blur 20, y 6).
  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x12000000),
          blurRadius: 20,
          offset: Offset(0, 6),
        ),
      ];

  /// Gradient kartu saldo & input nominal (navyDeep -> navyBright).
  /// Teks di atasnya selalu [onNavy].
  static const LinearGradient balanceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDeep, navyBright],
  );

  /// Varian gradient "ocean": navy -> teal gelap, diagonal topLeft-bottomRight.
  /// Teks di atasnya selalu [onNavy].
  static const LinearGradient oceanDeep = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, Color(0xFF383838)],
  );

  /// Varian gradient "midnight": navyDeep -> biru-hitam, diagonal
  /// topLeft-bottomRight. Teks di atasnya selalu [onNavy].
  static const LinearGradient midnightBlue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDeep, Color(0xFF141414)],
  );

  /// Varian gradient "steel": biru-abu -> navyBright, diagonal
  /// topLeft-bottomRight. Teks di atasnya selalu [onNavy].
  static const LinearGradient steelBlue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3D3D3D), navyBright],
  );

  /// Teks sekunder di atas kartu putih.
  static const Color textSecondary = Color(0xFF636363);

  /// Bolder aksi utama (hover/penting), tetap satu keluarga biru.
  static const Color primaryStrong = Color(0xFF2C2C2C);

  /// Border kartu/sepertor.
  static const Color border = Color(0xFFC6C6C6);

  /// Teks aksen di surface terang (a11y).
  static const Color accentOrangeText = Color(0xFF636363);

  // Varian TEKS di atas [accentOrangeBg]: digelapkan dari #B96A12
  // (3.51) ke #9D5A0F (4.61) agar lolos AA sebagai teks; fill identitas
  // [accentOrange]/[accentOrangeText] tidak berubah.
  static const Color accentOrangeTextDark = Color(0xFF656565);

  /// Badge/tint aksen non-bahaya.
  static const Color accentOrangeBg = Color(0xFFEEEEEE);

  // Fill non-teks (grafik/ikon besar saja, ambang 3.0). Teks sukses/
  // destruktif memakai primer/destruktif per tema (spec §5).
  static const Color success = Color(0xFF5B5B5B);

  static const Color error = Color(0xFFC0503F);

  /// Ungu/pink HANYA untuk badge kategori pastel, bukan tombol/CTA.
  /// Pengecualian identitas: fill + glyph saja; teks biasa di atas
  /// tint pastelnya wajib lolos AA terpisah (audit Task 12).
  static const Color purple = Color(0xFF656565);
  static const Color purpleBg = Color(0xFFE2E2E2);
  static const Color pink = Color(0xFF707070);
  static const Color pinkBg = Color(0xFFE6E6E6);

  /// Nama family font (sudah dibundel di assets/fonts).
  static const String fontFamily = 'PlusJakartaSans';

  /// Gaya angka besar: tebal + tabular (kolom rata, tak goyang).
  static TextStyle bigNumber({
    double size = 32,
    Color color = navy,
    FontWeight weight = FontWeight.w800,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// Format Rupiah standar BI: "Rp 1.250.000" (spasi setelah Rp).
/// Pemakaian nominal tetap lewat amt()/rp() yang sudah disesuaikan;
/// konstanta ini hanya dokumentasi kontrak + prefix untuk rakitan manual.
const dribRupiahPrefix = 'Rp ';
