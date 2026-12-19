/// Logika murni fondasi SSR Entry Sheet (tahap 1, 19 Des 2026):
/// parse judul/tag format lama, konversi mata uang ketat, kaki saldo
/// fee/transfer beda mata uang, dan toleransi kolom server belum ada.
/// Tanpa Flutter/Supabase supaya bisa diuji unit tanpa backend.
///
/// Semantik field baru transaksi (migration_40):
/// - `amount` tetap nominal utama IDR (kanonis laporan/budget).
/// - `currency` + `amount_original`: mata uang + nominal asal yang
///   diketik user (sisi asal untuk transfer).
/// - `fx_rate`: IDR per 1 unit `currency` saat simpan
///   (amount ~= amount_original * fx_rate).
/// - `amount_to`: nominal yang DITERIMA dompet tujuan transfer, dalam
///   mata uang dompet tujuan (eksplisit untuk beda mata uang).
///   Null = tujuan menerima `amount` (perilaku lama).
/// - `fee_amount`: biaya admin dalam mata uang dompet ASAL; asal
///   keluar nominal + fee, tujuan menerima nominal utuh.
/// - `title`/`tags` terpisah dari `note`; `updated_at` dari trigger.

/// Kolom baru migration_40. Payload ke server yang kolomnya belum ada
/// di-retry tanpa kolom ini (data inti tetap masuk, nilai baru
/// dititipkan lokal — lihat TxOutbox stash).
const kTxNewColumns = <String>{
  'title',
  'tags',
  'currency',
  'amount_original',
  'amount_to',
  'fx_rate',
  'fee_amount',
  'updated_at',
};

/// Salinan payload tanpa kolom baru (retry server pra-migrasi).
Map<String, dynamic> stripNewTxColumns(Map<String, dynamic> payload) => {
      for (final e in payload.entries)
        if (!kTxNewColumns.contains(e.key)) e.key: e.value,
    };

/// Subset kolom baru dari payload (untuk dititipkan lokal bila server
/// belum punya kolomnya). Nilai null dibuang: tak ada yang dititipkan.
Map<String, dynamic> newTxColumnValues(Map<String, dynamic> payload) => {
      for (final e in payload.entries)
        if (kTxNewColumns.contains(e.key) && e.value != null)
          e.key: e.value,
    };

/// True bila error PostgREST berarti kolom belum ada di server:
/// PGRST204 (schema cache) / 42703 (undefined_column Postgres).
/// [message] ikut dicek agar error kolom lain tidak ikut tertelan:
/// hanya kolom baru kita yang memicu retry-tanpa-kolom.
bool isMissingNewColumnError(String? code, String message) {
  if (code != 'PGRST204' && code != '42703') return false;
  final m = message.toLowerCase();
  return kTxNewColumns.any((c) => m.contains(c));
}

/// Label tag chip format lama, dua bahasa (strings entry_tag_*).
const kLegacyTagLabels = <String>{
  'Reimburse',
  'Bagi tagihan',
  'Split Bill',
  'CC/Paylater',
};

/// Hasil urai catatan format lama `{judul} · [{tag}] · {catatan}`.
typedef LegacyNoteParts = ({String? title, List<String> tags, String? note});

/// Urai HANYA pola yang yakin: ada segmen tag murni `[{tag}][{tag}]`
/// dengan label dikenal, paling banyak satu segmen judul di depannya.
/// Tanpa segmen tag dikenal = tidak diurai (judul/catatan biasa yang
/// mengandung `·` tidak boleh terpotong diam-diam) -> title null,
/// tags kosong, note utuh.
LegacyNoteParts parseLegacyNote(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return (title: null, tags: const [], note: null);
  final segments = text.split(' · ').map((s) => s.trim()).toList();
  final tagRe = RegExp(r'^\[([^\]]+)\]$');
  for (var i = 0; i < segments.length; i++) {
    final seg = segments[i];
    if (!seg.startsWith('[')) continue;
    // Segmen tag murni: '[A][B]' -> ['A', 'B'], semua label dikenal.
    final inner = seg.split('][');
    final labels = <String>[];
    var ok = true;
    for (var j = 0; j < inner.length; j++) {
      var part = inner[j];
      if (j == 0) part = part.substring(1);
      if (j == inner.length - 1) {
        if (!part.endsWith(']')) {
          ok = false;
          break;
        }
        part = part.substring(0, part.length - 1);
      }
      final label = part.trim();
      if (!kLegacyTagLabels.contains(label) || tagRe.hasMatch(label)) {
        ok = false;
        break;
      }
      labels.add(label);
    }
    if (!ok || labels.isEmpty) continue;
    // Lebih dari satu segmen sebelum tag = ambigu (judul ber-`·`
    // atau catatan biasa) -> jangan tebak.
    if (i > 1) break;
    final title = i == 1 && segments[0].isNotEmpty ? segments[0] : null;
    final rest = segments.sublist(i + 1).join(' · ').trim();
    return (
      title: title,
      tags: labels,
      note: rest.isEmpty ? null : rest,
    );
  }
  return (title: null, tags: const [], note: text);
}

/// Bersihkan daftar tag: trim, buang kosong, dedupe tak sensitif
/// huruf (label pertama menang), cap 10. Kosong -> null (kolom null,
/// bukan array kosong, supaya payload lama tetap ramping).
List<String>? sanitizeTags(Iterable<String>? raw) {
  if (raw == null) return null;
  final seen = <String>{};
  final out = <String>[];
  for (final t in raw) {
    final v = t.trim();
    if (v.isEmpty || v.length > 40) continue;
    if (!seen.add(v.toLowerCase())) continue;
    out.add(v);
    if (out.length >= 10) break;
  }
  return out.isEmpty ? null : out;
}

/// Kategori penyesuaian saldo berlabel (NFC + koreksi manual tahap 2).
const kAdjustmentCategory = 'Penyesuaian';

bool isAdjustmentTx({String? category, List<String>? tags}) =>
    category?.trim() == kAdjustmentCategory ||
    (tags?.any((t) => t.trim() == kAdjustmentCategory) ?? false);

// ---- Konversi mata uang ketat ----
// [rates] = peta CurrencyService: 1 IDR = rates[code] unit asing.

/// IDR per 1 unit [code]. Null bila kurs tidak ada (JANGAN dianggap
/// IDR diam-diam — pemanggil wajib menampilkan peringatan/error).
double? fxRateIdrPerUnit(String code, Map<String, double> rates) {
  final c = code.toUpperCase();
  if (c == 'IDR') return 1;
  final r = rates[c];
  if (r == null || r == 0) return null;
  return 1 / r;
}

/// Konversi [amount] dari [from] ke [to]. Null bila kurs salah satu
/// sisi hilang. IDR<->IDR dan kode sama = identitas.
double? convertCurrencyStrict(
  double amount,
  String from,
  String to,
  Map<String, double> rates,
) {
  final f = from.toUpperCase();
  final t = to.toUpperCase();
  if (f == t) return amount;
  final rf = fxRateIdrPerUnit(f, rates);
  final rt = fxRateIdrPerUnit(t, rates);
  if (rf == null || rt == null) return null;
  return amount * rf / rt;
}

/// Nominal IDR hasil edit: bila user tidak menyentuh nominal,
/// nominal lama kembali PERSIS (tanpa round-trip kurs/desimal yang
/// menggeser angka). Bila disentuh, konversi ketat dari tampilan;
/// null = kurs hilang, simpan harus ditolak dengan pesan eksplisit.
double? resolveEditedAmountIdr({
  required double originalAmountIdr,
  required double displayed,
  required String currency,
  required Map<String, double> rates,
  required bool amountTouched,
}) {
  if (!amountTouched) return originalAmountIdr;
  return convertCurrencyStrict(displayed, currency, 'IDR', rates);
}

// ---- Kaki saldo ----

/// Delta saldo per dompet untuk satu transaksi, dalam mata uang
/// masing-masing dompet. Cermin persis view `wallet_balance`
/// migration_40 + saldo guest + delta outbox pending:
/// - in: +nominal asal bila mata uangnya sama dengan dompet,
///   selain itu +amount (IDR).
/// - out/transfer asal: -(nominal asal/amount) - fee.
/// - transfer tujuan: +amount_to bila ada, selain itu +amount.
/// [walletCurrencies] walletId -> kode mata uang; absen = IDR.
Map<String, double> txWalletLegs({
  required String type,
  required double amount,
  String? walletId,
  String? toWalletId,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? feeAmount,
  Map<String, String> walletCurrencies = const {},
}) {
  final out = <String, double>{};
  void add(String? id, double v) {
    if (id == null || id.isEmpty || v == 0) return;
    out[id] = (out[id] ?? 0) + v;
  }

  double originNominal(String? id) {
    final walletCur = (walletCurrencies[id] ?? 'IDR').toUpperCase();
    if (amountOriginal != null &&
        currency != null &&
        currency.toUpperCase() == walletCur) {
      return amountOriginal;
    }
    return amount;
  }

  final fee = feeAmount ?? 0;
  switch (type) {
    case 'in':
      add(walletId, originNominal(walletId));
    case 'out':
      add(walletId, -originNominal(walletId) - fee);
    case 'transfer':
      add(walletId, -originNominal(walletId) - fee);
      add(toWalletId, amountTo ?? amount);
  }
  return out;
}
