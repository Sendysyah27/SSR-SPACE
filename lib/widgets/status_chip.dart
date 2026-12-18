import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';

enum StatusTone { neutral, accent, danger, ink }

class StatusChip extends StatelessWidget {
  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool isSmall;

  /// Override warna eksplisit (ruling pre-review Task 4): bila non-null
  /// menang atas warna tone — dipakai CategoryChips agar chip kategori
  /// terpilih primer solid dan tak terpilih fill token (spec §8.3.5)
  /// tanpa mengubah tone/semantik status untuk pemanggil lain.
  /// Null (default) = perilaku tone existing persis.
  final Color? backgroundColor;
  final Color? foregroundColor;

  const StatusChip({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
    this.isSmall = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Latar chip: tone selain danger memakai tint terang yang lolos
  /// AA di kedua mode. Danger gelap memakai tint gelap token
  /// ([AppColors.chipWarnBgDark]) agar teks destruktif gelap terbaca;
  /// terang tidak berubah ([AppColors.chipWarnBg]).
  Color _bgOf(bool dark, ColorScheme scheme) {
    switch (tone) {
      case StatusTone.accent:
        return dark ? const Color(0xFF2C2C2C) : AppColors.chipAutoBg;
      case StatusTone.danger:
        return dark ? AppColors.chipWarnBgDark : AppColors.chipWarnBg;
      case StatusTone.ink:
        return dark ? Colors.white : const Color(0xFF111111);
      case StatusTone.neutral:
        return scheme.outline;
    }
  }

  /// Teks chip. Tone accent tadinya memakai [ColorScheme.primary]
  /// mentah: di dark itu Ind.primaryD #5FCBB0 di atas chipAutoBg terang
  /// = 1,67:1 (tidak terbaca). Di dark pakai Ind.primaryL #0E4B44 yang
  /// sama dengan light = 8,46:1. Danger gelap memakai
  /// [AppColors.destructiveTextD] di atas [AppColors.chipWarnBgDark];
  /// terang tidak berubah. Tone lain sudah lolos di kedua mode
  /// (ink = chipSurplusText di atas goldSoft 4,73:1; neutral =
  /// onSurfaceVariant di atas outline 7,07:1 light / 8,38:1 dark).
  Color _fgOf(bool dark, ColorScheme scheme) {
    switch (tone) {
      case StatusTone.accent:
        return dark ? Colors.white : Ind.labelL;
      case StatusTone.danger:
        return dark ? AppColors.destructiveTextD : scheme.error;
      case StatusTone.ink:
        return dark ? const Color(0xFF111111) : Colors.white;
      case StatusTone.neutral:
        return scheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? _bgOf(dark, scheme);
    final fg = foregroundColor ?? _fgOf(dark, scheme);
    final text = tone == StatusTone.ink ? label.toUpperCase() : label;
    final padding = isSmall
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 5);
    final fontSize = isSmall ? 11.0 : 12.5;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            DuoIcon(icon!, size: isSmall ? 10 : 12, color: fg),
            SizedBox(width: isSmall ? 3 : 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: fg,
              height: isSmall ? 1.0 : 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
