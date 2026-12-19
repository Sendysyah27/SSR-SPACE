import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
        constraints:
            const BoxConstraints(minHeight: 32, maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: selected
              ? scheme.onSurface
              : (dark ? Ind.fillD : Ind.fillL),
          border: Border.all(
            color: selected
                ? scheme.onSurface
                : scheme.outlineVariant.withValues(alpha: 0.55),
          ),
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


/// Satu baris chip scroll horizontal (keputusan Sendy 19 Des 2026):
/// subkategori + tag tidak lagi wrap menumpuk ke bawah, supaya
/// nominal/judul/catatan/dompet naik lebih atas. Chip berikutnya
/// mengintip di tepi sebagai petunjuk bisa digeser; tinggi baris
/// mengikuti isi (font sistem besar tidak overflow). Chip
/// terpilih ([revealId]) digeser masuk pandangan saat dipilih
/// atau saat draft/edit dimuat, bila belum terlihat penuh.
class _ChipScrollRow extends StatefulWidget {
  final List<String> ids;
  final List<Widget> children;
  final String? revealId;

  const _ChipScrollRow({
    required this.ids,
    required this.children,
    this.revealId,
  });

  @override
  State<_ChipScrollRow> createState() => _ChipScrollRowState();
}

class _ChipScrollRowState extends State<_ChipScrollRow> {
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scheduleReveal();
  }

  @override
  void didUpdateWidget(_ChipScrollRow old) {
    super.didUpdateWidget(old);
    if (widget.revealId != old.revealId ||
        widget.ids.join('|') != old.ids.join('|')) {
      _scheduleReveal();
    }
  }

  void _scheduleReveal() {
    final id = widget.revealId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(id));
  }

  void _reveal(String id) {
    if (!mounted || !_scroll.hasClients) return;
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    final viewBox = context.findRenderObject() as RenderBox?;
    if (box == null || viewBox == null || !box.attached) return;
    final chipRect = box.localToGlobal(Offset.zero) & box.size;
    final viewRect = viewBox.localToGlobal(Offset.zero) & viewBox.size;
    // Sudah terlihat penuh: jangan gerakkan baris.
    if (chipRect.left >= viewRect.left &&
        chipRect.right <= viewRect.right) {
      return;
    }
    final target = RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, 0.5)
        .offset
        .clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < widget.children.length; i++)
            KeyedSubtree(
              key: _keyFor(widget.ids[i]),
              child: Padding(
                padding: EdgeInsets.only(
                  right: i == widget.children.length - 1 ? 0 : 8,
                ),
                child: widget.children[i],
              ),
            ),
        ],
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

  /// Chip terpilih yang digeser masuk pandangan: subkategori
  /// terpilih didahulukan, lalu tag terpilih pertama.
  String? _revealId(List<String> customTags) {
    if (subcategory.isNotEmpty && subOptions.contains(subcategory)) {
      return 'sub:$subcategory';
    }
    for (final label in tagLabels) {
      if (tags.any((t) => t.toLowerCase() == label.toLowerCase())) {
        return 'tag:$label';
      }
    }
    if (customTags.isNotEmpty) return 'tag:${customTags.first}';
    return null;
  }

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
                          decoration: ssrFieldDecoration(
                            context,
                            radius: 17,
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
        const SizedBox(height: 10),
        // Subkategori + tag satu baris geser samping: subkategori
        // dulu, lalu Reimburse/Split Bill/CC-Paylater/tag custom/
        // +Tag. Tidak menumpuk ke bawah lagi.
        _ChipScrollRow(
          ids: [
            for (final s in subOptions) 'sub:$s',
            for (final label in tagLabels) 'tag:$label',
            for (final t in customTags) 'tag:$t',
            'add-tag',
          ],
          revealId: _revealId(customTags),
          children: [
            for (final s in subOptions)
              SsrEntryChip(
                label: category.isEmpty ? s : '$category > $s',
                selected: subcategory == s,
                onTap: () => onSubcategory(subcategory == s ? '' : s),
              ),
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
    return _ChipScrollRow(
      ids: [for (final s in all) 'sub:$s', 'pick-category'],
      revealId:
          subcategory.isNotEmpty && all.contains(subcategory)
              ? 'sub:$subcategory'
              : null,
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
