import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'setting_tile.dart';

/// Where tiles with a [SettingTile.key] keep their values.
///
/// Set [instance] once at start-up, before the first settings screen is
/// built:
///
/// ```dart
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   SettingsStorage.instance =
///       SharedPreferencesSettingsStorage(await SharedPreferences.getInstance());
///   runApp(const MyApp());
/// }
/// ```
///
/// Every write notifies listeners, so open settings screens show values that
/// were changed elsewhere (for example a "reset to defaults" button that
/// writes several keys with [set]).
///
/// To keep values somewhere else (a file, a server), extend this class and
/// call [notifyListeners] after each change.
abstract class SettingsStorage extends ChangeNotifier {
  /// The storage every [SettingTile] uses. Defaults to a
  /// [MemorySettingsStorage] (values are lost when the app closes).
  static SettingsStorage instance = MemorySettingsStorage();

  /// The value stored under [key], or null.
  Object? get(String key);

  /// Whether a value is stored under [key].
  bool containsKey(String key) => get(key) != null;

  /// Stores [value] (null removes the key) and notifies listeners. Returns
  /// whether it was saved.
  Future<bool> set(String key, Object? value);
}

/// Values kept in memory only (the default, and for tests).
class MemorySettingsStorage extends SettingsStorage {
  final Map<String, Object> _values = {};

  @override
  Object? get(String key) => _values[key];

  @override
  Future<bool> set(String key, Object? value) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
    notifyListeners();
    return true;
  }
}

/// Values kept in [SharedPreferences] (String, bool, int, double,
/// `List<String>`, and [SettingTimeRange] as `HH:MM-HH:MM` text); other
/// types throw an [ArgumentError] on [set].
class SharedPreferencesSettingsStorage extends SettingsStorage {
  /// Stores values in [prefs] (from `await SharedPreferences.getInstance()`).
  SharedPreferencesSettingsStorage(this.prefs);

  /// The preferences the values are kept in.
  final SharedPreferences prefs;

  @override
  Object? get(String key) => prefs.get(key);

  @override
  bool containsKey(String key) => prefs.containsKey(key);

  @override
  Future<bool> set(String key, Object? value) async {
    final bool saved;
    if (value == null) {
      saved = await prefs.remove(key);
    } else if (value is SettingTimeRange) {
      saved = await prefs.setString(key, value.toString());
    } else if (value is String) {
      saved = await prefs.setString(key, value);
    } else if (value is List<String>) {
      saved = await prefs.setStringList(key, value);
    } else if (value is bool) {
      saved = await prefs.setBool(key, value);
    } else if (value is int) {
      saved = await prefs.setInt(key, value);
    } else if (value is double) {
      saved = await prefs.setDouble(key, value);
    } else {
      throw ArgumentError.value(value, 'value', 'Unsupported setting type ${value.runtimeType}');
    }
    notifyListeners();
    return saved;
  }
}
