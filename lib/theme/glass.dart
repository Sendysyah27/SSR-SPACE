import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';

import 'tokens.dart';

/// Permukaan kartu solid gaya grup iOS (eks "kartu kaca").
///
/// Batch 7 (2.61.0+170): blur real-time dihapus demi performa.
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

/// Latar mesh statis premium glass: base grouped per tema plus tiga
/// blob radial di sudut-sudutnya (peran token spec §5). Tanpa animasi
/// dan tanpa backdrop filter; pemakai menaruhnya sebagai lapisan
/// belakang di dalam Stack. Blob terang: mint kanan-atas, peach
/// kiri-atas, sky kanan-bawah. Blob gelap: emerald kiri-bawah, teal
/// kanan-atas, gold kanan-bawah.
class MeshBackground extends StatelessWidget {
  const MeshBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // RepaintBoundary mengisolasi repaint gradien statis mesh dari konten scroll (nol perubahan visual).
    return RepaintBoundary(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: dark ? Ind.groupedD : Ind.groupedL,
              ),
            ),
            if (dark) ...[
              _meshBlob(Ind.meshTealD, 380, top: -120, right: -140),
              _meshBlob(Ind.meshEmeraldD, 420, bottom: -140, left: -120),
              _meshBlob(Ind.meshGoldD, 320, bottom: -160, right: -140),
            ] else ...[
              _meshBlob(Ind.meshPeachL, 380, top: -120, left: -140),
              _meshBlob(Ind.meshMintL, 420, top: -140, right: -120),
              _meshBlob(Ind.meshSkyL, 360, bottom: -140, right: -120),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _meshBlob(
  Color color,
  double size, {
  double? top,
  double? left,
  double? right,
  double? bottom,
}) {
  return Positioned(
    top: top,
    left: left,
    right: right,
    bottom: bottom,
    child: SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withAlpha(0)]),
        ),
      ),
    ),
  );
}

/// Dekorasi permukaan kaca simulasi bersama: gradasi diagonal
/// glassFill ke glassFillSoft plus border glassBorder per tema,
/// tanpa bayangan.
BoxDecoration glassDecoration(BuildContext context, {double radius = 16}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? const [Ind.glassFillD, Ind.glassFillSoftD]
          : const [Ind.glassFillL, Ind.glassFillSoftL],
    ),
    border: Border.all(
      color: dark ? Ind.glassBorderD : Ind.glassBorderL,
      width: 0.5,
    ),
    borderRadius: BorderRadius.circular(radius),
  );
}
