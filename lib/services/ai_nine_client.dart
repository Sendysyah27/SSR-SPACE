// Klien AI 9router (OpenAI-compatible) — provider 'nine'.
//
// 9router (https://github.com/9router) milik user diakses lewat router
// publik https://router.pos-ssr.site/v1 (default sejak 2.83.1+306;
// sebelumnya lokal http://127.0.0.1:20128, masih bisa dipilih di
// Provider AI) dan menyediakan endpoint kompatibel OpenAI:
//   GET  /v1/models           (WAJIB key untuk akses remote)
//   POST /v1/chat/completions (WAJIB Authorization: Bearer <key>)
//
// Jalur ini menggantikan Edge Function `mang-ai-chat` untuk chat,
// asisten, insight laporan, DAN scan struk (vision) — semuanya lewat
// model lokal milik user. Karena tidak ada EF, dua pekerjaan yang di
// server dilakukan EF dikerjakan di sini:
//   1. prompt receipt dirakit lokal (receiptSystemPrompt, kategori app)
//   2. keluaran model dinormalisasi jadi JSON ketat (normalizeReceiptContract)
// Port murni keduanya ada di `nine_prompts.dart`.
//
// Kunci API disimpan di Keystore (ai_key_store: ssr_nine_api_key),
// base + model di prefs. Kunci TIDAK PERNAH di-log.
// Throw [AiFailure] jujur (kode: empty | timeout | denied | server).

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_key_store.dart';
import 'ai_pii.dart';
import 'ai_soul.dart';
import 'firebase_ai_parser.dart' show AiFailure;
import 'fondasi_aman.dart';
import 'nine_prompts.dart';

/// Label provider untuk tracking riwayat/telemetri.
const nineProviderName = '9router';

const nineTimeout = aiChatAttemptTimeout;
const nineVisionTimeout = Duration(seconds: 120);

String _snip(String s, [int max = 200]) =>
    s.length <= max ? s : s.substring(0, max);

/// Pesan error ringkas dari body 9router (`{error:{message}}` /
/// `{message}` / `{error:"..."}`), fallback ke body mentah.
String _nineError(Object? body) {
  if (body is Map) {
    final err = body['error'];
    if (err is Map && err['message'] != null) return err['message'].toString();
    if (err is String && err.isNotEmpty) return err;
    if (body['message'] != null) return body['message'].toString();
  }
  if (body is String && body.isNotEmpty) return body;
  return '';
}

/// Teks balasan dari satu choice: content (String/list part), fallback
/// reasoning_content bila content kosong. Lihat [chatReplyText].
String _choiceText(Map<dynamic, dynamic> first) {
  final msg = first['message'];
  if (msg is! Map) return '';
  return chatReplyText(msg['content'], msg['reasoning_content']);
}

/// Chat lewat 9router lokal. [kind]: 'chat' | 'receipt' | 'quick'.
/// kind 'receipt' -> system prompt receipt dirakit dari [categories]
/// (default daftar bawaan), keluaran dinormalisasi ke JSON ketat
/// `{merchant,date,total,category,items[]}` — kontrak yang sama dengan
/// EF mang-ai-chat, jadi `parseReceiptScanJson` klien tak berubah.
Future<({String text, String provider})> aiChatViaNine(
  String prompt, {
  List<int>? imageBytes,
  String? mimeType,
  List<({bool mine, String text})>? history,
  String? dataContext,
  String? system,
  String kind = 'chat',
  List<String>? categories,
  Duration? timeout,
}) async {
  if (prompt.trim().isEmpty) {
    throw const AiFailure('empty', 'prompt kosong');
  }
  final key = await effectiveNineKey();
  if (key == null) {
    throw const AiFailure(
      'denied',
      '[9router] Belum ada API key 9router. Buka Provider AI untuk mengisi.',
    );
  }
  final base = await nineBaseUrl();
  final model = await nineModel();
  final hasImage = imageBytes != null && imageBytes.isNotEmpty;

  final isReceipt = kind == 'receipt';
  final cats = isReceipt
      ? (categories == null || categories.isEmpty
            ? defaultReceiptCategories
            : categories)
      : const <String>[];

  final sys = isReceipt
      ? receiptSystemPrompt(cats)
      : ((system != null && system.trim().isNotEmpty) ? system : aiSoul);

  // Messages API asli: riwayat sebagai role, bukan blok transkrip.
  final maskedHistory = [
    for (final h in (history ?? const <({bool mine, String text})>[]))
      (mine: h.mine, text: maskPii(h.text)),
  ];
  final messages = buildChatMessages(
    system: sys,
    userPrompt: maskPii(prompt),
    history: maskedHistory,
    dataContext: (dataContext ?? '').trim().isEmpty
        ? null
        : maskPii(dataContext!),
  );
  final Object userContent = hasImage
      ? <Map<String, dynamic>>[
          {'type': 'text', 'text': maskPii(prompt)},
          {
            'type': 'image_url',
            'image_url': {
              'url':
                  'data:${mimeType ?? 'image/jpeg'};base64,'
                  '${base64Encode(imageBytes)}',
            },
          },
        ]
      : maskPii(prompt);
  if (hasImage) {
    messages[messages.length - 1] = {'role': 'user', 'content': userContent};
  }

  final body = <String, dynamic>{
    'model': model,
    'messages': messages,
    'stream': false,
    // Rem panjang jawaban chat Asisten/Catat (bukan receipt vision).
    if (!isReceipt) 'max_tokens': aiAssistantMaxTokens,
  };

  final effectiveTimeout =
      timeout ?? (hasImage ? nineVisionTimeout : nineTimeout);
  final uri = Uri.parse('$base/v1/chat/completions');
  // Satu percobaan dicoba [_nineAttempt]; bila balasan kosong (model
  // reasoning combo menghabiskan budget tanpa konten, atau timeout
  // backend lambat) dicoba SEKALI lagi — combo fastest memang
  // failover antar-backend, percobaan kedua sering kena backend
  // sehat (bug Mang AI 2026-12-10). Kunci ditolak/login tidak diulang.
  // Chat teks: retry diam hanya gagal cepat (shouldRetryAiChat).
  // Receipt/vision: perilaku lama (satu retry) tidak diubah.
  final chatText = !isReceipt && !hasImage;
  bool canRetry(String code, String detail, int attempt, Stopwatch sw) =>
      chatText
          ? shouldRetryAiChat(
              code: code,
              detail: detail,
              attempt: attempt,
              elapsedSeconds: sw.elapsed.inSeconds)
          : attempt == 0;
  for (var attempt = 0; attempt < 2; attempt++) {
    final sw = Stopwatch()..start();
    try {
      final res = await http
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $key',
            },
            body: jsonEncode(body),
          )
          .timeout(effectiveTimeout);

      Object? decoded;
      try {
        decoded = jsonDecode(res.body);
      } catch (_) {
        decoded = res.body;
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const AiFailure(
          'denied',
          '[9router] API key ditolak. Periksa key di Provider AI.',
        );
      }
      if (res.statusCode == 429) {
        throw const AiFailure(
          'server',
          '[9router] Limit model tercapai, coba lagi nanti.',
        );
      }
      if (res.statusCode >= 400) {
        final msg = _nineError(decoded);
        throw AiFailure(
          'server',
          '[9router] HTTP ${res.statusCode}'
              '${msg.isEmpty ? '' : ': ${_snip(msg)}'}',
        );
      }
      if (decoded is! Map) {
        throw const AiFailure('server', '[9router] body bukan JSON.');
      }
      final choices = decoded['choices'];
      String text = '';
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map) text = _choiceText(first);
      }
      if (text.trim().isEmpty) {
        if (canRetry('server', 'kosong', attempt, sw)) continue;
        throw const AiFailure(
          'server',
          '[9router] AI tidak mengembalikan teks.',
        );
      }
      if (isReceipt) {
        text = normalizeReceiptContract(text, cats);
      } else {
        text = normalizeChatContract(text);
      }
      return (text: text, provider: nineProviderName);
    } on AiFailure catch (e) {
      // Kunci ditolak & limit tidak berubah oleh retry; selain itu
      // (body bukan JSON) percobaan kedua boleh dicoba.
      if (e.code == 'denied') rethrow;
      if (!canRetry(e.code, e.detail ?? '', attempt, sw)) rethrow;
      continue;
    } on TimeoutException {
      if (canRetry('timeout', '', attempt, sw)) continue;
      throw const AiFailure('timeout', '[9router] Timeout.');
    } on http.ClientException catch (e) {
      if (canRetry('server', e.message, attempt, sw)) continue;
      throw AiFailure(
        'server',
        '[9router] Tidak bisa menghubungi $base (${_snip(e.message)}).',
      );
    } catch (e) {
      if (canRetry('server', e.toString(), attempt, sw)) continue;
      throw AiFailure('server', '[9router] ${_snip(e.toString())}');
    }
  }
  // Tak terjangkau (loop selalu return/throw), tapi compiler butuh.
  throw const AiFailure('server', '[9router] AI tidak mengembalikan teks.');
}
