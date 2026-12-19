import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Ikon SSR Entry Sheet: SELALU aset gambar generate
/// (`assets/illustrations/ssr_entry_<nama>_<varian>.png`), tidak
/// pernah digambar kode. Varian black di tema terang, white di gelap;
/// [red] untuk semantik hapus/error (trash/warning).
class SsrEntryIcon extends StatelessWidget {
  final String name;
  final double size;
  final bool red;

  /// Paksa varian putih (di atas pill hitam tombol Simpan).
  final bool forceWhite;
  final bool forceBlack;

  const SsrEntryIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.red = false,
    this.forceWhite = false,
    this.forceBlack = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final variant = red
        ? 'red'
        : forceBlack
            ? 'black'
            : (forceWhite || dark)
                ? 'white'
                : 'black';
    return Image.asset(
      'assets/illustrations/ssr_entry_${name}_$variant.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      cacheWidth: (size * 3).round(),
      // Aset hilang tidak boleh menumbangkan sheet: kotak kosong
      // seukuran ikon (tombol tetap bisa diketuk + berlabel semantik).
      errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
    );
  }
}

/// Dekorasi kotak field sheet: SATU warna permukaan (fill tema),
/// hairline border + bayangan lembut satu bahasa visual monokrom
/// premium SSR-SPACE (radius kartu, tanpa aksen warna). Field di
/// dalamnya WAJIB `filled: false` + border none — tema input
/// mengecat fill translusen kedua di atasnya (dua tone abu,
/// laporan Sendy 19 Des 2026) dan focusedBorder tema menggambar
/// kotak dalam. Fokus ditandai border luar [active], bukan kotak
/// kedua di dalam.
BoxDecoration ssrFieldDecoration(
  BuildContext context, {
  bool active = false,
  bool error = false,
  double radius = SsrRadius.card,
}) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: dark ? Ind.fillD : Ind.fillL,
    border: Border.all(
      color: error
          ? scheme.error
          : active
              ? scheme.onSurface
              : scheme.outlineVariant.withValues(alpha: 0.55),
      width: active || error ? 1.5 : 1,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.22 : 0.045),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
    ],
  );
}

/// Watermark logo D (kucing tidur ekor sangat pendek) di belakang
/// konten sheet. Opacity 0.15/0.17 dipertahankan dari +360; lebar
/// maks 300dp (spek §1). Anak pertama Stack, tak menerima sentuhan.
class TxBgWatermark extends StatelessWidget {
  const TxBgWatermark({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Opacity(
            opacity: dark ? 0.17 : 0.15,
            child: Image.asset(
              dark
                  ? 'assets/illustrations/tx_bg_logo_dark.png'
                  : 'assets/illustrations/tx_bg_logo_light.png',
              width: 300,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dekorasi input melayang: tanpa isian kotak, garis bawah tak
/// terlihat saat diam, primer saat fokus, destruktif saat error.
InputDecoration ssrFloatingInputDecoration(
  BuildContext context, {
  String? label,
  String? hint,
  String? helper,
  String? error,
  Widget? prefixIcon,
  Widget? suffixIcon,
  TextStyle? hintStyle,
}) {
  final scheme = Theme.of(context).colorScheme;
  const enabled = UnderlineInputBorder(
    borderSide: BorderSide(color: Colors.transparent, width: 0.5),
  );
  final focused = UnderlineInputBorder(
    borderSide: BorderSide(color: scheme.primary, width: 1.5),
  );
  final errorBorder = UnderlineInputBorder(
    borderSide: BorderSide(color: scheme.error, width: 1.5),
  );
  return InputDecoration(
    filled: false,
    labelText: label,
    hintText: hint,
    hintStyle: hintStyle,
    helperText: helper,
    errorText: error,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    border: enabled,
    enabledBorder: enabled,
    focusedBorder: focused,
    errorBorder: errorBorder,
    focusedErrorBorder: errorBorder,
    disabledBorder: enabled,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  );
}

/// Header sheet: drag handle, judul + subjudul, tombol tutup gambar.
/// [compact] (landscape): satu baris, subjudul hilang.
class SsrEntryHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final bool compact;
  final bool showHandle;

  const SsrEntryHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
    this.compact = false,
    this.showHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showHandle) ...[
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 17 : 20,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (!compact && subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: dark ? Ind.fillD : Ind.fillL,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onClose,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(child: SsrEntryIcon('close', size: 20)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
