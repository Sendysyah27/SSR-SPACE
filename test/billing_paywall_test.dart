import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/screens/lainnya/billing_screen.dart';
import 'package:ssr_space/services/pro_pricing.dart';
import 'package:ssr_space/utils/strings.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  testWidgets('kartu paket skema A: harga, per-bulan, badge hemat', (
    tester,
  ) async {
    final plans = fallbackQrisPlans();
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            for (final p in plans)
              QrisPlanCard(plan: p, plans: plans, onPay: () {}),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('30.000'), findsWidgets);
    expect(find.textContaining('49.900'), findsWidgets);
    expect(find.textContaining('99.000'), findsWidgets);
    // Per-bulan jujur + hemat 17% + permanen sekali bayar.
    expect(find.textContaining('5.000'), findsWidgets);
    expect(find.textContaining('4.158'), findsWidgets);
    expect(find.textContaining('17%'), findsOneWidget);
    expect(find.text(tr('bl_once')), findsOneWidget);
    // Harga lama tidak tampil di permukaan mana pun.
    expect(find.textContaining('120.000'), findsNothing);
    expect(find.textContaining('133.000'), findsNothing);
  });

  testWidgets('kartu trial: CTA mulai dan sisa hari aktif', (tester) async {
    var started = false;
    await tester.pumpWidget(
      _host(
        TrialProCard(
          active: false,
          daysLeft: 14,
          expiresLabel: '',
          busy: false,
          onStart: () => started = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('bl_trial_title')), findsOneWidget);
    await tester.tap(find.text(tr('bl_trial_cta')));
    expect(started, isTrue);

    await tester.pumpWidget(
      _host(
        const TrialProCard(
          active: true,
          daysLeft: 9,
          expiresLabel: '27 Des 2026',
          busy: false,
          onStart: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('9'), findsWidgets);
    expect(find.text(tr('bl_trial_cta')), findsNothing);
  });

  testWidgets(
    'paywall tanpa server: alasan gate tampil + harga fallback tampil',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(
          home: BillingScreen(reason: 'Paket Gratis maks 7 dompet.'),
        ),
      );
      // Beri waktu _load/_loadQris gagal -> fallback, animasi selesai.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Paket Gratis maks 7 dompet.'), findsOneWidget);
      expect(find.textContaining('49.900'), findsWidgets);
      expect(find.textContaining('99.000'), findsWidgets);
      expect(find.text(tr('bl_price_fallback_note')), findsOneWidget);
      expect(find.textContaining('120.000'), findsNothing);
      expect(find.textContaining('133.000'), findsNothing);
    },
  );
}
