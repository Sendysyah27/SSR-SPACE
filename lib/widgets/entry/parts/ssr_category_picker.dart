import 'package:flutter/material.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_category_row.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';

/// Hasil picker kategori: lapis atas + sub (sub yatim dipertahankan).
typedef SsrCategoryPick = ({String top, String sub});

/// Panel picker kategori: grid clay 64dp + subkategori anak kategori
/// terpilih + teks bebas kategori/subkategori (fitur sheet edit lama).
Future<SsrCategoryPick?> showSsrCategoryPicker(
  BuildContext context, {
  required List<String> categories,
  required String category,
  required String subcategory,
}) {
  return showModalBottomSheet<SsrCategoryPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _SsrCategoryPickerBody(
      categories: categories,
      category: category,
      subcategory: subcategory,
    ),
  );
}

class _SsrCategoryPickerBody extends StatefulWidget {
  final List<String> categories;
  final String category;
  final String subcategory;

  const _SsrCategoryPickerBody({
    required this.categories,
    required this.category,
    required this.subcategory,
  });

  @override
  State<_SsrCategoryPickerBody> createState() =>
      _SsrCategoryPickerBodyState();
}

class _SsrCategoryPickerBodyState extends State<_SsrCategoryPickerBody> {
  late String _top;
  late String _sub;
  final _freeTopC = TextEditingController();
  final _freeSubC = TextEditingController();

  // Mekanisme fokus yang sama dengan sheet utama: FocusNode +
  // GlobalKey dipegang State supaya field teks bebas tidak
  // ter-unmount (fokus hilang, keyboard mental) saat pohon
  // berubah — keyboard naik, chip sub muncul/hilang, error tampil.
  final _freeTopFocus = FocusNode();
  final _freeSubFocus = FocusNode();
  final _freeTopKey = GlobalKey();
  final _freeSubKey = GlobalKey();
  String? _err;

  @override
  void initState() {
    super.initState();
    _top = widget.category;
    _sub = widget.subcategory;
    if (_top.isNotEmpty && !widget.categories.contains(_top)) {
      _freeTopC.text = _top;
    }
    if (_sub.isNotEmpty &&
        !subcategoriesFor(_top).contains(_sub)) {
      _freeSubC.text = _sub;
    }
  }

  @override
  void dispose() {
    _freeTopC.dispose();
    _freeSubC.dispose();
    _freeTopFocus.dispose();
    _freeSubFocus.dispose();
    super.dispose();
  }

  void _done() {
    final freeTop = _freeTopC.text.trim();
    final freeSub = _freeSubC.text.trim();
    final top = freeTop.isNotEmpty ? freeTop : _top;
    final sub = freeSub.isNotEmpty ? freeSub : _sub;
    if (top.contains('>') || sub.contains('>')) {
      setState(() => _err = tr('sub_sep_err'));
      return;
    }
    Navigator.pop(context, (top: top, sub: sub));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cats = <String>[
      if (_top.isNotEmpty && !widget.categories.contains(_top)) _top,
      ...widget.categories,
    ];
    final subOpts = subcategoryOptions(_top, current: _sub);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('entry_pick_category'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const SsrEntryIcon('close', size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.78,
                ),
                itemCount: cats.length,
                itemBuilder: (_, i) {
                  final c = cats[i];
                  final selected = c == _top && _freeTopC.text.trim().isEmpty;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _top = c;
                      _freeTopC.clear();
                      if (!subcategoriesFor(c).contains(_sub)) {
                        // Sub lama dari kategori lain tidak ikut pindah;
                        // yatim hanya dipertahankan bila top tak ganti.
                        _sub = '';
                        _freeSubC.clear();
                      }
                      _err = null;
                    }),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected
                                  ? scheme.onSurface
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: CategoryClayIcon(category: c, size: 60),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: selected
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (subOpts.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  '${tr('entry_sub_label')} ${_top.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in subOpts)
                      SsrEntryChip(
                        label: s,
                        selected:
                            _sub == s && _freeSubC.text.trim().isEmpty,
                        onTap: () => setState(() {
                          _sub = _sub == s ? '' : s;
                          _freeSubC.clear();
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                key: _freeTopKey,
                controller: _freeTopC,
                focusNode: _freeTopFocus,
                decoration: ssrFloatingInputDecoration(
                  context,
                  label: tr('entry_cat_free'),
                  hint: tr('entry_cat_free_hint'),
                ),
                onChanged: (_) => setState(() => _err = null),
              ),
              TextField(
                key: _freeSubKey,
                controller: _freeSubC,
                focusNode: _freeSubFocus,
                decoration: ssrFloatingInputDecoration(
                  context,
                  label: tr('entry_sub_label'),
                  hint: tr('entry_sub_free_hint'),
                ),
                onChanged: (_) => setState(() => _err = null),
              ),
              if (_err != null) ...[
                const SizedBox(height: 8),
                Text(
                  _err!,
                  style: TextStyle(color: scheme.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              Material(
                color: scheme.onSurface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _done,
                  child: SizedBox(
                    height: 50,
                    child: Center(
                      child: Text(
                        tr('entry_save'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
