import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class CurrencyMeta {
  const CurrencyMeta({
    required this.code,
    required this.name,
    required this.symbol,
    required this.flag,
    this.decimals = 2,
    this.separator = ',',
  });

  final String code;
  final String name;
  final String symbol;
  final String flag;
  final int decimals;
  final String separator;
}

@immutable
class ExchangeRatesSnapshot {
  const ExchangeRatesSnapshot({
    required this.base,
    required this.date,
    required this.rates,
    required this.fetchedAt,
    this.isFromCache = false,
  });

  final String base;
  final String date;
  final Map<String, double> rates;
  final DateTime fetchedAt;
  final bool isFromCache;

  /// Returns exact rate for 1 unit of [from] in [to].
  double rateBetween({required String from, required String to}) {
    final f = from.toUpperCase();
    final t = to.toUpperCase();
    if (f == t) return 1.0;

    final rateFrom = f == base ? 1.0 : rates[f];
    final rateTo = t == base ? 1.0 : rates[t];
    if (rateFrom == null || rateFrom <= 0 || rateTo == null || rateTo <= 0) {
      return 1.0;
    }
    return rateTo / rateFrom;
  }

  double convert({
    required double amount,
    required String from,
    required String to,
  }) {
    return amount * rateBetween(from: from, to: to);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'base': base,
        'date': date,
        'rates': rates,
        'fetchedAt': fetchedAt.toUtc().toIso8601String(),
      };

  factory ExchangeRatesSnapshot.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
  }) {
    final rawRates = (json['rates'] as Map<String, dynamic>?) ?? const {};
    final parsedRates = <String, double>{};
    for (final entry in rawRates.entries) {
      final numVal = entry.value;
      if (numVal is num && numVal > 0) {
        parsedRates[entry.key.toUpperCase()] = numVal.toDouble();
      }
    }
    final baseCode = '${json['base'] ?? 'IDR'}'.toUpperCase();
    parsedRates[baseCode] = 1.0;

    return ExchangeRatesSnapshot(
      base: baseCode,
      date: '${json['date'] ?? ''}',
      rates: parsedRates,
      fetchedAt:
          DateTime.tryParse('${json['fetchedAt'] ?? ''}')?.toLocal() ??
              DateTime.now(),
      isFromCache: isFromCache,
    );
  }
}

@immutable
class HistoricalRatePoint {
  const HistoricalRatePoint({
    required this.date,
    required this.rate,
  });

  final DateTime date;
  final double rate;
}

/// Live currency exchange rate & historical trend service powered by Frankfurter API
/// (`https://api.frankfurter.dev/v1`, official European Central Bank reference rates).
/// Free, open-source, no API key required, with SharedPreferences offline cache.
class FrankfurterCurrencyService {
  FrankfurterCurrencyService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  static const String baseUrl = 'https://api.frankfurter.dev/v1';
  static const String _supplementUrl = 'https://open.er-api.com/v6/latest';
  static const String _cachePrefix = 'zetrax_frankfurter_rates_v2_';

  final http.Client _http;

  static const List<CurrencyMeta> supportedCurrencies = <CurrencyMeta>[
    CurrencyMeta(code: 'IDR', name: 'Rupiah Indonesia', symbol: 'Rp ', flag: '🇮🇩', decimals: 0, separator: '.'),
    CurrencyMeta(code: 'USD', name: 'Dolar Amerika Serikat', symbol: r'$', flag: '🇺🇸'),
    CurrencyMeta(code: 'TWD', name: 'Dolar Baru Taiwan (NTD)', symbol: r'NT$', flag: '🇹🇼'),
    CurrencyMeta(code: 'SGD', name: 'Dolar Singapura', symbol: r'S$', flag: '🇸🇬'),
    CurrencyMeta(code: 'MYR', name: 'Ringgit Malaysia', symbol: 'RM ', flag: '🇲🇾'),
    CurrencyMeta(code: 'EUR', name: 'Euro', symbol: '€', flag: '🇪🇺', separator: '.'),
    CurrencyMeta(code: 'JPY', name: 'Yen Jepang', symbol: '¥', flag: '🇯🇵', decimals: 0),
    CurrencyMeta(code: 'GBP', name: 'Pound Inggris', symbol: '£', flag: '🇬🇧'),
    CurrencyMeta(code: 'AUD', name: 'Dolar Australia', symbol: r'A$', flag: '🇦🇺'),
    CurrencyMeta(code: 'KRW', name: 'Won Korea Selatan', symbol: '₩', flag: '🇰🇷', decimals: 0),
    CurrencyMeta(code: 'THB', name: 'Baht Thailand', symbol: '฿', flag: '🇹🇭'),
    CurrencyMeta(code: 'CNY', name: 'Yuan Tiongkok', symbol: '¥', flag: '🇨🇳'),
    CurrencyMeta(code: 'HKD', name: 'Dolar Hong Kong', symbol: r'HK$', flag: '🇭🇰'),
    CurrencyMeta(code: 'CHF', name: 'Franc Swiss', symbol: 'CHF ', flag: '🇨🇭'),
    CurrencyMeta(code: 'CAD', name: 'Dolar Kanada', symbol: r'C$', flag: '🇨🇦'),
    CurrencyMeta(code: 'NZD', name: 'Dolar Selandia Baru', symbol: r'NZ$', flag: '🇳🇿'),
    CurrencyMeta(code: 'PHP', name: 'Peso Filipina', symbol: '₱', flag: '🇵🇭'),
    CurrencyMeta(code: 'INR', name: 'Rupee India', symbol: '₹', flag: '🇮🇳'),
    CurrencyMeta(code: 'TRY', name: 'Lira Turki', symbol: '₺', flag: '🇹🇷'),
    CurrencyMeta(code: 'BRL', name: 'Real Brasil', symbol: r'R$', flag: '🇧🇷'),
    CurrencyMeta(code: 'MXN', name: 'Peso Meksiko', symbol: r'MX$', flag: '🇲🇽'),
    CurrencyMeta(code: 'SEK', name: 'Krona Swedia', symbol: 'kr ', flag: '🇸🇪'),
    CurrencyMeta(code: 'NOK', name: 'Krone Norwegia', symbol: 'kr ', flag: '🇳🇴'),
    CurrencyMeta(code: 'DKK', name: 'Krone Denmark', symbol: 'kr ', flag: '🇩🇰'),
    CurrencyMeta(code: 'PLN', name: 'Zloty Polandia', symbol: 'zł ', flag: '🇵🇱'),
    CurrencyMeta(code: 'CZK', name: 'Koruna Ceko', symbol: 'Kč ', flag: '🇨🇿'),
    CurrencyMeta(code: 'HUF', name: 'Forint Hungaria', symbol: 'Ft ', flag: '🇭🇺', decimals: 0),
    CurrencyMeta(code: 'RON', name: 'Leu Rumania', symbol: 'lei ', flag: '🇷🇴'),
    CurrencyMeta(code: 'ZAR', name: 'Rand Afrika Selatan', symbol: 'R ', flag: '🇿🇦'),
    CurrencyMeta(code: 'ILS', name: 'Shekel Israel', symbol: '₪', flag: '🇮🇱'),
    CurrencyMeta(code: 'ISK', name: 'Krona Islandia', symbol: 'kr ', flag: '🇮🇸', decimals: 0),
  ];

  static CurrencyMeta metaOf(String code) {
    final upper = code.toUpperCase();
    for (final m in supportedCurrencies) {
      if (m.code == upper) return m;
    }
    return CurrencyMeta(code: upper, name: upper, symbol: '$upper ', flag: '💱');
  }

  static final ExchangeRatesSnapshot fallbackIdrSnapshot = ExchangeRatesSnapshot(
    base: 'IDR',
    date: 'Offline',
    fetchedAt: DateTime(2026, 12, 1),
    isFromCache: true,
    rates: const <String, double>{
      'IDR': 1.0,
      'USD': 0.0000595,
      'TWD': 0.001786,
      'SGD': 0.0000795,
      'MYR': 0.000264,
      'EUR': 0.0000555,
      'JPY': 0.00915,
      'GBP': 0.0000468,
      'AUD': 0.0000912,
      'KRW': 0.0835,
      'THB': 0.00205,
      'CNY': 0.000431,
      'HKD': 0.000463,
      'CHF': 0.0000525,
      'CAD': 0.0000832,
      'NZD': 0.000101,
      'PHP': 0.00348,
      'INR': 0.00503,
    },
  );

  Future<ExchangeRatesSnapshot?> readCachedRates({String base = 'IDR'}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix${base.toUpperCase()}');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return ExchangeRatesSnapshot.fromJson(decoded, isFromCache: true);
    } catch (_) {
      return null;
    }
  }

  Future<ExchangeRatesSnapshot> fetchLatestRates({
    String base = 'IDR',
    bool forceRefresh = false,
  }) async {
    final baseUpper = base.toUpperCase();
    if (!forceRefresh) {
      final cached = await readCachedRates(base: baseUpper);
      if (cached != null &&
          DateTime.now().difference(cached.fetchedAt) <
              const Duration(minutes: 30)) {
        return cached;
      }
    }

    try {
      final uri = Uri.parse('$baseUrl/latest?base=$baseUpper');
      final resp = await _http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final rawRates = Map<String, dynamic>.from(
          (decoded['rates'] as Map<String, dynamic>?) ?? const {},
        );

        // Frankfurter (ECB) does not publish TWD; supplement live TWD rate cleanly.
        if (!rawRates.containsKey('TWD')) {
          final twdRate = await _fetchSupplementRate(
            base: baseUpper,
            target: 'TWD',
          );
          if (twdRate != null && twdRate > 0) {
            rawRates['TWD'] = twdRate;
          } else if (baseUpper == 'IDR') {
            rawRates['TWD'] = fallbackIdrSnapshot.rates['TWD']!;
          }
        }

        final snapshot = ExchangeRatesSnapshot.fromJson(
          <String, dynamic>{
            ...decoded,
            'rates': rawRates,
            'fetchedAt': DateTime.now().toUtc().toIso8601String(),
          },
          isFromCache: false,
        );
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            '$_cachePrefix$baseUpper',
            jsonEncode(snapshot.toJson()),
          );
        } catch (_) {}
        return snapshot;
      }
    } catch (_) {
      // Offline fallback below
    }

    final cached = await readCachedRates(base: baseUpper);
    if (cached != null) return cached;
    return fallbackIdrSnapshot;
  }

  Future<double?> _fetchSupplementRate({
    required String base,
    required String target,
  }) async {
    try {
      final resp = await _http
          .get(Uri.parse('$_supplementUrl/$base'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final rates = decoded['rates'];
      if (rates is Map<String, dynamic>) {
        final val = rates[target];
        if (val is num && val > 0) return val.toDouble();
      }
    } catch (_) {}
    return null;
  }

  /// Fetches historical daily exchange rates from Frankfurter for trend charts.
  Future<List<HistoricalRatePoint>> fetchHistoricalRates({
    required String from,
    required String to,
    int days = 30,
  }) async {
    final f = from.toUpperCase();
    final t = to.toUpperCase();
    if (f == t) return const [];

    final end = DateTime.now();
    final start = end.subtract(Duration(days: days));
    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    try {
      final uri = Uri.parse(
        '$baseUrl/${fmt(start)}..${fmt(end)}?base=$f&symbols=$t',
      );
      final resp = await _http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return const [];

      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawRates = decoded['rates'];
      if (rawRates is! Map<String, dynamic>) return const [];

      final points = <HistoricalRatePoint>[];
      for (final entry in rawRates.entries) {
        final dt = DateTime.tryParse(entry.key);
        final dayMap = entry.value;
        if (dt != null && dayMap is Map<String, dynamic>) {
          final val = dayMap[t];
          if (val is num && val > 0) {
            points.add(HistoricalRatePoint(date: dt, rate: val.toDouble()));
          }
        }
      }
      points.sort((a, b) => a.date.compareTo(b.date));
      return points;
    } catch (_) {
      return const [];
    }
  }
}
