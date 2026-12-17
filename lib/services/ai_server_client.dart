import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/org_prefs.dart';
import 'ai_key_store.dart';
import 'ai_pii.dart';
import 'ai_soul.dart';
import 'firebase_ai_parser.dart';
import 'fondasi_aman.dart';
import 'supabase_config.dart';

// Mang AI via SERVER (jalur default sejak 2.82.13+280): app memanggil
// Edge Function `mang-ai-chat` (Supabase) — JWT user + cek anggota org +
// kuota AI per plan (check_quota 'ai') ditegakkan server-side, lalu
// request diteruskan ke AI Gateway (Cloudflare Worker) yang membentuk
// request ala OpenCode CLI ke free-tier OpenCode. Menggantikan jalur
// OpenCode lokal (Termux) agar Mang AI bisa dipakai SEMUA user, bukan
// cuma device yang menjalankan opencode serve sendiri.
//
// Komposisi prompt PERSIS seperti jalur lama di aiChatViaCli:
// history block (chatHistoryBlock) + dataContext + prompt, lalu
// masking PII (kartu/rekening/telepon — nominal uang dibiarkan utuh,
// lihat `maskPii` di ai_pii.dart). System: dari pemanggil bila ada; bila
// tidak, aiSoul — dulu system default datang dari native Kotlin
// (DEFAULT_SYSTEM), di jalur server soul dikirim eksplisit sebagai
// message 'system'. Nilai timeout disamakan dengan ai_cli_client
// (cliTimeout 30 dtk / visionScanTimeout 120 dtk); file ini TIDAK
// mengimpor ai_cli_client agar tidak ada siklus impor (ai_cli_client
// mengimpor file ini untuk delegasi).

/// Nama provider untuk tracking.
const serverProviderName = 'mang-ai-server';

const _serverTimeout = aiChatAttemptTimeout;
const _serverVisionTimeout = Duration(seconds: 120);

String _snip(String s, [int max = 200]) =>
    s.length <= max ? s : s.substring(0, max);

/// Batas karakter gabungan prompt (riwayat + konteks data + prompt)
/// yang boleh dikirim ke Edge Function (audit P3-5). Klien tampered
/// bisa mengirim payload raksasa; batas ini menjaga server tak dibanjiri.
/// Chat normal jauh di bawah ambang (satu pesan + 16 turn riwayat).
const aiServerPromptMaxChars = 24000;

/// Potong [s] ke maksimum [max] karakter. MURNI. Simpan bagian AWAL
/// (riwayat/konteks) + bagian AKHIR (prompt user terbaru ada di akhir)
/// dengan penanda di tengah, jadi konteks awal & pertanyaan terakhir
/// tetap terbaca model.
String capPromptLength(String s, [int max = aiServerPromptMaxChars]) {
  if (max <= 0 || s.length <= max) return s;
  const marker = '\n…[dipotong]…\n';
  if (max <= marker.length + 2) return s.substring(s.length - max);
  final head = ((max - marker.length) * 0.6).floor();
  final tail = max - marker.length - head;
  return '${s.substring(0, head)}$marker${s.substring(s.length - tail)}';
}

/// Ekstrak pesan error ringkas dari detail FunctionException
/// (Map {error: ...} / String JSON / String polos).
String _fnDetail(Object? details) {
  if (details is Map && details['error'] != null) {
    return details['error'].toString();
  }
  if (details is String && details.isNotEmpty) {
    try {
      final d = jsonDecode(details);
      if (d is Map && d['error'] != null) return d['error'].toString();
    } catch (_) {}
    return details;
  }
  return '';
}

/// Chat AI lewat Edge Function `mang-ai-chat`.
/// [kind]: 'chat' | 'receipt' | 'quick' (dicatat server sebagai
/// pemakaian kuota). Gambar selalu dikirim sebagai part image_url
/// data-URI. Model vision di-pin di body HANYA untuk chat
/// bergambar; kind 'receipt' tanpa pin — routing model (utama +
/// fallback) ditentukan EF (batch 284 tahap E).
/// Throw [AiFailure] jujur (kode: empty | timeout | denied | server).
Future<({String text, String provider})> aiChatViaServer(
  String prompt, {
  List<int>? imageBytes,
  String? mimeType,
  List<({bool mine, String text})>? history,
  String? dataContext,
  String? system,
  String kind = 'chat',
  Duration? timeout,
}) async {
  if (prompt.trim().isEmpty) {
    throw const AiFailure('empty', 'prompt kosong');
  }
  final hasImage = imageBytes != null && imageBytes.isNotEmpty;

  final orgId = await activeOrgId();
  if (orgId.isEmpty) {
    throw const AiFailure('denied', '[AI] Workspace aktif tidak ditemukan.');
  }

  final sys = (system != null && system.trim().isNotEmpty) ? system : aiSoul;
  // Messages API asli (EF sudah menerima array messages).
  final maskedHistory = [
    for (final h in (history ?? const <({bool mine, String text})>[]))
      (mine: h.mine, text: maskPii(h.text)),
  ];
  final messages = buildChatMessages(
    system: sys,
    userPrompt: capPromptLength(maskPii(prompt)),
    history: maskedHistory,
    dataContext:
        (dataContext ?? '').trim().isEmpty ? null : maskPii(dataContext!),
  );
  if (hasImage) {
    final Object userContent = <Map<String, dynamic>>[
      {'type': 'text', 'text': capPromptLength(maskPii(prompt))},
      {
        'type': 'image_url',
        'image_url': {
          'url':
              'data:${mimeType ?? 'image/jpeg'};base64,${base64Encode(imageBytes)}',
        },
      },
    ];
    messages[messages.length - 1] = {
      'role': 'user',
      'content': userContent,
    };
  }

  final effectiveTimeout =
      timeout ?? (hasImage ? _serverVisionTimeout : _serverTimeout);
  // Chat teks: satu coba lagi bila timeout/upstream sibuk (maks
  // ~90 dtk total). Vision/struk (timeout eksplisit / bergambar)
  // tetap satu percobaan panjang seperti sebelumnya.
  final maxAttempts =
      (timeout == null && !hasImage) ? aiChatMaxAttempts : 1;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
  final sw = Stopwatch()..start();
  try {
    final res = await SupabaseConfig.client.functions
        .invoke('mang-ai-chat', body: {
          'org_id': orgId,
          'kind': kind,
          'messages': messages,
          if (kind != 'receipt') 'max_tokens': aiAssistantMaxTokens,
          if (hasImage && kind != 'receipt')
            'model': 'nemotron-3.5-super-vl-free',
        })
        .timeout(effectiveTimeout);
    final d = res.data;
    if (d is Map) {
      final text = d['text'];
      if (text is String && text.trim().isNotEmpty) {
        return (text: text, provider: serverProviderName);
      }
    }
    throw const AiFailure('server', '[AI] response kosong');
  } on AiFailure catch (e) {
    if (shouldRetryAiChat(
        code: e.code,
        detail: e.detail ?? '',
        attempt: attempt,
        elapsedSeconds: sw.elapsed.inSeconds)) {
      continue;
    }
    rethrow;
  } on FunctionException catch (e) {
    final detail = _fnDetail(e.details);
    final blob = '${e.details ?? ''} $detail';
    if (e.status == 403 || blob.contains('QUOTA_EXCEEDED')) {
      await noteQuotaHit();
      throw const AiFailure('server',
          '[AI] Kuota AI bulan ini habis. Upgrade Pro untuk tanpa batas.');
    }
    if (e.status == 401) {
      throw const AiFailure('denied', '[AI] Sesi login berakhir, masuk lagi.');
    }
    if (e.status >= 500 &&
        shouldRetryAiChat(
            code: 'server',
            detail: detail,
            attempt: attempt,
            elapsedSeconds: sw.elapsed.inSeconds)) {
      continue;
    }
    throw AiFailure('server',
        '[AI] ${_snip(detail.isNotEmpty ? detail : 'server error (${e.status})')}');
  } on TimeoutException {
    if (shouldRetryAiChat(
        code: 'timeout',
        detail: '',
        attempt: attempt,
        elapsedSeconds: sw.elapsed.inSeconds)) {
      continue;
    }
    throw const AiFailure('timeout', '[AI] Timeout.');
  } catch (e) {
    if (e is AiFailure) rethrow;
    throw AiFailure('server', '[AI] ${_snip(e.toString())}');
  }
  }
  // Tak terjangkau (loop selalu return/throw), tapi compiler butuh.
  throw const AiFailure('timeout', '[AI] Timeout.');
}
