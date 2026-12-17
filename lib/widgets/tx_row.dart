import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ssr_space/services/category_icons.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/brand_icon.dart';
import 'package:ssr_space/services/wallet_brand.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/services/tx_outbox.dart';
import 'package:ssr_space/services/tx_wallet_check.dart';
import 'package:ssr_space/services/space_logic.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/status_chip.dart';
import 'package:ssr_space/widgets/brand_icon.dart';
import 'package:ssr_space/widgets/wallet_art.dart';
import 'package:ssr_space/theme/category_emoji.dart';
import 'package:ssr_space/theme/tokens.dart';
import 'package:ssr_space/widgets/premium/glass_sheet.dart';
import 'package:ssr_space/services/receipt_scan_parse.dart';

class TxRow extends StatelessWidget {
  final SaasTransaction tx;
  final VoidCallback? onTap;
  final bool selected;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;

  /// Varian poster (Beranda): tile ikon kategori + badge dompet +
  /// nominal rata kanan + jam. Default false = tampilan lama utuh.
  final bool poster;

  /// Nama dompet untuk badge brand varian poster. Transfer memakai
  /// dompet sumber, jadi pemanggil meneruskan nama dari `walletId`.
  final String? walletName;

  /// Seam tes: id user saat ini tanpa init Supabase. Null di produksi
  /// berarti baca sesi Supabase seperti sebelumnya.
  final String? currentUserId;

  const TxRow({
    super.key,
    required this.tx,
    this.onTap,
    this.selected = false,
    this.onDelete,
    this.onEdit,
    this.poster = false,
    this.walletName,
    this.currentUserId,
  });

  String get _kindLabel {
    switch (tx.type) {
      case 'in':
        return tr('tx_in');
      case 'transfer':
        return tr('tx_transfer');
      default:
        return tr('tx_out');
    }
  }

  Color _amountColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (tx.type == 'in') return scheme.primary;
    if (tx.type == 'out') return scheme.error;
    return scheme.onSurface;
  }

  IconData get _directionIcon {
    if (tx.type == 'in') return AppIcons.txIn;
    if (tx.type == 'out') return AppIcons.txOut;
    return AppIcons.transfer;
  }

  String get _signedAmount {
    final nominal = amt(tx.amount);
    if (tx.type == 'in') return '+ $nominal';
    if (tx.type == 'out') return '− $nominal';
    return nominal;
  }

  String get _subtitle {
    final when = txWhenLabel(tx.date, tx.createdAt);
    final code = tx.code;
    if (code == null || code.isEmpty) return when;
    if (when.isEmpty) return code;
    return '$when · $code';
  }

  /// Judul varian poster: baris pertama catatan (bukan detail struk),
  /// selain itu kategori, selain itu label jenis.
  String get _posterTitle {
    final n = tx.note;
    if (n != null && n.trim().isNotEmpty && !isReceiptDetailNote(n)) {
      return n.trim().split('\n').first.trim();
    }
    final c = tx.category?.trim() ?? '';
    if (c.isNotEmpty) return c;
    return _kindLabel;
  }

  /// Brand terdeteksi dari catatan (bukan detail struk) lalu kategori.
  String? get _brandId {
    final n = tx.note;
    return detectBrandIcon([
      if (n != null && !isReceiptDetailNote(n)) n,
      tx.category,
    ]);
  }

  /// Tile ikon kategori: logo brand asli menang bila brand terdeteksi
  /// dari catatan/kategori; selain itu meta kustom user, lalu tile
  /// kategori sadar tema `catTileFor` dengan ikon `svgForCategory`.
  /// Kategori kosong = tile arah (masuk/keluar/transfer) bertint
  /// warna nominal, supaya SETIAP baris selalu punya tile seukuran.
  Widget _tile(BuildContext context, double size) {
    final brandId = _brandId;
    if (brandId != null) {
      return BrandIcon(
        id: brandId,
        size: size,
        fallback: DuoIcon(
          iconForCategory(tx.category),
          size: size / 2,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }
    final cat = tx.category?.trim() ?? '';
    if (cat.isEmpty) {
      final c = _amountColor(context);
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(SsrRadius.tile),
        ),
        child: Center(child: DuoIcon(_directionIcon, size: size / 2, color: c)),
      );
    }
    return ValueListenableBuilder<Map<String, CatMeta>>(
      valueListenable: categoryMeta,
      builder: (context, metas, _) {
        final meta = metas[cat];
        final Color bg;
        final Color fg;
        final String svg;
        if (meta != null) {
          fg = metaSlotColor(context, meta.color);
          bg = fg.withValues(alpha: 0.14);
          svg = svgForMetaIcon(meta.icon);
        } else {
          final t = catTileFor(context, cat);
          bg = t.bg;
          fg = t.fg;
          svg = svgForCategory(cat);
        }
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(SsrRadius.tile),
          ),
          child: Center(
            child: SvgPicture.asset(
              svg,
              width: size / 2,
              height: size / 2,
              colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
              errorBuilder: (_, _, _) =>
                  DuoIcon(iconForCategory(cat), size: size / 2, color: fg),
            ),
          ),
        );
      },
    );
  }

  /// Isi baris varian poster: tile + judul/badge/kategori di kiri,
  /// nominal bertanda + jam di kanan, chip di baris bawah selebar kartu.
  Widget _posterBody(BuildContext context, bool compact, String myId) {
    final theme = Theme.of(context);
    final amountColor = _amountColor(context);
    final title = _posterTitle;
    final cat = tx.category?.trim() ?? '';
    final showCat = cat.isNotEmpty && cat != title;
    // Dedup: badge dompet tidak tampil bila brand-nya sama dengan
    // logo tile besar (BCA jangan muncul dua kali sebaris). Badge
    // tetap tampil bila brand dompet beda dari tile.
    final walletBrandId = detectBrandIcon([walletName]);
    final brand = (walletName == null || walletBrandId == _brandId)
        ? null
        : brandForWallet(walletName);
    final time = txTime(tx.createdAt);
    final chips = _chips(myId, poster: true);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? 4.0 : GlassSpace.sm,
        horizontal: GlassSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _tile(context, 44),
              const SizedBox(width: GlassSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (brand != null || showCat) ...[
                      SizedBox(height: compact ? 3.0 : 6.0),
                      Row(
                        children: [
                          if (brand != null) ...[
                            WalletArt('cash', name: walletName, size: 18),
                            const SizedBox(width: 6),
                          ],
                          if (showCat)
                            Flexible(
                              child: Text(
                                cat,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _signedAmount,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: amountColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (time.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      time,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 4, runSpacing: 2, children: chips),
          ],
        ],
      ),
    );
  }

  List<Widget> _chips(String myId, {bool poster = false}) {
    final by = tx.createdBy;
    final r = (by == null || by.isEmpty) ? null : actorLabel(by, myId);
    final byLabel = r == null
        ? null
        : (r.$2
              ? tr('sp_by_you')
              : tr('sp_by_member').replaceFirst('{s}', r.$1));
    // P0-2: penanda jujur catatan belum tersinkron / gagal sinkron.
    final syncChip = TxOutbox.failedTxIds.contains(tx.id)
        ? StatusChip(
            label: tr('ob_failed'),
            tone: StatusTone.danger,
            isSmall: poster,
          )
        : TxOutbox.pendingTxIds.contains(tx.id)
            ? StatusChip(
                label: tr('ob_pending'),
                tone: StatusTone.accent,
                isSmall: poster,
              )
            : null;
    if (poster) {
      // Varian poster: Otomatis + tanpa-dompet + pencatat (kategori teks).
      final posterChips = <Widget>[if (syncChip != null) syncChip];
      if (tx.sourcePackage != null) {
        posterChips.add(
          StatusChip(
            label: tr('tx_auto'),
            tone: StatusTone.accent,
            icon: AppIcons.autoBadge,
            isSmall: true,
          ),
        );
      }
      if (hasNoWallet(tx)) {
        posterChips.add(
          StatusChip(
            label: tr('tx_nowallet'),
            tone: StatusTone.danger,
            isSmall: true,
          ),
        );
      }
      // Chip pencatat hanya bila anggota LAIN: "Kamu" di workspace
      // pribadi tidak membedakan apa pun, cuma kebisingan tiap baris.
      if (byLabel != null && !r!.$2) {
        posterChips.add(
          StatusChip(
            label: byLabel,
            tone: StatusTone.neutral,
            isSmall: true,
          ),
        );
      }
      return posterChips;
    }
    // Chip: otomatis, tanpa-dompet, kategori; pencatat hanya anggota lain.
    final chips = <Widget>[if (syncChip != null) syncChip];
    if (tx.sourcePackage != null) {
      chips.add(
        StatusChip(
          label: tr('tx_auto'),
          tone: StatusTone.accent,
          icon: AppIcons.autoBadge,
          isSmall: true,
        ),
      );
    }
    if (hasNoWallet(tx)) {
      chips.add(StatusChip(label: tr('tx_nowallet'), tone: StatusTone.danger));
    }
    if (tx.category != null && tx.category!.isNotEmpty) {
      chips.add(
        StatusChip(
          label: "${categoryEmoji(tx.category!)} ${tx.category!}",
          tone: StatusTone.neutral,
        ),
      );
    }
    if (byLabel != null && !r!.$2) {
      chips.add(StatusChip(label: byLabel, tone: StatusTone.neutral));
    }
    return chips;
  }

  Widget _title(ThemeData theme, Color amountColor) {
    return Row(
      children: [
        DuoIcon(_directionIcon, size: 16, color: amountColor),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$_kindLabel: ',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: _signedAmount,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: amountColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amountColor = _amountColor(context);
    final subtitle = _subtitle;
    final myId =
        currentUserId ?? SupabaseConfig.client.auth.currentUser?.id ?? '';
    final scheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: Key(tx.id),
      direction: DismissDirection.horizontal,
      // Geser kiri-ke-kanan = edit; geser kanan-ke-kiri = hapus.
      // confirmDismiss=false selalu: aksi dijalankan manual, tidak ada
      // animasi hapus yang merusak state list.
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          if (onEdit == null) return false;
          onEdit!();
          return false;
        }
        if (onDelete == null) return false;
        final ok = await _confirmDelete(context);
        if (ok == true) onDelete!();
        return false;
      },
      background: poster
          ? ClipRRect(
              borderRadius: BorderRadius.circular(SsrRadius.card),
              child: _buildEditBg(context, scheme),
            )
          : _buildEditBg(context, scheme),
      secondaryBackground: poster
          ? ClipRRect(
              borderRadius: BorderRadius.circular(SsrRadius.card),
              child: _buildDeleteBg(context, scheme),
            )
          : _buildDeleteBg(context, scheme),
      child: ValueListenableBuilder<String>(
        valueListenable: uiListStyle,
        builder: (context, listStyle, _) {
          // P3: gaya list compact/comfortable dari Settings (_ListStyleCard).
          // Baris datar (Task 7): tanpa kartu per baris — permukaan grup
          // disediakan pemanggil (kartu grup per hari / DribCard / sheet).
          // Padding internal dipertahankan dari kartu lama.
          final compact = listStyle == 'compact';
          if (poster) {
            return GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: _posterBody(context, compact, myId),
            );
          }
          return Padding(
            padding: EdgeInsets.symmetric(
              vertical: compact ? 4.0 : GlassSpace.sm,
              horizontal: GlassSpace.md,
            ),
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tile selalu ada (brand/kategori/arah) supaya
                  // alignment antar baris tidak loncat.
                  _tile(context, 40),
                  const SizedBox(width: GlassSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _title(theme, amountColor),
                        SizedBox(height: compact ? 3.0 : 6.0),
                        Wrap(spacing: 4, runSpacing: 2, children: _chips(myId)),
                        if (subtitle.isNotEmpty) ...[
                          SizedBox(height: compact ? 2.0 : 4.0),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                        if (tx.note != null && tx.note!.isNotEmpty) ...[
                          SizedBox(height: compact ? 2.0 : 4.0),
                          GestureDetector(
                            onTap: () => showNoteDialog(context, tx.note!),
                            child: Text(
                              tx.note!,
                              style: theme.textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Latar saat geser kiri-ke-kanan: edit.
  Widget _buildEditBg(BuildContext context, ColorScheme scheme) {
    return Container(
      color: scheme.primary,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: const Text(
        'Edit',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  /// Latar saat geser kanan-ke-kiri: hapus.
  Widget _buildDeleteBg(BuildContext context, ColorScheme scheme) {
    return Container(
      color: scheme.error,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        tr('tx_delete'),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  /// Dialog konfirmasi hapus. True = user setuju.
  Future<bool?> _confirmDelete(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('tx_del_title')),
        content: Text(tr('tx_del_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('tx_delete')),
          ),
        ],
      ),
    );
  }
}

/// Tampilkan dialog baca catatan transaksi (teks penuh).
/// Catatan detail struk ([STRUK]) dirender monospace gaya struk.
void showNoteDialog(BuildContext context, String note) {
  final receipt = isReceiptDetailNote(note);
  showGlassDialog(
    context: context,
    title: Text(tr('tx_f_note')),
    content: SingleChildScrollView(
      child: Text(
        note,
        style: receipt ? const TextStyle(fontFamily: 'monospace') : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('close')),
      ),
    ],
  );
}
