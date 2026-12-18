import "dart:io";

import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:ssr_space/theme/app_theme.dart";
import "package:ssr_space/theme/dribbble_tokens.dart";
import "package:ssr_space/widgets/nfc_scan_hero.dart";

bool _isGray(Color c) => c.r == c.g && c.g == c.b;

void main() {
  test("token pusat + scheme kedua tema grayscale murni (+347)", () {
    final tokens = <Color>[
      Ind.primaryL,
      Ind.primaryD,
      Ind.meshMintL,
      Ind.meshPeachL,
      Ind.meshSkyL,
      Ind.meshEmeraldD,
      Ind.meshTealD,
      Ind.meshGoldD,
      Ind.green,
      Ind.orange,
      AppColors.emerald,
      AppColors.emeraldDeep,
      AppColors.gold,
      AppColors.goldSoft,
      AppColors.chipAutoBg,
      AppColors.chipSurplusText,
      DribTokens.primary,
      DribTokens.primaryStrong,
      DribTokens.success,
      DribTokens.accentOrange,
      DribTokens.accentOrangeText,
      DribTokens.purple,
      DribTokens.pink,
    ];
    for (final c in tokens) {
      expect(_isGray(c), isTrue, reason: "$c bukan abu murni");
    }
    expect(Ind.primaryL, const Color(0xFF111111));
    expect(Ind.primaryD, const Color(0xFFFFFFFF));
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final s = theme.colorScheme;
      final slots = <Color>[
        s.primary,
        s.onPrimary,
        s.primaryContainer,
        s.onPrimaryContainer,
        s.secondary,
        s.onSecondary,
        s.secondaryContainer,
        s.onSecondaryContainer,
        s.tertiary,
        s.onTertiary,
        s.tertiaryContainer,
        s.onTertiaryContainer,
        s.surface,
        s.onSurface,
        s.onSurfaceVariant,
        s.outline,
        s.outlineVariant,
        s.inverseSurface,
        s.onInverseSurface,
        s.inversePrimary,
      ];
      for (final c in slots) {
        expect(_isGray(c), isTrue, reason: "slot scheme $c bukan abu");
      }
      // FAB + chip ikut primer hitam-putih, bukan container M3 ungu.
      expect(theme.floatingActionButtonTheme.backgroundColor, s.primary);
      expect(theme.floatingActionButtonTheme.foregroundColor, s.onPrimary);
      expect(theme.chipTheme.selectedColor, s.primary);
    }
  });

  test("pindai sumber lib: nol hijau/emas, sisa non-abu hanya merah", () {
    final hex = RegExp(r"0x([0-9A-Fa-f]{8})\b");
    final bad = <String>[];
    for (final e in Directory("lib").listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith(".dart")) continue;
      // Data identitas brand: dirender grayscale (BrandIcon/badge).
      if (e.path.endsWith("wallet_brand.dart")) continue;
      final src = e.readAsStringSync();
      for (final banned in [
        "Colors.green",
        "Colors.teal",
        "Colors.amber",
        "Colors.lime",
        "ExcelColor.teal",
        "0xFF0E4B44",
        "0xFF5FCBB0",
        "0xFFC9A227",
      ]) {
        if (src.contains(banned)) bad.add("${e.path}: $banned");
      }
      for (final m in hex.allMatches(src)) {
        final v = int.parse(m.group(1)!, radix: 16);
        final r = (v >> 16) & 0xFF;
        final g = (v >> 8) & 0xFF;
        final b = v & 0xFF;
        if (r == g && g == b) continue;
        // Satu-satunya pengecualian: merah/rust semantik
        // (expense + destruktif), r dominan jelas.
        final red = r > g + 12 && r > b + 12 && g >= b - 24;
        if (!red) bad.add("${e.path}: 0x${m.group(1)}");
      }
    }
    expect(bad, isEmpty, reason: bad.join("\n"));
  });

  test("ilustrasi clay baru terpasang + palet PNG grayscale", () {
    final debts = File("lib/screens/lainnya/debts_screen.dart")
        .readAsStringSync();
    final subs = File("lib/screens/lainnya/subscriptions_screen.dart")
        .readAsStringSync();
    expect(debts, contains("clay_debts_wallet.png"));
    expect(subs, contains("clay_subscriptions_calendar.png"));
    expect(debts, isNot(contains("gen_utang.png")));
    expect(subs, isNot(contains("gen_langganan.png")));
    for (final name in [
      "clay_debts_wallet.png",
      "clay_subscriptions_calendar.png",
      "emoney_card_flat_light.png",
      "emoney_card_flat_dark.png",
      "nfc_tap_bg_light.png",
      "nfc_tap_bg_dark.png",
      "gen_budget.png",
      "gen_dompet.png",
      "gen_laporan.png",
      "gen_patungan.png",
      "gen_tagihan.png",
      "gen_target.png",
      "gen_transaksi.png",
      "gen_workspace.png",
    ]) {
      final bytes = File("assets/illustrations/$name").readAsBytesSync();
      expect(bytes.length, greaterThan(1000), reason: name);
      // Chunk PLTE (PNG terkuantisasi): semua entri r==g==b.
      var i = 8;
      var sawPlte = false;
      while (i + 8 <= bytes.length) {
        final len =
            (bytes[i] << 24) |
            (bytes[i + 1] << 16) |
            (bytes[i + 2] << 8) |
            bytes[i + 3];
        final type = String.fromCharCodes(bytes.sublist(i + 4, i + 8));
        if (type == "PLTE") {
          sawPlte = true;
          for (var j = i + 8; j + 2 < i + 8 + len; j += 3) {
            expect(bytes[j], bytes[j + 1], reason: "$name PLTE");
            expect(bytes[j + 1], bytes[j + 2], reason: "$name PLTE");
          }
        }
        i += 12 + len;
      }
      expect(sawPlte, isTrue, reason: "$name tanpa PLTE");
    }
  });

  Future<NfcScanHeroState> pumpHero(
    WidgetTester tester,
    NfcScanState state, {
    bool dark = false,
    bool reduced = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Scaffold(body: NfcScanHero(state: state)),
        ),
      ),
    );
    await tester.pump();
    return tester.state<NfcScanHeroState>(find.byType(NfcScanHero));
  }

  testWidgets("NFC hero waiting: ring + garis scan + controller jalan", (
    tester,
  ) async {
    final st = await pumpHero(tester, NfcScanState.waiting);
    expect(find.byKey(const ValueKey("nfc-scan-ring-0")), findsOneWidget);
    expect(find.byKey(const ValueKey("nfc-scan-line")), findsOneWidget);
    expect(st.animating, isTrue);
    await tester.pump(const Duration(milliseconds: 300));
    expect(st.controller.value, greaterThan(0));
  });

  testWidgets("NFC hero sukses/gagal: berhenti + lencana", (tester) async {
    var st = await pumpHero(tester, NfcScanState.success, dark: true);
    expect(find.byKey(const ValueKey("nfc-scan-badge")), findsOneWidget);
    expect(find.byKey(const ValueKey("nfc-scan-ring-solid")), findsOneWidget);
    expect(st.animating, isFalse);
    st = await pumpHero(tester, NfcScanState.failed);
    expect(find.byKey(const ValueKey("nfc-scan-badge")), findsOneWidget);
    expect(st.animating, isFalse);
  });

  testWidgets("NFC hero reduce-motion: diam walau waiting", (tester) async {
    final st = await pumpHero(tester, NfcScanState.waiting, reduced: true);
    expect(st.animating, isFalse);
    expect(find.byKey(const ValueKey("nfc-scan-line")), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    expect(st.controller.value, 0);
  });
}
