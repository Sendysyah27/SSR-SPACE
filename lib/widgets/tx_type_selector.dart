import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

/// Segmented ala iOS dengan thumb MELUNCUR sungguhan (P1-4): satu
/// thumb AnimatedPositioned bergerak ke segmen terpilih (standard
/// 240, kurva move), warna teks ikut beranimasi. Kontainer fill
/// token radius pill padding 2 (dilewati bila [embedded]). Tap
/// segmen terpilih / saat [enabled] false tidak menembakkan
/// [onChanged]; ganti segmen = haptic selection. [selected] boleh
/// null (tanpa thumb — Beranda saat pil kalender terpisah aktif).
/// [expand] membungkus tiap segmen dengan `Expanded`.
class SsrSegmented<T> extends StatefulWidget {
  final List<(T, String)> segments;
  final T? selected;
  final ValueChanged<T> onChanged;
  final bool expand;
  final bool enabled;
  final bool embedded;

  /// Override warna opsional (header monokrom Beranda); null =
  /// token Ind bawaan, pemakai lama tidak berubah.
  final Color? thumbColor;
  final Color? selectedFgColor;
  final Color? unselectedFgColor;
  final double segmentHeight;

  const SsrSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = false,
    this.enabled = true,
    this.embedded = false,
    this.thumbColor,
    this.selectedFgColor,
    this.unselectedFgColor,
    this.segmentHeight = 40,
  });

  @override
  State<SsrSegmented<T>> createState() => _SsrSegmentedState<T>();
}

class _SsrSegmentedState<T> extends State<SsrSegmented<T>> {
  final _rowKey = GlobalKey();
  List<GlobalKey> _keys = const [];
  List<Rect> _rects = const [];

  @override
  void initState() {
    super.initState();
    _keys = [for (final _ in widget.segments) GlobalKey()];
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(SsrSegmented<T> old) {
    super.didUpdateWidget(old);
    if (old.segments.length != widget.segments.length) {
      _keys = [for (final _ in widget.segments) GlobalKey()];
      _rects = const [];
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) return;
    final rowBox = _rowKey.currentContext?.findRenderObject() as RenderBox?;
    if (rowBox == null || !rowBox.hasSize) return;
    final rects = <Rect>[];
    for (final k in _keys) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final offset = box.localToGlobal(Offset.zero, ancestor: rowBox);
      rects.add(offset & box.size);
    }
    var same = rects.length == _rects.length;
    if (same) {
      for (var i = 0; i < rects.length; i++) {
        if ((rects[i].left - _rects[i].left).abs() > 0.5 ||
            (rects[i].width - _rects[i].width).abs() > 0.5) {
          same = false;
          break;
        }
      }
    }
    if (!same) setState(() => _rects = rects);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? Ind.fillD : Ind.fillL;
    final thumb =
        widget.thumbColor ?? (dark ? Ind.segmentThumbDark : Ind.surfaceL);
    final separator = dark ? Ind.separatorD : Ind.separatorL;
    final selectedFg =
        widget.selectedFgColor ?? (dark ? Ind.labelD : Ind.labelL);
    final unselectedFg =
        widget.unselectedFgColor ?? (dark ? Ind.secondaryD : Ind.secondaryL);
    final pill = BorderRadius.circular(SsrRadius.pill);
    final selIdx = widget.selected == null
        ? -1
        : widget.segments.indexWhere((s) => s.$1 == widget.selected);
    final dur = SsrMotion.dur(context, SsrMotion.standard);

    Widget segment(int i) {
      final (value, label) = widget.segments[i];
      final isSelected = i == selIdx;
      final tappable = widget.enabled && !isSelected;
      final child = InkWell(
        key: _keys[i],
        onTap: tappable
            ? () {
                SsrHaptics.selection();
                widget.onChanged(value);
              }
            : null,
        borderRadius: pill,
        child: Container(
          constraints: BoxConstraints(minHeight: widget.segmentHeight),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: AnimatedDefaultTextStyle(
            duration: dur,
            curve: SsrMotion.enter,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? selectedFg : unselectedFg,
            ),
            child: Text(label, maxLines: 1),
          ),
        ),
      );
      return widget.expand ? Expanded(child: child) : child;
    }

    final row = Material(
      type: MaterialType.transparency,
      child: Stack(
        key: _rowKey,
        children: [
          if (selIdx >= 0 && selIdx < _rects.length)
            AnimatedPositioned(
              duration: dur,
              curve: SsrMotion.move,
              left: _rects[selIdx].left,
              top: _rects[selIdx].top,
              width: _rects[selIdx].width,
              height: _rects[selIdx].height,
              child: AnimatedContainer(
                duration: dur,
                curve: SsrMotion.enter,
                decoration: BoxDecoration(
                  color: thumb,
                  borderRadius: pill,
                  border: Border.all(
                    color: separator.withValues(alpha: 0.6),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                          Colors.black.withValues(alpha: dark ? 0.25 : 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.segments.length; i++) segment(i),
            ],
          ),
        ],
      ),
    );
    if (widget.embedded) return row;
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
