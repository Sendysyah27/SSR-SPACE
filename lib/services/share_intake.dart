import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/screens/lainnya/nfc_cards_screen.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/catat_link.dart';
import 'package:ssr_space/services/nfc_diag.dart';
import 'package:ssr_space/services/nfc_scan_link.dart';
import 'package:ssr_space/services/quick_link.dart';
import 'package:ssr_space/services/receipt_kind.dart';
import 'package:ssr_space/services/receipt_parse.dart';
import 'package:ssr_space/services/receipt_scan_service.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/ollo_entry_sheet.dart';
import 'package:ssr_space/widgets/entry/voice_draft_sheet.dart';
import 'package:ssr_space/widgets/tx_input_sheet.dart';

// Deep-link quick-entry + share-gambar intake (Fase 2 widget suite).
//
// Pembagian tugas dingin/hangat: splash hanya MENITIPKAN (stashCold:
// initial link + initial media -> antrean prefs); MainShell yang
// MENGONSUMSI (consumeAll: bingkai pertama + tiap resume) lalu membuka
// sheet. Alasan: context splash mati setelah pushReplacement, jadi sheet
// tak bisa dibuka dari sana. Satu-satunya titik consume->sheet = consumeAll.

/// Kunci antrean path gambar share (milik Task 3, bukan Task 1).
const _shareKey = 'pending_share_image';
const _shareMoreKey = 'pending_share_more';

/// Pilih gambar pertama dari daftar share (Dart murni, testable).
/// Kosong -> (null, false); 1 -> (itu, false); N -> (pertama, true).
({String? first, bool hadMore}) pickFirstImage(List<String> paths) {
  if (paths.isEmpty) return (first: null, hadMore: false);
  return (first: paths.first, hadMore: paths.length > 1);
}

/// Titip path gambar share ke prefs (mis. terkunci/belum siap).
/// Foto milik app pengirim: tak pernah dihapus/diutak-atik di sini.
Future<void> queueSharePath(String path, {bool hadMore = false}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_shareKey, path);
  await prefs.setBool(_shareMoreKey, hadMore);
}

/// Ambil antrean share + hapus (single-take).
/// [wasQueued] true + [path] null = berkas hilang sesudah diantre ->
/// hanguskan (pemanggil snackbar jujur). Tak pernah melempar.
Future<({String? path, bool hadMore, bool wasQueued})> takeSharePath() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_shareKey);
    if (path == null || path.isEmpty) {
      return (path: null, hadMore: false, wasQueued: false);
    }
    final hadMore = prefs.getBool(_shareMoreKey) ?? false;
    await prefs.remove(_shareKey);
    await prefs.remove(_shareMoreKey);
    if (!await File(path).exists()) {
      return (path: null, hadMore: false, wasQueued: true);
    }
    return (path: path, hadMore: hadMore, wasQueued: true);
  } catch (_) {
    return (path: null, hadMore: false, wasQueued: false);
  }
}

/// OCR gratis (ML Kit on-device) dari path berkas yang sudah ada.
/// Tanpa picker, tanpa upload, TANPA hapus berkas. AI-fallback bukan di
/// sini: tombol scan di sheet tetap menyediakan jalur AI berkuota.
/// Batas ukuran file share-intent (NICE-TO-HAVE #N11): cegah OOM baca
/// file raksasa dari aplikasi luar ke memori.
const shareIntakeMaxBytes = 25 * 1024 * 1024;

Future<ReceiptData> scanSharedFile(String path) async {
  final f = File(path);
  if (await f.length() > shareIntakeMaxBytes) {
    throw const ReceiptScanException('rcp_too_big');
  }
  final bytes = await f.readAsBytes();
  if (bytes.isEmpty) throw const ReceiptScanException('rcp_empty');
  final text = await ocrBytesToText(bytes);
  lastRawOcrText = text;
  if (text.trim().isEmpty) throw const ReceiptScanException('rcp_empty');
  return parseReceipt(text);
}

/// tr() dengan fallback Indonesia: kunci Task-5 yang belum didefinisikan
/// mengembalikan nama kunci apa adanya (lihat strings.dart tr) — fallback
/// menjaga copy tetap manusiawi sampai Task 5 tiba.
String _t(String key, String fallback) {
  final s = tr(key);
  return s == key ? fallback : s;
}

void _snack(BuildContext context, String msg) {
  try {
    if (!context.mounted || msg.trim().isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  } catch (_) {}
}

/// Antre ulang tanpa context (cabang tak-mounted). Tak pernah melempar.
Future<bool> _requeueType(String type, bool saved) async {
  try {
    await queuePending(type);
  } catch (_) {}
  return saved;
}

/// Antre ulang path share tanpa context. Tak pernah melempar.
Future<bool> _requeueShare(String path, bool hadMore, bool saved) async {
  try {
    await queueSharePath(path, hadMore: hadMore);
  } catch (_) {}
  return saved;
}

/// Wiring deep-link + share-intake. Semua entry fail-silent ke pemanggil
/// (snackbar jujur hanya untuk kejadian yang perlu diketahui user).
class ShareIntake {
  static bool _busy = false;
  static StreamSubscription<Uri>? _linkSub;
  static StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  /// Probe kunci: diset MainShell (pemilik SessionService). True =
  /// relock tertunda -> jalur terkunci (antre, jangan buka sheet).
  /// Default false (fail-open seperti sebelumnya bila tak diset).
  static bool Function() isLocked = () => false;

  /// Dingin (dipanggil splash _boot): initial link -> antre; initial
  /// media -> antre path pertama. Tanpa UI, tanpa sheet. Tak melempar.
  static Future<void> stashCold() async {
    try {
      final uri = await AppLinks().getInitialLink();
      if (uri != null) {
        // +355: parseCatatLink kini mencakup quick-entry + nfc-scan;
        // antre SATU jalur saja (catat) agar sheet tak terbuka ganda.
        final catat = parseCatatLink(uri);
        if (catat != null) {
          try {
            await queuePendingCatat(catat);
          } catch (_) {}
        }
        if (catat == null && isNfcScanLink(uri)) {
          nfcDiag('stash-nfc');
          try {
            await queuePendingNfcScan();
          } catch (e) {
            // best-effort: stash dingin tak melempar; gagal antre = tap hilang.
            debugPrint('antre nfc-scan (cold) gagal: $e');
          }
        }
      }
    } catch (_) {}
    try {
      final files = await ReceiveSharingIntent.instance.getInitialMedia();
      final picked = pickFirstImage([for (final f in files) f.path]);
      if (picked.first != null && picked.first!.isNotEmpty) {
        try {
          await queueSharePath(picked.first!, hadMore: picked.hadMore);
        } catch (_) {}
      }
      try {
        await ReceiveSharingIntent.instance.reset();
      } catch (_) {}
    } catch (_) {}
  }

  /// Hangat: dengar deep-link + share selama MainShell hidup.
  /// [context] milik MainShell (stabil lintas resume; diganti saat ganti
  /// workspace karena MainShell baru attach ulang). Tak melempar.
  static void attachWarm(BuildContext context) {
    detachWarm();
    try {
      _linkSub = AppLinks().uriLinkStream.listen(
        (uri) {
          if (!context.mounted) return;
          unawaited(handleLink(context, uri));
        },
        onError: (_) {},
      );
    } catch (_) {}
    try {
      _mediaSub = ReceiveSharingIntent.instance.getMediaStream().listen(
        (files) {
          if (!context.mounted) return;
          unawaited(handleMedia(context, [for (final f in files) f.path]));
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Lepas langganan hangat (MainShell dispose / sebelum attach ulang).
  static void detachWarm() {
    try {
      _linkSub?.cancel();
    } catch (_) {}
    _linkSub = null;
    try {
      _mediaSub?.cancel();
    } catch (_) {}
    _mediaSub = null;
  }

  /// Deep-link hangat: siap -> sheet langsung; belum siap (keluar/belum
  /// workspace/terkunci) -> antre + snackbar jujur. Asing -> diam.
  static Future<void> handleLink(BuildContext context, Uri uri) async {
    final catat = parseCatatLink(uri);
    if (catat != null) {
      // Terkunci -> antre + snackbar jujur (jangan buka suara/scan).
      if (isLocked()) {
        try {
          await queuePendingCatat(catat);
        } catch (_) {}
        if (!context.mounted) return;
        _snack(
          context,
          _t('wg_locked_queued', 'Terkunci — antrean dibuka setelah unlock.'),
        );
        return;
      }
      final catatReady = await _ready();
      if (catatReady && !_busy) {
        if (!context.mounted) return;
        await _openCatat(context, catat);
        return;
      }
      try {
        await queuePendingCatat(catat);
      } catch (_) {}
      if (!context.mounted) return;
      _snack(
        context,
        _t('wg_locked_queued', 'Belum siap — antrean dibuka setelah siap.'),
      );
      return;
    }
    if (isNfcScanLink(uri)) {
      nfcDiag('handle-nfc');
      // Terkunci -> antre + snackbar jujur (jangan buka layar NFC).
      if (isLocked()) {
        try {
          await queuePendingNfcScan();
        } catch (e) {
          // best-effort: antre gagal = tap hilang; snackbar tetap jujur.
          debugPrint('antre nfc-scan (terkunci) gagal: $e');
        }
        if (!context.mounted) return;
        _snack(
          context,
          _t('wg_locked_queued', 'Terkunci — antrean dibuka setelah unlock.'),
        );
        return;
      }
      final nfcReady = await _ready();
      // Sibuk (sheet lain terbuka) -> antre juga: single-slot, latest wins.
      if (nfcReady && !_busy) {
        if (!context.mounted) return;
        await _openNfc(context);
        return;
      }
      try {
        await queuePendingNfcScan();
      } catch (e) {
        // best-effort: antre gagal = tap hilang; snackbar tetap jujur.
        debugPrint('antre nfc-scan (belum siap) gagal: $e');
      }
      if (!context.mounted) return;
      _snack(
        context,
        _t('wg_locked_queued', 'Belum siap — antrean dibuka setelah siap.'),
      );
      return;
    }
    final type = parseQuickLink(uri);
    if (type == null) return;
    // Terkunci -> antre + snackbar jujur (jangan buka sheet).
    if (isLocked()) {
      try {
        await queuePending(type);
      } catch (_) {}
      if (!context.mounted) return;
      _snack(
        context,
        _t('wg_locked_queued', 'Terkunci — antrean dibuka setelah unlock.'),
      );
      return;
    }
    final ready = await _ready();
    // Sibuk (sheet lain terbuka) -> antre juga: single-slot, latest wins.
    // Pengecekan sinkron -> atomik menuju _openQuick (tanpa await di
    // antaranya), jadi false dari _openQuick = batal user, bukan balapan.
    if (ready && !_busy) {
      if (!context.mounted) return;
      await _openQuick(context, type);
      return;
    }
    try {
      await queuePending(type);
    } catch (_) {}
    if (!context.mounted) return;
    _snack(
      context,
      _t('wg_locked_queued', 'Belum siap — antrean dibuka setelah siap.'),
    );
  }

  /// Share hangat: gambar pertama -> scan -> prefill sheet (tanpa
  /// auto-save); belum siap -> antre path + snackbar jujur.
  static Future<void> handleMedia(
    BuildContext context,
    List<String> paths,
  ) async {
    final picked = pickFirstImage(paths);
    if (picked.first == null || picked.first!.isEmpty) return;
    try {
      await ReceiveSharingIntent.instance.reset();
    } catch (_) {}
    // Terkunci -> antre path + snackbar jujur (jangan scan/buka sheet).
    if (isLocked()) {
      try {
        await queueSharePath(picked.first!, hadMore: picked.hadMore);
      } catch (_) {}
      if (!context.mounted) return;
      _snack(
        context,
        _t('wg_locked_queued', 'Terkunci — antrean dibuka setelah unlock.'),
      );
      return;
    }
    if (!await _ready()) {
      try {
        await queueSharePath(picked.first!, hadMore: picked.hadMore);
      } catch (_) {}
      if (!context.mounted) return;
      _snack(
        context,
        _t('wg_locked_queued', 'Belum siap — antrean dibuka setelah siap.'),
      );
      return;
    }
    // Sama seperti handleLink: sibuk -> antre (bukan hilang).
    if (_busy) {
      try {
        await queueSharePath(picked.first!, hadMore: picked.hadMore);
      } catch (_) {}
      return;
    }
    if (!context.mounted) return;
    await _openShare(context, picked.first!, hadMore: picked.hadMore);
  }

  /// Konsumsi antrean (bingkai pertama MainShell + tiap resume):
  /// quick-entry dulu, lalu share-gambar. True bila ada sheet tersimpan
  /// (pemanggil muat ulang). Tanpa sheet ganda ([_busy] guard).
  static Future<bool> consumeAll(BuildContext context) async {
    var saved = false;
    // Tak pernah buang antrean diam-diam: terkunci/sibuk -> keluar awal
    // (antrean utuh); kalah balapan tengah-jalan -> antre ulang di bawah.
    if (isLocked() || _busy) return false;
    if (!await _ready()) return false;
    String? type;
    try {
      type = await takePending();
    } catch (_) {}
    if (type != null && type.isNotEmpty) {
      // Shell mati sesudah ambil: kembalikan via helper tanpa-context
      // (guard bare agar lint mounted-check mengenalinya).
      if (!context.mounted) return _requeueType(type, saved);
      var opened = false;
      if (!_busy) opened = await _openQuick(context, type);
      if (opened) {
        saved = true;
      } else if (_busy || !context.mounted) {
        // Kalah balapan dgn sheet lain / shell mati: kembalikan antrean.
        // Batal user / gagal buka (_busy false + mounted) = hangus benar.
        try {
          await queuePending(type);
        } catch (_) {}
      }
      if (!context.mounted) return saved;
    }
    var nfcPending = false;
    try {
      nfcPending = await takePendingNfcScan();
      nfcDiag(nfcPending ? 'consume-take-yes' : 'consume-take-no');
    } catch (e) {
      // best-effort: baca antre gagal = anggap tak ada (fail-soft).
      debugPrint('ambil antre nfc-scan gagal: $e');
    }
    if (nfcPending) {
      // Shell mati sesudah ambil: kembalikan antrean (pending sudah
      // terambil, jangan hilang diam-diam).
      if (!context.mounted) {
        try {
          await queuePendingNfcScan();
        } catch (e) {
          // best-effort: antre ulang gagal = tap hilang saat shell mati.
          debugPrint('antre ulang nfc-scan (shell mati) gagal: $e');
        }
        return saved;
      }
      var nfcOpened = false;
      if (!_busy) nfcOpened = await _openNfc(context);
      if (nfcOpened) {
        saved = true;
      } else if (_busy || !context.mounted) {
        // Kalah balapan dgn sheet lain / shell mati: kembalikan antrean.
        try {
          await queuePendingNfcScan();
        } catch (e) {
          // best-effort: antre ulang gagal = tap hilang saat kalah balapan.
          debugPrint('antre ulang nfc-scan (kalah balapan) gagal: $e');
        }
      }
      if (!context.mounted) return saved;
    }
    String? catatPending;
    try {
      catatPending = await takePendingCatat();
    } catch (_) {}
    if (catatPending != null) {
      if (!context.mounted) {
        try {
          await queuePendingCatat(catatPending);
        } catch (_) {}
        return saved;
      }
      var catatOpened = false;
      if (!_busy) catatOpened = await _openCatat(context, catatPending);
      if (catatOpened) {
        saved = true;
      } else if (_busy || !context.mounted) {
        try {
          await queuePendingCatat(catatPending);
        } catch (_) {}
      }
      if (!context.mounted) return saved;
    }
    final share = await takeSharePath();
    if (!share.wasQueued) return saved;
    if (share.path == null) {
      // Berkas hilang sesudah diantre -> hanguskan + jujur (tanpa antre
      // ulang: path mati akan gagal lagi tiap resume).
      if (!context.mounted) return saved;
      _snack(context, tr('rcp_empty'));
      return saved;
    }
    if (!context.mounted) return _requeueShare(share.path!, share.hadMore, saved);
    var shareOpened = false;
    if (!_busy) {
      shareOpened = await _openShare(
        context,
        share.path!,
        hadMore: share.hadMore,
      );
    }
    if (shareOpened) {
      saved = true;
    } else if (_busy || !context.mounted) {
      try {
        await queueSharePath(share.path!, hadMore: share.hadMore);
      } catch (_) {}
    }
    return saved;
  }

  /// Siap konsumsi: sesi login + workspace aktif ada. Terkunci tak dicek
  /// di sini: pemanggil (init/resume MainShell) berjalan sesudah unlock.
  static Future<bool> _ready() async {
    var loggedIn = false;
    try {
      loggedIn = SupabaseConfig.client.auth.currentSession != null;
    } catch (_) {}
    if (!loggedIn) return false;
    try {
      if ((await activeOrgId()).isEmpty) return false;
    } catch (_) {
      return false;
    }
    return quickLinkReady(loggedIn: true, hasOrg: true, locked: false);
  }

  static Future<bool> _openQuick(BuildContext context, String type) async {
    if (_busy || !context.mounted) return false;
    _busy = true;
    try {
      return await openTxInputSheet(context, initialType: type);
    } catch (_) {
      return false;
    } finally {
      _busy = false;
    }
  }

  /// Buka mode catat cepat: suara = alur asisten suara existing
  /// (openOlloVoiceFlow, rekaman-saja +336), scan = entry sheet
  /// existing dengan autoScan (dialog sumber -> scan struk).
  /// Persis pemanggilan tombol Aksi Cepat di MainShell.
  static Future<bool> _openCatat(
    BuildContext context,
    String action,
  ) async {
    if (_busy || !context.mounted) return false;
    _busy = true;
    try {
      switch (action) {
        case catatActionVoice:
          return await openOlloVoiceFlow(context);
        case catatActionScan:
          await showOlloEntrySheet(context, autoScan: true);
          return true;
        case catatActionNfc:
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const NfcCardsScreen(autoScan: true),
            ),
          );
          return true;
        default: // out | in | transfer (+355)
          return await openTxInputSheet(context, initialType: action);
      }
    } catch (_) {
      return false;
    } finally {
      _busy = false;
    }
  }

  static Future<bool> _openNfc(BuildContext context) async {
    if (_busy || !context.mounted) return false;
    _busy = true;
    try {
      nfcDiag('open-nfc-push');
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const NfcCardsScreen(autoScan: true),
        ),
      );
      nfcDiag('open-nfc-popped');
      return true;
    } catch (e) {
      debugPrint('nfc open: $e');
      return false;
    } finally {
      _busy = false;
    }
  }

  static Future<bool> _openShare(
    BuildContext context,
    String path, {
    required bool hadMore,
  }) async {
    if (_busy || !context.mounted) return false;
    _busy = true;
    try {
      ReceiptData data;
      try {
        data = await scanSharedFile(path);
      } on ReceiptScanException catch (e) {
        if (!context.mounted) return false;
        _snack(context, tr(e.trKey));
        return false;
      } catch (_) {
        if (!context.mounted) return false;
        _snack(context, tr('rcp_fail'));
        return false;
      }
      if (!context.mounted) return false;
      if (hadMore) {
        _snack(
          context,
          _t(
            'wg_share_first',
            'Hanya gambar pertama yang diproses.',
          ),
        );
      }
      final hasAmount = data.amount != null && data.amount! > 0;
      final note = receiptNote(data);
      final ok = await openTxInputSheet(
        context,
        initialType: 'out',
        initialAmountIdr: hasAmount ? data.amount : null,
        initialCategory: suggestReceiptCategory(
          merchant: data.merchant,
          items: data.items,
          raw: lastRawOcrText,
          categories: appCategories.value,
        ),
        initialNote: note.trim().isEmpty ? null : note,
      );
      // Parsed tapi tanpa total: sheet tetap dibuka (catatan+kategori
      // terisi), beri tahu jujur sesudahnya.
      if (!context.mounted) return ok;
      if (!hasAmount) _snack(context, tr('rcp_partial'));
      return ok;
    } finally {
      _busy = false;
    }
  }
}
