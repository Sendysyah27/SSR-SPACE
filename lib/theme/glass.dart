import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';

import 'tokens.dart';

/// Permukaan kartu solid gaya grup iOS (eks "kartu kaca").
///
/// Batch 7 (2.61.0+170): BackdropFilter blur dihapus demi performa.
/// Kini gradient putih + bayangan kartu juga dihapus: permukaan solid
/// [DribTokens.cardOf] plus border separator. Parameter `blur`/
/// `opacity`/`borderOpacity` dipertahankan di API demi kompatibilitas
/// dan diabaikan (pola existing file ini sejak Batch 7).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(GlassSpace.md),
    this.margin,
    this.borderRadius = GlassRadius.lg,
    this.blur = 18,
    this.opacity = 0.10,
    this.borderOpacity = 0.08,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blur;
  final double opacity;
  final double borderOpacity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: radius,
        border: Border.all(color: DribTokens.borderOf(context), width: 0.5),
      ),
      child: child,
    );
    if (margin != null) {
      return Padding(padding: margin!, child: _tapWrap(card));
    }
    return _tapWrap(card);
  }

  Widget _tapWrap(Widget c) {
    if (onTap == null) return c;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: onTap,
        child: c,
      ),
    );
  }
}

/// Panel besar — untuk hero / dashboard atas. Kini permukaan solid
/// sama dengan [GlassCard]; parameter diteruskan apa adanya.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(GlassSpace.lg),
    this.borderRadius = GlassRadius.xl,
    this.blur = 24,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      borderRadius: borderRadius,
      blur: blur,
      opacity: 0.14,
      borderOpacity: 0.12,
      child: child,
    );
  }
}

/// Chip kecil — untuk label / status mengambang. Permukaan solid
/// sama dengan [GlassCard] radius penuh.
class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: GlassSpace.sm,
      vertical: GlassSpace.xs,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      borderRadius: GlassRadius.full,
      blur: 12,
      opacity: 0.12,
      child: child,
    );
  }
}

/// Dekorasi permukaan solid untuk Sliver, selaras [GlassCard].
/// API lama (tanpa context) dipertahankan: tanpa [context] jatuh ke
/// permukaan terang sebagai fallback; pemakai baru sebaiknya
/// meneruskan context agar kartu gelap mengikuti tema.
BoxDecoration glassSliverDecoration({
  double borderRadius = GlassRadius.lg,
  BuildContext? context,
}) {
  final color = context == null ? Ind.surfaceL : DribTokens.cardOf(context);
  final borderColor = context == null
      ? Ind.separatorL
      : DribTokens.borderOf(context);
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(borderRadius),
    border: Border.all(color: borderColor, width: 0.5),
  );
}
