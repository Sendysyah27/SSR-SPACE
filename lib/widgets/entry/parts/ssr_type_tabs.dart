import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';

/// Tab Keluar/Masuk/Transfer pill hitam (style sheet lama) +
/// tombol mic + scan (aset flat asli widget, varian ssr_entry_*).
class SsrTypeTabs extends StatelessWidget {
  final String type;
  final ValueChanged<String> onChanged;
  final VoidCallback? onMic;
  final VoidCallback? onScan;
  final bool listening;
  final bool scanning;

  const SsrTypeTabs({
    super.key,
    required this.type,
    required this.onChanged,
    this.onMic,
    this.onScan,
    this.listening = false,
    this.scanning = false,
  });

  Widget _roundButton(
    BuildContext context, {
    required Widget child,
    required VoidCallback? onTap,
    required String semantic,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: semantic,
      child: Material(
        color: dark ? Ind.fillD : Ind.fillL,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final tabs = <(String, String)>[
      ('out', tr('tx_out')),
      ('in', tr('tx_in')),
      ('transfer', tr('tx_transfer')),
    ];
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: dark ? Ind.fillD : Ind.fillL,
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final (value, label) in tabs)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onChanged(value),
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: type == value
                              ? scheme.onSurface
                              : Colors.transparent,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: type == value
                                ? scheme.surface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _roundButton(
          context,
          semantic: tr('vc_mic'),
          onTap: onMic,
          child: listening
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.error,
                  ),
                )
              : const SsrEntryIcon('mic', size: 22),
        ),
        const SizedBox(width: 8),
        _roundButton(
          context,
          semantic: tr('rcp_scan'),
          onTap: scanning ? null : onScan,
          child: scanning
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const SsrEntryIcon('scan', size: 22),
        ),
      ],
    );
  }
}
