import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/cool_icons.dart';

IconData iconForCategory(String? category) {
  final c = (category ?? '').toLowerCase();
  if (c.contains('makan') || c.contains('minum') || c.contains('jajan') || c.contains('kuliner')) {
    return AppIcons.food;
  }
  if (c.contains('transport') || c.contains('bensin') || c.contains('parkir') || c.contains('ojek') || c.contains('tol')) {
    return AppIcons.transport;
  }
  if (c.contains('belanja')) return AppIcons.shopping;
  if (c.contains('tagihan') || c.contains('listrik') || c.contains('air') || c.contains('internet') || c.contains('pulsa') || c.contains('kuota')) {
    return AppIcons.bills;
  }
  if (c.contains('sehat') || c.contains('obat') || c.contains('dokter')) {
    return AppIcons.health;
  }
  if (c.contains('sekolah') || c.contains('kuliah') || c.contains('kursus') || c.contains('buku')) {
    return AppIcons.education;
  }
  if (c.contains('hiburan') || c.contains('film') || c.contains('game') || c.contains('musik')) {
    return AppIcons.entertainment;
  }
  if (c.contains('gaji') || c.contains('upah') || c.contains('bonus')) {
    return AppIcons.income;
  }
  if (c.contains('topup') || c.contains('top up') || c.contains('isi saldo')) {
    return AppIcons.topup;
  }
  if (c.contains('transfer')) return AppIcons.transfer;
  return AppIcons.categoryFallback;
}

/// Path SVG badge kategori: Coolicons subset (satu keluarga dengan DuoIcon)
/// kecuali sport/pet/sos yang tak punya padanan (tetap ledger).
/// Cabang SAMA PERSIS dengan [iconForCategory] plus wifi (sebelum tagihan)
/// dan tabungan/saving; income → Download, topup → Add, transfer → transfer.
/// [iconForCategory] lama dipertahankan untuk layar lain hingga migrasi T6.
String svgForCategory(String? category) {
  // Kategori baru (investasi, donasi, keluarga, olahraga, hewan, darurat)
  // dicek dulu; cabang lama di bawah tak berubah perilaku.
  final cool = coolForNewCategory(category);
  if (cool != null) return cool;
  final c = (category ?? '').toLowerCase();
  if (c.contains('makan') || c.contains('minum') || c.contains('jajan') || c.contains('kuliner')) {
    return 'assets/icons/coolicons/Coffee.svg';
  }
  if (c.contains('transport') || c.contains('bensin') || c.contains('parkir') || c.contains('ojek') || c.contains('tol')) {
    return 'assets/icons/coolicons/Car_Auto.svg';
  }
  if (c.contains('belanja')) return 'assets/icons/coolicons/Shopping_Cart_01.svg';
  if (c.contains('pulsa') || c.contains('internet') || c.contains('wifi')) {
    return 'assets/icons/coolicons/Wifi_High.svg';
  }
  if (c.contains('tagihan') || c.contains('listrik') || c.contains('air') || c.contains('internet') || c.contains('pulsa') || c.contains('kuota')) {
    return 'assets/icons/coolicons/File_Document.svg';
  }
  if (c.contains('sehat') || c.contains('obat') || c.contains('dokter')) {
    return 'assets/icons/coolicons/Heart_01.svg';
  }
  if (c.contains('pendidikan') ||
      c.contains('didik') ||
      c.contains('sekolah') ||
      c.contains('kuliah') ||
      c.contains('kursus') ||
      c.contains('buku')) {
    return 'assets/icons/coolicons/Book_Open.svg';
  }
  if (c.contains('hiburan') || c.contains('film') || c.contains('game') || c.contains('musik')) {
    return 'assets/icons/coolicons/Headphones.svg';
  }
  if (c.contains('tabungan') || c.contains('saving')) {
    return 'assets/icons/coolicons/Save.svg';
  }
  if (c.contains('gaji') || c.contains('upah') || c.contains('bonus')) {
    return 'assets/icons/coolicons/Download.svg';
  }
  if (c.contains('topup') || c.contains('top up') || c.contains('isi saldo')) {
    return 'assets/icons/coolicons/Add_Plus_Circle.svg';
  }
  if (c.contains('transfer')) return 'assets/icons/coolicons/Arrow_Left_Right.svg';
  return 'assets/icons/coolicons/Tag.svg';
}

/// SVG untuk kunci ikon hasil kustomisasi user (picker kategori).
/// Kunci di luar daftar dikenal jatuh ke Tag (tak pernah throw).
String svgForMetaIcon(String key) {
  switch (key) {
    case 'food':
      return 'assets/icons/coolicons/Coffee.svg';
    case 'transport':
      return 'assets/icons/coolicons/Car_Auto.svg';
    case 'shopping':
      return 'assets/icons/coolicons/Shopping_Cart_01.svg';
    case 'bills':
      return 'assets/icons/coolicons/File_Document.svg';
    case 'health':
      return 'assets/icons/coolicons/Heart_01.svg';
    case 'education':
      return 'assets/icons/coolicons/Book_Open.svg';
    case 'entertainment':
      return 'assets/icons/coolicons/Headphones.svg';
    case 'topup':
      return 'assets/icons/coolicons/Add_Plus_Circle.svg';
    case 'income':
      return 'assets/icons/coolicons/Download.svg';
    case 'wallet':
      return 'assets/icons/coolicons/Credit_Card_01.svg';
    case 'transfer':
      return 'assets/icons/coolicons/Arrow_Left_Right.svg';
    default:
      return 'assets/icons/coolicons/Tag.svg';
  }
}

/// Palet 12 slot kategori hitam-putih (+345): tangga abu murni,
/// urutan dibalik di tema gelap agar slot awal tetap kontras.
/// Indeks tersimpan user tidak bergeser makna posisi.
Color metaSlotColor(BuildContext context, int index) {
  const shades = <int>[
    0, 36, 64, 92, 120, 148, 168, 188, 204, 218, 230, 242,
  ];
  final i = index < 0 ? 0 : (index >= shades.length ? shades.length - 1 : index);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final v = dark ? 255 - shades[i] : shades[i];
  return Color.fromARGB(255, v, v, v);
}

/// Pasangan pastel (latar + ikon) per kategori ala mockup Batch 287:
/// kotak kategori pastel dengan ikon berwarna di tengah. Cabang kata
/// kunci mengikuti [iconForCategory]/[svgForCategory].
({Color bg, Color fg}) catPastelFor(String? category) {
  final c = (category ?? '').toLowerCase();
  if (c.contains('kopi')) {
    return (bg: const Color(0xFFEDEDED), fg: const Color(0xFF737373));
  }
  if (c.contains('makan') ||
      c.contains('minum') ||
      c.contains('jajan') ||
      c.contains('kuliner')) {
      // fg digelapkan dari #D97316 (2.65 di bg ini, gagal grafis 3.0)
      // ke #A35610 (4.37 pastel / 5.39 putih / 3.16 permukaan gelap).
      return (bg: const Color(0xFFE8E8E8), fg: const Color(0xFF656565));
  }
  if (c.contains('transport') ||
      c.contains('bensin') ||
      c.contains('parkir') ||
      c.contains('ojek') ||
      c.contains('tol')) {
    return (bg: const Color(0xFFE5E5E5), fg: const Color(0xFF676767));
  }
  if (c.contains('belanja')) {
    return (bg: const Color(0xFFE6E6E6), fg: const Color(0xFF707070));
  }
  if (c.contains('tagihan') ||
      c.contains('listrik') ||
      c.contains('air') ||
      c.contains('internet') ||
      c.contains('pulsa') ||
      c.contains('kuota')) {
    return (bg: const Color(0xFFE2E2E2), fg: const Color(0xFF656565));
  }
  if (c.contains('sehat') || c.contains('obat') || c.contains('dokter')) {
    return (bg: const Color(0xFFEBEBEB), fg: const Color(0xFF5B5B5B));
  }
  if (c.contains('hiburan') ||
      c.contains('film') ||
      c.contains('game') ||
      c.contains('musik')) {
    return (bg: const Color(0xFFEFEFEF), fg: const Color(0xFF7C7C7C));
  }
  if (c.contains('tabungan') || c.contains('saving')) {
    return (bg: const Color(0xFFE7E7E7), fg: const Color(0xFF5A5A5A));
  }
  return (bg: const Color(0xFFE5E5E5), fg: const Color(0xFF676767));
}

/// Pasangan warna tile kategori hitam-putih sadar tema (+345):
/// terang tile abu muda ikon hitam, gelap tile charcoal ikon putih.
/// (Tile clay sendiri sudah membawa latar sheet-nya; pasangan ini
/// untuk permukaan yang masih butuh warna tile/ikon polos.)
({Color bg, Color fg}) catTileFor(BuildContext context, String? category) {
  if (Theme.of(context).brightness == Brightness.dark) {
    return (bg: const Color(0xFF2C2C2C), fg: Colors.white);
  }
  return (bg: const Color(0xFFF3F3F3), fg: Colors.black);
}

/// Kunci ikon clay kategori (+345): 10 kategori bawaan persis urutan
/// sheet generate. Kata kunci mengikuti [svgForCategory], dengan
/// pulsa/internet dicek sebelum tagihan (tile sendiri di sheet).
/// Custom/tak dikenal (termasuk gaji/transfer/topup) -> 'lainnya'.
String clayKeyForCategory(String? category) {
  final c = (category ?? '').toLowerCase();
  if (c.contains('makan') ||
      c.contains('minum') ||
      c.contains('jajan') ||
      c.contains('kuliner') ||
      c.contains('kopi')) {
    return 'makanan';
  }
  if (c.contains('transport') ||
      c.contains('bensin') ||
      c.contains('parkir') ||
      c.contains('ojek') ||
      c.contains('tol')) {
    return 'transportasi';
  }
  if (c.contains('belanja')) return 'belanja';
  if (c.contains('pulsa') || c.contains('internet') || c.contains('wifi')) {
    return 'pulsa';
  }
  if (c.contains('tagihan') ||
      c.contains('listrik') ||
      c.contains('air') ||
      c.contains('kuota')) {
    return 'tagihan';
  }
  if (c.contains('sehat') || c.contains('obat') || c.contains('dokter')) {
    return 'kesehatan';
  }
  if (c.contains('pendidikan') ||
      c.contains('didik') ||
      c.contains('sekolah') ||
      c.contains('kuliah') ||
      c.contains('kursus') ||
      c.contains('buku')) {
    return 'pendidikan';
  }
  if (c.contains('hiburan') ||
      c.contains('film') ||
      c.contains('game') ||
      c.contains('musik')) {
    return 'hiburan';
  }
  if (c.contains('tabungan') || c.contains('saving')) return 'tabungan';
  return 'lainnya';
}

/// Path aset clay kategori: varian gelap di tema gelap, terang di
/// tema terang. Tile ikut sheet (abu muda / charcoal), grayscale murni.
String clayAssetForCategory(String? category, {required bool dark}) {
  final key = clayKeyForCategory(category);
  return 'assets/illustrations/clay_cat_${key}_${dark ? 'dark' : 'light'}.png';
}

/// Aset clay untuk kunci ikon kustomisasi user (picker kategori).
/// Kunci di luar 10 tile clay jatuh ke Lainnya (tag).
String clayAssetForMetaIcon(String key, {required bool dark}) {
  final clayKey = switch (key) {
    'food' => 'makanan',
    'transport' => 'transportasi',
    'shopping' => 'belanja',
    'bills' => 'tagihan',
    'health' => 'kesehatan',
    'education' => 'pendidikan',
    'entertainment' => 'hiburan',
    _ => 'lainnya',
  };
  return 'assets/illustrations/clay_cat_${clayKey}_${dark ? 'dark' : 'light'}.png';
}
