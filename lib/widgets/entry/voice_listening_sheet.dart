import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/quick_input_parse.dart';
import 'package:ssr_space/services/voice_ai.dart';
import 'package:ssr_space/services/voice_native.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ai_energy.dart';
import 'package:ssr_space/widgets/entry/voice_draft_sheet.dart';

/// Bottom sheet dengar suara (2.88.16+336): panggung animasi besar
/// di tengah display — orb + waveform dari level PCM rekaman.
/// Mode utama REKAMAN-SAJA: recognizer tidak dijalankan bersamaan
/// (vonis HP +334/+335: AudioRecord + SpeechRecognizer bareng di
/// POCO/MIUI = dua-duanya bisu). Berhenti otomatis saat selesai
/// bicara (hening) / maks 20 dtk / Stop & Proses, lalu rekaman
/// dikirim sekali ke model AI. Recognizer caption id-ID hanya
/// fallback sequential bila rekaman gagal start. Draft membawa
/// label sumber (AI/perangkat).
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

/// Alur gabungan +339: satu sheet suara -> proses -> draft
/// glass. Hasil (aksi, draft): 'saved' | 'edit', null bila batal.
Future<(String, VoiceDraft?)?> showVoiceFlowSheet(
  BuildContext context,
) {
  return showModalBottomSheet<(String, VoiceDraft?)>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    builder: (_) => const _VoiceListeningSheet(combined: true),
  );
}

enum _Phase { init, listening, processing, error, draft }

class _VoiceListeningSheet extends StatefulWidget {
  /// Alur gabungan (+339): draft tampil di sheet yang SAMA
  /// (morph suara -> proses -> draft), hasil pop berupa
  /// (aksi, draft): aksi 'saved' | 'edit'.
  final bool combined;
  const _VoiceListeningSheet({this.combined = false});

  @override
  State<_VoiceListeningSheet> createState() => _VoiceListeningSheetState();
}

class _VoiceListeningSheetState extends State<_VoiceListeningSheet>
    with SingleTickerProviderStateMixin {
  final _voice = VoiceNative();
  _Phase _phase = _Phase.init;
  String _errKey = '';
  final _caption = VoiceCaptionState();
  String _errCode = '';
  String _errPhase = '';
  String _lastLocale = 'id-ID';
  bool _errOffline = false;
  List<String> _walletNames = const [];
  bool _busy = false;
  bool _cancelled = false;
  bool _recording = false;
  bool _recordMode = false;
  bool _recognizerAvailable = true;
  final _silence = VoiceSilenceTracker();
  Timer? _maxTimer;
  int _attempt = 0;
  late final AnimationController _pulse;
  VoiceDraft? _draft;
  int _lastLevelPaintMs = 0;

  // Level suara untuk panggung animasi: riwayat 28 bar waveform.
  static const _barCount = 28;
  final List<double> _levels = List.filled(_barCount, 0.08);
  double _level = 0.08;
  bool _levelSeen = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _prepare();
  }

  @override
  void dispose() {
    _maxTimer?.cancel();
    _voice.stop();
    if (_phase != _Phase.processing) _voice.cancelRecord();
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
    // Recognizer hanya fallback bila rekaman gagal start (+336),
    // jadi ketiadaannya bukan kegagalan selama rekaman bisa jalan.
    _recognizerAvailable = await _voice.isAvailable();
    if (!mounted) return;
    _startListening();
  }

  void _onLevel(int peak) {
    if (!mounted || _phase != _Phase.listening) return;
    final v = normalizePcmLevel(peak);
    // +339 throttle paint ~30fps (dulu setState seluruh sheet
    // tiap callback level): tracker hening tetap di bawah.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastLevelPaintMs >= 33) {
      _lastLevelPaintMs = nowMs;
      setState(() {
      _levelSeen = true;
      // Haluskan: naik cepat, turun pelan (rasa gelombang nyata).
      _level = v > _level ? v : _level * 0.72 + v * 0.28;
        _levels.removeAt(0);
        _levels.add(_level);
      });
    }
    // Auto-stop hening / batas maks (mode rekaman-saja).
    if (_recordMode &&
        _silence.add(peak, DateTime.now().millisecondsSinceEpoch)) {
      _process();
    }
  }

  void _syncPulse() {
    if (_phase == _Phase.listening && !_levelSeen) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
    }
  }

  Future<void> _startListening() async {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.listening;
      _errKey = '';
      _caption.reset();
      _recordMode = false;
      _attempt = 0;
      _levelSeen = false;
      _level = 0.08;
      for (var i = 0; i < _barCount; i++) {
        _levels[i] = 0.08;
      }
    });
    _syncPulse();
    // +336 mode rekaman-saja: recognizer TIDAK dijalankan selama
    // rekaman jalan — bersamaan terbukti membisukan dua-duanya.
    _silence.reset();
    if (!_recording) {
      _recording = await _voice.startRecord(onLevel: _onLevel);
    }
    if (!mounted) return;
    if (_recording) {
      _recordMode = true;
      _lastLocale = 'rekam';
      _maxTimer?.cancel();
      // Jaring pengaman batas maks bila level berhenti datang.
      _maxTimer = Timer(
        const Duration(milliseconds: voiceMaxRecordMs),
        () {
          if (mounted && _phase == _Phase.listening) _process();
        },
      );
      return;
    }
    // Rekaman gagal start: fallback SEQUENTIAL recognizer-saja
    // (caption id-ID lama), tetap tidak pernah bersamaan.
    _recordMode = false;
    if (!_recognizerAvailable) {
      _fail('vc_error', phase: 'init');
      return;
    }
    await _startAttempt();
  }

  Future<void> _startAttempt() async {
    final attempts = voiceLocaleAttempts('id-ID');
    if (!mounted || _attempt >= attempts.length) return;
    final locale = attempts[_attempt];
    _lastLocale = locale ?? 'default';
    final started = await _voice.start(
      localeId: locale,
      onResult: (words, isFinal) {
        if (mounted) setState(() => _caption.apply(words, isFinal));
      },
      onLevel: _onLevel,
      onError: (code) {
        if (!mounted || _phase != _Phase.listening) return;
        // Bahasa tak tersedia sebelum ada caption: coba locale
        // berikutnya otomatis, jangan langsung error ke user.
        if (voiceShouldRetryLocale(
          code,
          hasCaption: _caption.displayText.trim().isNotEmpty,
          attempt: _attempt,
          totalAttempts: attempts.length,
        )) {
          _attempt++;
          _startAttempt();
          return;
        }
        // Error recognizer bukan dead-end (+335): rekaman yang
        // merebut mic kemungkinan berisi suara user — proses AI
        // dari rekaman. _process yang memutuskan Coba Lagi hanya
        // bila rekaman bisu + caption kosong.
        _process(errCode: code, errKey: voiceErrorKey(code));
        return;
      },
      onStatus: (s) {
        if (mounted &&
            s == 'done' &&
            _phase == _Phase.listening &&
            _caption.displayText.trim().isEmpty) {
          _process(errCode: 'no_match', errKey: 'vc_hear');
        }
      },
    );
    if (!mounted) return;
    if (!started) {
      if (_attempt < attempts.length - 1) {
        _attempt++;
        await _startAttempt();
      } else if (_phase == _Phase.listening) {
        // Recognizer tak pernah start: rekaman tetap bisa ke AI.
        _process(errCode: 'start_failed', errKey: 'vc_error');
      }
      return;
    }
  }

  void _fail(String key, {String? code, required String phase}) {
    if (!mounted) return;
    _maxTimer?.cancel();
    _voice.stop();
    _voice.cancelRecord();
    _recording = false;
    _pulse.stop();
    setState(() {
      _errCode = code ?? key;
      _errPhase = phase;
      _phase = _Phase.error;
      _errKey = key;
      _errOffline = !netOnline.value;
    });
  }

  Future<void> _onStop() => _process();

  /// Proses akhir dari rekaman (+335): dipanggil Stop & Proses
  /// maupun error recognizer. [errCode]/[errKey] terisi bila dari
  /// error — diagnostik dipertahankan untuk vonis berikutnya, dan
  /// Coba Lagi hanya bila rekaman bisu + caption kosong.
  Future<void> _process({String? errCode, String? errKey}) async {
    if (_busy) return;
    _busy = true;
    _maxTimer?.cancel();
    setState(() => _phase = _Phase.processing);
    _syncPulse();
    final String heard;
    if (_recordMode) {
      // Rekaman-saja: tak ada recognizer, tak ada caption.
      heard = '';
    } else if (errCode == null) {
      heard = await waitForVoiceFinal(
        stop: () => _voice.stop(),
        caption: _caption,
      );
    } else {
      await _voice.stop();
      heard = _caption.latestText;
    }
    // Rekaman: ambil, baca, hapus file apa pun hasilnya.
    List<int>? wavBytes;
    var peak = 0;
    if (_recording) {
      _recording = false;
      final rec = await _voice.stopRecord();
      if (rec != null) {
        peak = rec.peak;
        try {
          wavBytes = await File(rec.path).readAsBytes();
        } catch (_) {
          wavBytes = null;
        }
        try {
          await File(rec.path).delete();
        } catch (_) {
          // best-effort: file cache dibersihkan sistem bila gagal hapus
        }
      }
    }
    if (!mounted || _cancelled) {
      _busy = false;
      return;
    }
    if (_phase == _Phase.error) {
      _busy = false;
      return;
    }
    // Dari error recognizer: rekaman bisu + caption kosong saja
    // yang pantas Coba Lagi; selain itu lanjut proses di bawah.
    if (errCode != null &&
        voiceErrorAction(
              recordPeak: peak,
              hasCaption: heard.trim().isNotEmpty,
            ) ==
            VoiceErrorAction.retry) {
      _busy = false;
      _fail(errKey ?? 'vc_hear', code: errCode, phase: 'dengar');
      return;
    }
    // AI hasil akhir: hanya bila rekaman ada isinya (bukan bisu
    // karena mic konflik). Gagal apa pun -> fallback on-device.
    VoiceAiResult? ai;
    var aiRaw = '';
    if (wavBytes != null && voiceRecordingHasSignal(peak)) {
      ai = await aiVoiceParse(
        wavBytes: wavBytes,
        categories: appCategories.value,
        wallets: _walletNames,
        onRawText: (t) => aiRaw = t,
      );
    }
    if (!mounted || _cancelled) {
      _busy = false;
      return;
    }
    // Fase 1 +368: alias merchant lokal mengisi kategori/dompet
    // draft suara yang kosong. Fail-open.
    var aliases = const <MerchantAlias>[];
    try {
      aliases = await loadMerchantAliases();
    } catch (_) {}
    if (!mounted || _cancelled) {
      _busy = false;
      return;
    }
    final chosen =
        chooseVoiceResult(
          ai: ai,
          heard: heard,
          categories: appCategories.value,
          wallets: _walletNames,
          aliases: aliases,
        ) ??
        chooseVoiceFallback(
          aiTranscript: extractVoiceTranscript(aiRaw),
          heard: heard,
          categories: appCategories.value,
          wallets: _walletNames,
          aliases: aliases,
        );
    _busy = false;
    if (!mounted) return;
    if (chosen == null) {
      // Coba Lagi dengan diagnostik berangka peak asli (+336)
      // supaya vonis berikutnya tak menebak: bisu total, file
      // rekaman gagal dibaca, atau AI gagal padahal ada suara.
      if (_recordMode && !voiceRecordingHasSignal(peak)) {
        _fail('vc_hear', code: 'bisu/peak:$peak', phase: 'rekam');
      } else if (_recordMode && wavBytes == null) {
        _fail('vc_error', code: 'rekam_gagal/peak:$peak', phase: 'rekam');
      } else if (_recordMode) {
        _fail('voice_err_ai', code: 'ai_gagal/peak:$peak', phase: 'ai');
      } else {
        _fail(
          errKey ?? 'voice_err_empty',
          code: errCode ?? 'empty',
          phase: errCode == null ? 'stop' : 'dengar',
        );
      }
      return;
    }
    final q = chosen.q;
    final draft = VoiceDraft(
      amount: q.amount,
      type: q.type == 'in' ? 'in' : 'out',
      category: q.category,
      walletName: q.walletName,
      title: chosen.title,
      source: chosen.source,
      dateTime: DateTime.now(),
    );
    if (widget.combined) {
      // Morph berkesinambungan: sheet tidak ditutup, panggung
      // suara berubah jadi kartu draft glass (+339).
      setState(() {
        _draft = draft;
        _phase = _Phase.draft;
      });
      _syncPulse();
    } else {
      Navigator.of(context).pop(draft);
    }
  }

  void _onClose() {
    _cancelled = true;
    _maxTimer?.cancel();
    if (_phase != _Phase.processing) _voice.cancelRecord();
    Navigator.of(context).pop();
  }


  Widget _stage(ColorScheme scheme, bool reduced) {
    final processing = _phase == _Phase.processing;
    final level = reduced
        ? 0.18
        : (_levelSeen ? _level : 0.22 + _pulse.value * 0.18);
    final micColor = scheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 210,
          height: 210,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final (size, alpha, grow) in [
                (196.0, 0.07, 0.10),
                (160.0, 0.11, 0.07),
              ])
                Transform.scale(
                  scale: 1 + level * grow,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: micColor.withValues(alpha: alpha),
                    ),
                  ),
                ),
              Transform.scale(
                scale: 1 + level * 0.06,
                child: Container(
                  width: 118,
                  height: 118,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: micColor.withValues(
                          alpha: 0.20 + aiEnergyHaloAlpha(level) * 0.5,
                        ),
                        blurRadius: 14 + 16 * level.clamp(0.0, 1.0),
                      ),
                    ],
                    gradient: RadialGradient(
                      center: const Alignment(-0.38, -0.42),
                      radius: 1.15,
                      colors: [
                        Color.lerp(micColor, Colors.white, 0.42)!,
                        micColor,
                        Color.lerp(micColor, const Color(0xFF282828), 0.62)!,
                      ],
                      stops: const [0, 0.52, 1],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 14,
                        left: 18,
                        child: Transform.rotate(
                          angle: -0.6,
                          child: Container(
                            width: 44,
                            height: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.5),
                                  Colors.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (processing) ...[
                        SizedBox(
                          width: 64,
                          height: 64,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: scheme.onPrimary,
                          ),
                        ),
                        SsrIcon(
                          AppIcons.voice,
                          size: 34,
                          color: scheme.onPrimary.withValues(alpha: 0.9),
                        ),
                      ] else
                        SsrIcon(
                          AppIcons.voice,
                          size: 48,
                          color: scheme.onPrimary,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AiWaveform(
          levels: List.of(_levels),
          processing: processing,
          color: micColor,
        ),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = SsrMotion.reduced(context);
    final height = MediaQuery.sizeOf(context).height * 0.92;
    // Fase draft di sheet yang sama (+339): kartu glass naik
    // dengan spring, tanpa tutup-buka sheet.
    if (_phase == _Phase.draft && _draft != null) {
      return SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: DribTokens.cardOf(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(DribTokens.sheetRadius),
                  ),
                ),
              ),
            ),
            AiSpringEntrance(
              child: VoiceDraftBody(
                draft: _draft!,
                onSaved: () =>
                    Navigator.of(context).pop(('saved', _draft)),
                onEdit: () => Navigator.of(context).pop(('edit', _draft)),
              ),
            ),
          ],
        ),
      );
    }
    final processing = _phase == _Phase.processing;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          AiSpringEntrance(
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: DribTokens.cardOf(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(DribTokens.sheetRadius),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              child: Column(
                children: [
                  // Ruang aman panel liquid (132px): headline di
                  // BAWAH tepi gelombang, tidak terpotong (+339).
                  const SizedBox(height: 104),
                  AiStatusMorph(
                    statusKey: _phase,
                    child: AiHeadlineReveal(
                      text: processing
                          ? tr('voice_processing')
                          : tr('voice_listen_title'),
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('voice_listen_hint'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      for (final ex in const [
                        'makan siang 50rb',
                        'gaji masuk BCA',
                        'bayar listrik 200rb',
                      ])
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: scheme.primary.withValues(alpha: 0.10),
                            border: Border.all(
                              color: scheme.primary.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Text(
                            ex,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _pulse,
                          builder: (context, _) => _stage(scheme, reduced),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    alignment: Alignment.center,
                    child: AiStatusMorph(
                      statusKey: _phase,
                      child: _caption.displayText.isEmpty
                          ? (_phase == _Phase.listening && _recordMode
                                ? Text(
                                    tr('voice_record_status'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  )
                                : processing
                                ? Text(
                                    tr('voice_processing'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                : const SizedBox.shrink())
                          : Text(
                              _caption.displayText,
                              textAlign: TextAlign.center,
                              style: _caption.hasFinal
                                  ? Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 17,
                                          color: scheme.onSurface,
                                        )
                                  : TextStyle(
                                      fontSize: 16,
                                      fontStyle: FontStyle.italic,
                                      color: scheme.onSurfaceVariant,
                                    ),
                            ),
                    ),
                  ),
                  _VoicePreview(caption: _caption, wallets: _walletNames),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.public,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr('voice_input_lang'),
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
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
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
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
                    child: processing
                        ? Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                SsrRadius.button,
                              ),
                              color: scheme.primary,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  tr('voice_processing'),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  SsrRadius.button,
                                ),
                              ),
                            ),
                            onPressed: _phase == _Phase.listening
                                ? _onStop
                                : (_phase == _Phase.error ? _prepare : null),
                            child: Text(
                              _phase == _Phase.error
                                  ? tr('voice_retry')
                                  : tr('voice_stop'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AiLiquidGlassPanel(
              level: _levelSeen ? _level : 0.2,
              processing: processing,
              active: aiEdgeGlowActive(
                listening: _phase == _Phase.listening,
                processing: processing,
              ),
              radius: DribTokens.sheetRadius,
            ),
          ),
          // Tombol tutup di atas panel liquid.
          Positioned(
            top: 36,
            right: 12,
            child: IconButton(
              onPressed: _onClose,
              icon: const Icon(Icons.close),
            ),
          ),
          AiEdgeGlow(
            active: aiEdgeGlowActive(
              listening: _phase == _Phase.listening,
              processing: processing,
            ),
            radius: DribTokens.sheetRadius,
          ),
        ],
      ),
    );
  }
}

/// Chip uraian berjalan (nominal/kategori/dompet) bila caption
/// terurai parser. Teks caption TIDAK diulang di sini (dulu dobel).
class _VoicePreview extends StatelessWidget {
  const _VoicePreview({required this.caption, required this.wallets});

  final VoiceCaptionState caption;
  final List<String> wallets;

  @override
  Widget build(BuildContext context) {
    final running = normalizeSpoken(caption.displayText);
    if (running.isEmpty) return const SizedBox.shrink();
    final q = parseQuickInput(
      running,
      categories: appCategories.value,
      wallets: wallets,
    );
    if (q == null) return const SizedBox.shrink();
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
