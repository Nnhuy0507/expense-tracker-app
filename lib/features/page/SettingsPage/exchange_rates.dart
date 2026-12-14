import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ExchangeRates {
  final DateTime date;
  final Map<String, double> rates;
  ExchangeRates(this.date, this.rates);
  static const sources = [
    'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/vnd.json',
    'https://latest.currency-api.pages.dev/v1/currencies/vnd.json',
  ];
  static const codes = [
    'USD',
    'EUR',
    'JPY',
    'GBP',
    'CNY',
    'KRW',
    'THB',
    'SGD',
    'AUD',
    'CAD',
    'INR',
    'CHF',
    'TWD',
    'HKD',
    'MYR',
    'IDR',
  ];
  static const cacheKey = 'exchange.vnd.v1';
  static ExchangeRates parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final date = DateTime.parse(json['date']);
    final table = json['vnd'] as Map<String, dynamic>;
    final result = <String, double>{};
    for (final code in codes) {
      final value = table[code.toLowerCase()];
      if (value is! num ||
          !value.isFinite ||
          value <= 0 ||
          !(1 / value).isFinite)
        throw const FormatException('Invalid rate');
      result[code] = 1 / value;
    }
    return ExchangeRates(date, result);
  }

  static ExchangeRates? cached(SharedPreferences prefs) {
    try {
      return parse(prefs.getString(cacheKey) ?? '');
    } catch (_) {
      return null;
    }
  }

  static Future<ExchangeRates?>? pending;
  static Future<ExchangeRates?> refresh(
    SharedPreferences prefs, {
    bool force = false,
  }) {
    final previous = cached(prefs);
    final elapsed =
        DateTime.now().millisecondsSinceEpoch -
        (prefs.getInt('$cacheKey.time') ?? 0);
    if (!force &&
        previous != null &&
        elapsed >= 0 &&
        elapsed < const Duration(hours: 6).inMilliseconds)
      return Future.value(previous);
    return pending ??= _fetch(prefs, previous).whenComplete(() {
      pending = null;
    });
  }

  static Future<ExchangeRates?> _fetch(
    SharedPreferences prefs,
    ExchangeRates? previous,
  ) async {
    for (final url in sources) {
      try {
        final r = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 7));
        if (r.statusCode != 200) continue;
        final data = parse(r.body);
        if (previous != null && data.date.isBefore(previous.date)) continue;
        if (!await prefs.setString(cacheKey, r.body)) continue;
        await prefs.setInt(
          '$cacheKey.time',
          DateTime.now().millisecondsSinceEpoch,
        );
        return data;
      } catch (_) {
        continue;
      }
    }
    return null;
  }
}
