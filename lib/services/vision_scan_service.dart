import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/ai_quota.dart';
import 'package:ssr_space/services/ai_pii.dart';
import 'package:ssr_space/services/ai_cli_client.dart';
import 'package:ssr_space/services/ai_server_client.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/receipt_scan_service.dart';
import 'package:ssr_space/services/error_reporter.dart';
import 'package:ssr_space/services/receipt_currency.dart';
import 'package:ssr_space/services/receipt_parse.dart';
import 'package:ssr_space/services/receipt_scan_parse.dart';
import 'package:ssr_space/services/firebase_ai_parser.dart';
import 'package:ssr_space/services/nine_prompts.dart';
import 'package:ssr_space/utils/org_prefs.dart';

export 'package:image_picker/image_picker.dart' show ImageSource;

/// Gagal scan vision; [trKey] kunci strings, [detail] diagnostik.
class VisionScanException implements Exception {
  final String trKey;
  final String? detail;
  const VisionScanException(this.trKey, [this.detail]);
}

/// Byte foto struk terakhir jalur vision (batch 284 tahap D):
/// disimpan di memori selama alur scan hidup agar error bisa
/// "Coba Lagi" foto yang sama tanpa kamera/galeri ulang.
/// Dikosongkan pemanggil saat user keluar dari alur scan.
Uint8List? lastVisionPhotoBytes;

/// MIME foto di [lastVisionPhotoBytes].
String? lastVisionPhotoMime;

/// Kunci string catatan persetujuan upload foto struk ke AI (audit
/// P2-12). Teksnya di strings.dart `rcp_consent`; permukaan scan
/// menampilkannya sebelum user memilih sumber foto.
const receiptConsentKey = 'rcp_consent';

/// Kunci prefs: kirim teks OCR saja (tanpa foto) untuk scan struk.
/// Mengurangi PII (nomor kartu/nama/alamat) yang keluar device.
const receiptOcrOnlyPref = 'rcp_ocr_only';

/// True bila user memilih "teks saja, tanpa upload foto".
/// Default OFF (jalur vision foto). Fail-safe -> false.
Future<bool> receiptOcrOnly() async {
  try {
    return (await SharedPreferences.getInstance())
            .getBool(receiptOcrOnlyPref) ??
        false;
  } catch (_) {
    return false;
  }
}

Future<void> setReceiptOcrOnly(bool v) async {
  try {
    await (await SharedPreferences.getInstance())
        .setBool(receiptOcrOnlyPref, v);
  } catch (e) {
    // best-effort: gagal simpan pref = tetap jalur default (vision).
    debugPrint('setReceiptOcrOnly gagal: $e');
  }
}

/// Foto struk (kamera/galeri) -> Mang AI SERVER vision langsung
/// (model VL via Edge Function mang-ai-chat), TANPA OCR.
/// Gagal vision -> OCR lokal -> Mang AI server (teks), KECUALI [strictVision]
/// true (mode "AI Vision" eksplisit pilihan user): tanpa fallback diam-diam,
/// error vision dilempar apa adanya agar user tahu mode yang dipakai gagal.
/// File foto dihapus. Null = user batal.
/// Return [ReceiptData] + nama provider + kategori AI (untuk prefill form).
/// Hasil HANYA mengisi form; tidak ada simpan otomatis.
Future<({ReceiptData data, String provider, String? category})?> scanReceiptVision(
  ImageSource source, {
  bool strictVision = false,
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw const VisionScanException('rcp_fail');
  }
  final picker = ImagePicker();
  // Kecilkan dulu: sisi terpanjang ~1280px, JPEG kualitas 80
  // (cepat + hemat token, tanpa dependency baru).
  final shot = await picker.pickImage(
    source: source,
    maxWidth: 1280,
    maxHeight: 1280,
    imageQuality: 80,
  );
  if (shot == null) return null;
  final path = shot.path;
  try {
    final bytes = await File(path).readAsBytes();
    if (bytes.isEmpty) throw const VisionScanException('rcp_empty');
    final mime = path.toLowerCase().endsWith('.png')
        ? 'image/png'
        : 'image/jpeg';
    // Batch 284 tahap D: simpan byte foto untuk retry foto yang sama.
    lastVisionPhotoBytes = bytes;
    lastVisionPhotoMime = mime;
    return await scanReceiptVisionBytes(
      bytes,
      mimeType: mime,
      strictVision: strictVision,
    );
  } catch (e) {
    if (e is VisionScanException || e is AiFailure) rethrow;
    throw VisionScanException('rcp_fail', _snip(e.toString()));
  } finally {
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

/// Inti scan vision dari byte foto (dipisah dari picking agar retry
/// tahap D bisa memproses foto yang sama). [strictVision]: tanpa
/// fallback OCR diam-diam. Throw [VisionScanException] / [AiFailure]
/// seperti [scanReceiptVision].
Future<({ReceiptData data, String provider, String? category})>
    scanReceiptVisionBytes(
  List<int> bytes, {
  String mimeType = 'image/jpeg',
  bool strictVision = false,
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw const VisionScanException('rcp_fail');
  }
  try {
    final categories = appCategories.value;
    // Batch 284 tahap E: prompt receipt lengkap + daftar kategori
    // dirakit EF dari DB; klien mengirim prompt JSON ringkas TANPA
    // daftar kategori (scanReceiptJsonPrompt). 2.83.0+296: jalur
    // 9router merakit prompt receipt lokal dari [cats] (port EF).
    final system = scanReceiptJsonPrompt();
    final cats = receiptCategoriesFor(categories);

    // Gate kuota AI (entitlement Fase 1) HANYA untuk jalur AI
    // (vision langsung + OCR->AI di bawah). OCR on-device
    // (ocrBytesToText) tetap gratis tanpa batas; bila kuota mentok,
    // lempar sebelum model dipanggil (pemanggil petakan ke paywall).
    // Fail-open: server diam -> lolos.
    final orgId = await activeOrgId();
    if (!await aiQuotaAllows(orgId)) {
      throw const VisionScanException('q_ai_exceeded');
    }

    ReceiptScanResult? scanned;
    String? lastDetail;
    // Teks mentah terakhir (balasan model / OCR) — bahan deteksi mata
    // uang asing tahap B.
    var lastRaw = '';
    var usedProvider = serverProviderName;

    // Audit P2-12: preferensi "teks saja (tanpa foto)" — lewati
    // upload gambar, langsung jalur OCR->AI teks. Mode "AI Vision"
    // eksplisit (strictVision) tetap dihormati.
    final ocrOnly = await receiptOcrOnly();
    final skipVision = ocrOnly && !strictVision;

    // 1) Vision langsung via Mang AI server (model VL).
    if (!skipVision) {
      try {
        final r = await aiChatViaCli(
          'Uraikan struk pada gambar terlampir.',
          imageBytes: bytes,
          mimeType: mimeType,
          system: system,
          kind: 'receipt',
          categories: cats,
          // Struk 43 item -> JSON ribuan token; 30 dtk terlalu sempit.
          timeout: visionScanTimeout,
        );
        usedProvider = r.provider;
        lastRaw = r.text;
        // Tahap E: satu parser JSON (EF menormalisasi keluaran
        // model jadi JSON ketat; parser format baris dipensiunkan).
        scanned = parseReceiptScanJson(_stripFence(r.text), cats);
        if (scanned == null) {
          lastDetail = 'AI tidak mengembalikan data struk yang valid.';
        }
      } on AiFailure catch (e) {
        lastDetail = (e.detail ?? e.code).trim();
      } catch (e) {
        lastDetail = _snip(e.toString());
      }
    } else {
      lastDetail = 'Mode teks saja aktif (tanpa upload foto).';
    }

    // 2) OCR lokal -> Mang AI server (teks), untuk model yang buta gambar.
    // Dilewati bila strictVision: user memilih "AI Vision" eksplisit, jadi
    // kegagalan vision dilaporkan jujur tanpa pindah mode diam-diam.
    if (scanned == null && !strictVision) {
      try {
        final ocr = await ocrBytesToText(bytes);
        if (ocr.trim().isNotEmpty) {
          final r = await aiChatViaCli(
            // Batch 281D tahap 4: teks OCR dimasking dulu
            // (nomor kartu di struk); nominal struk tak tersentuh pola.
            // Batch 284 tahap E: hanya teks OCR yang dikirim —
            // prompt receipt dirakit EF (kategori dari DB), bukan
            // disuntikkan klien per scan.
            'TEKS OCR STRUK:\n${maskPii(ocr.length <= 4000 ? ocr : ocr.substring(0, 4000))}',
            system: system,
            kind: 'receipt',
            categories: cats,
          );
          usedProvider = r.provider;
          lastRaw = '$ocr\n${r.text}';
          // Tahap E: satu parser JSON (sama seperti jalur vision).
          scanned = parseReceiptScanJson(_stripFence(r.text), cats);
          if (scanned == null) {
            lastDetail = 'AI tidak mengembalikan data struk yang valid.';
          }
        }
      } on AiFailure catch (e) {
        lastDetail = (e.detail ?? e.code).trim();
      } catch (e) {
        lastDetail = _snip(e.toString());
      }
    }

    if (scanned == null) {
      throw VisionScanException(
          'rcp_fail', (lastDetail ?? 'Struk tak terbaca.').trim());
    }
    // Sukses AI -> catat satu pemakaian kuota (fail-silent).
    // Jalur server sudah dicatat EF per panggilan (+367).
    if (orgId.isNotEmpty && await aiShouldRecordUsage(usedProvider)) {
      unawaited(recordAiUse(orgId, 'receipt'));
    }
    final s = scanned;
    // Kategori hasil AI dipetakan ke daftar app user (bisa saja model
    // memilih kategori di luar daftar app saat daftar kustom).
    String outCategory = s.category;
    if (!categories.any(
        (c) => c.trim().toLowerCase() == s.category.toLowerCase())) {
      outCategory = categories.contains('Lainnya')
          ? 'Lainnya'
          : (categories.isEmpty ? s.category : categories.first);
    }
    // Batch 284 tahap B: deteksi mata uang asing dari teks mentah;
    // konversi ke IDR dikerjakan pemanggil (applyFxConversion) agar
    // kurs + hasil konversi tampil di sheet review.
    final fxCode = detectReceiptCurrency(lastRaw);
    // Teks detail gaya struk -> disimpan sebagai catatan transaksi
    // (terlihat lengkap di detail transaksi).
    final detailText = receiptDetailText(s);
    // Petakan item vision -> lineItems agar ReceiptResultSheet menampilkan
    // replika struk lengkap (nama + qty + harga per baris).
    final lineItems = <ReceiptItem>[
      for (final it in s.items)
        ReceiptItem(
          name: it.name,
          qty: it.qty,
          price: it.price.toDouble(),
          suspicious: it.price > s.total,
        ),
    ];
    return (
      data: ReceiptData(
        amount: s.total.toDouble(),
        date: DateTime.tryParse(s.date),
        merchant: s.merchant,
        items: [for (final it in s.items) it.name],
        lineItems: lineItems,
        confident: true,
        detailText: detailText,
        fxCurrency: fxCode,
        fxOriginal: fxCode == null ? null : s.total.toDouble(),
      ),
      provider: usedProvider,
      category: outCategory,
    );
  } catch (e, st) {
    if (e is VisionScanException || e is AiFailure) rethrow;
    unawaited(ErrorReporter.capture(e, st, context: 'vision_scan'));
    var detail = e.toString();
    if (detail.length > 220) detail = detail.substring(0, 220);
    throw VisionScanException('rcp_fail', detail);
  }
}

/// Buang pagar markdown bila model membungkus JSON.
String _stripFence(String s) {
  var t = s.trim();
  t = t.replaceAll(RegExp(r'^```(json)?\s*'), '');
  t = t.replaceAll(RegExp(r'\s*```$'), '');
  return t;
}

String _snip(String s, [int max = 220]) =>
    s.length <= max ? s : s.substring(0, max);
