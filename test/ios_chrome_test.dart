import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/screens/budget/budgets_screen.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/quick_input_parse.dart';
import 'package:ssr_space/services/wallet_usage.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/cool_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/tokens.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/category_chips.dart';
import 'package:ssr_space/widgets/labeled_section_card.dart';
import 'package:ssr_space/widgets/nav_tile.dart';
import 'package:ssr_space/widgets/restyle/member_avatar_row.dart';
import 'package:ssr_space/widgets/section_card.dart';
import 'package:ssr_space/widgets/status_chip.dart';
import 'package:ssr_space/widgets/tx_type_selector.dart';

// Fondasi token iOS hibrida (Task 1): nama + nilai persis spec §5.
// Tes ini HANYA bisa jalan di CI — flutter tidak ada di VM Termux.

/// Luminans relatif WCAG 2.x dari satu channel sRGB 0..255.
double _lin(int c) {
  final v = c / 255;
  return v <= 0.03928
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4) as double;
}

double _luminance(Color c) =>
    0.2126 * _lin((c.toARGB32() >> 16) & 0xFF) +
    0.7152 * _lin((c.toARGB32() >> 8) & 0xFF) +
    0.0722 * _lin(c.toARGB32() & 0xFF);

/// Rasio kontras WCAG antara warna teks [fg] dan latar [bg].
double _contrast(Color fg, Color bg) {
  final l1 = _luminance(fg);
  final l2 = _luminance(bg);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

/// Blend manual [fg] (beralpha) di atas [bg] opaque.
Color _blend(Color fg, Color bg) {
  final a = ((fg.toARGB32() >> 24) & 0xFF) / 255;
  int ch(int shift) =>
      ((((fg.toARGB32() >> shift) & 0xFF) * a) +
              (((bg.toARGB32() >> shift) & 0xFF) * (1 - a)))
          .round();
  return Color.fromARGB(0xFF, ch(16), ch(8), ch(0));
}

void main() {
  test('token Ind kedua tema persis spec', () {
    expect(Ind.groupedL, const Color(0xFFF3F3F3));
    expect(Ind.groupedD, const Color(0xFF000000));
    expect(Ind.surfaceL, const Color(0xFFFFFFFF));
    expect(Ind.surfaceD, const Color(0xFF1C1C1C));
    expect(Ind.labelL, const Color(0xFF1C1C1C));
    expect(Ind.labelD, const Color(0xFFF3F3F3));
    expect(Ind.secondaryL, const Color(0xFF636363));
    expect(Ind.secondaryD, const Color(0xFF999999));
    expect(Ind.separatorL, const Color(0xFFC6C6C6));
    expect(Ind.separatorD, const Color(0xFF383838));
    expect(Ind.primaryL, const Color(0xFF111111));
    expect(Ind.primaryD, const Color(0xFFFFFFFF));
    expect(Ind.fillL, const Color(0x1F777777));
    expect(Ind.fillD, const Color(0xFF2C2C2C));
    expect(Ind.onPrimaryD, const Color(0xFF000000));
    expect(AppColors.destructiveTextL, const Color(0xFFB23A2E));
    expect(AppColors.destructiveTextD, const Color(0xFFE88A79));
    expect(AppColors.chipWarnBgDark, const Color(0x29E88A79));
  });

  test('radius persis spec', () {
    expect(SsrRadius.card, 16.0);
    expect(SsrRadius.hero, 20.0);
    expect(SsrRadius.input, 10.0);
    expect(SsrRadius.tile, 10.0);
    expect(SsrRadius.button, 14.0);
    expect(SsrRadius.chip, 8.0);
    expect(SsrRadius.pill, 999.0);
    expect(DribTokens.cardRadius, 16.0);
    expect(GlassRadius.lg, 16.0);
  });

  group('tema komponen AppTheme kedua mode', () {
    test('permukaan, isian, divider, dan error mengikuti token', () {
      final light = AppTheme.light();
      expect(light.scaffoldBackgroundColor, Ind.groupedL);
      expect(light.colorScheme.surface, Ind.surfaceL);
      expect(light.colorScheme.error, AppColors.destructiveTextL);
      expect(light.inputDecorationTheme.fillColor, Ind.fillL);
      expect(light.dividerTheme.thickness, 0.5);
      expect(light.dividerTheme.color, Ind.separatorL);
      expect(light.listTileTheme.minTileHeight, 44);

      final dark = AppTheme.dark();
      expect(dark.scaffoldBackgroundColor, Ind.groupedD);
      expect(dark.colorScheme.surface, Ind.surfaceD);
      expect(dark.colorScheme.error, AppColors.destructiveTextD);
      expect(dark.inputDecorationTheme.fillColor, Ind.fillD);
      expect(dark.dividerTheme.thickness, 0.5);
      expect(dark.dividerTheme.color, Ind.separatorD);
      expect(dark.listTileTheme.minTileHeight, 44);
    });

    test('input radius token di kedua tema', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final enabled =
            theme.inputDecorationTheme.enabledBorder as OutlineInputBorder;
        expect(enabled.borderRadius, BorderRadius.circular(SsrRadius.input));
        expect(enabled.borderSide.style, BorderStyle.none);
        expect(enabled.borderSide.width, 0);
        final base = theme.inputDecorationTheme.border as OutlineInputBorder;
        expect(base.borderSide.style, BorderStyle.none);
        final focused =
            theme.inputDecorationTheme.focusedBorder as OutlineInputBorder;
        expect(focused.borderRadius, BorderRadius.circular(SsrRadius.input));
        expect(focused.borderSide.width, 1.6);
      }
      final lightFocused =
          AppTheme.light().inputDecorationTheme.focusedBorder
              as OutlineInputBorder;
      expect(lightFocused.borderSide.color, Ind.primaryL);
      final darkFocused =
          AppTheme.dark().inputDecorationTheme.focusedBorder
              as OutlineInputBorder;
      expect(darkFocused.borderSide.color, Ind.primaryD);
      expect(
        AppTheme.light().inputDecorationTheme.hintStyle!.color,
        Ind.secondaryL,
      );
      expect(
        AppTheme.light().inputDecorationTheme.floatingLabelStyle!.color,
        Ind.secondaryL,
      );
      expect(
        AppTheme.dark().inputDecorationTheme.hintStyle!.color,
        Ind.secondaryD,
      );
      expect(
        AppTheme.dark().inputDecorationTheme.floatingLabelStyle!.color,
        Ind.secondaryD,
      );
    });

    test('bottom sheet radius atas 20 + drag handle', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.bottomSheetTheme.showDragHandle, isTrue);
        final shape = theme.bottomSheetTheme.shape! as RoundedRectangleBorder;
        expect(
          shape.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(20)),
        );
      }
      expect(AppTheme.light().bottomSheetTheme.backgroundColor, Ind.surfaceL);
      expect(AppTheme.dark().bottomSheetTheme.backgroundColor, Ind.surfaceD);
      expect(
        AppTheme.light().bottomSheetTheme.dragHandleColor,
        Ind.secondaryL.withValues(alpha: 0.4),
      );
      expect(
        AppTheme.dark().bottomSheetTheme.dragHandleColor,
        Ind.secondaryD.withValues(alpha: 0.4),
      );
    });

    test('switch terpilih primer, outline transparan, tak terpilih fill', () {
      final light = AppTheme.light();
      expect(
        light.switchTheme.trackColor!.resolve({WidgetState.selected}),
        Ind.primaryL,
      );
      expect(
        light.switchTheme.thumbColor!.resolve({WidgetState.selected}),
        Colors.white,
      );
      expect(light.switchTheme.trackColor!.resolve(<WidgetState>{}), Ind.fillL);
      expect(
        light.switchTheme.trackOutlineColor!.resolve(<WidgetState>{}),
        Colors.transparent,
      );
      expect(
        light.switchTheme.trackOutlineColor!.resolve({WidgetState.selected}),
        Colors.transparent,
      );

      final dark = AppTheme.dark();
      expect(
        dark.switchTheme.trackColor!.resolve({WidgetState.selected}),
        Ind.primaryD,
      );
      expect(
        dark.switchTheme.thumbColor!.resolve({WidgetState.selected}),
        Colors.black,
      );
      expect(dark.switchTheme.trackColor!.resolve(<WidgetState>{}), Ind.fillD);
      expect(
        dark.switchTheme.trackOutlineColor!.resolve(<WidgetState>{}),
        Colors.transparent,
      );
    });

    test('tipografi persis spec bagian 6', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final text = theme.textTheme;
        expect(text.displaySmall!.fontSize, 32);
        expect(text.displaySmall!.fontWeight, FontWeight.w700);
        expect(text.titleLarge!.fontSize, 22);
        expect(text.titleLarge!.fontWeight, FontWeight.w600);
        expect(text.titleMedium!.fontSize, 17);
        expect(text.titleMedium!.fontWeight, FontWeight.w600);
        expect(text.titleSmall!.fontSize, 15);
        expect(text.titleSmall!.fontWeight, FontWeight.w600);
        expect(text.bodyLarge!.fontSize, 16);
        expect(text.bodyLarge!.height, 1.45);
        expect(text.bodyMedium!.fontSize, 14);
        expect(text.bodyMedium!.height, 1.4);
        expect(text.bodySmall!.fontSize, 13);
        expect(text.labelLarge!.fontSize, 14);
        expect(text.labelLarge!.fontWeight, FontWeight.w600);
      }
      expect(AppTheme.light().textTheme.bodySmall!.color, Ind.secondaryL);
      expect(AppTheme.dark().textTheme.bodySmall!.color, Ind.secondaryD);
    });

    test('appbar hairline, slider, dialog, snackbar', () {
      final lightShape = AppTheme.light().appBarTheme.shape! as Border;
      expect(lightShape.bottom.color, Ind.separatorL);
      expect(lightShape.bottom.width, 0.5);
      final darkShape = AppTheme.dark().appBarTheme.shape! as Border;
      expect(darkShape.bottom.color, Ind.separatorD);
      expect(darkShape.bottom.width, 0.5);

      expect(AppTheme.light().sliderTheme.thumbColor, Ind.primaryL);
      expect(AppTheme.light().sliderTheme.activeTrackColor, Ind.primaryL);
      expect(AppTheme.light().sliderTheme.inactiveTrackColor, Ind.fillL);
      expect(
        AppTheme.light().sliderTheme.overlayColor,
        Ind.primaryL.withValues(alpha: 0.12),
      );
      expect(AppTheme.dark().sliderTheme.thumbColor, Ind.primaryD);
      expect(AppTheme.dark().sliderTheme.activeTrackColor, Ind.primaryD);
      expect(AppTheme.dark().sliderTheme.inactiveTrackColor, Ind.fillD);
      expect(
        AppTheme.dark().sliderTheme.overlayColor,
        Ind.primaryD.withValues(alpha: 0.12),
      );

      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final dialogShape = theme.dialogTheme.shape! as RoundedRectangleBorder;
        expect(dialogShape.borderRadius, BorderRadius.circular(14));
        final snackShape = theme.snackBarTheme.shape! as RoundedRectangleBorder;
        expect(snackShape.borderRadius, BorderRadius.circular(14));
      }
      expect(AppTheme.light().dialogTheme.backgroundColor, Ind.surfaceL);
      expect(AppTheme.dark().dialogTheme.backgroundColor, Ind.surfaceD);
      expect(AppTheme.light().snackBarTheme.backgroundColor, Ind.labelL);
      expect(
        AppTheme.light().snackBarTheme.contentTextStyle!.color,
        Colors.white,
      );
      expect(AppTheme.dark().snackBarTheme.backgroundColor, Ind.labelD);
      expect(
        AppTheme.dark().snackBarTheme.contentTextStyle!.color,
        Ind.groupedD,
      );
    });

    test('search dan dropdown mengikuti fill/surface', () {
      final light = AppTheme.light();
      expect(
        light.searchBarTheme.backgroundColor!.resolve(<WidgetState>{}),
        Ind.fillL,
      );
      expect(light.searchBarTheme.elevation!.resolve(<WidgetState>{}), 0);
      final lightSearchShape = light.searchBarTheme.shape!.resolve(
        <WidgetState>{},
      ) as RoundedRectangleBorder;
      expect(
        lightSearchShape.borderRadius,
        BorderRadius.circular(SsrRadius.input),
      );
      expect(
        light.dropdownMenuTheme.menuStyle!.backgroundColor!.resolve(
          <WidgetState>{},
        ),
        Ind.surfaceL,
      );
      final lightMenuShape = light.dropdownMenuTheme.menuStyle!.shape!.resolve(
        <WidgetState>{},
      ) as RoundedRectangleBorder;
      expect(lightMenuShape.borderRadius, BorderRadius.circular(14));

      final dark = AppTheme.dark();
      expect(
        dark.searchBarTheme.backgroundColor!.resolve(<WidgetState>{}),
        Ind.fillD,
      );
      expect(dark.searchBarTheme.elevation!.resolve(<WidgetState>{}), 0);
      expect(
        dark.dropdownMenuTheme.menuStyle!.backgroundColor!.resolve(
          <WidgetState>{},
        ),
        Ind.surfaceD,
      );
    });
  });

  test('pasangan kunci kedua tema lolos AA (>= 4.5)', () {
    expect(_contrast(Ind.labelL, Ind.surfaceL), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.secondaryL, Ind.groupedL), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.labelD, Ind.surfaceD), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.secondaryD, Ind.groupedD), greaterThanOrEqualTo(4.5));
    expect(_contrast(Ind.primaryD, Ind.groupedD), greaterThanOrEqualTo(4.5));
    expect(
      _contrast(AppColors.destructiveTextD, Ind.surfaceD),
      greaterThanOrEqualTo(4.5),
    );
    final tint = _blend(AppColors.chipWarnBgDark, Ind.surfaceD);
    expect(tint, const Color(0xFF3D2E2B));
    expect(
      _contrast(AppColors.destructiveTextD, tint),
      greaterThanOrEqualTo(4.5),
    );
  });

  // Sapuan palet Task 12: pasangan teks aktual chip/pill identitas
  // harus lolos AA di bg aktualnya (kedua tema, bg chip tetap terang).
  test('pasangan teks identitas Task 12 lolos AA (>= 4.5)', () {
    // Pill waspada budget + banner tanpa-dompet: teks oranye gelap
    // di atas bg pastel oranye.
    expect(
      _contrast(DribTokens.accentOrangeTextDark, DribTokens.accentOrangeBg),
      greaterThanOrEqualTo(4.5),
    );
    // Chip masuk/peran owner: teks primer terang di atas mint terang.
    expect(
      _contrast(Ind.primaryL, const Color(0xFFEBEBEB)),
      greaterThanOrEqualTo(4.5),
    );
    // Pill/chart keluar: destruktif terang di atas merah muda.
    expect(
      _contrast(AppColors.destructiveTextL, const Color(0xFFFBDCDD)),
      greaterThanOrEqualTo(4.5),
    );
    // Chip danger tema terang (tombol hapus detail).
    expect(
      _contrast(AppColors.destructiveTextL, AppColors.chipWarnBg),
      greaterThanOrEqualTo(4.5),
    );
  });

  group('widget fondasi iOS (Task 3)', () {
    testWidgets('label LabeledSectionCard di atas kartu (tema terang)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: LabeledSectionCard(
                label: 'Seksi Uji',
                children: [Text('Isi satu'), Text('Isi dua')],
              ),
            ),
          ),
        ),
      );
      final labelY = tester.getTopLeft(find.text('Seksi Uji')).dy;
      final card = find
          .ancestor(of: find.text('Isi satu'), matching: find.byType(Container))
          .first;
      final cardY = tester.getTopLeft(card).dy;
      expect(labelY, lessThan(cardY));
    });

    testWidgets('NavTile 360x640 scale 1.3 tanpa exception, judul 16', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (ctx) => MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: Scaffold(
                body: NavTile(
                  icon: Icons.settings,
                  title: 'Judul Panjang Sekali',
                  subtitle: 'Subjudul juga panjang untuk diuji',
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final title = tester.widget<Text>(find.text('Judul Panjang Sekali'));
      expect(title.style!.fontSize, 16);
      expect(title.style!.fontWeight, FontWeight.w400);
      final sub = tester.widget<Text>(
        find.text('Subjudul juga panjang untuk diuji'),
      );
      expect(sub.style!.fontSize, 13);
      expect(sub.style!.fontWeight, FontWeight.w400);
    });

    testWidgets('SsrBackButton menampilkan chevron kiri 44 + callback', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SsrBackButton(
              tooltip: 'Kembali',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsOneWidget);
      final backSize = tester.getSize(find.byType(SsrBackButton));
      expect(backSize.width, greaterThanOrEqualTo(44));
      expect(backSize.height, greaterThanOrEqualTo(44));
      await tester.tap(find.byType(SsrBackButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('SsrBackButton default memanggil maybePop', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(body: SsrBackButton()),
                    ),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.byType(SsrBackButton), findsOneWidget);
      await tester.tap(find.byType(SsrBackButton));
      await tester.pumpAndSettle();
      expect(find.text('Buka'), findsOneWidget);
      expect(find.byType(SsrBackButton), findsNothing);
    });

    testWidgets('MemberAvatarRow: slot primer putih, +n adaptif tema', (
      tester,
    ) async {
      Color fgOf(String text) =>
          tester.widget<Text>(find.text(text)).style!.color!;
      Future<void> pump(ThemeData theme) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: MemberAvatarRow(
                names: ['Alpha', 'Beta', 'Gamma', 'Delta', 'Epsilon', 'Zeta'],
              ),
            ),
          ),
        );
        // AnimatedTheme menganimasikan pergantian tema antar-pompa;
        // tanpa settle, fase gelap masih membaca nilai tema terang.
        await tester.pumpAndSettle();
      }
      await pump(AppTheme.light());
      expect(fgOf('AL'), Colors.white);
      expect(fgOf('GA'), DribTokens.navy);
      expect(fgOf('+1'), DribTokens.navy);
      await pump(AppTheme.dark());
      expect(fgOf('AL'), Colors.white);
      expect(fgOf('GA'), DribTokens.navy);
      expect(fgOf('+1'), Ind.labelD);
    });

    testWidgets('dekorasi sectionCardDecoration terang datar tanpa shadow', (
      tester,
    ) async {
      late BoxDecoration deco;
      late BoxDecoration decoBordered;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (ctx) {
              deco = sectionCardDecoration(ctx);
              decoBordered = sectionCardDecoration(
                ctx,
                borderColor: Colors.red,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(deco.boxShadow, isNull);
      expect(deco.color, Ind.surfaceL);
      expect(deco.borderRadius, BorderRadius.circular(SsrRadius.card));
      expect(deco.border, isNull);
      expect(decoBordered.border, isNotNull);
    });

    testWidgets('SsrLargeTitleBar judul 32 + trailing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SsrLargeTitleBar(
              title: 'Beranda',
              trailing: IconButton(
                tooltip: 'Aksi',
                icon: const Icon(Icons.more_horiz),
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final title = tester.widget<Text>(find.text('Beranda'));
      expect(title.style!.fontSize, 32);
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(title.style!.letterSpacing, -0.4);
      expect(find.byTooltip('Aksi'), findsOneWidget);
    });
  });

  group('SsrSegmented thumb melayang (glass premium Task 2)', () {
    Future<void> pumpSeg(
      WidgetTester tester, {
      String? selected = 'a',
      bool enabled = true,
      ValueChanged<String>? onChanged,
      ThemeData? theme,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme ?? AppTheme.light(),
          home: Scaffold(
            body: SsrSegmented<String>(
              segments: const [
                ('a', 'Satu'),
                ('b', 'Dua'),
                ('c', 'Tiga'),
              ],
              selected: selected,
              enabled: enabled,
              onChanged: onChanged ?? (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('(a) tap segmen kedua menembakkan nilai segmen itu satu kali', (
      tester,
    ) async {
      final got = <String>[];
      await pumpSeg(tester, onChanged: got.add);
      await tester.tap(find.text('Dua'));
      await tester.pump();
      expect(got, ['b']);
    });

    testWidgets('(b) tap segmen yang sudah terpilih tidak menembakkan callback', (
      tester,
    ) async {
      final got = <String>[];
      await pumpSeg(tester, onChanged: got.add);
      await tester.tap(find.text('Satu'));
      await tester.pump();
      expect(got, isEmpty);
    });

    testWidgets('(c) selected null tidak menggambar thumb', (tester) async {
      await pumpSeg(tester, selected: null);
      // P1-4: thumb satu AnimatedPositioned meluncur; selected null =
      // thumb tidak digambar sama sekali.
      expect(
        find.descendant(
          of: find.byType(SsrSegmented<String>),
          matching: find.byType(AnimatedPositioned),
        ),
        findsNothing,
      );
    });

    testWidgets('(d) enabled false tap tidak menembakkan callback', (
      tester,
    ) async {
      final got = <String>[];
      await pumpSeg(tester, enabled: false, onChanged: got.add);
      await tester.tap(find.text('Dua'));
      await tester.pump();
      expect(got, isEmpty);
    });

    testWidgets(
      '(d2) enabled false: label segmen terpilih tetap labelL (terang)',
      (tester) async {
        await pumpSeg(tester, enabled: false);
        // P1-4: warna label hidup di AnimatedDefaultTextStyle.
        // AnimatedDefaultTextStyle terdekat di atas tiap label
        // (Material/InkWell juga menyisipkan miliknya).
        AnimatedDefaultTextStyle styleOf(String label) => tester
            .widgetList<AnimatedDefaultTextStyle>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(AnimatedDefaultTextStyle),
              ),
            )
            .first;
        final selected = styleOf('Satu');
        expect(
          selected.style.color,
          Ind.labelL,
          reason:
              'segmen terpilih selalu selectedFg walau disabled '
              '(ruling final review: AA menang atas redaksi spec §7.2; '
              'affordance disabled = tap senyap via tappable)',
        );
        final other = styleOf('Dua');
        expect(other.style.color, Ind.secondaryL);
      },
    );

    testWidgets(
      '(d3) enabled false gelap: label terpilih labelD, thumb/fill gelap',
      (tester) async {
        await pumpSeg(tester, enabled: false, theme: AppTheme.dark());
        await tester.pumpAndSettle();
        // AnimatedDefaultTextStyle terdekat di atas tiap label
        // (Material/InkWell juga menyisipkan miliknya).
        AnimatedDefaultTextStyle styleOf(String label) => tester
            .widgetList<AnimatedDefaultTextStyle>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(AnimatedDefaultTextStyle),
              ),
            )
            .first;
        final selected = styleOf('Satu');
        expect(
          selected.style.color,
          Ind.labelD,
          reason:
              'labelD di thumbD = 8.18:1; secondaryD lama = 3.18:1 (gagal AA)',
        );
        final other = styleOf('Dua');
        expect(other.style.color, Ind.secondaryD);
        final thumbs = tester
            .widgetList<AnimatedContainer>(
              find.descendant(
                of: find.byType(SsrSegmented<String>),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .map((w) => (w.decoration as BoxDecoration?)?.color)
            .toList();
        expect(thumbs, contains(Ind.segmentThumbDark));
        expect(thumbs, isNot(contains(Ind.surfaceL)));
        final decorated = tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(SsrSegmented<String>),
            matching: find.byType(DecoratedBox),
          ),
        );
        final outerColors = decorated
            .map((w) => (w.decoration as BoxDecoration).color)
            .toList();
        expect(outerColors, contains(Ind.fillD));
        expect(outerColors, isNot(contains(Ind.fillL)));
      },
    );

    testWidgets('(e) tinggi hasil pump TxTypeSelector >= 44', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: TxTypeSelector(value: 'in', onChanged: (_) {}),
          ),
        ),
      );
      await tester.pump();
      final size = tester.getSize(find.byType(TxTypeSelector));
      expect(size.height, greaterThanOrEqualTo(44));
    });

    testWidgets("(f) TxTypeSelector tap label Keluar menembakkan 'out'", (
      tester,
    ) async {
      String? got;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: TxTypeSelector(
              value: 'in',
              onChanged: (v) => got = v,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(tr('tx_out')));
      await tester.pump();
      expect(got, 'out');
    });
  });

  // Ruling pre-review Task 4 (§8.3.5 mengikat): CategoryChips tetap
  // meneruskan tone accent/neutral (test tone existing di
  // category_chips_test.dart tetap valid), tetapi warna final datang
  // dari override token — terpilih primer solid + onPrimary tema,
  // tak terpilih fill + label. Assertion di sini mengikat field
  // override pada widget StatusChip hasil pompa.
  group('CategoryChips override warna (ruling Task 4)', () {
    Future<void> pumpChips(WidgetTester tester, ThemeData theme) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: CategoryChips(
              controller: TextEditingController(text: 'Makanan'),
              selected: 'Makanan',
            ),
          ),
        ),
      );
    }

    StatusChip chipNamed(WidgetTester tester, String label) =>
        tester.widget<StatusChip>(find.widgetWithText(StatusChip, label));

    testWidgets('terang: terpilih primaryL/onPrimary, lain fillL/labelL', (
      tester,
    ) async {
      await pumpChips(tester, AppTheme.light());
      final selected = chipNamed(tester, 'Makanan');
      expect(selected.tone, StatusTone.accent);
      expect(selected.backgroundColor, Ind.primaryL);
      expect(selected.foregroundColor, AppTheme.light().colorScheme.onPrimary);
      final other = chipNamed(tester, 'Belanja');
      expect(other.tone, StatusTone.neutral);
      expect(other.backgroundColor, Ind.fillL);
      expect(other.foregroundColor, Ind.labelL);
    });

    testWidgets('gelap: terpilih primaryD/onPrimaryD, lain fillD/labelD', (
      tester,
    ) async {
      await pumpChips(tester, AppTheme.dark());
      final selected = chipNamed(tester, 'Makanan');
      expect(selected.tone, StatusTone.accent);
      expect(selected.backgroundColor, Ind.primaryD);
      expect(selected.foregroundColor, Ind.onPrimaryD);
      final other = chipNamed(tester, 'Belanja');
      expect(other.tone, StatusTone.neutral);
      expect(other.backgroundColor, Ind.fillD);
      expect(other.foregroundColor, Ind.labelD);
    });
  });

  // Fondasi mesh/kaca premium (Task 1 glass): token persis Interfaces,
  // latar AppBar translusen, dan kontras terburuk dari komposit token
  // (blob di atas base grouped, lalu isian kaca/bar di atasnya) memakai
  // helper _blend/_contrast file ini.
  group('mesh dan kaca fondasi', () {
    test('token mesh dan kaca persis Interfaces', () {
      expect(Ind.meshMintL, const Color(0x4DC4C4C4));
      expect(Ind.meshPeachL, const Color(0x42CFCFCF));
      expect(Ind.meshSkyL, const Color(0x38C3C3C3));
      expect(Ind.meshEmeraldD, const Color(0x66383838));
      expect(Ind.meshTealD, const Color(0x732C2C2C));
      expect(Ind.meshGoldD, const Color(0x1FA0A0A0));
      expect(Ind.glassFillL, const Color(0x9EFFFFFF));
      expect(Ind.glassFillSoftL, const Color(0x73FFFFFF));
      expect(Ind.glassFillD, const Color(0x14FFFFFF));
      expect(Ind.glassFillSoftD, const Color(0x0AFFFFFF));
      expect(Ind.glassBorderL, const Color(0xA6FFFFFF));
      expect(Ind.glassBorderD, const Color(0x29FFFFFF));
      expect(Ind.glassBarL, const Color(0x8CFFFFFF));
      expect(Ind.glassBarD, const Color(0x73000000));
      expect(Ind.segmentThumbDark, const Color(0xFF484848));
    });

    test('latar AppBar memakai glassBar per tema', () {
      expect(AppTheme.light().appBarTheme.backgroundColor, Ind.glassBarL);
      expect(AppTheme.dark().appBarTheme.backgroundColor, Ind.glassBarD);
    });

    test('kontras terburuk di atas mesh dan kaca lolos AA (>= 4.5)', () {
      // Semua blob di atas base grouped masing-masing tema: label dan
      // sekunder sama-sama lolos di komposit mesh murni.
      for (final blob in [Ind.meshMintL, Ind.meshPeachL, Ind.meshSkyL]) {
        final bg = _blend(blob, Ind.groupedL);
        expect(_contrast(Ind.labelL, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(Ind.secondaryL, bg), greaterThanOrEqualTo(4.5));
      }
      for (final blob in [Ind.meshEmeraldD, Ind.meshTealD, Ind.meshGoldD]) {
        final bg = _blend(blob, Ind.groupedD);
        expect(_contrast(Ind.labelD, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(Ind.secondaryD, bg), greaterThanOrEqualTo(4.5));
      }

      // Blob terburuk per tema (mint terang, emerald gelap) di bawah
      // kedua ujung gradasi isian kaca.
      final mint = _blend(Ind.meshMintL, Ind.groupedL);
      final mintFill = _blend(Ind.glassFillL, mint);
      final mintSoft = _blend(Ind.glassFillSoftL, mint);
      expect(_contrast(Ind.labelL, mintFill), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.secondaryL, mintFill), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.labelL, mintSoft), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.secondaryL, mintSoft), greaterThanOrEqualTo(4.5));

      final emerald = _blend(Ind.meshEmeraldD, Ind.groupedD);
      final emeraldFill = _blend(Ind.glassFillD, emerald);
      final emeraldSoft = _blend(Ind.glassFillSoftD, emerald);
      expect(_contrast(Ind.labelD, emeraldFill), greaterThanOrEqualTo(4.5));
      // Terukur (ruling controller, replika _blend/_contrast file ini):
      // secondaryD di atas ujung penuh glassFillD di atas emerald
      // alpha 0.40 = 4.86 >= 4.5 (sebelumnya alpha 0.50 = 4.46 < 4.5).
      expect(_contrast(Ind.secondaryD, emeraldFill), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.labelD, emeraldSoft), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.secondaryD, emeraldSoft), greaterThanOrEqualTo(4.5));

      // AppBar dan pill: glassBar di atas komposit blob terburuk.
      final mintBar = _blend(Ind.glassBarL, mint);
      final emeraldBar = _blend(Ind.glassBarD, emerald);
      expect(_contrast(Ind.labelL, mintBar), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.secondaryL, mintBar), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.labelD, emeraldBar), greaterThanOrEqualTo(4.5));
      expect(_contrast(Ind.secondaryD, emeraldBar), greaterThanOrEqualTo(4.5));
    });
  });

  // Regresi fix 2026-12-15: layar tab ganda (tab + push) tidak boleh
  // transparan saat di luar shell, dan sheet SSR membaca dompet
  // default pengaturan lewat resolver bersama.
  group('regresi scaffold layar ganda dan dompet default', () {
    testWidgets('BudgetsScreen di luar shell memakai scaffold solid grouped', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const BudgetsScreen()),
      );
      await tester.pump();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, Ind.groupedL);
    });

    testWidgets('BudgetsScreen embedded di shell tetap transparan', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const BudgetsScreen(embeddedInShell: true),
        ),
      );
      await tester.pump();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, Colors.transparent);
    });

    test('resolveDefaultWalletId: default menang, selain itu null', () {
      final wallets = [
        Wallet(id: '1', orgId: 'o', name: 'Blue Bca', type: 'bank'),
        Wallet(id: '2', orgId: 'o', name: 'DANA', type: 'ewallet'),
      ];
      expect(resolveDefaultWalletId(wallets, '2'), '2');
      expect(resolveDefaultWalletId(wallets, ''), isNull);
      expect(resolveDefaultWalletId(wallets, 'id-stale'), isNull);
      expect(resolveDefaultWalletId(const [], '2'), isNull);
    });
  });

  group('dispatcher ikon SsrIcon', () {
    testWidgets('(a) AppIcons.add digambar sebagai SVG, bukan Icon font', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: SsrIcon(AppIcons.add, size: 24)),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Codepoint add terpetakan Coolicons: hasil benar = SVG, bukan tofu.
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(
        tester.getSize(find.byType(SvgPicture).first).width,
        closeTo(24, 0.5),
      );
      // Tidak ada Icon font PhosphorDuotone yang digambar langsung.
      final fontIcons = tester
          .widgetList<Icon>(find.byType(Icon))
          .where((w) => (w.icon?.fontFamily ?? '') == kPhosphorDuotoneFamily);
      expect(fontIcons, isEmpty);
    });

    testWidgets('(b) ikon Material diteruskan sebagai satu Icon apa adanya', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: SsrIcon(Icons.smart_toy_outlined, size: 24)),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(SvgPicture), findsNothing);
      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      expect(icons, hasLength(1));
      expect(icons.single.icon, Icons.smart_toy_outlined);
    });

    testWidgets('(c) size dan color diteruskan ke render', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SsrIcon(
                Icons.smart_toy_outlined,
                size: 28,
                color: Colors.red,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final size = tester.getSize(find.byType(SsrIcon).first);
      expect(size.width, closeTo(28, 0.5));
      expect(size.height, closeTo(28, 0.5));
      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        Colors.red,
      );
    });
  });

  group('pemetaan ikon premium', () {
    test('codepoint konstanta baru persis 0xe1f2/0xe1f3/0xe1f4', () {
      expect(AppIcons.chat.codePoint, 0xe1f2);
      expect(AppIcons.docOcr.codePoint, 0xe1f3);
      expect(AppIcons.camera.codePoint, 0xe1f4);
    });

    test('premiumPathForCodePoint mengembalikan path premium persis', () {
      const base = 'assets/icons/premium';
      final expected = <int, String>{
        AppIcons.home.codePoint: '$base/home.svg',
        AppIcons.transactions.codePoint: '$base/transactions.svg',
        AppIcons.budget.codePoint: '$base/budget.svg',
        AppIcons.reports.codePoint: '$base/reports.svg',
        AppIcons.add.codePoint: '$base/add.svg',
        AppIcons.scan.codePoint: '$base/scan.svg',
        AppIcons.voice.codePoint: '$base/voice.svg',
        AppIcons.chat.codePoint: '$base/chat.svg',
        AppIcons.settings.codePoint: '$base/settings.svg',
        AppIcons.eye.codePoint: '$base/eye.svg',
        AppIcons.eyeOff.codePoint: '$base/eye_off.svg',
        AppIcons.search.codePoint: '$base/search.svg',
        AppIcons.close.codePoint: '$base/close.svg',
        AppIcons.check.codePoint: '$base/check.svg',
        AppIcons.trash.codePoint: '$base/trash.svg',
        AppIcons.lock.codePoint: '$base/lock.svg',
        AppIcons.calendar.codePoint: '$base/calendar.svg',
        AppIcons.wallet.codePoint: '$base/wallet.svg',
        AppIcons.monthPrev.codePoint: '$base/chevron_left.svg',
        AppIcons.chevron.codePoint: '$base/chevron_right.svg',
        AppIcons.arrowDown.codePoint: '$base/arrow_down.svg',
        AppIcons.arrowUp.codePoint: '$base/arrow_up.svg',
        AppIcons.docOcr.codePoint: '$base/doc_ocr.svg',
        AppIcons.backspace.codePoint: '$base/backspace.svg',
        AppIcons.camera.codePoint: '$base/camera.svg',
      };
      expect(expected, hasLength(25));
      expected.forEach((cp, path) {
        expect(
          CoolSvg.premiumPathForCodePoint(cp),
          path,
          reason: 'codepoint 0x${cp.toRadixString(16)}',
        );
        expect(path, startsWith('assets/icons/premium/'));
      });
      // Codepoint tanpa garapan premium tetap null (jalur Coolicons lama).
      expect(CoolSvg.premiumPathForCodePoint(AppIcons.food.codePoint), isNull);
      expect(CoolSvg.premiumPathForCodePoint(0xe000), isNull);
    });

    testWidgets(
      'SsrIcon(AppIcons.chat) menggambar SvgPicture aset premium',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: SsrIcon(AppIcons.chat, size: 24)),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(Icon), findsNothing);
        final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
        expect(svg.bytesLoader, isA<SvgAssetLoader>());
        expect(
          (svg.bytesLoader as SvgAssetLoader).assetName,
          'assets/icons/premium/chat.svg',
        );
      },
    );
  });

  group('pilihan font (Task 4 premium-input-voice)', () {
    setUp(() {
      addTearDown(() {
        appFontFamily.value = 'pjs';
      });
    });

    test(
      'setter hanya menerima himpunan sah dan menyimpan ke prefs',
      () async {
        SharedPreferences.setMockInitialValues({});
        await setAppFontFamily('fraunces');
        expect(appFontFamily.value, 'fraunces');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('app_font_family'), 'fraunces');

        await setAppFontFamily('bogus');
        expect(appFontFamily.value, 'pjs');
        expect(prefs.getString('app_font_family'), 'pjs');

        await setAppFontFamily('system');
        expect(appFontFamily.value, 'system');
        expect(prefs.getString('app_font_family'), 'system');
      },
    );

    test('AppTheme mengikuti notifier: fraunces/pjs/system-null', () {
      appFontFamily.value = 'fraunces';
      expect(AppTheme.light().textTheme.bodyMedium?.fontFamily, 'Fraunces');
      expect(AppTheme.dark().textTheme.bodyMedium?.fontFamily, 'Fraunces');

      appFontFamily.value = 'pjs';
      expect(
        AppTheme.light().textTheme.bodyMedium?.fontFamily,
        'PlusJakartaSans',
      );

      appFontFamily.value = 'system';
      // system = resolusi null di tema; slot textTheme terisi
      // keluarga default tipografi Material ('Roboto').
      expect(AppTheme.light().textTheme.bodyMedium?.fontFamily, 'Roboto');
      expect(AppTheme.dark().textTheme.bodyMedium?.fontFamily, 'Roboto');
    });
  });

  // Task 5 premium-input-voice: caption live sheet suara. Pompa sheet
  // penuh tidak realistis (widget privat, VoiceNative + izin platform
  // hardcoded tanpa seam, pulsasi tak berhenti) -> logika pemisah
  // interim/final + grace stop diuji sebagai fungsi murni yang sama
  // yang dipakai sheet dan jalur mic SsrEntrySheet.
  group('suara: caption interim/final dan grace stop', () {
    test('partial menahan interim, final menimpa jadi teks final', () {
      final c = VoiceCaptionState();
      c.apply('makan siang', false);
      expect(c.interim, 'makan siang');
      expect(c.finalText, isEmpty);
      expect(c.hasFinal, isFalse);
      expect(c.displayText, 'makan siang');
      c.apply('makan siang 25 ribu', false);
      expect(c.displayText, 'makan siang 25 ribu');
      c.apply('Makan siang 25 ribu pakai GoPay', true);
      expect(c.finalText, 'Makan siang 25 ribu pakai GoPay');
      expect(c.hasFinal, isTrue);
      expect(c.displayText, 'Makan siang 25 ribu pakai GoPay');
      expect(c.latestText, 'Makan siang 25 ribu pakai GoPay');
    });

    test('partial baru sesudah final memulai interim baru', () {
      final c = VoiceCaptionState();
      c.apply('gaji 5 juta', true);
      c.apply('bonus', false);
      expect(c.finalText, isEmpty);
      expect(c.hasFinal, isFalse);
      expect(c.displayText, 'bonus');
    });

    test('partial kosong sesudah final tak menghapus final', () {
      final c = VoiceCaptionState();
      c.apply('makan 25 ribu', true);
      c.apply('', false);
      expect(c.finalText, 'makan 25 ribu');
      expect(c.hasFinal, isTrue);
      expect(c.displayText, 'makan 25 ribu');
    });

    test('grace: final yang tiba saat menunggu dipakai', () async {
      final c = VoiceCaptionState();
      c.apply('makan 25', false);
      final text = await waitForVoiceFinal(
        stop: () async {
          unawaited(
            Future.delayed(const Duration(milliseconds: 5), () {
              c.apply('makan 25 ribu', true);
            }),
          );
        },
        caption: c,
        grace: const Duration(milliseconds: 120),
      );
      expect(text, 'makan 25 ribu');
      expect(c.hasFinal, isTrue);
    });

    test('grace: tanpa final, teks interim terakhir dipakai', () async {
      final c = VoiceCaptionState();
      c.apply('makan 25', false);
      final text = await waitForVoiceFinal(
        stop: () async {},
        caption: c,
        grace: const Duration(milliseconds: 30),
      );
      expect(text, 'makan 25');
    });

    test('grace: final sudah ada -> tanpa tunggu penuh', () async {
      final c = VoiceCaptionState();
      c.apply('gaji 5 juta', true);
      final sw = Stopwatch()..start();
      final text = await waitForVoiceFinal(
        stop: () async {},
        caption: c,
        grace: const Duration(milliseconds: 400),
      );
      sw.stop();
      expect(text, 'gaji 5 juta');
      expect(sw.elapsedMilliseconds, lessThan(400));
    });

    test('grace window di rentang brief 800-1500ms', () {
      expect(voiceStopGrace.inMilliseconds, inInclusiveRange(800, 1500));
    });
  });
}
