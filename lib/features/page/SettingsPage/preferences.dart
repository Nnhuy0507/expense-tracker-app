import 'exchange_rates.dart';
import 'settings_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsPrefs {
  final SharedPreferences store;
  final String uid;
  SettingsPrefs(this.store, this.uid);
  String key(String name) => 'settings.$uid.$name';
  bool enabled(String name) =>
      store.getBool(key(name)) ??
      store.getBool(name) ??
      (name == 'notif_transaction' || name == 'notif_budget');
  SettingsText get text =>
      SettingsText(store.getString(key('language')) ?? 'vi');
  String get selectedUnit => store.getString(key('unit')) ?? '₫';
  double get rate => ExchangeRates.cached(store)?.rates[selectedUnit] ?? 1;
  String get unit =>
      ExchangeRates.codes.contains(selectedUnit) &&
          ExchangeRates.cached(store) == null
      ? '₫'
      : selectedUnit;
  Future<bool> setFlag(String name, bool value) =>
      store.setBool(key(name), value);
  Future<bool> setUnit(String unit) => store.setString(key('unit'), unit);
  bool reportDue(DateTime now) {
    final start = store.getInt(key('reportStart'));
    return enabled('notif_report') &&
        (start == null || now.year * 12 + now.month >= start) &&
        store.getBool(reportKey(now)) != true;
  }

  Future<bool> setReports(bool value, DateTime now) async {
    if (value &&
        !await store.setInt(key('reportStart'), now.year * 12 + now.month + 1))
      return false;
    return setFlag('notif_report', value);
  }

  String reportKey(DateTime date) => key('report.${date.year}.${date.month}');
}
