import 'package:shared_preferences/shared_preferences.dart';

class PrefService {
  static SharedPreferences? _prefs;
  static String _prefix = '';
  static final Map<String, Object> _defaults = {};

  static Future<void> init({String prefix = ''}) async {
    _prefix = prefix;
    _prefs = await SharedPreferences.getInstance();
  }

  static void setDefaultValues(Map<String, Object> values) {
    _defaults.addAll(values);
  }

  static String _key(String key) => '$_prefix$key';

  static String? getString(String key) {
    return _prefs?.getString(_key(key)) ?? _defaults[key] as String?;
  }

  static Future<bool> setString(String key, String value) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(_key(key), value);
  }

  static bool? getBool(String key) {
    return _prefs?.getBool(_key(key)) ?? _defaults[key] as bool?;
  }

  static Future<bool> setBool(String key, bool value) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setBool(_key(key), value);
  }

  static int? getInt(String key) {
    return _prefs?.getInt(_key(key)) ?? _defaults[key] as int?;
  }

  static Future<bool> setInt(String key, int value) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setInt(_key(key), value);
  }
}
