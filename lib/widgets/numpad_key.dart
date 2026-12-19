import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Satu tombol numpad: 60px (di atas minimum sentuh 44px), isian fill
/// token per tema radius 12 tanpa bayangan/border, cipratan primer
/// saat ditekan. Dipakai keypad SSR Entry Sheet dan PinPad (PIN) supaya
/// gaya seragam.
class NumpadKey extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const NumpadKey({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: dark ? Ind.fillD : Ind.fillL,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        splashColor: scheme.primary.withValues(alpha: 0.22),
        highlightColor: scheme.primary.withValues(alpha: 0.12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: 60,
          child: Center(
            child: IconTheme(
              data: IconThemeData(color: scheme.onSurface, size: 24),
              child: DefaultTextStyle(
                style: TextStyle(color: scheme.onSurface),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
