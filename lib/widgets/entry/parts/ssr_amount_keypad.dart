import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_layout.dart';

/// Nominal besar serif + pill mata uang + tombol kalkulator gambar.
/// Kalkulator sembunyi bila kolom < 300dp (operator keypad tetap ada).
class SsrAmountSection extends StatelessWidget {
  final String amountText;
  final String currencySymbol;
  final double baseFontSize;
  final bool calcMode;
  final bool error;
  final VoidCallback onPickCurrency;
  final VoidCallback onToggleCalc;

  const SsrAmountSection({
    super.key,
    required this.amountText,
    required this.currencySymbol,
    required this.baseFontSize,
    required this.calcMode,
    required this.error,
    required this.onPickCurrency,
    required this.onToggleCalc,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final digitCount =
        amountText.replaceAll(RegExp(r'[^0-9]'), '').length;
    return LayoutBuilder(
      builder: (context, c) {
        final showCalc = c.maxWidth >= 300;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('entry_amount_label'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.6,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: onPickCurrency,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: dark ? Ind.fillD : Ind.fillL,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currencySymbol,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const SsrEntryIcon('chevron', size: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    amountText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize:
                          ssrAmountFontSize(baseFontSize, digitCount),
                      fontWeight: FontWeight.w700,
                      color: error ? scheme.error : scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (showCalc) ...[
                  const SizedBox(width: 12),
                  Material(
                    color: calcMode
                        ? scheme.onSurface
                        : (dark ? Ind.fillD : Ind.fillL),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onToggleCalc,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: SsrEntryIcon(
                            'calc',
                            size: 24,
                            forceWhite: calcMode && !dark,
                            forceBlack: calcMode && dark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Keypad membulat sticky + tombol Simpan di key kanan bawah.
/// Operator `+`/`−` masuk mode kalkulator; baris operator penuh
/// muncul saat mode kalkulator. Simpan nonaktif abu + spinner loading.
class SsrAmountKeypad extends StatelessWidget {
  final double keyHeight;
  final bool calcMode;
  final bool saving;
  final bool saveEnabled;
  final String saveLabel;
  final ValueChanged<String> onDigit;
  final VoidCallback onDot;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final ValueChanged<String> onOperator;
  final VoidCallback onEquals;
  final VoidCallback onSave;

  const SsrAmountKeypad({
    super.key,
    required this.keyHeight,
    required this.calcMode,
    required this.saving,
    required this.saveEnabled,
    required this.saveLabel,
    required this.onDigit,
    required this.onDot,
    required this.onBackspace,
    required this.onClear,
    required this.onOperator,
    required this.onEquals,
    required this.onSave,
  });

  Widget _key(
    BuildContext context,
    Widget child,
    VoidCallback? onTap, {
    Color? bg,
    Color? fg,
    VoidCallback? onLongPress,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final fore = fg ?? scheme.onSurface;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: bg ?? (dark ? Ind.fillD : Ind.fillL),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            onLongPress: onLongPress,
            child: SizedBox(
              height: keyHeight,
              child: Center(
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: fore,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    Widget digit(String k) => _key(context, Text(k), () => onDigit(k));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (calcMode)
          Row(
            children: [
              for (final op in const ['+', '-', '×', '÷'])
                _key(
                  context,
                  Text(op, style: const TextStyle(fontSize: 22)),
                  () => onOperator(op),
                  bg: scheme.onSurface.withValues(alpha: 0.08),
                ),
              _key(
                context,
                const Text('=', style: TextStyle(fontSize: 22)),
                onEquals,
                bg: scheme.onSurface,
                fg: scheme.surface,
              ),
            ],
          ),
        Row(
          children: [
            digit('1'),
            digit('2'),
            digit('3'),
            _key(
              context,
              const SsrEntryIcon('backspace', size: 26),
              onBackspace,
              onLongPress: onClear,
            ),
          ],
        ),
        Row(
          children: [
            digit('4'),
            digit('5'),
            digit('6'),
            _key(
              context,
              const Text('+ −', style: TextStyle(fontSize: 17)),
              () => onOperator('+'),
              bg: calcMode ? scheme.onSurface : null,
              fg: calcMode ? scheme.surface : null,
            ),
          ],
        ),
        Row(
          children: [
            digit('7'),
            digit('8'),
            digit('9'),
            _key(
              context,
              const Text('× ÷', style: TextStyle(fontSize: 17)),
              () => onOperator('×'),
              bg: calcMode ? scheme.onSurface : null,
              fg: calcMode ? scheme.surface : null,
            ),
          ],
        ),
        Row(
          children: [
            _key(context, const Text('.'), onDot),
            digit('0'),
            _key(context, const Text('000'), () => onDigit('000')),
            _key(
              context,
              saving
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.surface,
                      ),
                    )
                  : Text(
                      saveLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
              saveEnabled && !saving ? onSave : null,
              bg: saveEnabled
                  ? scheme.onSurface
                  : (dark ? Ind.fillD : Ind.fillL),
              fg: saveEnabled
                  ? scheme.surface
                  : scheme.onSurfaceVariant,
            ),
          ],
        ),
      ],
    );
  }
}
