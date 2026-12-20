import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/biometric_auth.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/services/tx_input_logic.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/screens/shell/main_shell.dart';
import 'package:ssr_space/utils/strings.dart';

/// Layar kunci PIN gaya E2 Neon Ring (mockup FigCraft pilihan Sendy
/// 18 Des 2026): monokrom murni hitam-putih dua mode, ring outline
/// ganda + ikon gembok clay hasil generate image AI, kapsul pill PIN,
/// keypad radius 24. Restyle saja — verifikasi PIN, lockout, dan
/// biometrik persis perilaku sebelumnya.
class LockScreen extends StatefulWidget {
  final SessionService session;
  const LockScreen({super.key, required this.session});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final pinC = TextEditingController();
  String? err;
  Timer? _ticker;
  bool _verifying = false;
  bool _bioTried = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    pinC.addListener(_onPinChanged);
    if (widget.session.isLockedOut) {
      err = tr('lk_lockout');
      _startTicker();
    }
    _checkBio();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  /// Gambar ulang kapsul pill tiap digit berubah; 6 digit = verifikasi
  /// (pengganti onCompleted PinField lama, guard _verifying di _verify).
  void _onPinChanged() {
    if (_verifying) return;
    if (mounted) setState(() {});
    if (pinC.text.length == 6) _verify();
  }

  /// Cek dukungan biometrik sekali (untuk tombol manual). Gagal = sembunyi.
  Future<void> _checkBio() async {
    if (!biometricEnabled.value) return;
    final ok = await BiometricAuth.isSupported();
    if (mounted) setState(() => _bioAvailable = ok);
  }

  /// Coba biometrik otomatis sekali saat layar dibuka (opt-in saja).
  /// Batal/gagal = diam, PIN pad tetap jadi jalan utama.
  Future<void> _tryBiometric() async {
    if (_bioTried || !mounted) return;
    _bioTried = true;
    if (!biometricEnabled.value) return;
    if (!await BiometricAuth.isSupported()) return;
    if (!mounted) return;
    final ok = await BiometricAuth.unlock(tr('lk_bio'));
    if (!mounted) return;
    if (ok) _openApp();
  }

  /// Ketuk tombol sidik jari manual (coba ulang setelah batal).
  /// Gagal config = tampil jujur di bawah PIN (jangan diam seperti dulu).
  Future<void> _bioManual() async {
    _bioTried = true;
    if (!mounted) return;
    final ok = await BiometricAuth.unlock(tr('lk_bio'));
    if (!mounted) return;
    if (ok) {
      _openApp();
      return;
    }
    final errDetail = BiometricAuth.lastError;
    if (errDetail != null && errDetail.isNotEmpty) {
      setState(() {
        err = tr('bio_failed').replaceFirst('{c}', errDetail);
      });
    }
  }

  void _openApp() {
    widget.session.markUnlocked();
    // +364: buang SEMUA route di bawah (shell lama + lock relock).
    // pushReplacement lama menyisakan [MainShell lama, MainShell baru]
    // — back di root mendarat di shell basi, tidak pernah keluar.
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => MainShell(session: widget.session)),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    pinC.removeListener(_onPinChanged);
    pinC.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!widget.session.isLockedOut) {
        _ticker?.cancel();
        setState(() => err = null);
      }
    });
  }

  Future<void> _verify() async {
    if (_verifying) return;
    _verifying = true;
    var ok = false;
    try {
      ok = await widget.session.verifyPin(pinC.text);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      _openApp();
      return;
    }
    setState(() {
      err = widget.session.isLockedOut ? tr('lk_lockout') : tr('lk_wrong');
      pinC.clear();
    });
    _verifying = false;
    if (widget.session.isLockedOut) _startTicker();
  }

  void _press(String key) {
    pinC.text = pinKeyInput(pinC.text, key, maxLen: 6);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Palet E2 monokrom murni: nol hijau di dua mode.
    final bg = dark ? Colors.black : Colors.white;
    final ink = dark ? Colors.white : Colors.black;
    final sub = dark ? const Color(0xFFA3A3A3) : const Color(0xFF525252);
    // +364: back di layar kunci TIDAK boleh mem-pop lock (bypass
    // relock: kembali ke shell terbuka tanpa unlock). Back = keluar
    // app ke launcher; app tetap terkunci saat dibuka lagi.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop();
      },
      child: Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                // IntrinsicHeight: pola Expanded-di-scrollview supaya
                // logo bisa di tengah ruang atas tanpa error unbounded,
                // dan tetap bisa scroll di layar pendek.
                child: IntrinsicHeight(
                  child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    // +359: logo pas di tengah ruang antara batas atas
                    // (safe area) dan eyebrow SECURITY (screenshot Sendy
                    // 16:36 "kurang center"): Expanded menyerap sisa
                    // ruang atas, Center menaruh logo di tengahnya.
                    Expanded(
                      child: Center(
                        child:
                    // Logo maskot opsi A (+358, pilihan Sendy) di area
                    // kosong atas, di atas eyebrow. Murni tampilan;
                    // logika PIN/biometrik tidak disentuh. Ikut tema.
                        SizedBox(
                          width: 240,
                          height: 160,
                          child: Image.asset(
                            dark
                                ? 'assets/illustrations/pin_logo_dark.png'
                                : 'assets/illustrations/pin_logo_light.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tr('lk_eyebrow'),
                      style: TextStyle(
                        color: sub,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _ringIcon(dark, ink),
                    const SizedBox(height: 24),
                    Text(
                      tr('lk_title'),
                      style: TextStyle(
                        color: ink,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('lk_sub'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: sub, fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    _pill(dark, ink),
                    // Slot error tetap ada tingginya supaya keypad tidak
                    // melompat saat pesan salah PIN muncul.
                    SizedBox(
                      height: 32,
                      child: err == null
                          ? null
                          : Center(
                              child: Text(
                                err!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                    ),
                    _keypad(dark, ink),
                    const SizedBox(height: 24),
                  ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      ),
    );
  }

  /// Ring outline ganda + tile + ikon gembok clay tepat center visual.
  /// clay_lock.png bbox gelapnya asimetris (bayangan clay di kiri),
  /// jadi ikon 88 digeser (-6, +1.5) dari pusat ring — koreksi yang
  /// sama dengan mockup E2 terverifikasi pengukuran piksel.
  Widget _ringIcon(bool dark, Color ink) {
    return SizedBox(
      width: 176,
      height: 176,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Glow fokus sangat halus di belakang ring.
          Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  ink.withValues(alpha: dark ? 0.07 : 0.04),
                  ink.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: ink.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
          ),
          Container(
            width: 144,
            height: 144,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: ink.withValues(alpha: 0.95),
                width: 1.8,
              ),
            ),
          ),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark
                  ? Colors.white.withValues(alpha: 0.94)
                  : const Color(0xFFF5F5F5),
              border: dark
                  ? null
                  : Border.all(color: ink.withValues(alpha: 0.08)),
            ),
          ),
          Transform.translate(
            offset: const Offset(-6, 1.5),
            child: Image.asset(
              'assets/illustrations/clay_lock.png',
              width: 88,
              height: 88,
              cacheWidth: 176,
            ),
          ),
        ],
      ),
    );
  }

  /// Kapsul pill PIN 208x16: isian mengikuti jumlah digit terisi.
  Widget _pill(bool dark, Color ink) {
    final filled = pinC.text.length.clamp(0, 6);
    return Container(
      width: 208,
      height: 16,
      decoration: BoxDecoration(
        color: ink.withValues(alpha: dark ? 0.06 : 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ink.withValues(alpha: dark ? 0.35 : 0.30),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 208 * filled / 6,
            height: 16,
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keypad(bool dark, Color ink) {
    Widget key(Widget child, VoidCallback onTap, {bool outline = false}) {
      return Expanded(
        child: Material(
          color: outline
              ? Colors.transparent
              : dark
              ? ink.withValues(alpha: 0.06)
              : const Color(0xFFF5F5F5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(
              color: ink.withValues(
                alpha: outline ? (dark ? 0.55 : 0.45) : (dark ? 0.14 : 0.06),
              ),
              width: outline ? 1.4 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            splashColor: ink.withValues(alpha: 0.12),
            highlightColor: ink.withValues(alpha: 0.06),
            onTap: onTap,
            onLongPress: outline ? () => pinC.clear() : null,
            child: SizedBox(height: 72, child: Center(child: child)),
          ),
        ),
      );
    }

    Widget digit(String d) {
      return key(
        Text(
          d,
          style: TextStyle(
            color: ink,
            fontSize: 26,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        () => _press(d),
      );
    }

    const gap = SizedBox(width: 16);
    const rowGap = SizedBox(height: 16);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [digit('1'), gap, digit('2'), gap, digit('3')]),
        rowGap,
        Row(children: [digit('4'), gap, digit('5'), gap, digit('6')]),
        rowGap,
        Row(children: [digit('7'), gap, digit('8'), gap, digit('9')]),
        rowGap,
        Row(
          children: [
            if (_bioAvailable)
              key(
                Semantics(
                  label: tr('lk_bio'),
                  child: Icon(Icons.fingerprint, size: 28, color: ink),
                ),
                _bioManual,
              )
            else
              const Expanded(child: SizedBox(height: 72)),
            gap,
            digit('0'),
            gap,
            key(
              Semantics(
                label: tr('tx_delete'),
                child: DuoIcon(AppIcons.backspace, size: 26, color: ink),
              ),
              () => pinC.text = numpadBackspace(pinC.text),
              outline: true,
            ),
          ],
        ),
      ],
    );
  }
}
