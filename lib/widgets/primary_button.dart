import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  /// Override warna (permukaan monokrom, mis. Kategori +345).
  /// Null = primer tema lama.
  final Color? backgroundColor;
  final Color? foregroundColor;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: SsrPressable(
        onTap: loading ? null : onPressed,
        wide: true,
        haptic: SsrHaptic.light,
        semanticLabel: label,
        // Tap ditangani SsrPressable; tombol hanya visual agar tidak
        // ada dua recognizer berebut arena gestur.
        child: IgnorePointer(
          child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? scheme.primary,
          foregroundColor: foregroundColor ?? scheme.onPrimary,
          disabledBackgroundColor:
              (backgroundColor ?? scheme.primary).withValues(alpha: 0.4),
          disabledForegroundColor:
              (foregroundColor ?? scheme.onPrimary).withValues(alpha: 0.4),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SsrRadius.button),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: AnimatedSwitcher(
          duration: SsrMotion.dur(context, SsrMotion.micro),
          child: loading
              ? SizedBox(
                  key: const ValueKey('loading'),
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: foregroundColor ??
                        Theme.of(context).colorScheme.onPrimary,
                  ),
                )
              : Text(label, key: ValueKey(label)),
        ),
          ),
        ),
      ),
    );
  }
}
