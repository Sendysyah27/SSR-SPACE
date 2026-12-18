import 'package:flutter/material.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/category_icons.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/primary_button.dart';
import 'package:ssr_space/widgets/section_card.dart';
import 'package:ssr_space/widgets/nav_tile.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';

/// Palet 12 slot kategori hitam-putih (+345): tangga abu murni
/// ikut tema; urutan slot tetap sehingga indeks tersimpan tidak
/// bergeser makna posisi.
List<Color> _metaPalette(BuildContext context) {
  return List<Color>.generate(12, (i) => metaSlotColor(context, i));
}

/// Ikon terkurasi untuk picker (kunci meta -> tile clay +345;
/// kunci lama topup/income/transfer/wallet tetap terbaca sebagai
/// Lainnya, tidak ditawarkan lagi agar tak ada tile kembar).
const _kMetaIcons = <String>[
  'food',
  'transport',
  'shopping',
  'bills',
  'health',
  'education',
  'entertainment',
  'categoryFallback',
];

/// Atur daftar kategori global: tambah, hapus, simpan, kembalikan bawaan.
/// Dipakai form catat dan saran kategori.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late List<String> items;
  Map<String, CatMeta> meta = {};
  final addC = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    items = [...appCategories.value];
    refreshCategoryMeta().then((m) {
      if (mounted) setState(() => meta = m);
    });
  }

  @override
  void dispose() {
    addC.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _add() {
    final t = addC.text.trim();
    if (t.isEmpty || t.contains('>')) {
      if (t.contains('>')) _snack(tr('sub_sep_err'));
      return;
    }
    if (items.any((e) => e.toLowerCase() == t.toLowerCase())) {
      _snack(tr('c_dupe'));
      return;
    }
    setState(() {
      items.add(t);
      addC.clear();
    });
  }

  void _removeAt(int i) {
    if (items.length <= 1) {
      _snack(tr('c_min_one'));
      return;
    }
    setState(() => items.removeAt(i));
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await saveAppCategories(items);
      await saveCategoryMeta(meta);
      if (!mounted) return;
      setState(() => items = [...appCategories.value]);
      _snack(tr('c_saved'));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _pickColor(String name) async {
    final cur = meta[name] ?? CatMeta.def;
    final idx = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('sub_color')),
        children: [
          Padding(
            padding: const EdgeInsets.all(SsrSpace.lg),
            child: Wrap(
              spacing: SsrSpace.sm,
              runSpacing: SsrSpace.sm,
              children: [
                for (var i = 0; i < _metaPalette(context).length; i++)
                  InkWell(
                    onTap: () => Navigator.pop(context, i),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _metaPalette(context)[i],
                        border: Border.all(
                          color: i == cur.color
                              ? Theme.of(ctx).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (idx != null) {
      setState(
        () => meta[name] = CatMeta(color: idx, icon: cur.icon),
      );
    }
  }

  Future<void> _pickIcon(String name) async {
    final cur = meta[name] ?? CatMeta.def;
    final key = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('sub_icon')),
        children: [
          Padding(
            padding: const EdgeInsets.all(SsrSpace.lg),
            child: Wrap(
              spacing: SsrSpace.sm,
              runSpacing: SsrSpace.sm,
              children: [
                for (final k in _kMetaIcons)
                  InkWell(
                    onTap: () => Navigator.pop(context, k),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(SsrRadius.chip),
                        border: Border.all(
                          color: k == cur.icon
                              ? Theme.of(ctx).colorScheme.onSurface
                              : Theme.of(ctx).colorScheme.outline,
                          width: k == cur.icon ? 2 : 1,
                        ),
                      ),
                      child: CategoryClayIcon(
                        category: null,
                        metaIcon: k,
                        size: 46,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (key != null) {
      setState(
        () => meta[name] = CatMeta(color: cur.color, icon: key),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : Colors.black;
    return Scaffold(
      appBar: AppBar(
        leading: SsrBackButton(color: fg),
        title: Text(tr('o_cats')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(SsrSpace.lg),
        children: [
          _CatCard(
            items: items,
            meta: meta,
            onDelete: _removeAt,
            onColor: _pickColor,
            onIcon: _pickIcon,
          ),
          const SizedBox(height: SsrSpace.md),
          _AddRow(controller: addC, onAdd: _add),
          const SizedBox(height: SsrSpace.md),
          PrimaryButton(
            label: tr('save'),
            loading: saving,
            onPressed: _save,
            backgroundColor: fg,
            foregroundColor: dark ? Colors.black : Colors.white,
          ),
          TextButton(
            onPressed: () => setState(() => items = [...kDefaultCategories]),
            style: TextButton.styleFrom(foregroundColor: fg),
            child: Text(tr('c_reset')),
          ),
        ],
      ),
    );
  }
}

/// Daftar kategori + tombol hapus per baris ala ledger.
/// Dot warna dan ikon bisa diketuk untuk memilih dari palet terkurasi.
class _CatCard extends StatelessWidget {
  final List<String> items;
  final Map<String, CatMeta> meta;
  final void Function(int) onDelete;
  final ValueChanged<String> onColor;
  final ValueChanged<String> onIcon;

  const _CatCard({
    required this.items,
    required this.meta,
    required this.onDelete,
    required this.onColor,
    required this.onIcon,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(
        horizontal: SsrSpace.sm,
        vertical: SsrSpace.xs,
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            _CatRow(
              name: items[i],
              meta: meta[items[i]],
              onDelete: () => onDelete(i),
              onColor: onColor,
              onIcon: onIcon,
            ),
          ],
        ],
      ),
    );
  }
}

/// Satu baris kategori: dot abu + tile clay + nama + hapus.
/// Tile WYSIWYG: resolusi sama persis dengan TxRow (meta lokal ->
/// kunci ikon kustom; tanpa meta -> kata kunci nama kategori).
class _CatRow extends StatelessWidget {
  final String name;
  final CatMeta? meta;
  final VoidCallback onDelete;
  final ValueChanged<String> onColor;
  final ValueChanged<String> onIcon;

  const _CatRow({
    required this.name,
    required this.meta,
    required this.onDelete,
    required this.onColor,
    required this.onIcon,
  });

  @override
  Widget build(BuildContext context) {
    final m = meta;
    final dot = metaSlotColor(context, m?.color ?? 7);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        InkWell(
          onTap: () => onColor(name),
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dot,
              border: Border.all(
                color: (dark ? Colors.white : Colors.black)
                    .withValues(alpha: 0.25),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        InkWell(
          onTap: () => onIcon(name),
          borderRadius: BorderRadius.circular(11),
          child: CategoryClayIcon(
            category: name,
            metaIcon: m?.icon,
            size: 38,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 8,
            ),
            child: Text(
              name,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
        IconButton(
          icon: DuoIcon(
            AppIcons.trash,
            color: dark ? Colors.white : Colors.black,
          ),
          tooltip: tr('tx_delete'),
          onPressed: onDelete,
        ),
      ],
    );
  }
}

/// Kolom tambah kategori baru.
class _AddRow extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onAdd;

  const _AddRow({required this.controller, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onAdd(),
            decoration: InputDecoration(hintText: tr('c_add_hint')),
          ),
        ),
        const SizedBox(width: SsrSpace.sm),
        IconButton.filled(
          icon: DuoIcon(
            AppIcons.add,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black
                : Colors.white,
          ),
          style: IconButton.styleFrom(
            backgroundColor:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black,
          ),
          onPressed: onAdd,
        ),
      ],
    );
  }
}
