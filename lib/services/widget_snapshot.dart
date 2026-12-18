/// Snapshot widget homescreen, Dart murni.
///
/// Provider native tidak memegang token Supabase dan tidak query langsung:
/// app menulis snapshot JSON ke prefs, provider hanya membaca string itu.
///
/// Format lama yang WAJIB tetap terbaca:
/// `{date, text, text2, masked}` — dipakai QS tile + fallback provider.
///
/// Format +349 (Ledger Editorial) menambah field terstruktur opsional:
/// `{dateLabel, theme, pLabel, pValue, pMeta, r1Label, r1Value,
///   r2Label, r2Value, bars, chartLabel}`.
/// Semua nominal adalah string yang SUDAH diformat lewat `amt()` /
/// `amtCompact()` (menghormati samarkan nominal + mata uang); nominal
/// mentah tidak pernah disimpan. `bars` hanya nilai ternormalisasi
/// 0–100 (bentuk chart), bukan nominal.
String formatSnapshot({
  required String date,
  required String text,
  String text2 = '',
  required bool masked,
  String dateLabel = '',
  String theme = '',
  String pLabel = '',
  String pValue = '',
  String pMeta = '',
  String r1Label = '',
  String r1Value = '',
  String r2Label = '',
  String r2Value = '',
  List<int> bars = const [],
  String chartLabel = '',
}) {
  final safeBars = normalizeWidgetBars(
    bars.map((b) => b.toDouble()).toList(),
  );
  String field(String key, String value) => ',"$key":"${_esc(value)}"';
  return '{"date":"$date","text":"${_esc(text)}",'
      '"text2":"${_esc(text2)}","masked":${masked ? 1 : 0}'
      '${field('dateLabel', dateLabel)}'
      '${field('theme', theme)}'
      '${field('pLabel', pLabel)}'
      '${field('pValue', pValue)}'
      '${field('pMeta', pMeta)}'
      '${field('r1Label', r1Label)}'
      '${field('r1Value', r1Value)}'
      '${field('r2Label', r2Label)}'
      '${field('r2Value', r2Value)}'
      ',"bars":[${safeBars.join(',')}]'
      '${field('chartLabel', chartLabel)}}';
}

/// Kunci prefs snapshot per widget. Ketiga kunci memakai format JSON
/// yang sama via formatSnapshot/parseSnapshot.
const widgetBudgetSnapshotKey = 'widget_snapshot_budget';
const widgetBalanceSnapshotKey = 'widget_snapshot_balance';

/// Lampu status budget widget (murni, tanpa Flutter).
///
/// 'danger' bila total sisa negatif ATAU ada kategori jebol (belanja >
/// limit); selain itu 'safe'.
String widgetBudgetLamp({required double left, required bool anyOver}) =>
    (left < 0 || anyOver) ? 'danger' : 'safe';

String _esc(String s) => s
    .replaceAll('\\', '\\\\')
    .replaceAll('"', '\\"')
    .replaceAll('\n', ' ');

class TodaySnapshot {
  final String date;
  final String text;
  final String text2;
  final bool masked;

  // Field Ledger Editorial (+349), kosong pada snapshot lama.
  final String dateLabel;
  final String theme;
  final String pLabel;
  final String pValue;
  final String pMeta;
  final String r1Label;
  final String r1Value;
  final String r2Label;
  final String r2Value;
  final List<int> bars;
  final String chartLabel;

  const TodaySnapshot({
    required this.date,
    required this.text,
    this.text2 = '',
    required this.masked,
    this.dateLabel = '',
    this.theme = '',
    this.pLabel = '',
    this.pValue = '',
    this.pMeta = '',
    this.r1Label = '',
    this.r1Value = '',
    this.r2Label = '',
    this.r2Value = '',
    this.bars = const [],
    this.chartLabel = '',
  });

  /// True bila snapshot membawa field terstruktur +349.
  bool get enriched => pValue.isNotEmpty || pLabel.isNotEmpty;
}

/// Parse toleran: rusak/hilang -> null (provider tampilkan ajakan buka app).
/// Snapshot lama tanpa field +349 terbaca dengan field baru kosong.
TodaySnapshot? parseSnapshot(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final date = _strField(raw, 'date');
    final text = _strField(raw, 'text');
    if (date == null || text == null) return null;
    final masked = RegExp(r'"masked"\s*:\s*1').hasMatch(raw);
    return TodaySnapshot(
      date: date,
      text: text,
      text2: _strField(raw, 'text2') ?? '',
      masked: masked,
      dateLabel: _strField(raw, 'dateLabel') ?? '',
      theme: _strField(raw, 'theme') ?? '',
      pLabel: _strField(raw, 'pLabel') ?? '',
      pValue: _strField(raw, 'pValue') ?? '',
      pMeta: _strField(raw, 'pMeta') ?? '',
      r1Label: _strField(raw, 'r1Label') ?? '',
      r1Value: _strField(raw, 'r1Value') ?? '',
      r2Label: _strField(raw, 'r2Label') ?? '',
      r2Value: _strField(raw, 'r2Value') ?? '',
      bars: _barsField(raw),
      chartLabel: _strField(raw, 'chartLabel') ?? '',
    );
  } catch (_) {
    return null;
  }
}

String? _strField(String raw, String key) {
  final m = RegExp('"$key"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)"').firstMatch(raw);
  if (m == null) return null;
  return m.group(1)!.replaceAll('\\"', '"').replaceAll('\\\\', '\\');
}

List<int> _barsField(String raw) {
  final m = RegExp(r'"bars"\s*:\s*\[([0-9,\s-]*)\]').firstMatch(raw);
  if (m == null) return const [];
  final values = <double>[];
  for (final part in m.group(1)!.split(',')) {
    final v = double.tryParse(part.trim());
    if (v != null) values.add(v);
  }
  return normalizeWidgetBars(values);
}

/// Normalisasi deret harian menjadi tepat 7 bar 0–100 (tertua → hari ini).
///
/// Input kurang dari 7 di-pad nol di depan; lebih dari 7 diambil 7
/// terakhir. Nilai negatif dianggap 0. Semua nol → semua bar 0
/// (baseline jujur, bukan chart palsu).
List<int> normalizeWidgetBars(List<double> daily) {
  final tail = daily.length > 7 ? daily.sublist(daily.length - 7) : daily;
  final padded = <double>[
    for (var i = tail.length; i < 7; i++) 0,
    ...tail.map((v) => v < 0 ? 0.0 : v),
  ];
  var max = 0.0;
  for (final v in padded) {
    if (v > max) max = v;
  }
  if (max <= 0) return List<int>.filled(7, 0);
  return padded.map((v) => (v / max * 100).round().clamp(0, 100)).toList();
}

/// Jumlah keluar per hari untuk 7 hari terakhir (tertua → [today]),
/// termasuk menyeberang bulan/tahun. Hanya `type == 'out'` yang dihitung;
/// transfer/masuk tidak masuk chart keluar.
List<double> widgetOutByDay(
  Iterable<({String? date, String type, double amount})> txs,
  DateTime today,
) {
  final start = DateTime(today.year, today.month, today.day - 6);
  final sums = List<double>.filled(7, 0);
  for (final t in txs) {
    if (t.type != 'out' || t.date == null) continue;
    final d = DateTime.tryParse(t.date!);
    if (d == null) continue;
    final idx = DateTime(d.year, d.month, d.day).difference(start).inDays;
    if (idx >= 0 && idx < 7) sums[idx] += t.amount;
  }
  return sums;
}

/// Label tanggal widget: "Jumat, 18 Des 2026" / "Friday, 18 Dec 2026".
String widgetDateLabel(DateTime date, {bool english = false}) {
  const daysId = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
  ];
  const daysEn = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    'Sunday',
  ];
  const monthsId = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  const monthsEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final days = english ? daysEn : daysId;
  final months = english ? monthsEn : monthsId;
  return '${days[date.weekday - 1]}, ${date.day} '
      '${months[date.month - 1]} ${date.year}';
}

/// Sisa budget bulan ini: jumlah limit kurang belanja per kategori
/// (boleh negatif bila jebol, ditampilkan apa adanya).
double widgetBudgetLeft(
  Map<String, double> limitByCat,
  Map<String, double> spentByCat,
) {
  var left = 0.0;
  for (final e in limitByCat.entries) {
    left += e.value - (spentByCat[e.key] ?? 0);
  }
  return left;
}
