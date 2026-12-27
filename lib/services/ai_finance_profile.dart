import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ai_prefs_crypto.dart';
import 'ai_sync_trigger.dart';

// Profil keuangan terstruktur Mang AI (batch +371, Fase 2 memori):
// bidang inti opsional yang diisi eksplisit user di Pengaturan
// Asisten atau disetujui dari kartu kandidat chat. Kosong = tidak
// dipakai dan tidak masuk prompt sama sekali. TANPA data sensitif:
// tidak ada nomor rekening, nominal gaji, PIN, atau kunci di sini —
// target menabung pun opsional (nominal ATAU persen).
//
// Penyimpanan lokal terenkripsi-at-rest (pola ai_memory) + cap waktu
// perubahan; dengan login tersinkron antar HP sebagai satu baris
// kind='profile' di user_ai_memory (migration_45, mesin di
// ai_memory_sync: terakhir diubah menang, hapus = tombstone,
// profil kosong bawaan HP baru tidak menimpa profil HP lain).
// Tamu/belum login = tetap lokal.

/// Pilihan pola pemasukan yang sah.
const kAiIncomePatterns = <String>{'tetap', 'tidak_tetap'};

/// Pilihan gaya budget yang sah.
const kAiBudgetStyles = <String>{'ketat', 'santai', 'lihat_dulu'};

/// Cap teks pengeluaran tetap utama (singkat, mis. "kos, cicilan").
const aiFixedExpensesMaxChars = 80;

/// Cap nominal target menabung (rupiah) — pagar kewarasan input,
/// bukan batas produk; di atas ini dianggap salah ketik/rusak.
const aiSavingsTargetAmountMax = 999999999999;

class AiFinanceProfile {
  /// Tanggal gajian 1-31; null = tidak diisi / akhir bulan.
  final int? paydayDay;

  /// True = gajian akhir bulan (mengalahkan [paydayDay]).
  final bool paydayEndOfMonth;

  /// 'tetap' | 'tidak_tetap' | null.
  final String? incomePattern;

  /// Target menabung nominal rupiah; saling eksklusif dengan persen.
  final int? savingsTargetAmount;

  /// Target menabung persen dari pemasukan 1-100.
  final int? savingsTargetPercent;

  /// 'ketat' | 'santai' | 'lihat_dulu' | null.
  final String? budgetStyle;

  /// Pengeluaran tetap utama, teks singkat; '' = tidak diisi.
  final String fixedExpenses;

  const AiFinanceProfile({
    this.paydayDay,
    this.paydayEndOfMonth = false,
    this.incomePattern,
    this.savingsTargetAmount,
    this.savingsTargetPercent,
    this.budgetStyle,
    this.fixedExpenses = '',
  });

  bool get isEmpty =>
      paydayDay == null &&
      !paydayEndOfMonth &&
      incomePattern == null &&
      savingsTargetAmount == null &&
      savingsTargetPercent == null &&
      budgetStyle == null &&
      fixedExpenses.trim().isEmpty;

  /// Versi bersih: nilai di luar rentang/daftar sah dibuang (bukan
  /// di-clamp diam-diam jadi angka lain), teks dipadatkan + dipotong
  /// cap. Target nominal dan persen tidak pernah dua-duanya: nominal
  /// menang bila keduanya terisi (UI/kandidat hanya mengirim satu).
  AiFinanceProfile normalized() {
    var fixed = fixedExpenses.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (fixed.length > aiFixedExpensesMaxChars) {
      fixed = fixed.substring(0, aiFixedExpensesMaxChars).trimRight();
    }
    final amount =
        (savingsTargetAmount != null &&
            savingsTargetAmount! > 0 &&
            savingsTargetAmount! <= aiSavingsTargetAmountMax)
        ? savingsTargetAmount
        : null;
    final percent =
        (amount == null &&
            savingsTargetPercent != null &&
            savingsTargetPercent! >= 1 &&
            savingsTargetPercent! <= 100)
        ? savingsTargetPercent
        : null;
    return AiFinanceProfile(
      paydayDay: (!paydayEndOfMonth &&
              paydayDay != null &&
              paydayDay! >= 1 &&
              paydayDay! <= 31)
          ? paydayDay
          : null,
      paydayEndOfMonth: paydayEndOfMonth,
      incomePattern:
          kAiIncomePatterns.contains(incomePattern) ? incomePattern : null,
      savingsTargetAmount: amount,
      savingsTargetPercent: percent,
      budgetStyle: kAiBudgetStyles.contains(budgetStyle) ? budgetStyle : null,
      fixedExpenses: fixed,
    );
  }

  /// Terapkan bidang terisi dari [patch] (kandidat chat) di atas
  /// profil ini; bidang kosong di patch = tidak berubah. Kandidat
  /// tidak pernah mengosongkan bidang — kosongkan hanya manual di
  /// Pengaturan Asisten.
  AiFinanceProfile mergedWith(AiFinanceProfile patch) {
    final p = patch.normalized();
    return AiFinanceProfile(
      paydayDay: (p.paydayDay != null || p.paydayEndOfMonth)
          ? p.paydayDay
          : paydayDay,
      paydayEndOfMonth: (p.paydayDay != null || p.paydayEndOfMonth)
          ? p.paydayEndOfMonth
          : paydayEndOfMonth,
      incomePattern: p.incomePattern ?? incomePattern,
      savingsTargetAmount: p.savingsTargetAmount ??
          (p.savingsTargetPercent != null ? null : savingsTargetAmount),
      savingsTargetPercent: p.savingsTargetPercent ??
          (p.savingsTargetAmount != null ? null : savingsTargetPercent),
      budgetStyle: p.budgetStyle ?? budgetStyle,
      fixedExpenses:
          p.fixedExpenses.isNotEmpty ? p.fixedExpenses : fixedExpenses,
    ).normalized();
  }

  Map<String, dynamic> toJson() {
    final n = normalized();
    return {
      if (n.paydayDay != null) 'paydayDay': n.paydayDay,
      if (n.paydayEndOfMonth) 'paydayEndOfMonth': true,
      if (n.incomePattern != null) 'incomePattern': n.incomePattern,
      if (n.savingsTargetAmount != null)
        'savingsTargetAmount': n.savingsTargetAmount,
      if (n.savingsTargetPercent != null)
        'savingsTargetPercent': n.savingsTargetPercent,
      if (n.budgetStyle != null) 'budgetStyle': n.budgetStyle,
      if (n.fixedExpenses.isNotEmpty) 'fixedExpenses': n.fixedExpenses,
    };
  }

  /// Baca profil dari map JSON (sinkron/kandidat). Field tak dikenal
  /// diabaikan, tipe salah dibuang oleh [normalized]. MURNI.
  static AiFinanceProfile fromJson(Object? raw) {
    if (raw is! Map) return const AiFinanceProfile();
    int? asInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
    return AiFinanceProfile(
      paydayDay: asInt(raw['paydayDay']),
      paydayEndOfMonth: raw['paydayEndOfMonth'] == true,
      incomePattern: raw['incomePattern']?.toString(),
      savingsTargetAmount: asInt(raw['savingsTargetAmount']),
      savingsTargetPercent: asInt(raw['savingsTargetPercent']),
      budgetStyle: raw['budgetStyle']?.toString(),
      fixedExpenses: raw['fixedExpenses']?.toString() ?? '',
    ).normalized();
  }

  @override
  bool operator ==(Object other) =>
      other is AiFinanceProfile &&
      other.paydayDay == paydayDay &&
      other.paydayEndOfMonth == paydayEndOfMonth &&
      other.incomePattern == incomePattern &&
      other.savingsTargetAmount == savingsTargetAmount &&
      other.savingsTargetPercent == savingsTargetPercent &&
      other.budgetStyle == budgetStyle &&
      other.fixedExpenses == fixedExpenses;

  @override
  int get hashCode => Object.hash(
    paydayDay,
    paydayEndOfMonth,
    incomePattern,
    savingsTargetAmount,
    savingsTargetPercent,
    budgetStyle,
    fixedExpenses,
  );
}

/// Serialisasi profil untuk item_text baris sinkron. MURNI.
String aiFinanceProfileToSyncText(AiFinanceProfile v) =>
    jsonEncode(v.toJson());

/// Baca profil dari item_text sinkron; null bila rusak/bukan JSON
/// objek (pemanggil tidak menimpa lokal). MURNI.
AiFinanceProfile? aiFinanceProfileFromSyncText(String text) {
  try {
    final d = jsonDecode(text);
    if (d is! Map) return null;
    return AiFinanceProfile.fromJson(d);
  } catch (_) {
    // best-effort: teks sinkron rusak = tidak diterapkan.
    return null;
  }
}

String _rupiah(int v) {
  final s = v.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return 'Rp$buf';
}

/// Nilai satu bidang untuk ditampilkan (UI + kartu kandidat).
/// [field] salah satu: payday, income, target, budget, fixed.
/// Null = bidang kosong. MURNI.
String? aiProfileFieldValue(
  AiFinanceProfile p,
  String field, {
  bool english = false,
}) {
  final n = p.normalized();
  switch (field) {
    case 'payday':
      if (n.paydayEndOfMonth) return english ? 'end of month' : 'akhir bulan';
      if (n.paydayDay != null) {
        return english ? 'day ${n.paydayDay}' : 'tgl ${n.paydayDay}';
      }
      return null;
    case 'income':
      if (n.incomePattern == 'tetap') return english ? 'fixed' : 'tetap';
      if (n.incomePattern == 'tidak_tetap') {
        return english ? 'irregular' : 'tidak tetap';
      }
      return null;
    case 'target':
      if (n.savingsTargetAmount != null) {
        return _rupiah(n.savingsTargetAmount!);
      }
      if (n.savingsTargetPercent != null) {
        return english
            ? '${n.savingsTargetPercent}% of income'
            : '${n.savingsTargetPercent}% dari pemasukan';
      }
      return null;
    case 'budget':
      switch (n.budgetStyle) {
        case 'ketat':
          return english ? 'strict' : 'ketat';
        case 'santai':
          return english ? 'relaxed' : 'santai';
        case 'lihat_dulu':
          return english ? 'see how it goes' : 'lihat dulu';
      }
      return null;
    case 'fixed':
      return n.fixedExpenses.isEmpty ? null : n.fixedExpenses;
  }
  return null;
}

/// Bidang yang berubah bila [patch] diterapkan ke [current]:
/// (field, nilai lama, nilai baru) untuk kartu konfirmasi kandidat.
/// Bidang sama persis tidak ditawarkan. MURNI.
List<({String field, String? oldValue, String newValue})>
aiProfilePatchDiff(
  AiFinanceProfile current,
  AiFinanceProfile patch, {
  bool english = false,
}) {
  final merged = current.mergedWith(patch);
  final out = <({String field, String? oldValue, String newValue})>[];
  for (final field in const ['payday', 'income', 'target', 'budget', 'fixed']) {
    final oldV = aiProfileFieldValue(current, field, english: english);
    final newV = aiProfileFieldValue(merged, field, english: english);
    if (newV != null && newV != oldV) {
      out.add((field: field, oldValue: oldV, newValue: newV));
    }
  }
  return out;
}

/// Blok profil untuk prompt: satu baris konteks pendek berlabel
/// jelas + arahan pakai tanpa mengarang angka. Profil kosong =
/// string kosong (tidak masuk prompt sama sekali, termasuk dompet
/// utama — dompet hanya disebut sebagai pelengkap profil terisi;
/// daftar dompet sendiri sudah ada di konteks data). Nama dompet
/// utama (maks aiProfileBlockMaxChars char) dirujuk dari konsep dompet default yang sudah ada
/// (app_settings.defaultWalletId), dipotong 40 char. MURNI.
String aiFinanceProfileBlock(
  AiFinanceProfile profile, {
  String? defaultWalletName,
}) {
  final n = profile.normalized();
  if (n.isEmpty) return '';
  final parts = <String>[
    if (n.paydayEndOfMonth)
      'gajian akhir bulan'
    else if (n.paydayDay != null)
      'gajian tgl ${n.paydayDay}',
    if (n.incomePattern == 'tetap')
      'pemasukan tetap'
    else if (n.incomePattern == 'tidak_tetap')
      'pemasukan tidak tetap',
    if (n.savingsTargetAmount != null)
      'target nabung ${_rupiah(n.savingsTargetAmount!)}/bulan'
    else if (n.savingsTargetPercent != null)
      'target nabung ${n.savingsTargetPercent}% dari pemasukan',
    if (n.budgetStyle == 'ketat')
      'gaya budget ketat'
    else if (n.budgetStyle == 'santai')
      'gaya budget santai'
    else if (n.budgetStyle == 'lihat_dulu')
      'gaya budget lihat dulu',
    if (n.fixedExpenses.isNotEmpty)
      'pengeluaran tetap utama: ${n.fixedExpenses}',
    if ((defaultWalletName ?? '').trim().isNotEmpty)
      'dompet utama: '
          '${defaultWalletName!.trim().length > 40 ? defaultWalletName.trim().substring(0, 40).trimRight() : defaultWalletName.trim()}',
  ];
  return '\nProfil keuangan pengguna: ${parts.join('; ')}. '
      'Pakai profil ini untuk saran yang nyambung (mis. dekat '
      'tanggal gajian, progres target nabung); jangan mengarang '
      'angka di luar profil dan data yang diberikan.';
}

const _kProfile = 'ai_finance_profile';
const _kProfileUpdatedAt = 'ai_finance_profile_updated_at';

Future<AiFinanceProfile> loadAiFinanceProfile() async {
  try {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString(_kProfile);
    if (stored == null || stored.isEmpty) return const AiFinanceProfile();
    final raw = await decodeAiStore(stored);
    if (raw == null || raw.isEmpty) return const AiFinanceProfile();
    return AiFinanceProfile.fromJson(jsonDecode(raw));
  } catch (_) {
    // best-effort: profil tak terbaca = chat jalan tanpa profil.
    return const AiFinanceProfile();
  }
}

/// Cap waktu perubahan profil lokal terakhir; null = belum pernah
/// diubah di HP ini (profil kosong bawaan tidak menimpa HP lain).
Future<DateTime?> loadAiFinanceProfileUpdatedAt() async {
  try {
    final p = await SharedPreferences.getInstance();
    return DateTime.tryParse(p.getString(_kProfileUpdatedAt) ?? '');
  } catch (_) {
    // best-effort: cap waktu tak terbaca dianggap belum pernah diubah.
    return null;
  }
}

/// Simpan profil. Perubahan user (tanpa [fromSyncAt]) dicap waktu
/// sekarang, dicatat antrean sinkron, dan memicu sync; penerapan
/// hasil sinkron memakai [fromSyncAt] dan tidak memicu sync balik.
Future<void> saveAiFinanceProfile(
  AiFinanceProfile v, {
  DateTime? fromSyncAt,
}) async {
  try {
    final n = v.normalized();
    final p = await SharedPreferences.getInstance();
    if (n.isEmpty) {
      await p.remove(_kProfile);
    } else {
      await p.setString(_kProfile, await encodeAiStore(jsonEncode(n.toJson())));
    }
    final stamp = (fromSyncAt ?? DateTime.now()).toUtc();
    await p.setString(_kProfileUpdatedAt, stamp.toIso8601String());
    if (fromSyncAt == null) {
      await recordAiPendingOp(
        kind: aiSyncKindProfile,
        key: 'profile',
        isDelete: n.isEmpty,
        at: stamp,
      );
      notifyAiMemoryChanged();
    }
  } catch (_) {
    // best-effort: gagal simpan profil = profil lama tak berubah.
  }
}

/// Hapus profil seluruhnya. Niat hapus selalu dicatat antrean
/// (tombstone menyebar ke HP lain, termasuk hapus saat offline)
/// walau profil lokal sudah kosong.
Future<void> clearAiFinanceProfile({DateTime? fromSyncAt}) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kProfile);
    final stamp = (fromSyncAt ?? DateTime.now()).toUtc();
    await p.setString(_kProfileUpdatedAt, stamp.toIso8601String());
    if (fromSyncAt == null) {
      await recordAiPendingOp(
        kind: aiSyncKindProfile,
        key: 'profile',
        isDelete: true,
        at: stamp,
      );
      notifyAiMemoryChanged();
    }
  } catch (_) {
    // best-effort: gagal hapus profil = profil lama tak berubah.
  }
}
