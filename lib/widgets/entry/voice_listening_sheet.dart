import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/quick_input_parse.dart';
import 'package:ssr_space/services/voice_native.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/voice_draft_sheet.dart';

/// Bottom sheet dengar suara gaya Ollo. Dibuka -> langsung mulai listening
/// memakai [VoiceNative] + parser existing (tanpa ubah recognition/parsing).
/// Stop & Proses -> parse -> kembalikan [VoiceDraft]; gagal -> pesan error +
/// tombol Coba Lagi.
Future<VoiceDraft?> showVoiceListeningSheet(BuildContext context) {
  return showModalBottomSheet<VoiceDraft?>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    builder: (_) => const _VoiceListeningSheet(),
  );
}

enum _Phase { init, listening, error }

class _VoiceListeningSheet extends StatefulWidget {
  const _VoiceListeningSheet();

  @override
  State<_VoiceListeningSheet> createState() => _VoiceListeningSheetState();
}

class _VoiceListeningSheetState extends State<_VoiceListeningSheet>
    with SingleTickerProviderStateMixin {
  final _voice = VoiceNative();
  _Phase _phase = _Phase.init;
  String _errKey = '';
  final _caption = VoiceCaptionState();
  // Diagnostik error terakhir (kode recognizer + fase + locale coba);
  // _errOffline hanya petunjuk tampilan, BUKAN gerbang mulai.
  String _errCode = '';
  String _errPhase = '';
  String _lastLocale = 'default';
  bool _errOffline = false;
  List<String> _walletNames = const [];
  bool _busy = false;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _prepare();
  }

  @override
  void dispose() {
    _voice.stop();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    try {
      final orgId = await activeOrgId();
      if (orgId.isNotEmpty) {
        final ws = await WalletService().list(orgId);
        _walletNames = ws.map((w) => w.name).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    PermissionStatus st;
    try {
      st = await Permission.microphone.request();
    } catch (_) {
      if (mounted) _fail('vc_error', phase: 'izin');
      return;
    }
    if (!mounted) return;
    if (!st.isGranted) {
      _fail('vc_denied', phase: 'izin');
      return;
    }
    final ok = await _voice.isAvailable();
    if (!mounted) return;
    if (!ok) {
      _fail('vc_error', phase: 'init');
      return;
    }
    _startListening();
  }

  Future<void> _startListening() async {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.listening;
      _errKey = '';
      _caption.reset();
    });
    var started = false;
    for (final attempt in voiceLocaleAttempts('id-ID')) {
      if (!mounted) break;
      _lastLocale = attempt ?? 'default';
      started = await _voice.start(
        localeId: attempt,
        onResult: (words, isFinal) {
          if (mounted) setState(() => _caption.apply(words, isFinal));
        },
        onError: (code) {
          if (mounted) _fail(voiceErrorKey(code), code: code, phase: 'dengar');
        },
        onStatus: (s) {
          if (mounted && s == 'done' && _caption.displayText.trim().isEmpty) {
            _fail('vc_hear', phase: 'dengar');
          }
        },
      );
      if (started) break;
    }
    if (!started && mounted && _phase == _Phase.listening) {
      _fail('vc_error', phase: 'start');
    }
  }

  // Fase diagnostik eksplisit dari titik gagal (init/izin/start/dengar/
  // stop), BUKAN nama _phase UI — supaya baris diagnostik tak menipu.
  void _fail(String key, {String? code, required String phase}) {
    if (!mounted) return;
    _voice.stop();
    setState(() {
      _errCode = code ?? key;
      _errPhase = phase;
      _phase = _Phase.error;
      _errKey = key;
      // best-effort: petunjuk diagnostik saja (koneksi kemungkinan
      // penyebab bila start gagal saat flag pasif offline), bukan gate.
      _errOffline = !netOnline.value;
    });
  }

  Future<void> _onStop() async {
    if (_busy) return;
    _busy = true;
    final heard = await waitForVoiceFinal(
      stop: () => _voice.stop(),
      caption: _caption,
    );
    if (!mounted) {
      _busy = false;
      return;
    }
    if (_phase == _Phase.error) {
      // Error recognizer tiba selama grace: jangan tetap pop draft.
      _busy = false;
      return;
    }
    final text = normalizeSpoken(heard);
    final q = text.isEmpty
        ? null
        : parseQuickInput(
            text,
            categories: appCategories.value,
            wallets: _walletNames,
          );
    _busy = false;
    if (!mounted) return;
    if (q == null) {
      // Tak terurai -> tampilkan error + tombol jadi "Coba Lagi".
      _fail('voice_err_empty', phase: 'stop');
      return;
    }
    final title = q.note.isNotEmpty ? q.note : (q.category ?? '');
    Navigator.of(context).pop(VoiceDraft(
      amount: q.amount,
      type: q.type == 'in' ? 'in' : 'out',
      category: q.category,
      walletName: q.walletName,
      title: title,
      dateTime: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final micColor = scheme.primary;
    return Container(
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(DribTokens.sheetRadius),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: Theme.of(context).bottomSheetTheme.dragHandleColor ??
                      scheme.outlineVariant,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('voice_listen_title'),
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          ScaleTransition(
            scale: Tween(begin: 1.0, end: 1.06).animate(
              CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
            ),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: micColor.withValues(alpha: 0.15),
              ),
              alignment: Alignment.center,
              child: SsrIcon(AppIcons.voice, size: 44, color: micColor),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr('voice_listen_hint'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          // Caption live: tinggi minimum dicadangkan agar sheet tak
          // melompat. Interim miring sekunder; final label w600.
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.center,
            child: _caption.displayText.isEmpty
                ? const SizedBox.shrink()
                : Text(
                    _caption.displayText,
                    textAlign: TextAlign.center,
                    style: _caption.hasFinal
                        ? Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          )
                        : TextStyle(
                            fontSize: 15,
                            fontStyle: FontStyle.italic,
                            color: scheme.onSurfaceVariant,
                          ),
                  ),
          ),
          _VoicePreview(caption: _caption, wallets: _walletNames),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.public, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(
                tr('voice_input_lang'),
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          if (_phase == _Phase.error) ...[
            const SizedBox(height: 10),
            Text(
              tr(_errKey),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: scheme.error),
            ),
            const SizedBox(height: 4),
            Text(
              formatMicDiagnostic(
                _errCode.isEmpty ? null : _errCode,
                '$_errPhase/$_lastLocale',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            if (_errOffline && _errKey != 'vc_offline') ...[
              const SizedBox(height: 4),
              Text(
                tr('vc_offline'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SsrRadius.button),
                ),
              ),
              onPressed: _phase == _Phase.listening
                  ? _onStop
                  : (_phase == _Phase.error ? _prepare : null),
              child: Text(
                _phase == _Phase.error ? tr('voice_retry') : tr('voice_stop'),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uraian berjalan dari teks caption: nominal/kategori/dompet bila
/// terurai parser; selain itu teks terdengar apa adanya (sekunder
/// miring). Pratinjau saja — draft final tetap lewat Stop & Proses.
class _VoicePreview extends StatelessWidget {
  const _VoicePreview({required this.caption, required this.wallets});

  final VoiceCaptionState caption;
  final List<String> wallets;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final running = normalizeSpoken(caption.displayText);
    if (running.isEmpty) return const SizedBox.shrink();
    final q = parseQuickInput(
      running,
      categories: appCategories.value,
      wallets: wallets,
    );
    if (q == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          caption.displayText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontStyle: FontStyle.italic,
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final chips = <String>[
      amt(q.amount),
      if (q.category != null && q.category!.isNotEmpty) q.category!,
      if (q.walletName != null && q.walletName!.isNotEmpty) q.walletName!,
      if (q.note.isNotEmpty) q.note,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final label in chips)
            Chip(
              label: Text(label),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
        ],
      ),
    );
  }
}
