import 'package:flutter/services.dart';

// Voice input native: SpeechRecognizer Android langsung via channel
// `ssr_space/voice` (tanpa plugin speech_to_text). Implementasi native
// di-inject CI ke MainActivity. Semua gagal = false/null (tak throw).
//
// Protokol channel:
//   Dart -> native: isAvailable, start{locale?}, stop,
//     startRecord, stopRecord, cancelRecord.
//   Native -> Dart: onResult{words, final}, onError{code},
//     onStatus{status}, onLevel{peak} (level PCM rekaman,
//     throttle ~50ms), onRms{rms} (recognizer, warisan).
// Kode error: no_match, speech_timeout, permission, busy, service,
//   network, language_not_supported, language_unavailable, client,
//   audio.
//
// Rekaman = sumber audio UTAMA (2.88.15+335): AudioRecord WAV PCM
// 16kHz mono di cache app, maks 30 dtk, dikirim sekali ke model
// AI saat proses lalu dihapus pemanggil. Vonis +334 membuktikan
// mic konflik nyata: recognizer no_match + RMS datar karena mic
// direbut rekaman — jadi level animasi kini dari PCM rekaman
// sendiri (onLevel) dan error recognizer lanjut ke AI dari
// rekaman, bukan dead-end. Caption live tetap bonus bila
// recognizer kebagian mic di device lain.
class VoiceNative {
  static const channelName = 'ssr_space/voice';

  final MethodChannel _ch = const MethodChannel(channelName);
  bool _listening = false;

  bool get isListening => _listening;

  /// Recognizer tersedia di device (layanan suara + bukan emulator bisu).
  Future<bool> isAvailable() async {
    try {
      return await _ch.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Mulai dengar. [localeId] null = default sistem. [onRms]
  /// menerima level suara recognizer (dB kasar, kira-kira -2..10)
  /// untuk animasi waveform; boleh tak pernah dipanggil di OEM
  /// tertentu — UI wajib punya fallback denyut halus.
  Future<bool> start({
    required void Function(String words, bool finalResult) onResult,
    required void Function(String code) onError,
    required void Function(String status) onStatus,
    void Function(double rms)? onRms,
    void Function(int peak)? onLevel,
    String? localeId,
  }) async {
    try {
      _ch.setMethodCallHandler((call) async {
        final args = Map<String, dynamic>.from((call.arguments as Map?) ?? {});
        switch (call.method) {
          case 'onResult':
            onResult('${args['words'] ?? ''}', args['final'] == true);
          case 'onError':
            _listening = false;
            onError('${args['code'] ?? 'service'}');
          case 'onStatus':
            final s = '${args['status'] ?? ''}';
            if (s == 'done') _listening = false;
            onStatus(s);
          case 'onRms':
            final r = args['rms'];
            if (r is num) onRms?.call(r.toDouble());
          case 'onLevel':
            final p = args['peak'];
            if (p is num) onLevel?.call(p.toInt());
        }
      });
      final ok = await _ch.invokeMethod<bool>('start', {'locale': localeId});
      _listening = ok ?? false;
      return _listening;
    } catch (_) {
      _listening = false;
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
    _listening = false;
  }

  /// Mulai rekam WAV. Sejak +336 ini mode UTAMA sheet suara:
  /// recognizer TIDAK dijalankan bersamaan (vonis HP: di
  /// POCO/MIUI dua-duanya jadi bisu). [onLevel] menerima peak
  /// PCM per buffer untuk waveform + deteksi hening, didaftarkan
  /// SEBELUM native mulai supaya tak ada level yang hilang.
  /// False = tak bisa rekam — pemanggil fallback recognizer-saja.
  Future<bool> startRecord({void Function(int peak)? onLevel}) async {
    try {
      if (onLevel != null) {
        _ch.setMethodCallHandler((call) async {
          if (call.method != 'onLevel') return;
          final args =
              Map<String, dynamic>.from((call.arguments as Map?) ?? {});
          final p = args['peak'];
          if (p is num) onLevel(p.toInt());
        });
      }
      return await _ch.invokeMethod<bool>('startRecord') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Berhenti rekam; return path file WAV di cache + amplitudo
  /// puncak (0..32767) untuk deteksi rekaman bisu. Null bila tak
  /// ada rekaman. Pemanggil WAJIB menghapus file sesudah proses.
  Future<({String path, int peak})?> stopRecord() async {
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('stopRecord');
      final path = r?['path']?.toString() ?? '';
      if (path.isEmpty) return null;
      final peak = r?['peak'];
      return (path: path, peak: peak is num ? peak.toInt() : 0);
    } catch (_) {
      return null;
    }
  }

  /// Batal rekam + hapus file sementaranya (tutup sheet/batal).
  Future<void> cancelRecord() async {
    try {
      await _ch.invokeMethod('cancelRecord');
    } catch (_) {
      // best-effort: batal rekam gagal tak boleh mengganggu tutup sheet
    }
  }
}
