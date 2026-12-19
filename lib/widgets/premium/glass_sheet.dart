import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/tokens.dart';

/// Batch 6 (2.61.0+169) — wadah kaca untuk bottom sheet & dialog.
///
/// Pola pakai (satu pola grabber per route: route transparan ini
/// mematikan handle tema, [GlassSheetScaffold] menggambar grabber
/// sendiri di dalam wadah kaca):
/// ```dart
/// showGlassSheet(
///   context: context,
///   isScrollControlled: true,
///   useSafeArea: true,
///   builder: (_) => GlassSheetScaffold(child: MySheetContent()),
/// );
/// ```
/// Jangan pasang `shape` di route — radius diatur di sini (20).
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    // Token sheet P1-4: masuk 320 easeOutCubic, keluar 70% easeInCubic.
    sheetAnimationStyle: AnimationStyle(
      duration: SsrMotion.dur(context, SsrMotion.sheet),
      reverseDuration:
          SsrMotion.dur(context, SsrMotion.exitOf(SsrMotion.sheet)),
      curve: SsrMotion.enter,
      reverseCurve: SsrMotion.exit,
    ),
    builder: builder,
  );
}

class GlassSheetScaffold extends StatelessWidget {
  const GlassSheetScaffold({
    super.key,
    required this.child,
    this.showHandle = true,
  });

  final Widget child;
  final bool showHandle;

  static const _radius =
      BorderRadius.vertical(top: Radius.circular(SsrRadius.hero));

  @override
  Widget build(BuildContext context) {
    // BUG C fix: latar OPAK (surface solid) agar isi sheet tidak tembus
    // pandang di mode terang maupun gelap. Warna ikut tema.
    final surface = Theme.of(context).colorScheme.surface;
    return ClipRRect(
      borderRadius: _radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _radius,
          color: surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 1,
            ),
          ),
          boxShadow: GlassElevation.sheet,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHandle) ...[
                const SizedBox(height: GlassSpace.sm),
                const _GlassDragHandle(),
              ],
              // BUG 1 fix: batasi tinggi maksimum sheet. Column(mainAxisSize.min)
              // memberi child tinggi TAK TERBATAS sehingga SingleChildScrollView
              // di dalam child mengembang penuh mengikuti isi -> sheet kepotong
              // layar dan tidak bisa scroll. Dengan batas ini scroll view dapat
              // constraint terbatas dan berfungsi normal; sheet pendek tak
              // terpengaruh (Column tetap shrink-wrap).
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassDragHandle extends StatelessWidget {
  const _GlassDragHandle();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: theme.bottomSheetTheme.dragHandleColor ??
              theme.colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// Dialog kaca pengganti AlertDialog — layout title/content/actions sama.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required Widget title,
  required Widget content,
  List<Widget> actions = const [],
}) {
  final theme = Theme.of(context);
  return showDialog<T>(
    context: context,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SsrRadius.hero),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      // BUG C fix: Dialog bawaan sudah opak (surface solid ikut tema).
      insetPadding: const EdgeInsets.symmetric(
        horizontal: GlassSpace.lg,
        vertical: GlassSpace.xl,
      ),
      child: Padding(
        padding: const EdgeInsets.all(GlassSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle(
              style: theme.textTheme.titleLarge!,
              child: title,
            ),
            const SizedBox(height: GlassSpace.sm),
            DefaultTextStyle(
              style: theme.textTheme.bodyMedium!,
              child: content,
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: GlassSpace.md),
              // Wrap, bukan Row: aksi panjang/banyak (dialog scan
              // struk 5 tombol) tidak boleh tembus keluar kotak
              // dialog di lebar/font berapa pun — turun baris rapi
              // rata kanan. Tombol pill satu warna permukaan,
              // bahasa visual sama dengan field sheet.
              TextButtonTheme(
                data: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    backgroundColor: theme.brightness == Brightness.dark
                        ? Ind.fillD
                        : Ind.fillL,
                    foregroundColor: theme.colorScheme.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                      side: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: GlassSpace.sm,
                  runSpacing: GlassSpace.sm,
                  children: actions,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
