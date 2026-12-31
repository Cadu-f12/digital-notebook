import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ColumnOrderPreferences {
  Future<List<String>> read();
  Future<void> save(List<String> ids);
}

class LocalColumnOrderPreferences implements ColumnOrderPreferences {
  LocalColumnOrderPreferences(this._preferences);

  static const _key = 'sales_records.payment_method_order';
  final SharedPreferencesAsync _preferences;

  @override
  Future<List<String>> read() async =>
      await _preferences.getStringList(_key) ?? const [];

  @override
  Future<void> save(List<String> ids) => _preferences.setStringList(_key, ids);
}
