import 'package:ssr_space/services/ai_key_store.dart';
import 'package:ssr_space/services/ai_server_client.dart';
import 'package:ssr_space/services/plan_limits.dart';
import 'package:ssr_space/services/supabase_config.dart';

// Gate kuota AI: Gratis 30, Pro 1.000 panggilan/bulan per
// user+workspace (+365). Server (migration_41: RPC check_quota kind
// 'ai' + record_ai_usage) adalah sumber kebenaran; klien fail-open:
// server tak jawab / RPC belum ada di DB lama / offline -> izinkan,
// jangan blokir buta. Prefill tetap, simpan tetap manual.
//
// Sejak 2.83.0+296 provider default = 'nine' (9router lokal milik
// user). Panggilan itu TIDAK menyentuh server sama sekali, jadi kuota
// plan tidak berlaku: [aiQuotaAllows] selalu true, [aiShouldRecordUsage]
// false. Server/Zen tetap digerbangi seperti sebelumnya.

// true bila boleh pakai AI untuk [orgId]. Provider lokal (9router) =
// selalu boleh; selain itu server check_quota 'ai'.
// null/exception -> true (fail-open, jangan blokir buta).
Future<bool> aiQuotaAllows(String orgId) async {
  if (orgId.isEmpty) return true;
  if (await aiIsLocalProvider()) return true;
  return aiAllowed(orgId);
}

/// MURNI: apakah KLIEN yang mencatat pemakaian untuk [provider].
/// Jalur server ('mang-ai-server') dicatat Edge Function
/// mang-ai-chat sesudah sukses — klien TIDAK mencatat lagi
/// (batch +367: sebelumnya dua-duanya mencatat, kuota terkuras
/// 2x per panggilan; terbukti pasangan baris ai_usage <=2 dtk).
/// Provider lokal 9router bebas kuota. Selain itu (zen) klien
/// yang mencatat karena tidak lewat EF.
bool aiClientShouldRecordUsage({
  required String provider,
  required bool isLocalProvider,
}) =>
    !isLocalProvider && provider != serverProviderName;

// true bila klien perlu mencatat pemakaian [provider] hasil
// panggilan AI ke server (kuota plan). Jalur server = false
// (EF sudah mencatat), 9router lokal = false (bebas kuota).
Future<bool> aiShouldRecordUsage(String provider) async =>
    aiClientShouldRecordUsage(
      provider: provider,
      isLocalProvider: await aiIsLocalProvider(),
    );

// true bila boleh pakai AI untuk [orgId] (server check_quota 'ai').
// null/exception -> true (fail-open, jangan blokir buta).
Future<bool> aiAllowed(String orgId) async {
  try {
    final q = await quotaCheck(orgId, 'ai');
    if (q == null) return true;
    return q['allowed'] == true;
  } catch (_) {
    return true;
  }
}

// Catat satu pemakaian AI ([kind]: 'chat' | 'receipt' | 'quick') via RPC
// record_ai_usage. Dipanggil SETELAH panggilan AI sukses. Gagal = diam
// (fail-silent): RPC belum ada di DB lama, offline, dsb. Pemanggil
// wajib cek [aiShouldRecordUsage] dengan provider hasil panggilan dulu
// (jalur server sudah dicatat EF — jangan catat dobel, +367).
Future<void> recordAiUse(String orgId, String kind) async {
  try {
    await SupabaseConfig.client.rpc(
      'record_ai_usage',
      params: {'p_org_id': orgId, 'p_kind': kind},
    );
  } catch (_) {}
}
