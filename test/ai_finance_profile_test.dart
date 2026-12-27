import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/ai_finance_profile.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/ai_soul.dart';
import 'package:ssr_space/services/ai_sync_trigger.dart';

// Tes profil keuangan terstruktur Mang AI (+371): validasi bidang,
// simpan/ubah/kosongkan/hapus lokal + antrean sinkron, keputusan
// gabung/konflik/tombstone/default-kosong, blok prompt + cap,
// kandidat chat (parse + diff konfirmasi).

DateTime t(int day) => DateTime.utc(2026, 12, day);

AiRemoteMemoryRow profileRow({int updated = 1, int? deleted}) =>
    AiRemoteMemoryRow(
      key: 'profile',
      text: deleted == null ? '{"paydayDay":25}' : '',
      updatedAt: t(updated),
      deletedAt: deleted == null ? null : t(deleted),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('validasi bidang', () {
    test('kosong bawaan = isEmpty, blok prompt kosong', () {
      const p = AiFinanceProfile();
      expect(p.isEmpty, isTrue);
      expect(aiFinanceProfileBlock(p), '');
      // Dompet utama saja tidak membuat profil masuk prompt.
      expect(aiFinanceProfileBlock(p, defaultWalletName: 'BCA'), '');
    });

    test('nilai di luar rentang/daftar dibuang, bukan di-clamp', () {
      final p = const AiFinanceProfile(
        paydayDay: 32,
        incomePattern: 'kadang',
        savingsTargetPercent: 150,
        budgetStyle: 'bebas',
      ).normalized();
      expect(p.isEmpty, isTrue);
    });

    test('akhir bulan mengalahkan tanggal; nominal mengalahkan persen', () {
      final p = const AiFinanceProfile(
        paydayDay: 25,
        paydayEndOfMonth: true,
        savingsTargetAmount: 500000,
        savingsTargetPercent: 20,
      ).normalized();
      expect(p.paydayDay, isNull);
      expect(p.paydayEndOfMonth, isTrue);
      expect(p.savingsTargetAmount, 500000);
      expect(p.savingsTargetPercent, isNull);
    });

    test('pengeluaran tetap dipadatkan + dipotong 80 char', () {
      final p = AiFinanceProfile(fixedExpenses: 'kos\n  ${'x' * 100}')
          .normalized();
      expect(p.fixedExpenses.length, aiFixedExpensesMaxChars);
      expect(p.fixedExpenses.contains('\n'), isFalse);
    });

    test('serialisasi sinkron bolak-balik + teks rusak null', () {
      const p = AiFinanceProfile(
        paydayDay: 25,
        incomePattern: 'tetap',
        savingsTargetPercent: 20,
        budgetStyle: 'santai',
        fixedExpenses: 'kos',
      );
      expect(aiFinanceProfileFromSyncText(aiFinanceProfileToSyncText(p)), p);
      expect(aiFinanceProfileFromSyncText('bukan json'), isNull);
      expect(aiFinanceProfileFromSyncText('[1,2]'), isNull);
      // Field tak dikenal (mis. nomor rekening) tidak pernah disimpan.
      final dirty = AiFinanceProfile.fromJson({
        'paydayDay': 25,
        'accountNumber': '123456',
        'salary': 9000000,
      });
      expect(dirty.toJson().keys, ['paydayDay']);
    });
  });

  group('blok prompt', () {
    test('profil terisi = satu baris berlabel jelas', () {
      final block = aiFinanceProfileBlock(
        const AiFinanceProfile(
          paydayDay: 25,
          incomePattern: 'tetap',
          savingsTargetPercent: 20,
          budgetStyle: 'santai',
          fixedExpenses: 'kos',
        ),
        defaultWalletName: 'BCA',
      );
      expect(
        block,
        contains(
          'Profil keuangan pengguna: gajian tgl 25; pemasukan tetap; '
          'target nabung 20% dari pemasukan; gaya budget santai; '
          'pengeluaran tetap utama: kos; dompet utama: BCA.',
        ),
      );
      expect(block, contains('jangan mengarang angka'));
    });

    test('bidang maksimum tetap di bawah cap 460 char', () {
      final block = aiFinanceProfileBlock(
        AiFinanceProfile(
          paydayEndOfMonth: true,
          incomePattern: 'tidak_tetap',
          savingsTargetAmount: aiSavingsTargetAmountMax,
          budgetStyle: 'lihat_dulu',
          fixedExpenses: 'x' * aiFixedExpensesMaxChars,
        ),
        defaultWalletName: 'y' * 60,
      );
      expect(block.length, lessThanOrEqualTo(aiProfileBlockMaxChars));
      expect(aiProfileBlockMaxChars, 460);
    });

    test('cap blok memori Catat tetap 4000, profil di atas fakta', () {
      final facts = [for (var i = 0; i < 20; i++) 'fakta $i ${'f' * 180}'];
      final summaries = [
        for (var i = 0; i < 30; i++) 'ringkasan $i ${'r' * 480}',
      ];
      final profile = aiFinanceProfileBlock(
        const AiFinanceProfile(paydayDay: 25, budgetStyle: 'ketat'),
      );
      final block = aiContextBlock(
        facts,
        summaries,
        '\nGaya jawab pilihan user: santai.',
        profile,
      );
      expect(
        block.length,
        lessThanOrEqualTo(aiSoul.length + aiMemoryBlockMaxChars),
      );
      // Profil utuh + tampil sebelum fakta; persona tetap akhir.
      expect(block, contains('gajian tgl 25'));
      expect(
        block.indexOf('Profil keuangan'),
        lessThan(block.indexOf('Fakta tentang user')),
      );
      expect(block.endsWith('santai.'), isTrue);
    });

    test('Mode Asisten: profil masuk, kosong tidak masuk', () {
      final withProfile = aiAssistantContextBlock(
        ['nama Sendy'],
        const [],
        '',
        aiFinanceProfileBlock(const AiFinanceProfile(paydayDay: 1)),
      );
      expect(withProfile, contains('gajian tgl 1'));
      final without = aiAssistantContextBlock(['nama Sendy']);
      expect(without.contains('Profil keuangan'), isFalse);
    });
  });

  group('simpan lokal + antrean sinkron', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('simpan, ubah, kosongkan bidang, hapus profil', () async {
      await saveAiFinanceProfile(
        const AiFinanceProfile(paydayDay: 25, budgetStyle: 'santai'),
      );
      var p = await loadAiFinanceProfile();
      expect(p.paydayDay, 25);
      expect(await loadAiFinanceProfileUpdatedAt(), isNotNull);
      var ops = await loadAiPendingOps();
      expect(ops.single.kind, aiSyncKindProfile);
      expect(ops.single.isDelete, isFalse);

      // Ubah satu bidang lewat gabung kandidat.
      await saveAiFinanceProfile(
        p.mergedWith(const AiFinanceProfile(savingsTargetPercent: 20)),
      );
      p = await loadAiFinanceProfile();
      expect(p.paydayDay, 25);
      expect(p.savingsTargetPercent, 20);

      // Kosongkan bidang gajian saja.
      await saveAiFinanceProfile(
        AiFinanceProfile(
          incomePattern: p.incomePattern,
          savingsTargetPercent: p.savingsTargetPercent,
          budgetStyle: p.budgetStyle,
        ),
      );
      p = await loadAiFinanceProfile();
      expect(p.paydayDay, isNull);
      expect(p.savingsTargetPercent, 20);

      // Hapus profil: kosong + antrean hapus (tombstone menyebar).
      await clearAiFinanceProfile();
      p = await loadAiFinanceProfile();
      expect(p.isEmpty, isTrue);
      expect(await loadAiFinanceProfileUpdatedAt(), isNotNull);
      ops = await loadAiPendingOps();
      expect(ops.single.kind, aiSyncKindProfile);
      expect(ops.single.isDelete, isTrue);
    });

    test('penerapan hasil sinkron tidak mencatat antrean balik', () async {
      await saveAiFinanceProfile(
        const AiFinanceProfile(paydayDay: 25),
        fromSyncAt: t(10),
      );
      expect((await loadAiFinanceProfile()).paydayDay, 25);
      expect(await loadAiFinanceProfileUpdatedAt(), t(10));
      expect(await loadAiPendingOps(), isEmpty);
      await clearAiFinanceProfile(fromSyncAt: t(11));
      expect((await loadAiFinanceProfile()).isEmpty, isTrue);
      expect(await loadAiPendingOps(), isEmpty);
    });
  });

  group('keputusan sinkron profil', () {
    test('HP baru kosong bawaan tidak menimpa profil HP lain', () {
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: null,
          remote: profileRow(updated: 5),
        ),
        AiProfileSyncAction.applyRemote,
      );
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: null,
          remote: null,
        ),
        AiProfileSyncAction.none,
      );
    });

    test('konflik: terakhir diubah menang dua arah', () {
      expect(
        profileSyncDecision(
          localEmpty: false,
          localUpdatedAt: t(3),
          remote: profileRow(updated: 5),
        ),
        AiProfileSyncAction.applyRemote,
      );
      expect(
        profileSyncDecision(
          localEmpty: false,
          localUpdatedAt: t(7),
          remote: profileRow(updated: 5),
        ),
        AiProfileSyncAction.pushLocal,
      );
      expect(
        profileSyncDecision(
          localEmpty: false,
          localUpdatedAt: t(5),
          remote: profileRow(updated: 5),
        ),
        AiProfileSyncAction.none,
      );
    });

    test('tombstone server mengosongkan lokal basi', () {
      expect(
        profileSyncDecision(
          localEmpty: false,
          localUpdatedAt: t(3),
          remote: profileRow(updated: 5, deleted: 5),
        ),
        AiProfileSyncAction.applyRemoteDelete,
      );
    });

    test('isi lagi sesudah tombstone hidup lagi', () {
      expect(
        profileSyncDecision(
          localEmpty: false,
          localUpdatedAt: t(9),
          remote: profileRow(updated: 5, deleted: 5),
        ),
        AiProfileSyncAction.pushLocal,
      );
    });

    test('hapus lokal lebih baru naik jadi tombstone', () {
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: t(9),
          remote: profileRow(updated: 5),
        ),
        AiProfileSyncAction.pushTombstone,
      );
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: t(9),
          remote: null,
        ),
        AiProfileSyncAction.pushTombstone,
      );
    });

    test('antrean hapus offline menang, edit sesudahnya menang', () {
      final del = AiPendingOp(
        kind: aiSyncKindProfile,
        key: 'profile',
        isDelete: true,
        at: t(8),
      );
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: t(8),
          remote: profileRow(updated: 5),
          pending: del,
        ),
        AiProfileSyncAction.applyRemoteDelete,
      );
      expect(
        profileSyncDecision(
          localEmpty: true,
          localUpdatedAt: t(8),
          remote: profileRow(updated: 10),
          pending: del,
        ),
        AiProfileSyncAction.applyRemote,
      );
    });
  });

  group('kandidat chat', () {
    test('parse blok profil + strip dari kontrak JSON', () {
      const text =
          '{"reply":"Siap","action":null}\n'
          '```profil {"paydayDay":25,"budgetStyle":"santai"}```';
      final blocks = parseProfilBlocks(text);
      expect(blocks.single['paydayDay'], 25);
      expect(stripProfilBlocks(text), '{"reply":"Siap","action":null}');
      expect(parseProfilBlocks('tanpa blok'), isEmpty);
      expect(parseProfilBlocks('```profil {rusak}```'), isEmpty);
    });

    test('diff kartu: bidang baru vs lama, yang sama tidak ditawarkan', () {
      const current = AiFinanceProfile(paydayDay: 1, budgetStyle: 'santai');
      const patch = AiFinanceProfile(
        paydayDay: 25,
        budgetStyle: 'santai',
        savingsTargetPercent: 20,
      );
      final diff = aiProfilePatchDiff(current, patch);
      expect(diff.length, 2);
      expect(diff[0].field, 'payday');
      expect(diff[0].oldValue, 'tgl 1');
      expect(diff[0].newValue, 'tgl 25');
      expect(diff[1].field, 'target');
      expect(diff[1].oldValue, isNull);
      expect(diff[1].newValue, '20% dari pemasukan');
    });

    test('kandidat tidak mengosongkan bidang, gabung bidang lain utuh', () {
      const current = AiFinanceProfile(
        paydayDay: 25,
        fixedExpenses: 'kos',
        savingsTargetAmount: 500000,
      );
      final merged = current.mergedWith(
        const AiFinanceProfile(savingsTargetPercent: 20),
      );
      expect(merged.paydayDay, 25);
      expect(merged.fixedExpenses, 'kos');
      // Persen baru menggantikan nominal lama (tidak dua-duanya).
      expect(merged.savingsTargetAmount, isNull);
      expect(merged.savingsTargetPercent, 20);
    });
  });
}
