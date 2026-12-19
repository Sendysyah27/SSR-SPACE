import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/changelog_parse.dart';
import 'package:ssr_space/utils/app_info.dart';

void main() {
  test('parseChangelog blok per-versi + isInstalledVersion', () {
    const md = '''
# Catatan Perubahan SSR SPACE
Versi terpasang: 2.76.0+255.
## Yang baru di 2.76.0+255
- Pengumuman
- Roadmap
## Yang baru di 2.75.0+254
1. Perbaikan notifikasi
''';
    final vs = parseChangelog(md);
    expect(vs.length, 2);
    expect(vs[0].version, '2.76.0+255');
    expect(vs[0].items, ['Pengumuman', 'Roadmap']);
    expect(vs[1].items, ['Perbaikan notifikasi']);
    expect(isInstalledVersion(vs[0], '2.76.0+255'), isTrue);
    expect(isInstalledVersion(vs[1], '2.76.0+255'), isFalse);
    expect(parseChangelog(''), isEmpty);
  });

  test('blok tanpa item tetap ada + baris aneh diabaikan', () {
    const md = '''
## Yang baru di 1.0.0

Versi terpasang: 1.0.0.
''';
    final vs = parseChangelog(md);
    expect(vs.length, 1);
    expect(vs[0].version, '1.0.0');
    expect(vs[0].items, isEmpty);
  });

  test('marker campuran dash + nomor, marker telanjang dilewati', () {
    const md = '''
## Yang baru di 2.0.0
- Satu
2. Dua
3. Tiga
-
''';
    final vs = parseChangelog(md);
    expect(vs.single.items, ['Satu', 'Dua', 'Tiga']);
  });

  test('latestChangelog: >5 versi tampil 5 teratas, <=5 tak berubah', () {
    ChangelogVersion v(String n) => ChangelogVersion(version: n, items: const []);
    final many = [for (var i = 8; i >= 1; i--) v('v$i')];
    expect(latestChangelog(many).map((e) => e.version),
        ['v8', 'v7', 'v6', 'v5', 'v4']);
    final few = many.sublist(0, 3);
    expect(latestChangelog(few), few);
    expect(latestChangelog(const []), isEmpty);
  });

  test('aset nyata: tepat 5 versi, teratas == pubspec + AppInfo', () {
    final md = File('assets/changelog_id.md').readAsStringSync();
    final vs = parseChangelog(md);
    expect(vs.length, 5);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec);
    expect(m, isNotNull);
    expect(vs.first.version, m!.group(1));
    expect(vs.first.version, AppInfo.version);
    expect(isInstalledVersion(vs.first, AppInfo.version), isTrue);
    expect(
      vs.map((e) => e.version),
      [
        '2.88.43+363',
        '2.88.42+362',
        '2.88.41+361',
        '2.88.40+360',
        '2.88.39+359',
              ],
    );
    expect(vs.every((e) => e.items.isNotEmpty), isTrue);
    // heading EN tak jadi versi & itemnya tak bocor ke blok ID
    expect(vs.any((e) => e.version.contains("What's")), isFalse);
  });
}
