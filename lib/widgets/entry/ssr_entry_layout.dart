/// Keputusan adaptif SSR Entry Sheet (spek §3): fungsi murni dari
/// lebar + tinggi area sheet + skala font, tanpa Flutter supaya bisa
/// diuji unit per breakpoint. Angka hanya hidup di tabel ini.

enum SsrEntryLayoutMode {
  /// Lebar < 360: margin 12, key 44, field bertumpuk.
  compact,

  /// Lebar 360-599: satu kolom, key 48 (konten maks 520 di 480+).
  standard,

  /// Lebar 600-719: dialog tengah maks 560, satu kolom.
  dialogSingle,

  /// Lebar >= 720: dialog maks 720, dua kolom, key 56.
  dialogTwo,

  /// Tinggi < 480 (landscape/split): ringkas dua kolom, key 40.
  landscape,
}

class SsrEntryLayout {
  final SsrEntryLayoutMode mode;
  final double margin;
  final double keyHeight;

  /// Lebar maks konten satu kolom (null = selebar area).
  final double? contentMaxWidth;

  /// Lebar maks dialog (null = bottom sheet).
  final double? dialogMaxWidth;

  final bool twoColumn;
  final bool stackFields;
  final bool compactHeight;
  final double amountFontSize;
  final double categoryTile;

  const SsrEntryLayout({
    required this.mode,
    required this.margin,
    required this.keyHeight,
    this.contentMaxWidth,
    this.dialogMaxWidth,
    this.twoColumn = false,
    this.stackFields = false,
    this.compactHeight = false,
    this.amountFontSize = 40,
    this.categoryTile = 52,
  });

  bool get isDialog => dialogMaxWidth != null;
}

/// [width]/[height] = ukuran area yang tersedia untuk sheet/dialog.
/// [textScale] = MediaQuery.textScaler.scale(1).
SsrEntryLayout resolveSsrEntryLayout({
  required double width,
  required double height,
  double textScale = 1,
}) {
  final bigFont = textScale > 1.15;
  if (height < 480) {
    return SsrEntryLayout(
      mode: SsrEntryLayoutMode.landscape,
      margin: 12,
      keyHeight: bigFont ? 44 : 40,
      twoColumn: true,
      compactHeight: true,
      amountFontSize: 32,
      categoryTile: 44,
      dialogMaxWidth: width >= 600 ? 720 : null,
    );
  }
  if (width < 360) {
    return SsrEntryLayout(
      mode: SsrEntryLayoutMode.compact,
      margin: 12,
      keyHeight: bigFont ? 48 : 44,
      stackFields: true,
      amountFontSize: 34,
      categoryTile: 48,
    );
  }
  if (width < 600) {
    return SsrEntryLayout(
      mode: SsrEntryLayoutMode.standard,
      margin: 16,
      keyHeight: bigFont ? 52 : 48,
      contentMaxWidth: width >= 480 ? 520 : null,
      stackFields: bigFont,
    );
  }
  if (width < 720) {
    return SsrEntryLayout(
      mode: SsrEntryLayoutMode.dialogSingle,
      margin: 16,
      keyHeight: bigFont ? 52 : 48,
      dialogMaxWidth: 560,
      stackFields: bigFont,
    );
  }
  return SsrEntryLayout(
    mode: SsrEntryLayoutMode.dialogTwo,
    margin: 16,
    keyHeight: 56,
    dialogMaxWidth: 720,
    twoColumn: true,
    stackFields: bigFont,
  );
}

/// Ukuran font nominal menyusut per digit (min 24), spek §1.
double ssrAmountFontSize(double base, int digitCount) {
  if (digitCount <= 7) return base;
  final shrunk = base - (digitCount - 7) * 2.5;
  return shrunk < 24 ? 24 : shrunk;
}
