import 'package:flutter/foundation.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<String> currentPlan(String orgId) async {
  final row = await SupabaseConfig.client
      .from('organizations')
      .select('plan')
      .eq('id', orgId)
      .single();
  return ((row as Map)['plan'] ?? 'free').toString();
}

/// Status paket dari server (RPC plan_status, migration_20 + 37).
/// Sukses → {plan, source, expiresAt, stale:false, trialAvailable,
/// trialUsed, trialActive, trialDaysLeft, trialExpiresAt}.
/// Gagal (RPC belum ada / offline) → fallback currentPlan() lama +
/// stale:true dan trial dianggap tak tersedia (jangan tawarkan trial
/// yang server belum tentu kenal). Tak pernah rethrow.
Future<Map<String, dynamic>> planStatus(String orgId) async {
  try {
    final res = await SupabaseConfig.client.rpc(
      'plan_status',
      params: {'p_org_id': orgId},
    );
    final m = Map<String, dynamic>.from(res as Map);
    return <String, dynamic>{
      'plan': (m['plan'] ?? 'free').toString(),
      'source': m['source']?.toString(),
      'expiresAt': m['expires_at']?.toString(),
      'stale': false,
      'trialAvailable': m['trial_available'] == true,
      'trialUsed': m['trial_used'] == true,
      'trialActive': m['trial_active'] == true,
      'trialDaysLeft': (m['trial_days_left'] as num?)?.toInt() ?? 0,
      'trialExpiresAt': m['trial_expires_at']?.toString(),
    };
  } catch (_) {
    String plan = 'free';
    try {
      plan = await currentPlan(orgId);
    } catch (_) {
      plan = 'free';
    }
    return <String, dynamic>{
      'plan': plan,
      'source': null,
      'expiresAt': null,
      'stale': true,
      'trialAvailable': false,
      'trialUsed': false,
      'trialActive': false,
      'trialDaysLeft': 0,
      'trialExpiresAt': null,
    };
  }
}

/// Mulai trial Pro 14 hari (RPC start_pro_trial, migration_37).
/// Sukses (termasuk double-tap saat trial sudah aktif) → null.
/// Gagal → kode jujur untuk dipetakan UI ke teks lokal:
/// 'used' pernah Pro/trial, 'not_owner' bukan owner workspace,
/// 'unavailable' RPC belum ada di server, 'network' gagal lain.
Future<String?> startProTrial(String orgId) async {
  try {
    await SupabaseConfig.client.rpc(
      'start_pro_trial',
      params: {'p_org_id': orgId},
    );
    return null;
  } on PostgrestException catch (e) {
    final msg = e.message;
    if (msg.contains('TRIAL_USED')) return 'used';
    if (msg.contains('TRIAL_NOT_OWNER')) return 'not_owner';
    if (msg.contains('start_pro_trial') ||
        e.code == 'PGRST202' ||
        e.code == '42883') {
      return 'unavailable';
    }
    debugPrint('startProTrial ditolak: $msg');
    return 'network';
  } catch (e) {
    debugPrint('startProTrial gagal: $e');
    return 'network';
  }
}
