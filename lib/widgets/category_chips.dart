import 'package:flutter/material.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/status_chip.dart';

/// Saran kategori global: ketuk chip untuk mengisi [controller].
/// Mengetik bebas di field tetap bisa — chip hanya jalan pintas.
/// Chip yang sama dengan [selected] tampil aksen (umpan balik pilihan).
class CategoryChips extends StatelessWidget {
  final TextEditingController controller;
  final String? selected;
  final ValueChanged<String>? onPick;

  const CategoryChips({
    super.key,
    required this.controller,
    this.selected,
    this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    // Override token per spec §8.3.5 (tone tetap diteruskan apa adanya):
    // terpilih primer solid + onPrimary tema; tak terpilih fill + label.
    final selectedBg = dark ? Ind.primaryD : Ind.primaryL;
    final selectedFg = dark ? Ind.onPrimaryD : scheme.onPrimary;
    final unselectedBg = dark ? Ind.fillD : Ind.fillL;
    final unselectedFg = dark ? Ind.labelD : Ind.labelL;
    return ValueListenableBuilder<List<String>>(
      valueListenable: appCategories,
      builder: (_, cats, __) {
        if (cats.isEmpty) return const SizedBox.shrink();
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in cats)
              InkWell(
                borderRadius: BorderRadius.circular(SsrRadius.pill),
                onTap: () {
                  controller.text = c;
                  onPick?.call(c);
                },
                child: StatusChip(
                  label: c,
                  tone: c == selected ? StatusTone.accent : StatusTone.neutral,
                  backgroundColor: c == selected ? selectedBg : unselectedBg,
                  foregroundColor: c == selected ? selectedFg : unselectedFg,
                ),
              ),
          ],
        );
      },
    );
  }
}
