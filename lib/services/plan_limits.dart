import 'package:flutter/material.dart';
import 'package:ssr_space/screens/lainnya/billing_screen.dart';
import 'package:ssr_space/services/billing_service.dart';
import 'package:ssr_space/services/month.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/strings.dart';

/// Kuota paket: Gratis dibatasi; Pro longgar. Khusus AI dua-duanya
/// berbatas (Gratis 30, Pro 1.000 panggilan/bulan, +365).
class PlanLimits {
  PlanLimits._();

  /// Maks workspace yang diikuti per user (Gratis).
  static const freeWorkspaces = 2;

  /// Maks anggota per workspace (Gratis).
  static const freeMembers = 3;

  /// Maks auto-track per workspace per bulan (Gratis).
  static const freeAutoPerMonth = 150;

  /// Maks dompet per workspace (Gratis).
  static const freeWallets = 7;

  /// Maks bucket budget per bulan per workspace (Gratis).
  static const freeBudgetsPerMonth = 7;

  /// Maks panggilan AI per user per workspace per bulan (Gratis).
  static const freeAiPerMonth = 30;

  /// Maks panggilan AI per user per workspace per bulan (Pro).
  static const proAiPerMonth = 1000;

  /// Maks target nabung (Goals) per workspace (Gratis, prefs lokal).
  static const freeGoals = 3;

  /// Maks catatan utang-piutang per workspace (Gratis, prefs lokal).
  static const freeDebts = 5;

  /// Maks tagihan berulang per workspace (Gratis, prefs lokal).
  static const freeBills = 5;
}

bool isPro(String plan) => plan == 'pro';

bool canCreateWorkspace({required String plan, required int joined}) =>
    isPro(plan) || joined < PlanLimits.freeWorkspaces;

bool canInvite({required String plan, required int members}) =>
    isPro(plan) || members < PlanLimits.freeMembers;

bool canAutoTrack({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeAutoPerMonth;

bool canExportPdf({required String plan}) => isPro(plan);

bool canAddWallet({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeWallets;

bool canAddBudget({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeBudgetsPerMonth;

bool canUseAi({required String plan, required int used}) =>
    used <
    (isPro(plan) ? PlanLimits.proAiPerMonth : PlanLimits.freeAiPerMonth);

bool canAddGoal({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeGoals;

bool canAddDebt({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeDebts;

bool canAddBill({required String plan, required int used}) =>
    isPro(plan) || used < PlanLimits.freeBills;

/// Kebenaran kuota dari server (migration_17, RPC check_quota).
/// Null bila gagal (belum migration / offline) → pemanggil wajib pakai
/// hitungan lokal lama sebagai fallback, jangan blokir buta.
Future<Map<String, dynamic>?> quotaCheck(String orgId, String kind) async {
  try {
    final res = await SupabaseConfig.client.rpc(
      'check_quota',
      params: {'p_org_id': orgId, 'p_kind': kind},
    );
    return Map<String, dynamic>.from(res as Map);
  } catch (_) {
    return null;
  }
}

/// Gate auto-track: server dulu, lokal bila server tak jawab.
Future<bool> canAutoTrackServer(String orgId) async {
  final q = await quotaCheck(orgId, 'auto');
  if (q != null) return q['allowed'] == true;
  final plan = await _fallbackPlan(orgId);
  final used = await autoUsedThisMonth(orgId, currentMonth());
  return canAutoTrack(plan: plan, used: used);
}

/// Gate invite anggota: server dulu, lokal bila server tak jawab.
Future<bool> canInviteServer(String orgId) async {
  final q = await quotaCheck(orgId, 'members');
  if (q != null) return q['allowed'] == true;
  final plan = await _fallbackPlan(orgId);
  final members = await memberCount(orgId);
  return canInvite(plan: plan, members: members);
}

/// Gate buat workspace: server dulu, lokal bila server tak jawab.
/// [contextOrgId] boleh kosong (user tanpa org) → langsung lokal.
Future<bool> canCreateWorkspaceServer({
  required String contextOrgId,
  required int joined,
}) async {
  if (contextOrgId.isNotEmpty) {
    final q = await quotaCheck(contextOrgId, 'workspaces');
    if (q != null) return q['allowed'] == true;
    final plan = await _fallbackPlan(contextOrgId);
    return canCreateWorkspace(plan: plan, joined: joined);
  }
  return canCreateWorkspace(plan: 'free', joined: joined);
}

/// Gate tambah dompet: server dulu, lokal bila server tak jawab.
Future<bool> canAddWalletServer(String orgId) async {
  final q = await quotaCheck(orgId, 'wallets');
  if (q != null) return q['allowed'] == true;
  final plan = await _fallbackPlan(orgId);
  final used = await walletCount(orgId);
  return canAddWallet(plan: plan, used: used);
}

/// Gate tambah bucket budget: server dulu, lokal bila server tak jawab.
Future<bool> canAddBudgetServer(String orgId) async {
  final q = await quotaCheck(orgId, 'budgets');
  if (q != null) return q['allowed'] == true;
  final plan = await _fallbackPlan(orgId);
  final used = await budgetBucketsThisMonth(orgId, currentMonth());
  return canAddBudget(plan: plan, used: used);
}

/// Plan untuk fallback lokal saat check_quota tak menjawab: lewat
/// plan_status agar Pro dari trial/VIP (entitlement user) ikut terbaca,
/// bukan cuma kolom plan org. planStatus sendiri jatuh ke currentPlan
/// bila RPC gagal, jadi perilaku lama tetap jadi lantai terakhir.
Future<String> _fallbackPlan(String orgId) async {
  final st = await planStatus(orgId);
  return (st['plan'] ?? 'free').toString();
}

/// Beri tahu user ia mentok kuota Gratis, tawarkan ke Billing.
/// Alasan gate diteruskan ke paywall (banner di atas) supaya tidak
/// hilang tertutup halaman; teks ekornya lokal ID/EN via tr().
Future<void> requirePro(BuildContext context, String reason) async {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('$reason ${tr('bl_require_pro_suffix')}')),
  );
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => BillingScreen(reason: reason)),
  );
}

/// Hitung auto-track workspace bulan berjalan (untuk kuota).
Future<int> autoUsedThisMonth(String orgId, String monthPrefix) async {
  final rows = await SupabaseConfig.client
      .from('transactions')
      .select('id')
      .eq('org_id', orgId)
      .not('source_package', 'is', null)
      .gte('date', '$monthPrefix-01');
  return (rows as List).length;
}

/// Hitung anggota workspace (untuk kuota invite).
Future<int> memberCount(String orgId) async {
  final rows = await SupabaseConfig.client
      .from('org_members')
      .select('user_id')
      .eq('org_id', orgId);
  return (rows as List).length;
}

/// Hitung dompet workspace (untuk kuota).
Future<int> walletCount(String orgId) async {
  final rows = await SupabaseConfig.client
      .from('wallets')
      .select('id')
      .eq('org_id', orgId);
  return (rows as List).length;
}

/// Hitung bucket budget bulan berjalan (untuk kuota).
Future<int> budgetBucketsThisMonth(String orgId, String month) async {
  final rows = await SupabaseConfig.client
      .from('budgets')
      .select('category')
      .eq('org_id', orgId)
      .eq('month', month);
  return (rows as List).length;
}
