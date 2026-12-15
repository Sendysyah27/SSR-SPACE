import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ssr_space/theme/cool_icons.dart';

/// Keluarga font Phosphor Duotone yang dibundel (lihat pubspec).
const String kPhosphorDuotoneFamily = 'PhosphorDuotone';

/// Peta semantik ikon aplikasi ke Phosphor duotone.
///
/// Font divendor langsung (tanpa paket `phosphor_flutter` yang tak kompatibel
/// dengan Flutter stable kini: `IconData` sudah `final`). Render lewat widget
/// [DuoIcon], bukan `Icon`: hanya [DuoIcon] yang menggambar lapisan sekunder
/// pada opacity 20% (tint zamrud lembut), sesuai token desain.
class AppIcons {
  AppIcons._();

  // Navigasi bawah & aksi utama
  static const home = IconData(0xe2c3, fontFamily: kPhosphorDuotoneFamily);
  static const transactions = IconData(
    0xe3f1,
    fontFamily: kPhosphorDuotoneFamily,
  );
  static const budget = IconData(0xea05, fontFamily: kPhosphorDuotoneFamily);
  static const reports = IconData(0xe151, fontFamily: kPhosphorDuotoneFamily);
  static const menu = IconData(0xe465, fontFamily: kPhosphorDuotoneFamily);
  static const add = IconData(0xe3d5, fontFamily: kPhosphorDuotoneFamily);

  // Kategori transaksi (pengganti Material di category_icons)
  static const food = IconData(0xe263, fontFamily: kPhosphorDuotoneFamily);
  static const transport = IconData(0xe113, fontFamily: kPhosphorDuotoneFamily);
  static const shopping = IconData(0xe419, fontFamily: kPhosphorDuotoneFamily);
  static const bills = IconData(0xe3f1, fontFamily: kPhosphorDuotoneFamily);
  static const health = IconData(0xe2a9, fontFamily: kPhosphorDuotoneFamily);
  static const education = IconData(0xe62d, fontFamily: kPhosphorDuotoneFamily);
  static const entertainment = IconData(
    0xe8c3,
    fontFamily: kPhosphorDuotoneFamily,
  );
  static const income = IconData(0xe54d, fontFamily: kPhosphorDuotoneFamily);
  static const topup = IconData(0xe467, fontFamily: kPhosphorDuotoneFamily);
  static const transfer = IconData(0xe0a1, fontFamily: kPhosphorDuotoneFamily);
  static const categoryFallback = IconData(
    0xec5f,
    fontFamily: kPhosphorDuotoneFamily,
  );

  // Arah transaksi
  static const txIn = IconData(0xe041, fontFamily: kPhosphorDuotoneFamily);
  static const txOut = IconData(0xe093, fontFamily: kPhosphorDuotoneFamily);
  static const arrowDown = IconData(0xe03f, fontFamily: kPhosphorDuotoneFamily);
  static const arrowUp = IconData(0xe08f, fontFamily: kPhosphorDuotoneFamily);
  static const autoBadge = IconData(0xe2df, fontFamily: kPhosphorDuotoneFamily);

  // Dompet
  static const wallet = IconData(0xe68b, fontFamily: kPhosphorDuotoneFamily);
  static const walletCash = IconData(
    0xe589,
    fontFamily: kPhosphorDuotoneFamily,
  );
  static const walletEwallet = IconData(
    0xe1e1,
    fontFamily: kPhosphorDuotoneFamily,
  );
  static const walletBank = IconData(
    0xe0b5,
    fontFamily: kPhosphorDuotoneFamily,
  );

  // Menu Lainnya & utilitas
  static const workspace = IconData(0xe105, fontFamily: kPhosphorDuotoneFamily);
  static const workspaceSwitch = IconData(
    0xe0a1,
    fontFamily: kPhosphorDuotoneFamily,
  );
  static const invite = IconData(0xe68f, fontFamily: kPhosphorDuotoneFamily);
  // Anggota keluarga: codepoint bebas, render selalu via Coolicons
  // (font Phosphor sudah dilepas) — jangan pakai untuk glyph Phosphor.
  static const members = IconData(0xe1f1, fontFamily: kPhosphorDuotoneFamily);
  static const tracking = IconData(0xe0cf, fontFamily: kPhosphorDuotoneFamily);
  static const backup = IconData(0xe20d, fontFamily: kPhosphorDuotoneFamily);
  static const billing = IconData(0xe1d3, fontFamily: kPhosphorDuotoneFamily);
  static const logout = IconData(0xe42b, fontFamily: kPhosphorDuotoneFamily);
  static const revoke = IconData(0xe2e9, fontFamily: kPhosphorDuotoneFamily);
  static const scan = IconData(0xe095, fontFamily: kPhosphorDuotoneFamily);
  static const monthPrev = IconData(0xe139, fontFamily: kPhosphorDuotoneFamily);
  static const monthNext = IconData(0xe13b, fontFamily: kPhosphorDuotoneFamily);
  static const chevron = IconData(0xe13b, fontFamily: kPhosphorDuotoneFamily);
  static const eye = IconData(0xe221, fontFamily: kPhosphorDuotoneFamily);
  static const eyeOff = IconData(0xe225, fontFamily: kPhosphorDuotoneFamily);
  static const error = IconData(0xe1b7, fontFamily: kPhosphorDuotoneFamily);
  static const lock = IconData(0xe2fb, fontFamily: kPhosphorDuotoneFamily);
  static const addUser = IconData(0xe4d1, fontFamily: kPhosphorDuotoneFamily);
  static const success = IconData(0xe607, fontFamily: kPhosphorDuotoneFamily);

  // Aksi & utilitas umum (pengganti Material Icons)
  static const close = IconData(0xe4f7, fontFamily: kPhosphorDuotoneFamily);
  static const back = IconData(0xe059, fontFamily: kPhosphorDuotoneFamily);
  static const check = IconData(0xe183, fontFamily: kPhosphorDuotoneFamily);
  static const trash = IconData(0xe4a7, fontFamily: kPhosphorDuotoneFamily);
  static const search = IconData(0xe30d, fontFamily: kPhosphorDuotoneFamily);
  static const history = IconData(0xe1a1, fontFamily: kPhosphorDuotoneFamily);
  static const clock = IconData(0xe19b, fontFamily: kPhosphorDuotoneFamily);
  static const calendar = IconData(0xe10b, fontFamily: kPhosphorDuotoneFamily);
  static const backspace = IconData(0xe0af, fontFamily: kPhosphorDuotoneFamily);
  static const settings = IconData(0xe271, fontFamily: kPhosphorDuotoneFamily);
  static const warning = IconData(0xe4e3, fontFamily: kPhosphorDuotoneFamily);
  static const mail = IconData(0xe219, fontFamily: kPhosphorDuotoneFamily);
  // Suara (voice input): codepoint bebas, render selalu via Coolicons
  // (font Phosphor sudah dilepas) — jangan pakai untuk glyph Phosphor.
  static const voice = IconData(0xe1f0, fontFamily: kPhosphorDuotoneFamily);
  // Premium garapan (Task 2 input/voice): codepoint bebas setelah anggota
  // (0xe1f1), render SELALU via SVG premium — jangan pakai glyph Phosphor.
  static const chat = IconData(0xe1f2, fontFamily: kPhosphorDuotoneFamily);
  static const docOcr = IconData(0xe1f3, fontFamily: kPhosphorDuotoneFamily);
  static const camera = IconData(0xe1f4, fontFamily: kPhosphorDuotoneFamily);
  static const cloudOff = IconData(0xe1b7, fontFamily: kPhosphorDuotoneFamily);

  /// Lapisan sekunder untuk [icon] (diri sendiri bila tak dikenal).
  static IconData subOf(IconData icon) {
    switch (icon.codePoint) {
      case 0xe2c3:
        return const IconData(0xe2c2, fontFamily: kPhosphorDuotoneFamily);
      case 0xe3f1:
        return const IconData(0xe3ec, fontFamily: kPhosphorDuotoneFamily);
      case 0xea05:
        return const IconData(0xea04, fontFamily: kPhosphorDuotoneFamily);
      case 0xe151:
        return const IconData(0xe150, fontFamily: kPhosphorDuotoneFamily);
      case 0xe465:
        return const IconData(0xe464, fontFamily: kPhosphorDuotoneFamily);
      case 0xe3d5:
        return const IconData(0xe3d4, fontFamily: kPhosphorDuotoneFamily);
      case 0xe263:
        return const IconData(0xe262, fontFamily: kPhosphorDuotoneFamily);
      case 0xe113:
        return const IconData(0xe112, fontFamily: kPhosphorDuotoneFamily);
      case 0xe419:
        return const IconData(0xe418, fontFamily: kPhosphorDuotoneFamily);
      case 0xe2a9:
        return const IconData(0xe2a8, fontFamily: kPhosphorDuotoneFamily);
      case 0xe62d:
        return const IconData(0xe62c, fontFamily: kPhosphorDuotoneFamily);
      case 0xe8c3:
        return const IconData(0xe8c2, fontFamily: kPhosphorDuotoneFamily);
      case 0xe54d:
        return const IconData(0xe54c, fontFamily: kPhosphorDuotoneFamily);
      case 0xe467:
        return const IconData(0xe466, fontFamily: kPhosphorDuotoneFamily);
      case 0xe0a1:
        return const IconData(0xe0a0, fontFamily: kPhosphorDuotoneFamily);
      case 0xec5f:
        return const IconData(0xec5e, fontFamily: kPhosphorDuotoneFamily);
      case 0xe041:
        return const IconData(0xe040, fontFamily: kPhosphorDuotoneFamily);
      case 0xe093:
        return const IconData(0xe092, fontFamily: kPhosphorDuotoneFamily);
      case 0xe03f:
        return const IconData(0xe03e, fontFamily: kPhosphorDuotoneFamily);
      case 0xe08f:
        return const IconData(0xe08e, fontFamily: kPhosphorDuotoneFamily);
      case 0xe2df:
        return const IconData(0xe2de, fontFamily: kPhosphorDuotoneFamily);
      case 0xe68b:
        return const IconData(0xe68a, fontFamily: kPhosphorDuotoneFamily);
      case 0xe589:
        return const IconData(0xe588, fontFamily: kPhosphorDuotoneFamily);
      case 0xe1e1:
        return const IconData(0xe1e0, fontFamily: kPhosphorDuotoneFamily);
      case 0xe0b5:
        return const IconData(0xe0b4, fontFamily: kPhosphorDuotoneFamily);
      case 0xe105:
        return const IconData(0xe102, fontFamily: kPhosphorDuotoneFamily);
      case 0xe68f:
        return const IconData(0xe68e, fontFamily: kPhosphorDuotoneFamily);
      case 0xe0cf:
        return const IconData(0xe0ce, fontFamily: kPhosphorDuotoneFamily);
      case 0xe20d:
        return const IconData(0xe20c, fontFamily: kPhosphorDuotoneFamily);
      case 0xe1d3:
        return const IconData(0xe1d2, fontFamily: kPhosphorDuotoneFamily);
      case 0xe42b:
        return const IconData(0xe42a, fontFamily: kPhosphorDuotoneFamily);
      case 0xe2e9:
        return const IconData(0xe2e8, fontFamily: kPhosphorDuotoneFamily);
      case 0xe095:
        return const IconData(0xe094, fontFamily: kPhosphorDuotoneFamily);
      case 0xe139:
        return const IconData(0xe138, fontFamily: kPhosphorDuotoneFamily);
      case 0xe13b:
        return const IconData(0xe13a, fontFamily: kPhosphorDuotoneFamily);
      case 0xe221:
        return const IconData(0xe220, fontFamily: kPhosphorDuotoneFamily);
      case 0xe225:
        return const IconData(0xe224, fontFamily: kPhosphorDuotoneFamily);
      case 0xe1b7:
        return const IconData(0xe1b6, fontFamily: kPhosphorDuotoneFamily);
      case 0xe2fb:
        return const IconData(0xe2fa, fontFamily: kPhosphorDuotoneFamily);
      case 0xe4d1:
        return const IconData(0xe4d0, fontFamily: kPhosphorDuotoneFamily);
      case 0xe607:
        return const IconData(0xe606, fontFamily: kPhosphorDuotoneFamily);
      case 0xe4f7:
        return const IconData(0xe4f6, fontFamily: kPhosphorDuotoneFamily);
      case 0xe059:
        return const IconData(0xe058, fontFamily: kPhosphorDuotoneFamily);
      case 0xe183:
        return const IconData(0xe182, fontFamily: kPhosphorDuotoneFamily);
      case 0xe4a7:
        return const IconData(0xe4a6, fontFamily: kPhosphorDuotoneFamily);
      case 0xe30d:
        return const IconData(0xe30c, fontFamily: kPhosphorDuotoneFamily);
      case 0xe1a1:
        return const IconData(0xe1a0, fontFamily: kPhosphorDuotoneFamily);
      case 0xe19b:
        return const IconData(0xe19a, fontFamily: kPhosphorDuotoneFamily);
      case 0xe10b:
        return const IconData(0xe10a, fontFamily: kPhosphorDuotoneFamily);
      case 0xe0af:
        return const IconData(0xe0ae, fontFamily: kPhosphorDuotoneFamily);
      case 0xe271:
        return const IconData(0xe270, fontFamily: kPhosphorDuotoneFamily);
      case 0xe4e3:
        return const IconData(0xe4e2, fontFamily: kPhosphorDuotoneFamily);
      case 0xe219:
        return const IconData(0xe218, fontFamily: kPhosphorDuotoneFamily);
      default:
        return icon;
    }
  }
}

/// Ikon aplikasi: SVG premium garapan bila terpetakan, lalu Coolicons
/// (line, 24px), fallback duotone Phosphor bila belum. Peta di
/// [CoolSvg.premiumPathForCodePoint] dan [CoolSvg.pathForCodePoint]; warna
/// dan ukuran ikut [IconTheme] seperti [Icon] biasa sehingga call-site tak
/// berubah.
class DuoIcon extends StatelessWidget {
  final IconData icon;
  final double? size;
  final Color? color;
  final double secondaryOpacity;

  const DuoIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.secondaryOpacity = 0.20,
  });

  @override
  Widget build(BuildContext context) {
    // Urutan resolusi: premium garapan, lalu Coolicons, lalu font.
    final path = CoolSvg.premiumPathForCodePoint(icon.codePoint) ??
        CoolSvg.pathForCodePoint(icon.codePoint);
    if (path != null) {
      final theme = IconTheme.of(context);
      final c = color ?? theme.color;
      final s = size ?? theme.size;
      return SvgPicture.asset(
        path,
        width: s,
        height: s,
        colorFilter: c == null
            ? null
            : ColorFilter.mode(c, BlendMode.srcIn),
      );
    }
    final c = color ?? IconTheme.of(context).color;
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: secondaryOpacity,
          child: Icon(AppIcons.subOf(icon), size: size, color: c),
        ),
        Icon(icon, size: size, color: c),
      ],
    );
  }
}

/// Dispatcher ikon: [AppIcons] (keluarga [kPhosphorDuotoneFamily], font tak
/// dibundel) selalu lewat [DuoIcon] agar jadi SVG premium/Coolicons — jangan
/// digambar `Icon` polos (tofu). Ikon lain diteruskan apa adanya ke `Icon`.
class SsrIcon extends StatelessWidget {
  final IconData icon;
  final double? size;
  final Color? color;

  const SsrIcon(this.icon, {super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    if (icon.fontFamily == kPhosphorDuotoneFamily) {
      return DuoIcon(icon, size: size, color: color);
    }
    return Icon(icon, size: size, color: color);
  }
}
