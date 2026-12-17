import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/fondasi_aman.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/app_info.dart';

/// Hasil cek min-version dari server (app_config).
class MinVersionState {
  final bool blocked;
  final String minVersionName;
  final String updateUrl;
  const MinVersionState({
    required this.blocked,
    this.minVersionName = '',
    this.updateUrl = '',
  });
}

const _kCacheCode = 'min_version_code_cache';
const _kCacheName = 'min_version_name_cache';
const _kCacheUrl = 'min_version_url_cache';

/// Cek versi minimum saat start. Fail-open: cek gagal/offline dan
/// cache tidak bilang wajib -> app tetap jalan. Cache yang bilang
/// wajib tetap memblokir walau offline. Data lokal tidak dihapus.
Future<MinVersionState> checkMinVersion() async {
  final current = parseVersionCode(AppInfo.version);
  final prefs = await SharedPreferences.getInstance();
  var minCode = prefs.getInt(_kCacheCode);
  var minName = prefs.getString(_kCacheName) ?? '';
  var url = prefs.getString(_kCacheUrl) ?? '';
  try {
    final rows = await SupabaseConfig.client
        .from('app_config')
        .select('key, value')
        .inFilter('key', [
          'min_version_code',
          'min_version_name',
          'min_version_update_url',
        ])
        .timeout(const Duration(seconds: 4));
    for (final r in (rows as List)) {
      final k = (r['key'] ?? '').toString();
      final v = (r['value'] ?? '').toString();
      if (k == 'min_version_code') minCode = int.tryParse(v.trim());
      if (k == 'min_version_name') minName = v;
      if (k == 'min_version_update_url') url = v;
    }
    if (minCode != null) await prefs.setInt(_kCacheCode, minCode);
    await prefs.setString(_kCacheName, minName);
    await prefs.setString(_kCacheUrl, url);
  } catch (_) {
    // Offline/gagal: pakai cache apa adanya (fail-open bila kosong).
  }
  return MinVersionState(
    blocked: minVersionBlocked(currentCode: current, minCode: minCode),
    minVersionName: minName,
    updateUrl: url,
  );
}
