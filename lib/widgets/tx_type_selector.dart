import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';

/// Segmented ala iOS dengan thumb melayang bersama: kontainer fill
/// token radius pill padding 2 (dilewati bila [embedded]); segmen
/// terpilih digambar `AnimatedContainer` 150ms berisi permukaan
/// terangkat + border separator alpha 0.6 + satu bayangan lembut.
/// Tap segmen yang sudah terpilih atau saat [enabled] false tidak
/// menembakkan [onChanged]. [selected] boleh null (tanpa thumb —
/// dipakai Beranda saat pil kalender terpisah yang aktif).
/// [expand] membungkus tiap segmen dengan `Expanded`; default
/// menyusut mengikuti label.
class SsrSegmented<T> extends StatelessWidget {
  final List<(T, String)> segments;
  final T? selected;
  final ValueChanged<T> onChanged;
  final bool expand;
  final bool enabled;
  final bool embedded;

  const SsrSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = false,
    this.enabled = true,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? Ind.fillD : Ind.fillL;
    final thumb = dark ? Ind.segmentThumbDark : Ind.surfaceL;
    final separator = dark ? Ind.separatorD : Ind.separatorL;
    final selectedFg = dark ? Ind.labelD : Ind.labelL;
    final unselectedFg = dark ? Ind.secondaryD : Ind.secondaryL;
    final pill = BorderRadius.circular(SsrRadius.pill);

    Widget segment((T, String) seg) {
      final (value, label) = seg;
      final isSelected = selected != null && value == selected;
      final tappable = enabled && !isSelected;
      final child = InkWell(
        onTap: tappable ? () => onChanged(value) : null,
        borderRadius: pill,
        child: AnimatedContainer(
          duration: SsrMotion.fast,
          curve: SsrMotion.curve,
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isSelected ? thumb : Colors.transparent,
            borderRadius: pill,
            border: Border.all(
              color: isSelected
                  ? separator.withValues(alpha: 0.6)
                  : Colors.transparent,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.25 : 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: (!enabled || !isSelected) ? unselectedFg : selectedFg,
            ),
          ),
        ),
      );
      return expand ? Expanded(child: child) : child;
    }

    final row = Material(
      type: MaterialType.transparency,
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [for (final seg in segments) segment(seg)],
      ),
    );
    if (embedded) return row;
    return DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: pill),
      child: Padding(padding: const EdgeInsets.all(2), child: row),
    );
  }
}

/// Pilihan jenis transaksi Masuk / Keluar / Transfer (pill toggle).
/// API dan nilai string tidak berubah; dibangun dari [SsrSegmented].
class TxTypeSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const TxTypeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SsrSegmented<String>(
      expand: true,
      segments: [
        ('in', tr('tx_in')),
        ('out', tr('tx_out')),
        ('transfer', tr('tx_transfer')),
      ],
      selected: value,
      onChanged: onChanged,
    );
  }
}
