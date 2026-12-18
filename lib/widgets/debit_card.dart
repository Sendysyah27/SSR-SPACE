import 'package:flutter/material.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

/// Kartu debit datar hitam-putih Beranda (+345): permukaan SURPLUS
/// periode aktif. Gelap = kartu hitam teks putih, terang = kartu putih
/// teks hitam, nol hijau. Angka dinamis dari pemanggil (logika/query
/// Beranda tidak berubah); nominal ikut samarkan lewat [AnimatedAmount]
/// + [amt]. Maskot kucing clay = aset generate existing, pola gelombang
/// = crop halus dari gambar acuan (tint mengikuti tema).
class DebitSurplusCard extends StatelessWidget {
  final double surplus;
  final double totalIn;
  final double totalOut;

  /// Porsi masuk dari total arus 0..1 (bar kecil hitam-putih).
  final double inShare;

  /// Label SURPLUS/DEFISIT (sudah terlokalisasi pemanggil).
  final String label;

  /// "Selisih <periode>" terlokalisasi.
  final String diffLabel;

  /// Label periode aktif ("Desember 2026" dsb).
  final String periodLabel;

  /// Teks persen vs pengeluaran, null = sembunyi.
  final String? pctLabel;
  final String inLabel;
  final String outLabel;

  /// Nama pemegang kartu (data workspace bila ada, fallback pemanggil).
  final String holderName;
  final VoidCallback? onAmountTap;
  final VoidCallback? onInTap;
  final VoidCallback? onOutTap;

  const DebitSurplusCard({
    super.key,
    required this.surplus,
    required this.totalIn,
    required this.totalOut,
    required this.inShare,
    required this.label,
    required this.diffLabel,
    required this.periodLabel,
    required this.pctLabel,
    required this.inLabel,
    required this.outLabel,
    required this.holderName,
    this.onAmountTap,
    this.onInTap,
    this.onOutTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF050505) : Colors.white;
    final fg = dark ? Colors.white : Colors.black;
    final dim = fg.withValues(alpha: 0.62);
    final hairline = fg.withValues(alpha: dark ? 0.28 : 0.16);
    final share = inShare < 0 ? 0.0 : (inShare > 1 ? 1.0 : inShare);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              right: 0,
              bottom: 0,
              width: 300,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/illustrations/debit_wave.png',
                  fit: BoxFit.cover,
                  cacheWidth: 600,
                  color: fg.withValues(alpha: 0.5),
                  colorBlendMode: BlendMode.srcIn,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SSR SPACE',
                              style: TextStyle(
                                fontFamily: 'Fraunces',
                                fontSize: 23,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                                height: 1.1,
                                color: fg,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'DEBIT',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 4.5,
                                color: dim,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: fg.withValues(alpha: dark ? 0.08 : 0.04),
                          border: Border.all(color: hairline),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/illustrations/clay_maskot_kucing.png',
                            fit: BoxFit.cover,
                            cacheWidth: 168,
                            errorBuilder: (_, _, _) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _ChipMark(fg: fg, hairline: hairline),
                      const SizedBox(width: 10),
                      Icon(Icons.contactless, size: 22, color: dim),
                      const Spacer(),
                      if (pctLabel != null)
                        Text(
                          pctLabel!,
                          style: TextStyle(fontSize: 11.5, color: dim),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.2,
                      color: dim,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: onAmountTap,
                    behavior: onAmountTap == null
                        ? null
                        : HitTestBehavior.opaque,
                    child: AnimatedAmount(
                      value: surplus,
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.5,
                        height: 1.15,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$diffLabel · $periodLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: dim),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(
                      height: 3,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: fg.withValues(alpha: 0.14),
                            ),
                          ),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: share,
                                heightFactor: 1,
                                child: ColoredBox(color: fg),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(height: 1, color: hairline),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _FlowLine(
                          label: inLabel,
                          value: totalIn,
                          fg: fg,
                          dim: dim,
                          onTap: onInTap,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _FlowLine(
                          label: outLabel,
                          value: totalOut,
                          fg: fg,
                          dim: dim,
                          onTap: onOutTap,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          holderName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.6,
                            color: dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip kartu sederhana (elemen UI, bukan figur): kotak membulat +
/// garis kontak hairline.
class _ChipMark extends StatelessWidget {
  final Color fg;
  final Color hairline;
  const _ChipMark({required this.fg, required this.hairline});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 28,
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: hairline),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 13,
            child: Container(height: 1, color: hairline),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            left: 12,
            child: Container(width: 1, color: hairline),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: 12,
            child: Container(width: 1, color: hairline),
          ),
        ],
      ),
    );
  }
}

/// Baris Masuk/Keluar kecil di kaki kartu; ketuk membuka sheet rincian
/// (perilaku lama dipertahankan pemanggil).
class _FlowLine extends StatelessWidget {
  final String label;
  final double value;
  final Color fg;
  final Color dim;
  final VoidCallback? onTap;
  const _FlowLine({
    required this.label,
    required this.value,
    required this.fg,
    required this.dim,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: onTap == null ? null : HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
              color: dim,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedAmount(
            value: value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
