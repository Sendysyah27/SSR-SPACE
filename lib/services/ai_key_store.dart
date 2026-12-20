import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fondasi_aman.dart';

// Kunci API OpenCode Zen di Keystore/Keychain, bukan prefs.
// Tanpa init; semua gagal = default aman (null = mode anonim).
// Kunci tak pernah ditampilkan mentah di UI (hanya status ***).
const _kZenKey = 'ssr_zen_api_key';

/// True bila [url] aman dikirim bersama kunci AI/password.
/// Hanya `https://` — atau `http://` ke LOOPBACK (`127.0.0.1`,
/// `localhost`, `::1`) yang tak keluar device. MURNI (dart:core).
/// Alasan (audit P3-9): base URL `http://` non-loopback akan mengirim
/// kunci/password dalam cleartext di jaringan.
bool isSafeAiBaseUrl(String url) {
  final t = url.trim();
  if (t.startsWith('https://')) return true;
  if (!t.startsWith('http://')) return false;
  final host = Uri.tryParse(t)?.host.toLowerCase() ?? '';
  return host == '127.0.0.1' || host == 'localhost' || host == '::1';
}

const _storage = FlutterSecureStorage();

Future<String?> readZenKey() async {
  try {
    final v = await _storage.read(key: _kZenKey);
    if (v == null || v.trim().isEmpty) return null;
    return v.trim();
  } catch (_) {
    return null;
  }
}

Future<void> writeZenKey(String v) async {
  try {
    if (v.trim().isEmpty) {
      await _storage.delete(key: _kZenKey);
    } else {
      await _storage.write(key: _kZenKey, value: v.trim());
    }
  } catch (e) {
    // best-effort: gagal simpan kunci = tetap mode anonim (bukan crash).
    debugPrint('writeZenKey gagal: $e');
  }
}

Future<void> clearZenKey() async {
  try {
    await _storage.delete(key: _kZenKey);
  } catch (e) {
    // best-effort: hapus kunci gagal = sudah tak ada / tetap aman.
    debugPrint('clearZenKey gagal: $e');
  }
}

// Password opencode serve lokal (Keystore/Keychain, bukan prefs).
// Diisi dari layar Mang AI, dikirim per-call via MethodChannel,
// TIDAK PERNAH di-log di mana pun.
const _kLocalPass = 'ssr_local_ai_pass';

Future<String?> readLocalPass() async {
  try {
    final v = await _storage.read(key: _kLocalPass);
    if (v == null || v.trim().isEmpty) return null;
    return v.trim();
  } catch (_) {
    return null;
  }
}

Future<void> writeLocalPass(String v) async {
  try {
    if (v.trim().isEmpty) {
      await _storage.delete(key: _kLocalPass);
    } else {
      await _storage.write(key: _kLocalPass, value: v.trim());
    }
  } catch (e) {
    // best-effort: password lokal gagal disimpan (tak bocor ke log).
    debugPrint('writeLocalPass gagal: $e');
  }
}

Future<void> clearLocalPass() async {
  try {
    await _storage.delete(key: _kLocalPass);
  } catch (e) {
    // best-effort: hapus password gagal = tetap aman.
    debugPrint('clearLocalPass gagal: $e');
  }
}

// Kunci API 9router di Keystore/Keychain (OpenAI-compatible).
// Sejak 2.83.0+296 provider default 'nine'; sejak 2.83.1+306 default-nya
// router PUBLIK (https://router.pos-ssr.site/v1, bukan lagi lokal
// 127.0.0.1:20128). Kunci tersimpan diikat ke base URL saat disimpan
// (pref ai_nine_key_base) — kunci lokal lama TIDAK ikut ke host publik.
const _kNineKey = 'ssr_nine_api_key';
const _kNineKeyBase = 'ai_nine_key_base';

/// Default lokal lama (sebelum 2.83.1+306). Kunci legacy tanpa ikatan
/// dianggap milik base ini; base tersimpan yang nilainya ini dianggap
/// belum diubah -> ikut default baru (publik).
const _kOldNineBaseUrl = 'http://127.0.0.1:20128';

/// Model default lama (sebelum 2.83.1+307). Model tersimpan yang nilainya
/// ini dianggap belum diubah -> ikut default baru (`fastest`).
const _kOldNineModel = 'tokenharbor/deepseek-v4.1-flash:free';

/// Murni: base URL yang dipasangkan dengan kunci tersimpan.
/// - Ada ikatan (disimpan sejak 2.83.1+306) -> ikatan itu.
/// - Legacy tanpa ikatan: kunci milik base tersimpan saat itu; bila base
///   tersimpan kosong / = default lokal lama -> default lokal lama.
String resolveNineKeyBase({
  required String? boundBase,
  required String storedBasePref,
}) {
  final b = normalizeNineBase((boundBase ?? '').trim());
  if (b.isNotEmpty) return b;
  final s = normalizeNineBase(storedBasePref.trim());
  if (s.isEmpty || s == _kOldNineBaseUrl) return _kOldNineBaseUrl;
  return s;
}

/// Murni: kunci tersimpan berlaku hanya bila base ikatannya sama dengan
/// base aktif. null = tak ada kunci yang berlaku untuk base ini.
String? resolveNineKey({
  required String? storedKey,
  required String? boundBase,
  required String storedBasePref,
  required String effectiveBase,
}) {
  final k = (storedKey ?? '').trim();
  if (k.isEmpty) return null;
  final base = resolveNineKeyBase(
    boundBase: boundBase,
    storedBasePref: storedBasePref,
  );
  if (base != normalizeNineBase(effectiveBase.trim())) return null;
  return k;
}

/// Murni: kunci efektif — kunci tersimpan yang berlaku, atau default
/// publik dari build (bila ada). null = belum ada kunci sama sekali.
String? resolveEffectiveNineKey({
  required String? storedKey,
  required String? boundBase,
  required String storedBasePref,
  required String effectiveBase,
  required String defaultKey,
}) {
  final own = resolveNineKey(
    storedKey: storedKey,
    boundBase: boundBase,
    storedBasePref: storedBasePref,
    effectiveBase: effectiveBase,
  );
  if (own != null) return own;
  final d = defaultKey.trim();
  return d.isEmpty ? null : d;
}

/// Kunci tersimpan yang berlaku untuk base aktif (null bila tak ada /
/// milik host lain). Default publik TIDAK termasuk — lihat
/// [effectiveNineKey].
Future<String?> readNineKey() async {
  try {
    final stored = await _storage.read(key: _kNineKey);
    final p = await SharedPreferences.getInstance();
    return resolveNineKey(
      storedKey: stored,
      boundBase: p.getString(_kNineKeyBase),
      storedBasePref: p.getString(_kNineBase) ?? '',
      effectiveBase: await nineBaseUrl(),
    );
  } catch (_) {
    return null;
  }
}

/// Kunci yang dipakai: kunci tersimpan yang berlaku, atau default publik
/// dari build (bila ada).
Future<String?> effectiveNineKey() async {
  try {
    final stored = await _storage.read(key: _kNineKey);
    final p = await SharedPreferences.getInstance();
    return resolveEffectiveNineKey(
      storedKey: stored,
      boundBase: p.getString(_kNineKeyBase),
      storedBasePref: p.getString(_kNineBase) ?? '',
      effectiveBase: await nineBaseUrl(),
      defaultKey: '',
    );
  } catch (_) {
    return null;
  }
}

Future<void> writeNineKey(String v) async {
  try {
    if (v.trim().isEmpty) {
      await _storage.delete(key: _kNineKey);
    } else {
      await _storage.write(key: _kNineKey, value: v.trim());
      // Ikat kunci ke base URL yang aktif saat disimpan. Pemanggil
      // menyimpan base dulu (lihat _openProvider) supaya ikatan ini
      // mengikuti base yang baru dipilih, bukan yang lama.
      final base = await nineBaseUrl();
      await (await SharedPreferences.getInstance())
          .setString(_kNineKeyBase, base);
    }
  } catch (e) {
    // best-effort: gagal simpan key = mode tanpa key (tak bocor ke log).
    debugPrint('writeNineKey gagal: $e');
  }
}

Future<void> clearNineKey() async {
  try {
    await _storage.delete(key: _kNineKey);
    await (await SharedPreferences.getInstance()).remove(_kNineKeyBase);
  } catch (e) {
    // best-effort: hapus key gagal = sudah tak ada / tetap aman.
    debugPrint('clearNineKey gagal: $e');
  }
}

// Base URL + model 9router (prefs biasa, bukan rahasia).
const _kNineBase = 'ai_nine_base';
const _kNineModel = 'ai_nine_model';

/// Default 9router PUBLIK (sejak 2.83.1+306): router.pos-ssr.site milik
/// user. Tanpa akhiran `/v1` (klien menambahkannya sendiri; dulu
/// `.../v1` -> request `/v1/v1/...`, bug no-respons 2026-12-09).
/// Model default (2.88.8+328): `sb/google/gemini-3.5-flash-lite` — pemenang
/// benchmark 17 Des 2026 (median 1,6 dtk, vision jalan). Alias lama
/// `fastest` (combo reasoning) timeout/kosong untuk chat pendek;
/// nilai tersimpan `fastest` bermigrasi otomatis ke default baru,
/// kunci API TIDAK berubah. Dulu lokal 127.0.0.1:20128.
const defaultNineBaseUrl = 'https://router.pos-ssr.site';
const defaultNineModel = serverMangAiModel;

/// P0-1 (2.88.6+326): kunci AI bawaan bersama DIHAPUS dari app.
/// Jalur bawaan = server (EF mang-ai-chat, JWT + kuota, model
/// SAMA sb/google/gemini-3.5-flash-lite sejak +365, kunci
/// dipegang server). 9router = override kunci milik pengguna
/// sendiri, bukan syarat.

/// Murni: normalisasi base 9router. Klien selalu menambah `/v1/...`
/// sendiri (`ai_nine_client`), jadi base TIDAK boleh berakhiran `/v1`
/// (default lama `https://router.pos-ssr.site/v1` + `/v1/chat/...` =
/// `/v1/v1/chat/...` — bug no-respons 2026-12-09). Buang akhiran `/v1`
/// berulang + slash; base tanpa path dan base custom lain utuh.
String normalizeNineBase(String stored) {
  var v = stored.trim();
  while (v.endsWith('/')) {
    v = v.substring(0, v.length - 1);
  }
  while (v.endsWith('/v1')) {
    v = v.substring(0, v.length - 3);
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
  }
  return v;
}

/// Murni: base efektif dari pref tersimpan (cermin nineBaseUrl tanpa I/O).
String resolveNineBaseUrl(String stored) {
  var v = normalizeNineBase(stored);
  // Migrasi sekali jalan (2.83.1+306): nilai lama = default lokal lama
  // dianggap belum pernah diubah -> ikut default baru (publik).
  if (v == _kOldNineBaseUrl) return defaultNineBaseUrl;
  if (!v.startsWith('http://') && !v.startsWith('https://')) {
    return defaultNineBaseUrl;
  }
  // Netralkan nilai lama tak aman (http non-loopback) -> default.
  if (!isSafeAiBaseUrl(v)) return defaultNineBaseUrl;
  return v;
}

Future<String> nineBaseUrl() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString(_kNineBase);
    return resolveNineBaseUrl(v ?? '');
  } catch (_) {
    return defaultNineBaseUrl;
  }
}

/// Simpan base URL 9router. Nilai `http://` non-loopback DITOLAK
/// (audit P3-9): tak disimpan sama sekali, pemanggil tetap pakai
/// default publik. Return true bila tersimpan, false bila ditolak.
Future<bool> setNineBaseUrl(String v) async {
  final raw = v.trim();
  if (raw.isNotEmpty && !isSafeAiBaseUrl(raw)) {
    // tolak non-loopback http — kunci akan travel cleartext.
    debugPrint('setNineBaseUrl: tolak base URL tak aman (http non-loopback)');
    return false;
  }
  try {
    await (await SharedPreferences.getInstance()).setString(_kNineBase, raw);
    return true;
  } catch (e) {
    // best-effort: gagal simpan base = tetap pakai default publik.
    debugPrint('setNineBaseUrl gagal: $e');
    return false;
  }
}

/// Murni: model efektif dari pref tersimpan (cermin nineModel tanpa I/O).
/// Model tersimpan = default lama (DeepSeek gratis / alias `fastest`)
/// dianggap belum pernah diubah -> ikut default baru; model lain yang
/// sengaja dipilih dipertahankan persis.
String resolveNineModel(String stored) {
  final v = stored.trim();
  if (v.isEmpty || v == _kOldNineModel || v == 'fastest') {
    return defaultNineModel;
  }
  return v;
}

Future<String> nineModel() async {
  try {
    final v =
        ((await SharedPreferences.getInstance()).getString(_kNineModel) ?? '')
            .trim();
    return resolveNineModel(v);
  } catch (_) {
    return defaultNineModel;
  }
}

Future<void> setNineModel(String v) async {
  try {
    await (await SharedPreferences.getInstance())
        .setString(_kNineModel, v.trim());
  } catch (e) {
    // best-effort: gagal simpan model = tetap pakai model default.
    debugPrint('setNineModel gagal: $e');
  }
}

// Pilihan provider AI (prefs biasa, bukan rahasia):
// 'nine' (9router — DEFAULT sejak 2.83.0+296; publik sejak 2.83.1+306)
// Nilai lama 'local' (OpenCode lokal, sudah dihapus dari jalur
// eksekusi) bermigrasi ke 'nine'.
const _kAiProvider = 'ai_provider';

Future<String> aiProviderId() async {
  try {
    final v =
        (await SharedPreferences.getInstance()).getString(_kAiProvider);
    if (v == 'nine') return 'nine';
    if (v == 'zen') return 'zen';
    if (v == 'server') return 'server';
    return 'server';
  } catch (_) {
    return 'server';
  }
}

Future<void> setAiProviderId(String v) async {
  final id = (v == 'zen' || v == 'server') ? v : 'nine';
  try {
    await (await SharedPreferences.getInstance()).setString(_kAiProvider, id);
  } catch (e) {
    // best-effort: gagal simpan preferensi provider = default 'nine'.
    debugPrint('setAiProviderId gagal: $e');
  }
}

/// Provider EFEKTIF (hotfix 2.88.7+327): pilihan tersimpan lama
/// 'nine' TANPA kunci 9router sendiri otomatis pindah ke 'server'
/// (kunci bawaan sudah keluar dari app sejak P0-1); punya kunci
/// sendiri tetap 'nine'; 'zen' tetap pilihan pengguna. Satu sumber
/// untuk chip label, sheet provider, kuota, dan badge — sebelumnya
/// chip/kuota membaca pilihan mentah sehingga tetap tampil
/// '9router' padahal eksekusi sudah lewat server.
Future<String> aiEffectiveProviderId() async => resolveAiRoute(
      storedProvider: await aiProviderId(),
      hasOwnNineKey: (await readNineKey()) != null,
    );

/// True bila provider efektif = 9router (panggilan AI tidak lewat
/// server, jadi kuota AI plan & guard server tidak berlaku).
Future<bool> aiIsLocalProvider() async =>
    (await aiEffectiveProviderId()) == 'nine';

// Base URL opencode serve lokal (prefs biasa, bukan rahasia).
const _kAiBaseUrl = 'ai_base_url';
const defaultLocalBaseUrl = 'http://127.0.0.1:4096';

Future<String> aiBaseUrl() async {
  try {
    var v = ((await SharedPreferences.getInstance())
                .getString(_kAiBaseUrl) ??
            '')
        .trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    if (!v.startsWith('http://') && !v.startsWith('https://')) {
      return defaultLocalBaseUrl;
    }
    // Netralkan nilai lama tak aman (http non-loopback) -> default.
    if (!isSafeAiBaseUrl(v)) return defaultLocalBaseUrl;
    return v;
  } catch (_) {
    return defaultLocalBaseUrl;
  }
}

/// Simpan base URL opencode lokal. `http://` non-loopback DITOLAK
/// (audit P3-9): tak disimpan, pemanggil tetap pakai default loopback.
/// Return true bila tersimpan, false bila ditolak.
Future<bool> setAiBaseUrl(String v) async {
  final raw = v.trim();
  if (raw.isNotEmpty && !isSafeAiBaseUrl(raw)) {
    // tolak non-loopback http — password akan travel cleartext.
    debugPrint('setAiBaseUrl: tolak base URL tak aman (http non-loopback)');
    return false;
  }
  try {
    await (await SharedPreferences.getInstance()).setString(_kAiBaseUrl, raw);
    return true;
  } catch (e) {
    // best-effort: gagal simpan base = tetap pakai default 127.0.0.1.
    debugPrint('setAiBaseUrl gagal: $e');
    return false;
  }
}

// Sakelar AI (prefs biasa, default ON). Tanpa prefs (error) = ON.
const _kAiEnabled = 'ai_enabled';

Future<bool> aiEnabled() async {
  try {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kAiEnabled) ?? true;
  } catch (_) {
    return true;
  }
}

Future<void> setAiEnabled(bool v) async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_kAiEnabled, v);
  } catch (_) {}
}

// Cap waktu terakhir kuota habis (ISO, prefs biasa). Dibaca Settings
// untuk info jujur "terakhir kehabisan".
const _kQuotaHit = 'ai_quota_hit';

Future<void> noteQuotaHit() async {
  try {
    await (await SharedPreferences.getInstance())
        .setString(_kQuotaHit, DateTime.now().toIso8601String());
  } catch (_) {}
}

Future<DateTime?> lastQuotaHit() async {
  try {
    final v =
        (await SharedPreferences.getInstance()).getString(_kQuotaHit);
    if (v == null || v.isEmpty) return null;
    return DateTime.tryParse(v);
  } catch (_) {
    return null;
  }
}
