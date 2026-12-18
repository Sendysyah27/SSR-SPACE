import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Profil full hitam-putih + ikon clay + foto profil (2.88.24+344):
// perintah Sendy 18 Des 2026 dari 3 screenshot Profil +342 (semua
// menu hijau tua di kartu putih) -> monokrom murni, ikon clay hasil
// generate image AI, avatar bisa diganti maskot/foto pribadi/inisial.
void main() {
  String read(String path) => File(path).readAsStringSync();

  const clayIcons = [
    'dompet',
    'kategori',
    'budget',
    'transaksi',
    'tagihan_rutin',
    'utang_piutang',
    'patungan',
    'langganan',
    'target_nabung',
    'tantangan30',
    'pencapaian',
    'mang_ai',
    'ai_scan',
    'emoney_nfc',
    'pelacakan',
    'cadangkan',
    'cadangan_json',
    'laporan',
    'impor_csv',
    'hapus_cache',
    'undang',
    'anggota',
    'ganti_workspace',
    'kelola',
    'aktivitas',
    'billing',
    'samarkan',
    'ukuran_huruf',
    'bahasa',
    'pengingat',
    'pin',
    'keluar',
    'pengumuman',
    'roadmap',
    'tentang',
    'catatan_perubahan',
  ];
  const mascots = [
    'kucing',
    'burung_hantu',
    'robot',
    'panda',
    'rubah',
    'astronot',
    'beruang',
    'katak',
  ];

  test('aset clay profil + maskot ada semua', () {
    for (final name in clayIcons) {
      expect(
        File('assets/illustrations/clay_profil_$name.png').existsSync(),
        isTrue,
        reason: 'clay_profil_$name.png hilang',
      );
    }
    for (final name in mascots) {
      expect(
        File('assets/illustrations/clay_maskot_$name.png').existsSync(),
        isTrue,
        reason: 'clay_maskot_$name.png hilang',
      );
    }
  });

  test('layar Profil monokrom: nol hijau/aksen lama', () {
    final src = read('lib/screens/lainnya/other_screen.dart');
    for (final banned in [
      '0xFF0E4B44',
      '0xFF0A3B35',
      'primaryOf',
      'primaryStrong',
      'balanceGradient',
      'StatusTone.accent',
      'colorScheme.error',
      '0xFFE3EEFD',
      '0xFFFFD9AE',
    ]) {
      expect(src.contains(banned), isFalse, reason: '$banned masih ada');
    }
  });

  test('semua menu Profil terpasang ikon clay, menu utuh', () {
    final src = read('lib/screens/lainnya/other_screen.dart');
    final navTiles = 'NavTile('.allMatches(src).length;
    final clayTiles = 'clayAsset:'.allMatches(src).length;
    expect(navTiles, 39);
    expect(clayTiles, navTiles);
    // Toggle Samarkan bukan NavTile: tile clay-nya sendiri.
    expect(src.contains('clay_profil_samarkan.png'), isTrue);
    for (final key in [
      'o_wallets',
      'o_cats',
      'nav_budget',
      'nav_transaksi',
      'rb_title',
      'db_title',
      'bs_title',
      'sub_title',
      'goal_title',
      'sv30_title',
      'game_title',
      'chat_title',
      'ai_scan_settings_title',
      'nfc_title',
      'o_tracking',
      'o_backup',
      'bx_title',
      'nav_laporan',
      'imp_title',
      'o_clearcache_t',
      'o_invite',
      'fam_title',
      'o_switch',
      'wsm_detail',
      'sp_activity',
      'o_billing',
      'st_font',
      'st_lang',
      'st_reminder_on',
      'st_pin',
      'o_logout',
      'an_title',
      'rm_title',
      'ab_about',
      'ab_changelog',
      'ab_help',
      'ab_feedback',
      'ab_share',
      'ab_privacy',
    ]) {
      expect(src.contains("tr('$key')"), isTrue, reason: 'menu $key hilang');
    }
  });

  test('pilihan avatar persisten + foto pribadi lokal saja', () {
    final src = read('lib/widgets/profile_avatar.dart');
    expect(src.contains('profile_avatar_choice'), isTrue);
    expect(src.contains('SharedPreferences'), isTrue);
    expect(src.contains('ImageSource.gallery'), isTrue);
    expect(src.contains('getApplicationDocumentsDirectory'), isTrue);
    expect(src.contains('PlatformException'), isTrue);
    // Tidak ada jalur unggah server untuk foto pribadi.
    expect(src.contains('supabase'), isFalse);
    expect(src.contains('.upload('), isFalse);
    for (final name in mascots) {
      expect(src.contains("'$name'"), isTrue, reason: 'maskot $name hilang');
    }
  });

  test('avatar terpilih ikut header Beranda + ketuk Profil buka sheet', () {
    final beranda = read('lib/screens/beranda/beranda_screen.dart');
    expect(beranda.contains('ProfileAvatar('), isTrue);
    final profil = read('lib/screens/lainnya/other_screen.dart');
    expect(profil.contains('showProfileAvatarSheet'), isTrue);
    expect(profil.contains('ProfileAvatar('), isTrue);
  });

  test('decode ikon clay dibatasi cacheWidth sesuai tampil', () {
    final nav = read('lib/widgets/nav_tile.dart');
    expect(nav.contains('cacheWidth: 108'), isTrue);
    final avatar = read('lib/widgets/profile_avatar.dart');
    expect(avatar.contains('cacheWidth'), isTrue);
  });
}
