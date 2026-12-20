import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/org_prefs.dart';
import 'ai_key_store.dart';
import 'ai_soul.dart' show chatReplyText;
import 'quick_input_parse.dart';
import 'supabase_config.dart';

// Hasil akhir suara via model AI (hybrid 2.88.14+334): rekaman WAV
// dikirim SEKALI saat user tap Stop & Proses, part `input_audio`
// format OpenAI-compatible. Sejak +365 dua jalur model SAMA
// (sb/google/gemini-3.5-flash-lite): provider server lewat Edge
// Function mang-ai-chat kind 'voice' (tanpa kunci manual, kuota
// plan berlaku) dan provider 9router kunci sendiri. Provider Zen
// jatuh ke hasil on-device id-ID (lihat chooseVoiceResult).
// Semua kegagalan = null, tak pernah throw, supaya fallback
// selalu menutupinya. Audio tidak disimpan dan tidak pernah di-log.

/// Hasil urai AI yang sudah divalidasi keras di klien.
class VoiceAiResult {
  final String transcript;
  final double amount;
  final String type; // 'in' | 'out'
  final String? category;
  final String? walletName;
  final String title;

  const VoiceAiResult({
    required this.transcript,
    required this.amount,
    required this.type,
    this.category,
    this.walletName,
    required this.title,
  });
}

String? _matchExact(String? value, List<String> options) {
  final v = value?.trim().toLowerCase();
  if (v == null || v.isEmpty) return null;
  for (final o in options) {
    if (o.trim().toLowerCase() == v) return o;
  }
  return null;
}

double? _amountOf(Object? raw) {
  double? v;
  if (raw is num) {
    v = raw.toDouble();
  } else if (raw is String) {
    v = double.tryParse(raw.replaceAll(RegExp(r'[^0-9.]'), ''));
  }
  if (v == null || v <= 0 || v > 1000000000000) return null;
  return v;
}

/// Validasi JSON keluaran model. Murni (tanpa jaringan) supaya bisa
/// dites: amount harus angka > 0, type in/out (masuk/keluar
/// diterima), kategori/dompet hanya lolos bila persis ada di daftar
/// user (selain itu null, bukan karangan model). JSON boleh
/// dibungkus prosa/fence — objek {...} pertama yang diambil.
VoiceAiResult? parseVoiceAiJson(
  String raw, {
  required List<String> categories,
  required List<String> wallets,
}) {
  final start = raw.indexOf('{');
  final end = raw.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(raw.substring(start, end + 1));
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final amount = _amountOf(decoded['amount']);
  if (amount == null) return null;
  final rawType = '${decoded['type'] ?? ''}'.trim().toLowerCase();
  final type = switch (rawType) {
    'in' || 'masuk' || 'pemasukan' => 'in',
    'out' || 'keluar' || 'pengeluaran' => 'out',
    _ => null,
  };
  if (type == null) return null;
  final transcript = '${decoded['transcript'] ?? ''}'.trim();
  var title = '${decoded['title'] ?? ''}'.trim();
  if (title.length > 80) title = title.substring(0, 80).trim();
  final category = _matchExact(decoded['category']?.toString(), categories);
  if (title.isEmpty) title = category ?? transcript;
  return VoiceAiResult(
    transcript: transcript,
    amount: amount,
    type: type,
    category: category,
    walletName: _matchExact(decoded['wallet']?.toString(), wallets),
    title: title,
  );
}

/// Pilih hasil final hybrid. Murni: AI valid menang; JSON AI rusak
/// tapi transkrip AI ada -> parse lokal transkrip itu (sumber tetap
/// AI); selain itu parse lokal hasil on-device (sumber perangkat).
/// Null bila tak ada yang terurai sama sekali.
({QuickInput q, String title, String source})? chooseVoiceResult({
  required VoiceAiResult? ai,
  required String heard,
  required List<String> categories,
  required List<String> wallets,
}) {
  if (ai != null) {
    return (
      q: QuickInput(
        amount: ai.amount,
        type: ai.type,
        category: ai.category,
        walletName: ai.walletName,
        note: ai.title,
      ),
      title: ai.title,
      source: 'ai',
    );
  }
  return null;
}

/// Transkrip AI saja (JSON rusak) tetap lebih baik dari tebakan
/// on-device: parse lokal teksnya. Dipisah agar chooseVoiceResult
/// tetap sederhana untuk jalur utama; pemanggil memakai ini bila
/// [parseVoiceAiJson] null tapi model sempat menjawab teks.
({QuickInput q, String title, String source})? chooseVoiceFallback({
  required String aiTranscript,
  required String heard,
  required List<String> categories,
  required List<String> wallets,
}) {
  final aiText = normalizeSpoken(aiTranscript);
  if (aiText.isNotEmpty) {
    final q = parseQuickInput(aiText, categories: categories, wallets: wallets);
    if (q != null) {
      return (
        q: q,
        title: q.note.isNotEmpty ? q.note : (q.category ?? ''),
        source: 'ai',
      );
    }
  }
  final heardText = normalizeSpoken(heard);
  if (heardText.isEmpty) return null;
  final q = parseQuickInput(
    heardText,
    categories: categories,
    wallets: wallets,
  );
  if (q == null) return null;
  return (
    q: q,
    title: q.note.isNotEmpty ? q.note : (q.category ?? ''),
    source: 'device',
  );
}

String voiceAiPrompt({
  required List<String> categories,
  required List<String> wallets,
}) {
  return 'Dengarkan audio Bahasa Indonesia ini: user menyebutkan satu '
      'transaksi keuangan. Balas HANYA satu objek JSON tanpa teks lain, '
      'format persis: {"transcript":"...","amount":25000,"type":"out",'
      '"category":"Makanan","wallet":"GoPay","title":"makan siang"}. '
      'amount = nominal rupiah sebagai angka (dua puluh lima ribu = 25000, '
      'lima juta = 5000000). type "in" untuk uang masuk/gaji/terima, '
      '"out" untuk belanja/bayar/keluar. category HARUS salah satu dari: '
      '${categories.join(', ')} — atau null bila tak cocok. wallet HARUS '
      'salah satu dari: ${wallets.isEmpty ? '(tidak ada)' : wallets.join(', ')} '
      '— atau null bila tak disebut/tak cocok. title = ringkasan pendek '
      'transaksinya. transcript = kata-kata user apa adanya.';
}

/// Kirim WAV ke model AI: jalur server (tanpa kunci) atau 9router
/// kunci sendiri. Null bila provider Zen, tak ada kunci manual,
/// jaringan/timeout/HTTP gagal, kuota habis, atau jawaban tak
/// valid — pemanggil jatuh ke on-device.
/// [onRawText] menerima teks mentah model (untuk parse lokal
/// transkrip bila JSON-nya rusak); tak pernah di-log di sini.
Future<VoiceAiResult?> aiVoiceParse({
  required List<int> wavBytes,
  required List<String> categories,
  required List<String> wallets,
  void Function(String rawText)? onRawText,
}) async {
  try {
    if (wavBytes.length < 8000) return null;
    final provider = await aiEffectiveProviderId();
    if (provider != 'nine' && provider != 'server') return null;
    final messages = <Map<String, dynamic>>[
        {
          'role': 'system',
          'content':
              'Kamu pengurai transaksi dari suara Bahasa Indonesia. '
              'Jawab hanya JSON ketat sesuai instruksi user.',
        },
        {
          'role': 'user',
          'content': [
            {
              'type': 'text',
              'text': voiceAiPrompt(categories: categories, wallets: wallets),
            },
            {
              'type': 'input_audio',
              'input_audio': {'data': base64Encode(wavBytes), 'format': 'wav'},
            },
          ],
        },
    ];
    String text = '';
    if (provider == 'server') {
      // Jalur server: EF mang-ai-chat kind 'voice', JWT + kuota,
      // model sama, tanpa kunci manual.
      final orgId = await activeOrgId();
      if (orgId.isEmpty) return null;
      final res = await SupabaseConfig.client.functions
          .invoke('mang-ai-chat', body: {
            'org_id': orgId,
            'kind': 'voice',
            'messages': messages,
            'max_tokens': 600,
          })
          .timeout(const Duration(seconds: 25));
      final d = res.data;
      if (d is Map && d['text'] is String) text = d['text'] as String;
    } else {
      final key = await effectiveNineKey();
      if (key == null) return null;
      final base = await nineBaseUrl();
      final model = await nineModel();
      final res = await http
          .post(
            Uri.parse('$base/v1/chat/completions'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $key',
            },
            body: jsonEncode(<String, dynamic>{
              'model': model,
              'stream': false,
              'max_tokens': 600,
              'messages': messages,
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map) return null;
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) return null;
      final first = choices.first;
      if (first is! Map) return null;
      final msg = first['message'];
      if (msg is! Map) return null;
      text = chatReplyText(msg['content'], msg['reasoning_content']);
    }
    if (text.trim().isEmpty) return null;
    onRawText?.call(text);
    return parseVoiceAiJson(text, categories: categories, wallets: wallets);
  } catch (_) {
    return null;
  }
}

/// Ambil field transcript dari teks model walau JSON keseluruhan
/// rusak (untuk parse lokal cadangan). Murni.
String extractVoiceTranscript(String raw) {
  final m = RegExp(r'"transcript"\s*:\s*"((?:[^"\\]|\\.)*)"').firstMatch(raw);
  if (m == null) return '';
  try {
    return (jsonDecode('"${m.group(1)}"') as String).trim();
  } catch (_) {
    return m.group(1)!.trim();
  }
}
