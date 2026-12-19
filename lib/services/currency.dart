import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';

const _kRates = 'fx_rates_json';
const _kRatesAt = 'fx_rates_at';

/// Nilai tukar vs IDR (1 IDR = x asing). Cache prefs + refresh API.
class CurrencyService {
  CurrencyService._();

  static Map<String, double> rates = {};
  static DateTime? fetchedAt;

  static Future<void> loadCache(SharedPreferences prefs) async {
    final raw = prefs.getString(_kRates);
    if (raw == null) return;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      rates = {
        for (final e in m.entries)
          if (e.value is num) e.key: (e.value as num).toDouble(),
      };
      final at = prefs.getInt(_kRatesAt);
      if (at != null) {
        fetchedAt = DateTime.fromMillisecondsSinceEpoch(at);
      }
    } catch (_) {}
  }

  /// Ambil kurs terbaru (gratis, tanpa kunci). Gagal = pakai cache.
  /// Daftar kode = kCurrencySymbols (8, sama dengan picker/dompet:
  /// GBP/AUD ikut ter-refresh sejak tahap 1 entry sheet).
  static Future<bool> refresh() async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 12);
      final req = await client.getUrl(
        Uri.parse('https://open.er-api.com/v6/latest/IDR'),
      );
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return false;
      final body = await res.transform(utf8.decoder).join();
      final m = Map<String, dynamic>.from(jsonDecode(body) as Map);
      final r = Map<String, dynamic>.from(m['rates'] as Map);
      final next = <String, double>{};
      for (final code in kCurrencySymbols.keys) {
        final v = r[code];
        if (v is num) next[code] = v.toDouble();
      }
      if (next.isEmpty) return false;
      rates = next;
      fetchedAt = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kRates, jsonEncode(next));
      await prefs.setInt(_kRatesAt, fetchedAt!.millisecondsSinceEpoch);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Konversi nominal IDR ke mata uang aktif. TAMPILAN saja:
  /// kurs hilang jatuh ke angka IDR apa adanya; jalur simpan
  /// pakai [convertStrict]/[toIdrStrict] yang gagal eksplisit.
  static double convert(num idrAmount) {
    final code = currencyCode.value;
    if (code == 'IDR') return idrAmount.toDouble();
    final r = rates[code];
    if (r == null) return idrAmount.toDouble();
    return idrAmount.toDouble() * r;
  }

  /// Kembalikan input mata uang aktif ke IDR. Warisan tampilan/
  /// pratinjau; simpan transaksi pakai [toIdrStrict].
  static double toIdr(num displayed) {
    final code = currencyCode.value;
    if (code == 'IDR') return displayed.toDouble();
    final r = rates[code];
    if (r == null || r == 0) return displayed.toDouble();
    return displayed.toDouble() / r;
  }

  /// True bila kurs [code] tersedia (IDR selalu true).
  static bool hasRate(String code) =>
      fxRateIdrPerUnit(code, rates) != null;

  /// Konversi ketat antar mata uang: null bila kurs hilang.
  /// Jalur simpan/input WAJIB pakai ini (atau [toIdrStrict]) dan
  /// menampilkan peringatan — kurs hilang tidak pernah dianggap IDR.
  static double? convertStrict(num amount, String from, String to) =>
      convertCurrencyStrict(amount.toDouble(), from, to, rates);

  /// Input mata uang [code] -> IDR ketat; null bila kurs hilang.
  static double? toIdrStrict(num displayed, String code) =>
      convertCurrencyStrict(displayed.toDouble(), code, 'IDR', rates);

  /// IDR per 1 unit [code] untuk disimpan sebagai fx_rate; null
  /// bila kurs hilang.
  static double? fxRateFor(String code) => fxRateIdrPerUnit(code, rates);

  /// Format nominal IDR ke mata uang + simbol aktif. Grup ribuan IDR
  /// ikut pengaturan format angka ('id' vs 'us'); non-IDR tetap en_US.
  static String format(num idrAmount) {
    final code = currencyCode.value;
    final symbol = kCurrencySymbols[code] ?? 'Rp';
    // Standar BI: "Rp 1.250.000" (spasi setelah Rp). Non-IDR tak berubah.
    final sym = code == 'IDR' ? 'Rp ' : symbol;
    final dec =
        balanceShowDecimal.value ? kCurrencyDecimals(code) : 0;
    final v = convert(idrAmount);
    final locale = code == 'IDR'
        ? (numberFormat.value == 'us' ? 'en_US' : 'id_ID')
        : 'en_US';
    final f = NumberFormat.currency(
      locale: locale,
      symbol: sym,
      decimalDigits: dec,
    );
    return f.format(v);
  }

  /// Format ringkas untuk sumbu/label grafik: IDR "Rp 850 rb",
  /// "Rp 4,2 jt", "Rp 1,3 M"; non-IDR simbol + K/M. Nilai < 1000
  /// tampil penuh.
  static String formatCompact(num idrAmount) {
    final code = currencyCode.value;
    final v = convert(idrAmount);
    final abs = v.abs();
    String trim(double x) {
      final s = x.toStringAsFixed(1);
      return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    }

    if (code == 'IDR') {
      String idNum(double x) => trim(x).replaceAll('.', ',');
      if (abs >= 1e9) return 'Rp ${idNum(v / 1e9)} M';
      if (abs >= 1e6) return 'Rp ${idNum(v / 1e6)} jt';
      if (abs >= 1e3) return 'Rp ${idNum(v / 1e3)} rb';
      return format(idrAmount);
    }
    final symbol = kCurrencySymbols[code] ?? '';
    if (abs >= 1e6) return '$symbol${trim(v / 1e6)}M';
    if (abs >= 1e3) return '$symbol${trim(v / 1e3)}K';
    return format(idrAmount);
  }

  static String placeholder() {
    final symbol = kCurrencySymbols[currencyCode.value] ?? 'Rp';
    return '$symbol ••••••';
  }
}
