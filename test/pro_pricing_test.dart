import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/plan_limits.dart';
import 'package:ssr_space/services/pro_pricing.dart';

void main() {
  group('harga skema A (fallback paywall)', () {
    test('fallback persis 30.000 / 49.900 / 99.000', () {
      final plans = fallbackQrisPlans();
      expect(plans.length, 3);
      expect(plans[0]['plan_code'], '6bulan');
      expect(plans[0]['price_idr'], 30000);
      expect(plans[0]['duration_days'], 180);
      expect(plans[1]['plan_code'], '1tahun');
      expect(plans[1]['price_idr'], 49900);
      expect(plans[1]['duration_days'], 365);
      expect(plans[2]['plan_code'], 'permanen');
      expect(plans[2]['price_idr'], 99000);
      expect(plans[2]['duration_days'], isNull);
      expect(plans.every((p) => p['fallback'] == true), isTrue);
    });

    test('per bulan jujur: 5.000 dan 4.158, permanen sekali bayar', () {
      expect(planPerMonthIdr(priceIdr: 30000, durationDays: 180), 5000);
      expect(planPerMonthIdr(priceIdr: 49900, durationDays: 365), 4158);
      expect(planPerMonthIdr(priceIdr: 99000, durationDays: null), isNull);
      expect(planMonths(180), 6);
      expect(planMonths(365), 12);
      expect(planMonths(null), isNull);
    });

    test('hemat 1 tahun ~17% vs 6 bulan, basis tak hemat', () {
      final plans = fallbackQrisPlans();
      expect(planSavingsPercent(plans[1], plans), 17);
      expect(planSavingsPercent(plans[0], plans), 0);
      expect(planSavingsPercent(plans[2], plans), 0);
    });
  });

  group('trial 14 hari', () {
    test('sisa hari dibulatkan ke atas, habis = 0', () {
      final now = DateTime(2026, 12, 18, 1, 23);
      expect(
        trialDaysLeft(
          now.add(const Duration(days: 14)).toIso8601String(),
          now: now,
        ),
        14,
      );
      expect(
        trialDaysLeft(
          now.add(const Duration(days: 3, hours: 2)).toIso8601String(),
          now: now,
        ),
        4,
      );
      expect(
        trialDaysLeft(
          now.subtract(const Duration(hours: 1)).toIso8601String(),
          now: now,
        ),
        0,
      );
      expect(trialDaysLeft(null, now: now), 0);
      expect(trialDaysLeft('', now: now), 0);
      expect(ProPricing.trialDays, 14);
    });

    test('selama trial semua gate Pro terbuka, sesudahnya Gratis lagi', () {
      // Server memberi plan 'pro' selama trial (org_plan entitlement)
      // dan 'free' sesudah habis; gate klien mengikuti plan itu.
      for (final plan in ['pro']) {
        expect(canCreateWorkspace(plan: plan, joined: 99), isTrue);
        expect(canInvite(plan: plan, members: 99), isTrue);
        expect(canAutoTrack(plan: plan, used: 9999), isTrue);
        expect(canExportPdf(plan: plan), isTrue);
        expect(canAddWallet(plan: plan, used: 99), isTrue);
        expect(canAddBudget(plan: plan, used: 99), isTrue);
        expect(canUseAi(plan: plan, used: 999), isTrue);
        expect(canUseAi(plan: plan, used: 1000), isFalse);
        expect(canAddGoal(plan: plan, used: 99), isTrue);
        expect(canAddDebt(plan: plan, used: 99), isTrue);
        expect(canAddBill(plan: plan, used: 99), isTrue);
      }
      expect(canCreateWorkspace(plan: 'free', joined: 2), isFalse);
      expect(canExportPdf(plan: 'free'), isFalse);
      expect(canAddWallet(plan: 'free', used: 7), isFalse);
    });

    test('expiry permanen: kosong dan 9999, bukan tanggal biasa', () {
      expect(isPermanentExpiry(null), isTrue);
      expect(isPermanentExpiry(''), isTrue);
      expect(isPermanentExpiry('9999-12-31T00:00:00Z'), isTrue);
      expect(isPermanentExpiry('2027-12-18T00:00:00Z'), isFalse);
    });
  });
}
