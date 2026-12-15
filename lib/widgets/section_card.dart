import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';

class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final BoxDecoration? decoration;

  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.decoration,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration:
          decoration ??
          sectionCardDecoration(
            context,
            color: color,
            borderColor: borderColor,
          ),
      child: child,
    );
  }
}

/// Dekorasi kartu grup datar gaya iOS: sama persis dengan [SectionCard],
/// tanpa bayangan. Untuk Sliver yang tak bisa dibungkus Container
/// (riwayat lazy di dompet/laporan) dipakai via DecoratedSliver.
/// Border hanya bila [borderColor] diberikan.
BoxDecoration sectionCardDecoration(
  BuildContext context, {
  Color? color,
  Color? borderColor,
}) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: color ?? scheme.surface,
    borderRadius: BorderRadius.circular(SsrRadius.card),
    border: borderColor == null ? null : Border.all(color: borderColor),
  );
}

/// Judul besar tab akar (32/w700) mengikuti pola Large Title iOS.
/// Diletakkan sebagai item pertama scroll konten tab sehingga ikut
/// tergulung; [trailing] opsional berupa tombol ikon 44 di kanan.
/// [padding] opsional — default (20,16,20,8) dipertahankan persis;
/// pemakai yang scroll kontennya sudah berpadding sendiri boleh
/// melewatkan padding samping/atas lebih kecil (mis. (0,0,0,8)).
class SsrLargeTitleBar extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const SsrLargeTitleBar({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 8),
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final base = textTheme.displaySmall;
    final tr = trailing;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: base?.copyWith(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          if (tr != null) ...[
            const SizedBox(width: SsrSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: tr,
            ),
          ],
        ],
      ),
    );
  }
}
