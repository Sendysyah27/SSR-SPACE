import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

/// Tombol premium: animasi scale saat ditekan; tanpa gradient/shadow
/// bawaan — warna mengikuti tombol tema (primer solid + onPrimary)
/// kecuali pemanggil memberi [gradient]/[foreground] eksplisit.
/// Gantikan PrimaryButton untuk CTA baru mulai 2.61.0+164.
class PremiumButton extends StatefulWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient,
    this.fullWidth = true,
    this.height = 52,
    this.loading = false,
    this.foreground,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final Gradient? gradient;
  final bool fullWidth;
  final double height;
  final bool loading;

  /// Warna teks/spinner. Bila diberikan eksplisit, nilai ini selalu
  /// menang (dengan atau tanpa [gradient]). Bila null: putih bila
  /// [gradient] diberikan, else onPrimary tema.
  final Color? foreground;

  @override
  State<PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<PremiumButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: SsrMotion.press,
    );
    _scale = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _ctrl, curve: SsrMotion.enter),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ctrl.duration = SsrMotion.dur(context, SsrMotion.press);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final gradient =
        widget.gradient ?? LinearGradient(colors: [accent, accent]);
    final foreground = widget.foreground ??
        (widget.gradient != null
            ? Colors.white
            : theme.colorScheme.onPrimary);
    // NICE-TO-HAVE #N12: GestureDetector mentah tak terbaca sebagai tombol
    // oleh screen reader — bungkus Semantics (label + role button + status).
    final btn = Semantics(
      button: true,
      enabled: widget.onPressed != null && !widget.loading,
      label: widget.label,
      onTap: (widget.onPressed == null || widget.loading)
          ? null
          : () => widget.onPressed!(),
      excludeSemantics: true,
      child: GestureDetector(
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) => _ctrl.reverse(),
      onTapCancel: () => _ctrl.reverse(),
      onTap: widget.loading ? null : widget.onPressed,
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: GlassSpace.lg),
          decoration: BoxDecoration(
            gradient: widget.onPressed == null ? null : gradient,
            color: widget.onPressed == null
                ? theme.disabledColor.withValues(alpha: 0.3)
                : null,
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
          alignment: Alignment.center,
          child: widget.loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: foreground,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      widget.icon!,
                      const SizedBox(width: GlassSpace.sm),
                    ],
                    Text(
                      widget.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
    );
    if (widget.fullWidth) {
      return SizedBox(width: double.infinity, child: btn);
    }
    return btn;
  }
}
