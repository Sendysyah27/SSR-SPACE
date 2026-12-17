/// Harga Pro skema A (keputusan Sendy 18 Des 2026) + hitungan paywall
/// murni. Sumber kebenaran harga tetap tabel server `plan_pricing`
/// (migration_37); konstanta di sini HANYA fallback tampilan saat
/// server gagal/offline, supaya paywall tidak kosong. Nominal bayar
/// QRIS selalu ditentukan server saat order dibuat — fallback tidak
/// pernah menentukan yang dibayar.
class ProPricing {
  ProPricing._();

  static const price6Months = 30000;
  static const price12Months = 49900;
  static const pricePermanent = 99000;
  static const trialDays = 14;
}

/// Paket fallback bentuk sama persis baris `plan_pricing`, ditandai
/// `fallback: true` agar UI bisa jujur soal harga bisa berubah online.
List<Map<String, dynamic>> fallbackQrisPlans() => [
  {
    'plan_code': '6bulan',
    'name': '6 Bulan',
    'price_idr': ProPricing.price6Months,
    'duration_days': 180,
    'benefits': const <String>[],
    'is_active': true,
    'fallback': true,
  },
  {
    'plan_code': '1tahun',
    'name': '1 Tahun',
    'price_idr': ProPricing.price12Months,
    'duration_days': 365,
    'benefits': const <String>[],
    'is_active': true,
    'fallback': true,
  },
  {
    'plan_code': 'permanen',
    'name': 'Permanen',
    'price_idr': ProPricing.pricePermanent,
    'duration_days': null,
    'benefits': const <String>[],
    'is_active': true,
    'fallback': true,
  },
];

/// Bulan dari durasi hari paket; null = permanen (sekali bayar).
int? planMonths(int? durationDays) {
  if (durationDays == null) return null;
  if (durationDays == 180) return 6;
  if (durationDays == 365) return 12;
  final m = (durationDays / 30).round();
  return m < 1 ? 1 : m;
}

/// Harga per bulan dibulatkan ke rupiah terdekat; null = permanen.
int? planPerMonthIdr({required int priceIdr, required int? durationDays}) {
  final months = planMonths(durationDays);
  if (months == null) return null;
  return (priceIdr / months).round();
}

/// Persen hemat per bulan dibanding paket 6 bulan di daftar yang sama
/// (basis jujur: harga yang sedang ditampilkan, bukan angka karangan).
/// 0 bila paket ini sendiri basisnya / permanen / basis tak ada.
int planSavingsPercent(
  Map<String, dynamic> plan,
  List<Map<String, dynamic>> plans,
) {
  final perMonth = planPerMonthIdr(
    priceIdr: (plan['price_idr'] as num?)?.toInt() ?? 0,
    durationDays: (plan['duration_days'] as num?)?.toInt(),
  );
  if (perMonth == null) return 0;
  for (final p in plans) {
    if (p['plan_code'] == '6bulan') {
      final base = planPerMonthIdr(
        priceIdr: (p['price_idr'] as num?)?.toInt() ?? 0,
        durationDays: (p['duration_days'] as num?)?.toInt(),
      );
      if (base == null || base <= 0 || perMonth >= base) return 0;
      return ((1 - perMonth / base) * 100).round();
    }
  }
  return 0;
}

/// Sisa hari trial (dibulatkan ke atas, min 0). Habis/kosong = 0.
int trialDaysLeft(String? expiresAtIso, {DateTime? now}) {
  if (expiresAtIso == null || expiresAtIso.isEmpty) return 0;
  final exp = DateTime.tryParse(expiresAtIso);
  if (exp == null) return 0;
  final diff = exp.difference(now ?? DateTime.now());
  if (diff.isNegative || diff == Duration.zero) return 0;
  return (diff.inMinutes / (60 * 24)).ceil();
}

/// Expiry permanen: kosong, atau tahun 9999 (webhook QRIS menulis
/// 9999-12-31 untuk paket permanen).
bool isPermanentExpiry(String? expiresAtIso) {
  if (expiresAtIso == null || expiresAtIso.isEmpty) return true;
  final d = DateTime.tryParse(expiresAtIso);
  return d != null && d.year >= 9999;
}
