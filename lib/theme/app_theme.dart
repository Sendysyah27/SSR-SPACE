import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:ssr_space/services/app_settings.dart';

/// Token warna Ledger Premium (exact dari prompt desain, 2026-09-27).
/// Satu-satunya sumber hex untuk UI baru.
class AppColors {
  static const emerald = Color(0xFF111111);
  static const emeraldDeep = Color(0xFF000000);
  static const gold = Color(0xFF8E8E8E);
  static const goldSoft = Color(0xFFE2E2E2);
  static const rust = Color(0xFFB23A2E);
  static const cream = Color(0xFFF4F4F4);
  static const ink = Color(0xFF191919);
  static const inkSoft = Color(0xFF606060);
  static const line = Color(0xFFE0E0E0);
  static const bgDark = Color(0xFF101010);
  static const surfaceDark = Color(0xFF1A1A1A);
  static const inkDark = Color(0xFFEEEEEE);
  static const inkSoftDark = Color(0xFFA2A2A2);
  static const lineDark = Color(0xFF292929);
  // Chip ledger tetap (sama kedua mode): teks surplus, bg auto, bg warning.
  static const chipSurplusText = Color(0xFF5E5E5E);
  static const chipAutoBg = Color(0xFFEBEBEB);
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
  static const groupedL = Color(0xFFF3F3F3);
  static const groupedD = Color(0xFF000000);
  static const surfaceL = Color(0xFFFFFFFF);
  static const surfaceD = Color(0xFF1C1C1C);
  static const labelL = Color(0xFF1C1C1C);
  static const labelD = Color(0xFFF3F3F3);
  static const secondaryL = Color(0xFF636363);
  static const secondaryD = Color(0xFF999999);
  static const separatorL = Color(0xFFC6C6C6);
  static const separatorD = Color(0xFF383838);
  static const primaryL = Color(0xFF111111);
  static const primaryD = Color(0xFFFFFFFF);
  static const fillL = Color(0x1F777777);
  static const fillD = Color(0xFF2C2C2C);
  static const onPrimaryD = Color(0xFF000000);
  // Mesh/glass premium (spec glass §5): blob latar statis + permukaan
  // kaca simulasi. Nilai ARGB persis Interfaces Task 1; kontras teks di
  // atas kompositnya dipin grup 'mesh dan kaca fondasi' di
  // test/ios_chrome_test.dart.
  // meshEmeraldD alpha 0.40 (0x66) adalah nilai ruling AA: di 0.50 (0x80)
  // secondaryD di atas glassFillD+emerald = 4.46 < 4.5; di 0.40 = 4.86.
  // Jangan pulihkan 0x80.
  static const meshMintL = Color(0x4DC4C4C4);
  static const meshPeachL = Color(0x42CFCFCF);
  static const meshSkyL = Color(0x38C3C3C3);
  static const meshEmeraldD = Color(0x66383838);
  static const meshTealD = Color(0x732C2C2C);
  static const meshGoldD = Color(0x1FA0A0A0);
  static const glassFillL = Color(0x9EFFFFFF);
  static const glassFillSoftL = Color(0x73FFFFFF);
  static const glassFillD = Color(0x14FFFFFF);
  static const glassFillSoftD = Color(0x0AFFFFFF);
  static const glassBorderL = Color(0xA6FFFFFF);
  static const glassBorderD = Color(0x29FFFFFF);
  static const glassBarL = Color(0x8CFFFFFF);
  static const glassBarD = Color(0x73000000);
  static const segmentThumbDark = Color(0xFF484848);
  // Semantik iOS (brief §1.1): KHUSUS grafik/fill besar, BUKAN teks
  // (di putih gagal AA: green ±2.2, orange ±2.1). Teks makna tetap
  // emerald/rust/gold-dark yang lolos AA. Deviasi tercatat (R-37).
  static const green = Color(0xFF484848);
  static const red = Color(0xFFC0503F);
  static const orange = Color(0xFF8E8E8E);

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
    // Monokrom total +347: SEMUA slot scheme abu murni (default M3
    // ungu primaryContainer/secondaryContainer/tertiary tidak boleh
    // bocor ke FAB/chip/segmented/kalender). Merah hanya error/rust.
    const scheme = ColorScheme.light(
      primary: Ind.primaryL,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE5E5E5),
      onPrimaryContainer: Ind.labelL,
      secondary: Color(0xFF484848),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE5E5E5),
      onSecondaryContainer: Ind.labelL,
      tertiary: Color(0xFF636363),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFEEEEEE),
      onTertiaryContainer: Ind.labelL,
      surface: Ind.surfaceL,
      onSurface: Ind.labelL,
      onSurfaceVariant: Ind.secondaryL,
      surfaceContainerHighest: Color(0xFFEEEEEE),
      error: AppColors.destructiveTextL,
      onError: Colors.white,
      errorContainer: AppColors.chipWarnBg,
      onErrorContainer: AppColors.destructiveTextL,
      outline: Ind.separatorL,
      outlineVariant: Color(0xFFD9D9D9),
      inverseSurface: Ind.labelL,
      onInverseSurface: Colors.white,
      inversePrimary: Colors.white,
      surfaceTint: Colors.transparent,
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
            return Colors.black;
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
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Ind.primaryL,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Ind.primaryL,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Ind.surfaceL,
        selectedColor: Ind.primaryL,
        checkmarkColor: Colors.white,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
        side: const BorderSide(color: Color(0xFF8E8E8E), width: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsrRadius.pill),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryL : null,
        ),
        checkColor: WidgetStateProperty.all(Colors.white),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryL : null,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Ind.surfaceL,
        headerBackgroundColor: Ind.primaryL,
        headerForegroundColor: Colors.white,
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Colors.white : null,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryL : null,
        ),
        todayForegroundColor: WidgetStateProperty.all(Ind.primaryL),
        todayBorder: const BorderSide(color: Ind.primaryL),
        rangeSelectionBackgroundColor: const Color(0xFF8E8E8E),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorColor: Ind.primaryL,
        labelColor: Ind.primaryL,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: Ind.primaryL,
        textColor: Colors.white,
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
      primaryContainer: Color(0xFF2C2C2C),
      onPrimaryContainer: Ind.labelD,
      secondary: Color(0xFFC7C7C7),
      onSecondary: Color(0xFF111111),
      secondaryContainer: Color(0xFF2C2C2C),
      onSecondaryContainer: Ind.labelD,
      tertiary: Color(0xFFAEAEAE),
      onTertiary: Color(0xFF111111),
      tertiaryContainer: Color(0xFF383838),
      onTertiaryContainer: Ind.labelD,
      surface: Ind.surfaceD,
      onSurface: Ind.labelD,
      onSurfaceVariant: Ind.secondaryD,
      surfaceContainerHighest: Color(0xFF2C2C2C),
      error: AppColors.destructiveTextD,
      onError: Color(0xFF111111),
      errorContainer: Color(0xFF3A2320),
      onErrorContainer: AppColors.destructiveTextD,
      outline: Ind.separatorD,
      outlineVariant: Color(0xFF484848),
      inverseSurface: Ind.labelD,
      onInverseSurface: Color(0xFF111111),
      inversePrimary: Color(0xFF111111),
      surfaceTint: Colors.transparent,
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
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Ind.primaryD,
        foregroundColor: Ind.onPrimaryD,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Ind.primaryD,
          foregroundColor: Ind.onPrimaryD,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Ind.surfaceD,
        selectedColor: Ind.primaryD,
        checkmarkColor: Ind.onPrimaryD,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black),
        side: const BorderSide(color: Color(0xFF8E8E8E), width: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsrRadius.pill),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryD : null,
        ),
        checkColor: WidgetStateProperty.all(Ind.onPrimaryD),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryD : null,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Ind.surfaceD,
        headerBackgroundColor: Ind.primaryD,
        headerForegroundColor: Ind.onPrimaryD,
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.onPrimaryD : null,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Ind.primaryD : null,
        ),
        todayForegroundColor: WidgetStateProperty.all(Ind.primaryD),
        todayBorder: const BorderSide(color: Ind.primaryD),
        rangeSelectionBackgroundColor: const Color(0xFF8E8E8E),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorColor: Ind.primaryD,
        labelColor: Ind.primaryD,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: Ind.primaryD,
        textColor: Ind.onPrimaryD,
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
