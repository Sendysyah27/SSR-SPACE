import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';

/// Thumb terpilih mode gelap (satu-satunya hex segmented gelap yang
/// diizinkan spec iOS hibrida §8.3): abu terangkat di atas kontainer
/// fill gelap, teks label gelap di atasnya lolos AA.
const Color _segmentedThumbDark = Color(0xFF48484A);

/// Gaya segmented tunggal seluruh app ala iOS: kontainer fill per tema
/// (lihat [ssrSegmentedContainer]), segmen terpilih
/// permukaan terangkat (putih di terang, [_segmentedThumbDark] di
/// gelap) dengan teks label w600, segmen tidak terpilih transparan
/// dengan teks bodySmall, border antar segmen transparan di semua
/// state. Tanda tangan tetap untuk call site existing.
ButtonStyle ssrSegmentedStyle(BuildContext context) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  final thumb = dark ? _segmentedThumbDark : Ind.surfaceL;
  final selectedFg = dark ? Ind.labelD : Ind.labelL;
  final unselectedFg =
      theme.textTheme.bodySmall?.color ?? theme.colorScheme.onSurface;
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return thumb;
      }
      return Colors.transparent;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return selectedFg;
      }
      return unselectedFg;
    }),
    side: WidgetStateProperty.all(const BorderSide(color: Colors.transparent)),
    textStyle: WidgetStateProperty.all(
      const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
}

/// Kontainer segmented iOS bersama: fill token per brightness +
/// radius pill + Padding(3) mengelilingi [child]. Dipakai
/// TxTypeSelector; task-task pemakai `ssrSegmentedStyle` lain
/// membungkus `SegmentedButton`-nya dengan helper ini (ruling
/// pre-review Task 4) agar kontainer konsisten.
Widget ssrSegmentedContainer(BuildContext context, Widget child) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return DecoratedBox(
    decoration: BoxDecoration(
      color: dark ? Ind.fillD : Ind.fillL,
      borderRadius: BorderRadius.circular(SsrRadius.pill),
    ),
    child: Padding(padding: const EdgeInsets.all(3), child: child),
  );
}

/// Pilihan jenis transaksi Masuk / Keluar / Transfer (pill toggle).
/// API dan nilai string tidak berubah; kontainer fill per tema
/// menampung thumb terpilih ala segmented iOS.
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
    return ssrSegmentedContainer(
      context,
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'in', label: Text(tr('tx_in'))),
          ButtonSegment(value: 'out', label: Text(tr('tx_out'))),
          ButtonSegment(value: 'transfer', label: Text(tr('tx_transfer'))),
        ],
        selected: {value},
        onSelectionChanged: (v) => onChanged(v.first),
        showSelectedIcon: false,
        style: ssrSegmentedStyle(context),
      ),
    );
  }
}
