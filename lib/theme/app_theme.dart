import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:ssr_space/services/app_settings.dart';

/// Token warna Ledger Premium (exact dari prompt desain, 2026-09-27).
/// Satu-satunya sumber hex untuk UI baru.
class AppColors {
  static const emerald = Color(0xFF0E4B44);
  static const emeraldDeep = Color(0xFF0A332E);
  static const gold = Color(0xFFC9A227);
  static const goldSoft = Color(0xFFEDE2C1);
  static const rust = Color(0xFFB23A2E);
  static const cream = Color(0xFFF6F4EC);
  static const ink = Color(0xFF171A19);
  static const inkSoft = Color(0xFF5B6360);
  static const line = Color(0xFFE4E0D4);
  static const bgDark = Color(0xFF12100C);
  static const surfaceDark = Color(0xFF1C1A16);
  static const inkDark = Color(0xFFF1EEE6);
  static const inkSoftDark = Color(0xFFA6A296);
  static const lineDark = Color(0xFF2C2823);
  // Chip ledger tetap (sama kedua mode): teks surplus, bg auto, bg warning.
  static const chipSurplusText = Color(0xFF7A5E14);
  static const chipAutoBg = Color(0xFFE4EFEA);
  static const chipWarnBg = Color(0xFFF6E4E1);
  // Destruktif per tema (spec §5): teks rust terang/gelap lolos AA di
  // permukaan masing-masing; tint chip gelap alpha 0.16 di atas kartu.
  static const destructiveTextL = Color(0xFFB23A2E);
  static const destructiveTextD = Color(0xFFE88A79);
  static const chipWarnBgDark = Color(0x29E88A79);
}

/// Token iOS hibrida kedua tema (spec 2026-12-15 §5): grup iOS memisahkan
/// permukaan kartu tanpa bayangan; fill untuk isian inset; primer emerald
/// SSR per tema. Warna makna uang (emerald/rust/gold) TIDAK diubah: tetap
/// untuk masuk/keluar/tabungan + label kata.
class Ind {
  static const groupedL = Color(0xFFF2F2F7);
  static const groupedD = Color(0xFF000000);
  static const surfaceL = Color(0xFFFFFFFF);
  static const surfaceD = Color(0xFF1C1C1E);
  static const labelL = Color(0xFF1C1C1E);
  static const labelD = Color(0xFFF2F2F7);
  static const secondaryL = Color(0xFF636366);
  static const secondaryD = Color(0xFF98989D);
  static const separatorL = Color(0xFFC6C6C8);
  static const separatorD = Color(0xFF38383A);
  static const primaryL = Color(0xFF0E4B44);
  static const primaryD = Color(0xFF5FCBB0);
  static const fillL = Color(0x1F767680);
  static const fillD = Color(0xFF2C2C2E);
  static const onPrimaryD = Color(0xFF000000);
  // Mesh/glass premium (spec glass §5): blob latar statis + permukaan
  // kaca simulasi. Nilai ARGB persis Interfaces Task 1; kontras teks di
  // atas kompositnya dipin grup 'mesh dan kaca fondasi' di
  // test/ios_chrome_test.dart.
  // meshEmeraldD alpha 0.40 (0x66) adalah nilai ruling AA: di 0.50 (0x80)
  // secondaryD di atas glassFillD+emerald = 4.46 < 4.5; di 0.40 = 4.86.
  // Jangan pulihkan 0x80.
  static const meshMintL = Color(0x4D9FD8C0);
  static const meshPeachL = Color(0x42F2C894);
  static const meshSkyL = Color(0x38A8C8EC);
  static const meshEmeraldD = Color(0x660E4B44);
  static const meshTealD = Color(0x730A3B35);
  static const meshGoldD = Color(0x1FC9A227);
  static const glassFillL = Color(0x9EFFFFFF);
  static const glassFillSoftL = Color(0x73FFFFFF);
  static const glassFillD = Color(0x14FFFFFF);
  static const glassFillSoftD = Color(0x0AFFFFFF);
  static const glassBorderL = Color(0xA6FFFFFF);
  static const glassBorderD = Color(0x29FFFFFF);
  static const glassBarL = Color(0x8CFFFFFF);
  static const glassBarD = Color(0x73000000);
  static const segmentThumbDark = Color(0xFF48484A);
  // Semantik iOS (brief §1.1): KHUSUS grafik/fill besar, BUKAN teks
  // (di putih gagal AA: green ±2.2, orange ±2.1). Teks makna tetap
  // emerald/rust/gold-dark yang lolos AA. Deviasi tercatat (R-37).
  static const green = Color(0xFF2FA37F);
  static const red = Color(0xFFC0503F);
  static const orange = Color(0xFFC08A2E);

  static List<BoxShadow> heroShadow(bool dark) => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];
}

/// Motion system tunggal (P1-4, anti-slop): gerak hanya umpan balik
/// tekan, ganti konten/tab, sheet, angka berubah, sukses simpan.
/// Maks 1 animasi dominan per layar; tanpa loop dekoratif/partikel/
/// bounce; hanya transform+opacity; animasi tak pernah di-await
/// memblokir alur. Keluar = 70% durasi masuk. Semua durasi animasi
/// baru WAJIB lewat [dur] agar reduce-motion dihormati satu pintu.
class SsrMotion {
  static const press = Duration(milliseconds: 120);
  static const micro = Duration(milliseconds: 160);
  static const standard = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 320);
  static const screen = Duration(milliseconds: 400);

  /// Alias lama (150/200/250) dipetakan ke token baru.
  static const fast = micro;
  static const base = standard;
  static const slow = sheet;

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const move = Curves.easeInOutCubic;
  static const curve = enter;

  /// Stagger masuk daftar: langkah 28ms, maks 6 item pertama.
  static const staggerStep = Duration(milliseconds: 28);
  static const staggerMax = 6;

  /// Satu pintu reduce-motion: durasi jadi nol bila pengguna
  /// mengaktifkan kurangi animasi di sistem.
  static Duration dur(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// Durasi keluar = 70% durasi masuk (elemen pergi lebih cepat).
  static Duration exitOf(Duration d) =>
      Duration(milliseconds: (d.inMilliseconds * 0.7).round());
}

class SsrRadius {
  static const chip = 8.0;
  static const input = 10.0;
  static const tile = 10.0;
  static const button = 14.0;
  static const card = 16.0;
  static const hero = 20.0;
  static const pill = 999.0;
}

class SsrSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

class SsrFonts {
  static const body = 'PlusJakartaSans';
  static const display = 'PlusJakartaSans';
  static const numeric = 'PlusJakartaSans';
  static const icon = 'PhosphorFill';
}

/// Resolusi keluarga font efektif dari pilihan Pengaturan:
/// 'system' -> null (font platform); nilai tak dikenal -> PJS.
String? _resolvedAppFontFamily() => switch (appFontFamily.value) {
      'system' => null,
      'fraunces' => 'Fraunces',
      'anton' => 'Anton',
      'pjs' => 'PlusJakartaSans',
      _ => 'PlusJakartaSans',
    };

/// Theme Ledger Premium: light-first cream plus varian dark.
/// Dipakai via MaterialApp theme/darkTheme/themeMode system di main.dart.
class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: Ind.primaryL,
      onPrimary: Colors.white,
      surface: Ind.surfaceL,
      onSurface: Ind.labelL,
      error: AppColors.destructiveTextL,
      onError: Colors.white,
      outline: Ind.separatorL,
    );
    final fam = _resolvedAppFontFamily();
    return ThemeData(
      useMaterial3: true,
      // Transisi rute iOS-style seragam (geser+parallax halus).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      fontFamily: fam,
      scaffoldBackgroundColor: Ind.groupedL,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Ind.glassBarL,
        foregroundColor: Ind.labelL,
        elevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: Ind.separatorL, width: 0.5)),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Ind.labelL,
        ),
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: Ind.labelL,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Ind.labelL,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Ind.labelL,
        ),
        titleSmall: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Ind.labelL,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: Ind.labelL,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: Ind.labelL,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          height: 1.4,
          color: Ind.secondaryL,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Ind.labelL,
        ),
      ).apply(fontFamily: fam),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: Ind.primaryL,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: Ind.labelL,
          side: const BorderSide(color: Ind.separatorL),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          foregroundColor: Ind.primaryL,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Ind.fillL,
        hintStyle: const TextStyle(
          color: Ind.secondaryL,
        ),
        floatingLabelStyle: const TextStyle(
          color: Ind.secondaryL,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: const BorderSide(color: Ind.primaryL, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      dividerTheme: const DividerThemeData(
        thickness: 0.5,
        space: 1,
        color: Ind.separatorL,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Ind.labelL,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsrRadius.button),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Ind.surfaceL,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(SsrRadius.hero),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: Ind.secondaryL.withValues(alpha: 0.4),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Ind.primaryL;
          }
          return Ind.fillL;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        thumbColor: Ind.primaryL,
        activeTrackColor: Ind.primaryL,
        inactiveTrackColor: Ind.fillL,
        overlayColor: Ind.primaryL.withValues(alpha: 0.12),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Ind.surfaceL,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(SsrRadius.button)),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: WidgetStateProperty.all(0),
        backgroundColor: WidgetStateProperty.all(Ind.fillL),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.input),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(Ind.surfaceL),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(SsrRadius.button),
            ),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Ind.primaryL,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 4),
        minTileHeight: 44,
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: Ind.primaryD,
      onPrimary: Ind.onPrimaryD,
      surface: Ind.surfaceD,
      onSurface: Ind.labelD,
      error: AppColors.destructiveTextD,
      onError: Ind.labelD,
      outline: Ind.separatorD,
    );
    final fam = _resolvedAppFontFamily();
    return ThemeData(
      useMaterial3: true,
      // Transisi rute iOS-style seragam (geser+parallax halus).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      fontFamily: fam,
      scaffoldBackgroundColor: Ind.groupedD,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Ind.glassBarD,
        foregroundColor: Ind.labelD,
        elevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: Ind.separatorD, width: 0.5)),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Ind.labelD,
        ),
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: Ind.labelD,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Ind.labelD,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Ind.labelD,
        ),
        titleSmall: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Ind.labelD,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: Ind.labelD,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: Ind.labelD,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          height: 1.4,
          color: Ind.secondaryD,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Ind.labelD,
        ),
      ).apply(fontFamily: fam),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: Ind.primaryD,
          foregroundColor: Ind.onPrimaryD,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: Ind.labelD,
          side: const BorderSide(color: Ind.separatorD),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          foregroundColor: Ind.primaryD,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Ind.fillD,
        hintStyle: const TextStyle(
          color: Ind.secondaryD,
        ),
        floatingLabelStyle: const TextStyle(
          color: Ind.secondaryD,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SsrRadius.input),
          borderSide: const BorderSide(color: Ind.primaryD, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      dividerTheme: const DividerThemeData(
        thickness: 0.5,
        space: 1,
        color: Ind.separatorD,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Ind.labelD,
        contentTextStyle: const TextStyle(
          color: Ind.groupedD,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsrRadius.button),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Ind.surfaceD,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(SsrRadius.hero),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: Ind.secondaryD.withValues(alpha: 0.4),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Ind.primaryD;
          }
          return Ind.fillD;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        thumbColor: Ind.primaryD,
        activeTrackColor: Ind.primaryD,
        inactiveTrackColor: Ind.fillD,
        overlayColor: Ind.primaryD.withValues(alpha: 0.12),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Ind.surfaceD,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(SsrRadius.button)),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: WidgetStateProperty.all(0),
        backgroundColor: WidgetStateProperty.all(Ind.fillD),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.input),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(Ind.surfaceD),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(SsrRadius.button),
            ),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Ind.primaryD,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 4),
        minTileHeight: 44,
      ),
    );
  }

  /// Nominal tabular tanpa warna eksplisit (ruling LP-T8): mewarisi warna
  /// teks konteks (onSurface di kartu terang, inkDark di hero gelap).
  static const money = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const moneyLarge = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const moneyOnDark = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
