import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';

/// Chip pill sheet: terpilih = pill primary + centang gambar.
class SsrEntryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const SsrEntryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: selected
              ? scheme.onSurface
              : (dark ? Ind.fillD : Ind.fillL),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              SsrEntryIcon(
                'check',
                size: 16,
                forceWhite: !dark,
                forceBlack: dark,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? scheme.surface
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris kategori clay + chip subkategori (anak kategori terpilih
/// saja, yatim ikut tampil) + chip tag. Kategori di luar daftar
/// (teks bebas/yatim) tampil sebagai tile terpilih apa adanya.
class SsrCategoryRow extends StatelessWidget {
  final List<String> categories;
  final String category;
  final String subcategory;
  final List<String> subOptions;
  final List<String> tags;
  final List<String> tagLabels;
  final double tileSize;
  final ValueChanged<String> onCategory;
  final ValueChanged<String> onSubcategory;
  final ValueChanged<String> onTagToggle;
  final VoidCallback onOpenPicker;
  final VoidCallback onAddTag;

  const SsrCategoryRow({
    super.key,
    required this.categories,
    required this.category,
    required this.subcategory,
    required this.subOptions,
    required this.tags,
    required this.tagLabels,
    required this.tileSize,
    required this.onCategory,
    required this.onSubcategory,
    required this.onTagToggle,
    required this.onOpenPicker,
    required this.onAddTag,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Kategori terpilih di luar daftar (teks bebas/data lama) tetap
    // tampil apa adanya di depan, tidak dibuang diam-diam.
    final cats = <String>[
      if (category.isNotEmpty && !categories.contains(category)) category,
      ...categories,
    ];
    final customTags = tags
        .where((t) => !tagLabels
            .any((l) => l.toLowerCase() == t.toLowerCase()))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: tileSize + 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cats.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              if (i == cats.length) {
                // Tile terakhir: buka picker grid + teks bebas.
                return GestureDetector(
                  onTap: onOpenPicker,
                  child: SizedBox(
                    width: tileSize + 12,
                    child: Column(
                      children: [
                        Container(
                          width: tileSize,
                          height: tileSize,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: scheme.outlineVariant,
                            ),
                          ),
                          child: const Center(
                            child: SsrEntryIcon('chevron', size: 24),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr('entry_pick_category'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final c = cats[i];
              final selected = c == category;
              return GestureDetector(
                onTap: () => onCategory(c),
                child: SizedBox(
                  width: tileSize + 12,
                  child: Column(
                    children: [
                      Container(
                        width: tileSize,
                        height: tileSize,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(
                            color: selected
                                ? scheme.onSurface
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: CategoryClayIcon(
                          category: c,
                          size: tileSize - 4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        c,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w400,
                          color: selected
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (subOptions.isNotEmpty || subcategory.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in subOptions)
                SsrEntryChip(
                  label: category.isEmpty ? s : '$category > $s',
                  selected: subcategory == s,
                  onTap: () =>
                      onSubcategory(subcategory == s ? '' : s),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final label in tagLabels)
              SsrEntryChip(
                label: label,
                selected: tags.any(
                  (t) => t.toLowerCase() == label.toLowerCase(),
                ),
                onTap: () => onTagToggle(label),
              ),
            for (final t in customTags)
              SsrEntryChip(
                label: t,
                selected: true,
                onTap: () => onTagToggle(t),
              ),
            SsrEntryChip(
              label: tr('entry_add_tag'),
              selected: false,
              onTap: onAddTag,
            ),
          ],
        ),
      ],
    );
  }
}

/// Chip kategori transfer (tersimpan sungguhan sebagai
/// `Transfer > <chip>`), menggantikan baris kategori clay.
class SsrTransferCategoryChips extends StatelessWidget {
  final List<String> options;
  final String subcategory;
  final ValueChanged<String> onSubcategory;
  final VoidCallback onOpenPicker;

  const SsrTransferCategoryChips({
    super.key,
    required this.options,
    required this.subcategory,
    required this.onSubcategory,
    required this.onOpenPicker,
  });

  @override
  Widget build(BuildContext context) {
    final all = <String>[
      ...options,
      if (subcategory.isNotEmpty && !options.contains(subcategory))
        subcategory,
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in all)
          SsrEntryChip(
            label: s,
            selected: subcategory == s,
            onTap: () => onSubcategory(subcategory == s ? '' : s),
          ),
        SsrEntryChip(
          label: tr('entry_pick_category'),
          selected: false,
          onTap: onOpenPicker,
        ),
      ],
    );
  }
}
