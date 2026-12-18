import 'package:flutter/material.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';

/// Baris transaksi gaya referensi TAHAP 3 (baru, belum dipakai layar).
///
/// Ikon kategori dalam kotak membulat pastel + nama + tanggal, nominal
/// tabular rata kanan (hijau masuk / merah keluar).
class TransactionItem extends StatelessWidget {
  /// Nama kategori untuk tile clay hitam-putih (+345).
  final String category;

  /// Warna ikon di atas kotak pastel (kotak = warna 14% alpha).
  final Color tint;

  /// Nama transaksi / kategori.
  final String title;

  /// Tanggal tampil ("26 Sep 2026 • 12:04").
  final String date;

  /// Nominal yang sudah diformat (mis. via amt()).
  final String amount;

  /// True = pemasukan (hijau), false = pengeluaran (merah).
  final bool isIncome;

  /// True = netral navy (mis. transfer). Mengalahkan [isIncome].
  final bool neutral;

  final VoidCallback? onTap;

  const TransactionItem({
    super.key,
    required this.category,
    required this.tint,
    required this.title,
    required this.date,
    required this.amount,
    required this.isIncome,
    this.neutral = false,
    this.onTap,
  });

  /// Warna nominal sadar-tema: teks makna uang mengikuti primer /
  /// destruktif per tema (fill success/error hanya untuk grafik).
  Color _amountColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (neutral) return scheme.onSurface;
    return isIncome ? scheme.primary : scheme.error;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius:
            BorderRadius.circular(DribTokens.cardRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              CategoryClayIcon(category: category, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                amount,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _amountColor(context),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
