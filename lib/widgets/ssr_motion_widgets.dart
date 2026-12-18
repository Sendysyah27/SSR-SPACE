import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/mask.dart';

/// Widget gerak bersama P1-4. Semua durasi lewat [SsrMotion.dur]
/// (satu pintu reduce-motion), hanya transform+opacity, dan tidak
/// ada animasi yang di-await memblokir alur pengguna.

/// Peta haptic: selection = ganti tab/segmen; light = tombol utama/
/// FAB; medium = sukses simpan/hapus terkonfirmasi; heavy hanya
/// destruktif final/PIN salah. Scroll/ketuk biasa tanpa haptic.
abstract final class SsrHaptics {
  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void heavy() => HapticFeedback.heavyImpact();
}

enum SsrHaptic { none, selection, light, medium }

/// Umpan balik tekan seragam: skala 0,97 (kartu lebar 0,985) +
/// opacity 0,92 selama press 120ms. Menggantikan InkWell/_PressScale
/// tak konsisten di permukaan utama.
class SsrPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool wide;
  final SsrHaptic haptic;
  final String? semanticLabel;

  const SsrPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.wide = false,
    this.haptic = SsrHaptic.none,
    this.semanticLabel,
  });

  @override
  State<SsrPressable> createState() => _SsrPressableState();
}

class _SsrPressableState extends State<SsrPressable> {
  var _pressed = false;

  void _set(bool v) {
    if (widget.onTap == null) return;
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final dur = SsrMotion.dur(context, SsrMotion.press);
    final scale = _pressed ? (widget.wide ? 0.985 : 0.97) : 1.0;
    final child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              switch (widget.haptic) {
                case SsrHaptic.selection:
                  SsrHaptics.selection();
                case SsrHaptic.light:
                  SsrHaptics.light();
                case SsrHaptic.medium:
                  SsrHaptics.medium();
                case SsrHaptic.none:
                  break;
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: scale,
        duration: dur,
        curve: _pressed ? SsrMotion.enter : SsrMotion.exit,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.92 : 1.0,
          duration: dur,
          curve: _pressed ? SsrMotion.enter : SsrMotion.exit,
          child: widget.child,
        ),
      ),
    );
    if (widget.semanticLabel == null) return child;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: child,
    );
  }
}

/// Nominal count-up dari nilai lama ke baru saat berubah karena aksi
/// pengguna/ganti periode; muat pertama tampil langsung. Tabular
/// figures dari gaya pemanggil; mode samarkan mematikan count
/// (placeholder [amt] konstan, angka asli tak bocor lewat animasi).
class AnimatedAmount extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final TextAlign? textAlign;

  const AnimatedAmount({
    super.key,
    required this.value,
    this.style,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final masked = maskAmounts.value;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: value, end: value),
      duration: masked
          ? Duration.zero
          : SsrMotion.dur(context, SsrMotion.standard),
      curve: SsrMotion.enter,
      builder: (context, v, _) => Text(
        amt(v),
        textAlign: textAlign,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// Crossfade skeleton -> konten (dan antar keadaan layar): fade +
/// naik 8px, standard masuk / 70% keluar. [stateKey] membedakan
/// keadaan; perubahan isi sekeadaan tidak menganimasikan ulang.
class SsrCrossfade extends StatelessWidget {
  final Object stateKey;
  final Widget child;

  const SsrCrossfade({super.key, required this.stateKey, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: SsrMotion.dur(context, SsrMotion.standard),
      reverseDuration:
          SsrMotion.dur(context, SsrMotion.exitOf(SsrMotion.standard)),
      switchInCurve: SsrMotion.enter,
      switchOutCurve: SsrMotion.exit,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(stateKey), child: child),
    );
  }
}

/// Masuk daftar sekali per muat: fade + naik 12px, stagger 28ms
/// untuk maks 6 item pertama; item berikutnya tampil langsung.
class SsrStaggerItem extends StatefulWidget {
  final int index;
  final Widget child;

  const SsrStaggerItem({super.key, required this.index, required this.child});

  @override
  State<SsrStaggerItem> createState() => _SsrStaggerItemState();
}

class _SsrStaggerItemState extends State<SsrStaggerItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    final i = widget.index.clamp(0, SsrMotion.staggerMax - 1);
    final total = SsrMotion.standard + SsrMotion.staggerStep * i;
    _ctrl = AnimationController(vsync: this, duration: total);
    final start = total.inMilliseconds == 0
        ? 0.0
        : (SsrMotion.staggerStep.inMilliseconds * i) / total.inMilliseconds;
    _anim = CurvedAnimation(
      parent: _ctrl,
      curve: Interval(start, 1, curve: SsrMotion.enter),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (SsrMotion.reduced(context) || widget.index >= SsrMotion.staggerMax) {
        _ctrl.value = 1;
      } else {
        _ctrl.forward();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(_anim),
        child: widget.child,
      ),
    );
  }
}

/// Centang sukses digambar (stroke) ~240ms, tanpa partikel.
/// Dipakai overlay sukses non-blokir menggantikan Lottie lama.
class SsrSuccessCheck extends StatelessWidget {
  final double size;
  final Color color;

  const SsrSuccessCheck({super.key, this.size = 56, required this.color});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: SsrMotion.dur(context, SsrMotion.standard),
      curve: SsrMotion.enter,
      builder: (context, t, _) => CustomPaint(
        size: Size.square(size),
        painter: _CheckPainter(progress: t, color: color),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _CheckPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..color = color.withValues(alpha: 0.25);
    canvas.drawCircle(
      Offset(w / 2, w / 2),
      w * 0.44,
      ring,
    );
    // Busur cincin mengikuti progres.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w / 2, w / 2), radius: w * 0.44),
      -1.5708,
      6.2832 * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
    // Centang: dua ruas, digambar sesudah cincin separuh jalan.
    final t = ((progress - 0.35) / 0.65).clamp(0.0, 1.0);
    if (t <= 0) return;
    final p1 = Offset(w * 0.32, w * 0.52);
    final p2 = Offset(w * 0.45, w * 0.65);
    final p3 = Offset(w * 0.70, w * 0.38);
    final path = Path()..moveTo(p1.dx, p1.dy);
    if (t < 0.4) {
      final f = t / 0.4;
      path.lineTo(p1.dx + (p2.dx - p1.dx) * f, p1.dy + (p2.dy - p1.dy) * f);
    } else {
      path.lineTo(p2.dx, p2.dy);
      final f = (t - 0.4) / 0.6;
      path.lineTo(p2.dx + (p3.dx - p2.dx) * f, p2.dy + (p3.dy - p2.dy) * f);
    }
    final check = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(path, check);
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// Tumpukan tab crossfade + geser searah (P1-4), state tiap tab
/// dipertahankan. HOTFIX 2.88.4: versi lama memakai AnimatedOpacity
/// di dalam TickerMode(enabled: tab aktif saja) — ticker tab yang
/// keluar mati sehingga fade-out tak pernah berjalan dan konten tab
/// lama tetap terpaint menumpuk. Sekarang satu AnimationController
/// milik stack: hanya tab aktif + tab keluar (selama transisi) yang
/// terpaint, sisanya Offstage; transisi selesai -> tab keluar ikut
/// Offstage. Pindah cepat beruntun: animasi di-restart dari tab
/// terakhir, tab lain langsung Offstage.
class SsrTabStack extends StatefulWidget {
  final int index;
  final int direction;
  final List<Widget> children;

  const SsrTabStack({
    super.key,
    required this.index,
    required this.direction,
    required this.children,
  });

  @override
  State<SsrTabStack> createState() => _SsrTabStackState();
}

class _SsrTabStackState extends State<SsrTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  int? _outgoing;

  /// Tab yang sudah pernah aktif (pernah dibangun). Tab lain TIDAK
  /// dibangun sama sekali sampai pertama dipilih: initState-nya
  /// (query network Transaksi/Budget/Laporan) tak lagi berebut
  /// bandwidth + CPU dengan Beranda pada frame pertama sesudah
  /// unlock PIN (keluhan lemot masuk Beranda 18 Des 2026). Sesudah
  /// pernah dibangun, state dipertahankan persis seperti dulu.
  final Set<int> _built = {};

  @override
  void initState() {
    super.initState();
    _built.add(widget.index);
    _ctrl = AnimationController(vsync: this, duration: SsrMotion.micro)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && _outgoing != null) {
          setState(() => _outgoing = null);
        }
      });
  }

  @override
  void didUpdateWidget(SsrTabStack old) {
    super.didUpdateWidget(old);
    _built.add(widget.index);
    if (old.index == widget.index) return;
    final dur = SsrMotion.dur(context, SsrMotion.micro);
    if (dur == Duration.zero) {
      _ctrl.stop();
      _outgoing = null;
      return;
    }
    _ctrl.duration = dur;
    setState(() => _outgoing = old.index);
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _outgoing == null ? 1.0 : _ctrl.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              Positioned.fill(
                child: Offstage(
                  offstage: i != widget.index && i != _outgoing,
                  child: IgnorePointer(
                    ignoring: i != widget.index,
                    child: ExcludeSemantics(
                      excluding: i != widget.index,
                      child: TickerMode(
                        enabled: i == widget.index || i == _outgoing,
                        child: Opacity(
                          opacity: i == widget.index
                              ? SsrMotion.enter.transform(t)
                              : 1 - SsrMotion.exit.transform(t),
                          child: Transform.translate(
                            offset: Offset(
                              8 *
                                  widget.direction *
                                  (i == widget.index
                                      ? (1 - SsrMotion.move.transform(t))
                                      : -SsrMotion.move.transform(t)),
                              0,
                            ),
                            // Belum pernah aktif = belum dibangun
                            // (placeholder kosong, nol initState/query).
                            child: _built.contains(i)
                              ? widget.children[i]
                              : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
