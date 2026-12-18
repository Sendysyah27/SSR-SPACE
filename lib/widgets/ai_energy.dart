import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Motion "energi AI" (2.88.17+337), adaptasi orisinal pola
/// referensi motion yang dipilih owner: cahaya spektrum HANYA
/// sebagai penanda AI sedang bekerja (mendengar/memproses/
/// berpikir), bukan dekorasi permukaan lain. Semua durasi lewat
/// [SsrMotion] (satu pintu reduce-motion), tanpa BackdropFilter
/// baru, loop hanya berjalan selama AI aktif, dan tidak ada
/// animasi yang di-await memblokir aksi pengguna.

/// Spektrum energi AI. Warna permukaan lain tetap token tema.
const aiSpectrumColors = <Color>[
  Color(0xFF5FCBB0),
  Color(0xFF6EA8FE),
  Color(0xFFA78BFA),
  Color(0xFFF472B6),
  Color(0xFFFBBF24),
  Color(0xFF5FCBB0),
];

/// Kapan edge glow boleh menyala: hanya saat AI benar-benar
/// bekerja. Idle/selesai/error = mati.
bool aiEdgeGlowActive({
  bool listening = false,
  bool processing = false,
  bool sending = false,
}) =>
    listening || processing || sending;

/// Alpha halo waveform mengikuti amplitudo (0..1), dibatasi agar
/// tidak menyilaukan pada level maksimum.
double aiEnergyHaloAlpha(double level) =>
    level.clamp(0.0, 1.0) * 0.55;

/// Lapis stroke edge glow (lebar, alpha) +338: lebih tebal dan
/// lebih terasa dari +337 (vonis HP: terlalu tipis/dim), tetap
/// menipis ke luar agar teks di tepi tidak terganggu.
/// +339 (vonis HP +338: berat): 4 lapis -> 2 lapis, hanya SATU
/// lapis blur (sigma 4, dulu 16.7+8.3+3.1) + garis tepi tegas
/// tanpa blur. Cahaya tetap terasa, biaya raster turun jauh.
const aiEdgeGlowLayers = <(double, double)>[
  (14.0, 0.12),
  (3.0, 0.72),
];

/// Jumlah lapis blur edge glow (batas performa +339, dites).
int get aiEdgeGlowBlurLayers =>
    aiEdgeGlowLayers.where((l) => l.$1 > 3).length;

/// Kuantisasi fase loop ke ~30fps: repaint dekoratif tidak perlu
/// 60fps. [steps] = langkah per putaran controller.
double aiQuantizedPhase(double value, int steps) =>
    (value * steps).floorToDouble() / steps * math.pi * 2;

/// Alpha garis tepi terkuat edge glow; reduce-motion jauh lebih
/// tenang dan statis.
double aiEdgeGlowPeakAlpha({bool reduced = false}) =>
    aiEdgeGlowLayers.last.$2 * (reduced ? 0.4 : 1);

/// Amplitudo gelombang panel liquid glass dari level PCM (0..1):
/// diam = riak kecil, suara keras = gelombang naik nyata. Saat
/// memproses panel menjepit jadi lensa tipis: amplitudo kecil.
double aiLiquidWaveAmplitude(double level, {bool processing = false}) =>
    processing ? 4.0 : 5.0 + level.clamp(0.0, 1.0) * 16.0;

/// Faktor tinggi panel liquid: penuh saat mendengar, menyusut
/// (droplet/lens) saat memproses, membuka lagi sesudahnya.
double aiLiquidPanelHeightFactor({bool processing = false}) =>
    processing ? 0.45 : 1.0;

/// Cahaya spektrum keliling tepi layar/sheet. Overlay
/// [IgnorePointer] + [RepaintBoundary]; hue berjalan pelan hanya
/// saat [active] dan reduce-motion mati. Reduce-motion = glow
/// statis sangat tipis tanpa hue berjalan. Fade in/out token
/// sheet (masuk) / 70%-nya (keluar).
class AiEdgeGlow extends StatefulWidget {
  final bool active;

  /// Radius sudut permukaan yang dikelilingi (0 = layar penuh).
  final double radius;

  const AiEdgeGlow({super.key, required this.active, this.radius = 0});

  @override
  State<AiEdgeGlow> createState() => _AiEdgeGlowState();
}

class _AiEdgeGlowState extends State<AiEdgeGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
  }

  void _sync() {
    final reduced = SsrMotion.reduced(context);
    if (widget.active && !reduced) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AiEdgeGlow old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SsrMotion.reduced(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: widget.active ? 1 : 0,
          duration: SsrMotion.dur(
            context,
            widget.active
                ? SsrMotion.sheet
                : SsrMotion.exitOf(SsrMotion.sheet),
          ),
          curve: widget.active ? SsrMotion.enter : SsrMotion.exit,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _AiEdgeGlowPainter(
                  angle: reduced ? 0.6 : aiQuantizedPhase(_ctrl.value, 210),
                  alphaScale: reduced ? 0.4 : 1,
                  radius: widget.radius,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AiEdgeGlowPainter extends CustomPainter {
  final double angle;
  final double alphaScale;
  final double radius;

  const _AiEdgeGlowPainter({
    required this.angle,
    required this.alphaScale,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1.5),
      Radius.circular(radius),
    );
    // Tiga lapis stroke: halo lebar sangat tipis, halo sedang,
    // garis tepi tegas. Blur hanya pada mask stroke ini (bukan
    // BackdropFilter), jadi biayanya satu path per frame.
    for (final (width, alpha) in aiEdgeGlowLayers) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = SweepGradient(
          colors: [
            for (final c in aiSpectrumColors)
              c.withValues(alpha: alpha * alphaScale),
          ],
          transform: GradientRotation(angle),
        ).createShader(rect);
      if (width > 3) {
        paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
      }
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(_AiEdgeGlowPainter old) =>
      old.angle != angle ||
      old.alphaScale != alphaScale ||
      old.radius != radius;
}

/// Morph status: ganti status (mendengar -> memproses ->
/// selesai/error, berpikir -> menjawab) dengan fade + blur
/// menurun + geser ringan 240ms, bukan ganti teks kasar.
/// [statusKey] membedakan status; isi se-status tidak
/// menganimasikan ulang.
class AiStatusMorph extends StatelessWidget {
  final Object statusKey;
  final Widget child;

  const AiStatusMorph({
    super.key,
    required this.statusKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: SsrMotion.dur(context, SsrMotion.standard),
      reverseDuration:
          SsrMotion.dur(context, SsrMotion.exitOf(SsrMotion.standard)),
      switchInCurve: SsrMotion.enter,
      switchOutCurve: SsrMotion.exit,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.center,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.18),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(statusKey), child: child),
    );
  }
}

/// Reveal headline sekali saat permukaan muncul: sapuan gradien
/// aksen kiri->kanan + blur menurun, berakhir di warna teks
/// normal. Perubahan teks sesudahnya tidak mengulang sapuan.
/// Reduce-motion = teks biasa.
class AiHeadlineReveal extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const AiHeadlineReveal({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    if (SsrMotion.reduced(context)) return Text(text, style: style);
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: SsrMotion.dur(context, SsrMotion.screen),
      curve: SsrMotion.enter,
      builder: (context, t, _) {
        // Sapuan masuk dari kiri, lalu gradien mint->cyan->violet
        // MENETAP di teks status (+338: headline +337 kembali
        // polos sesudah sapuan, terasa kurang premium).
        final shift = -0.55 * (1 - t);
        double stop(double v) => v.clamp(0.0, 1.0);
        final Widget child = ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              scheme.primary,
              const Color(0xFF38BDF8),
              const Color(0xFFA78BFA),
              scheme.primary,
            ],
            stops: [
              stop(shift),
              stop(shift + 0.42),
              stop(shift + 0.74),
              stop(shift + 1.08),
            ],
          ).createShader(bounds),
          child: Text(
            text,
            style: (style ?? const TextStyle()).copyWith(
              color: Colors.white,
            ),
          ),
        );
        return Opacity(opacity: 0.35 + 0.65 * t, child: child);
      },
    );
  }
}

/// Entrance spring ringan: naik + skala dengan overshoot kecil
/// lalu settle (~420ms). Hanya transform+opacity, tidak
/// memblokir sentuhan/aksi. Reduce-motion = tampil langsung.
class AiSpringEntrance extends StatelessWidget {
  final Widget child;

  const AiSpringEntrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: SsrMotion.dur(
        context,
        const Duration(milliseconds: 420),
      ),
      curve: Curves.easeOutBack,
      builder: (context, t, inner) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - t)),
          child: Transform.scale(
            scale: 0.965 + 0.035 * t,
            child: inner,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Cincin cahaya spektrum berjalan mengelilingi tombol aksi AI,
/// hanya saat AI sedang bekerja. Overlay tanpa mengubah layout
/// tombol; reduce-motion = cincin statis tipis.
class AiEnergyRing extends StatefulWidget {
  final bool active;
  final double radius;
  final Widget child;

  const AiEnergyRing({
    super.key,
    required this.active,
    required this.radius,
    required this.child,
  });

  @override
  State<AiEnergyRing> createState() => _AiEnergyRingState();
}

class _AiEnergyRingState extends State<AiEnergyRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  void _sync() {
    final reduced = SsrMotion.reduced(context);
    if (widget.active && !reduced) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AiEnergyRing old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SsrMotion.reduced(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: widget.active ? 1 : 0,
              duration: SsrMotion.dur(context, SsrMotion.standard),
              curve: SsrMotion.enter,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) => CustomPaint(
                    painter: _AiRingPainter(
                      angle: reduced ? 0.6 : aiQuantizedPhase(_ctrl.value, 72),
                      alphaScale: reduced ? 0.45 : 1,
                      radius: widget.radius,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AiRingPainter extends CustomPainter {
  final double angle;
  final double alphaScale;
  final double radius;

  const _AiRingPainter({
    required this.angle,
    required this.alphaScale,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = (Offset.zero & size).inflate(1);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    for (final (width, alpha) in [(6.0, 0.22), (2.5, 0.9)]) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = SweepGradient(
          colors: [
            for (final c in aiSpectrumColors)
              c.withValues(alpha: alpha * alphaScale),
          ],
          transform: GradientRotation(angle),
        ).createShader(rect);
      if (width > 3) {
        paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      }
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(_AiRingPainter old) =>
      old.angle != angle ||
      old.alphaScale != alphaScale ||
      old.radius != radius;
}


/// Panel liquid glass (+338): membran kaca translucent turun dari
/// atas sheet suara, tepi bawah bergelombang melengkung dengan rim
/// iridescent cyan/violet. Gelombang mengikuti level PCM asli
/// (keras = amplitudo naik, diam = riak tenang); saat memproses
/// panel menyusut menjepit seperti lensa/tetesan, lalu membuka
/// lagi. Ringan: satu CustomPaint gradien, TANPA BackdropFilter,
/// RepaintBoundary, loop berhenti saat tidak aktif. Reduce-motion
/// = panel statis tanpa gelombang berjalan.
class AiLiquidGlassPanel extends StatefulWidget {
  /// Level suara 0..1 dari PCM asli.
  final double level;
  final bool processing;
  final bool active;

  /// Radius sudut atas sheet yang ditempeli panel.
  final double radius;

  const AiLiquidGlassPanel({
    super.key,
    required this.level,
    required this.processing,
    required this.active,
    this.radius = 20,
  });

  @override
  State<AiLiquidGlassPanel> createState() => _AiLiquidGlassPanelState();
}

class _AiLiquidGlassPanelState extends State<AiLiquidGlassPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  void _sync() {
    final reduced = SsrMotion.reduced(context);
    if (widget.active && !reduced) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AiLiquidGlassPanel old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SsrMotion.reduced(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.active ? 1 : 0,
        duration: SsrMotion.dur(
          context,
          widget.active
              ? SsrMotion.sheet
              : SsrMotion.exitOf(SsrMotion.sheet),
        ),
        curve: widget.active ? SsrMotion.enter : SsrMotion.exit,
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(widget.radius),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: aiLiquidPanelHeightFactor(
                processing: widget.processing,
              ),
              end: aiLiquidPanelHeightFactor(
                processing: widget.processing,
              ),
            ),
            duration: SsrMotion.dur(context, SsrMotion.sheet),
            curve: SsrMotion.move,
            builder: (context, factor, _) => RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) => SizedBox(
                  width: double.infinity,
                  height: 132 * factor,
                  child: CustomPaint(
                    painter: _AiLiquidPainter(
                      level: reduced ? 0.18 : widget.level,
                      processing: widget.processing,
                      phase: reduced ? 0.8 : aiQuantizedPhase(_ctrl.value, 180),
                      primary: scheme.primary,
                      dark: dark,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AiLiquidPainter extends CustomPainter {
  final double level;
  final bool processing;
  final double phase;
  final Color primary;
  final bool dark;

  const _AiLiquidPainter({
    required this.level,
    required this.processing,
    required this.phase,
    required this.primary,
    required this.dark,
  });

  Path _wavePath(Size size, double phaseShift, double ampScale) {
    final amp = aiLiquidWaveAmplitude(level, processing: processing) *
        ampScale;
    final baseY = size.height - amp - 4;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, baseY);
    for (var x = size.width; x >= 0; x -= 6) {
      final u = x / size.width;
      // Envelope sin(pi*u): gelombang paling hidup di tengah,
      // menempel tenang di kedua tepi (surface tension).
      final envelope = 0.35 + 0.65 * math.sin(math.pi * u);
      final y = baseY +
          math.sin(u * math.pi * 3.2 + phase + phaseShift) *
              amp *
              envelope;
      path.lineTo(x, y);
    }
    return path..close();
  }

  Path _rimPath(Size size) {
    final amp = aiLiquidWaveAmplitude(level, processing: processing);
    final baseY = size.height - amp - 4;
    final path = Path();
    for (var x = 0.0; x <= size.width; x += 6) {
      final u = x / size.width;
      final envelope = 0.35 + 0.65 * math.sin(math.pi * u);
      final y = baseY +
          math.sin(u * math.pi * 3.2 + phase) * amp * envelope;
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    // Isian membran: gradien vertikal mint -> cyan -> violet,
    // makin transparan ke tepi gelombang.
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primary.withValues(alpha: dark ? 0.34 : 0.24),
          const Color(0xFF38BDF8).withValues(alpha: dark ? 0.20 : 0.15),
          const Color(0xFFA78BFA).withValues(alpha: dark ? 0.10 : 0.07),
        ],
        stops: const [0, 0.62, 1],
      ).createShader(rect);
    canvas.drawPath(_wavePath(size, 0, 1), fill);
    // Rim iridescent di tepi gelombang + garis putih tipis di
    // atasnya: tepi cair yang menangkap cahaya.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF5FCBB0),
          Color(0xFF38BDF8),
          Color(0xFFA78BFA),
          Color(0xFFF472B6),
        ],
      ).createShader(rect);
    canvas.drawPath(_rimPath(size), rim);
    final rimLight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: dark ? 0.38 : 0.55);
    canvas.save();
    canvas.translate(0, -1.6);
    canvas.drawPath(_rimPath(size), rimLight);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AiLiquidPainter old) =>
      old.level != level ||
      old.processing != processing ||
      old.phase != phase ||
      old.primary != primary ||
      old.dark != dark;
}


/// Tinggi bar waveform (0..1): mendengar = level PCM riwayat;
/// memproses = napas gelombang berjalan halus (bukan titik flat
/// vonis +338), tetap murni agar bisa dites.
double aiWaveBarLevel({
  required double level,
  required int index,
  bool processing = false,
  double phase = 0,
}) {
  if (!processing) return level.clamp(0.0, 1.0);
  return (0.34 + 0.30 * math.sin(phase + index * 0.55)).clamp(0.0, 1.0);
}

/// Waveform SATU CustomPainter (+339): dulu 28 AnimatedContainer
/// masing-masing boxShadow blur (28 blur/frame). Sekarang satu
/// halo lembut di belakang + bar gradien tanpa blur sama sekali.
/// Loop napas hanya saat memproses; mendengar repaint mengikuti
/// level yang sudah di-throttle pemanggil.
class AiWaveform extends StatefulWidget {
  final List<double> levels;
  final bool processing;
  final Color color;
  const AiWaveform({
    super.key,
    required this.levels,
    required this.color,
    this.processing = false,
  });
  @override
  State<AiWaveform> createState() => _AiWaveformState();
}

class _AiWaveformState extends State<AiWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  void _sync() {
    final reduced = SsrMotion.reduced(context);
    if (widget.processing && !reduced) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AiWaveform old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SsrMotion.reduced(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => CustomPaint(
          size: const Size(double.infinity, 72),
          painter: _AiWavePainter(
            levels: widget.levels,
            processing: widget.processing && !reduced,
            phase: aiQuantizedPhase(_ctrl.value, 42),
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _AiWavePainter extends CustomPainter {
  final List<double> levels;
  final bool processing;
  final double phase;
  final Color color;
  const _AiWavePainter({
    required this.levels,
    required this.processing,
    required this.phase,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || levels.isEmpty) return;
    final rect = Offset.zero & size;
    // Satu halo lembut di belakang seluruh waveform (pengganti
    // 28 boxShadow blur per bar).
    final halo = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.16),
          color.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, halo);
    const barW = 6.0;
    const gap = 4.0;
    final totalW = levels.length * barW + (levels.length - 1) * gap;
    var x = (size.width - totalW) / 2;
    for (var i = 0; i < levels.length; i++) {
      final lv = aiWaveBarLevel(
        level: levels[i],
        index: i,
        processing: processing,
        phase: phase,
      );
      final h = 8 + lv * 56;
      final u = i / levels.length;
      final barPaint = Paint()
        ..color = Color.lerp(color, const Color(0xFF38BDF8), u)!
            .withValues(alpha: 0.45 + 0.55 * u);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h) / 2, barW, h),
          const Radius.circular(3),
        ),
        barPaint,
      );
      x += barW + gap;
    }
  }

  @override
  bool shouldRepaint(_AiWavePainter old) =>
      old.levels != levels ||
      old.processing != processing ||
      old.phase != phase ||
      old.color != color;
}

/// Kartu kaca gelap (+339 draft glass): gradien translusen + rim
/// highlight 1px + border gradien tipis, TANPA BackdropFilter
/// (ringan, keterbacaan tetap nomor satu).
class AiGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AiGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [
                  Colors.white.withValues(alpha: 0.09),
                  scheme.primary.withValues(alpha: 0.07),
                  Colors.white.withValues(alpha: 0.03),
                ]
              : [
                  Colors.white.withValues(alpha: 0.85),
                  scheme.primary.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.55),
                ],
        ),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.16)
              : scheme.primary.withValues(alpha: 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: dark ? 0.14 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Masuk berjenjang halus (baris draft): fade + naik 10px,
/// jeda 45ms per indeks (maks 8), lewat SsrMotion.
class AiStaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  const AiStaggerIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final i = index.clamp(0, 8);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: SsrMotion.dur(
        context,
        Duration(milliseconds: 380 + i * 45),
      ),
      curve: SsrMotion.enter,
      builder: (context, t, inner) {
        final start = (i * 45) / (380 + i * 45);
        final v = ((t - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - v)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }
}
