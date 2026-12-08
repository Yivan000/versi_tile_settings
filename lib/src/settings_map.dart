import 'package:flutter/widgets.dart';

import 'setting_tile.dart';
import 'settings_storage.dart';
import 'ui/settings_activity.dart';

/// The settings screen's categories and tiles, for lookups by id (tile
/// prerequisites) from anywhere below [SettingsActivity].
///
/// [SettingsActivity] puts one above its pages; read it with
/// [SettingsMap.of]:
///
/// ```dart
/// final exposure = SettingsMap.of(context).getSettings('camera1', 'camera1Exposure');
/// ```
class SettingsMap extends InheritedWidget {
  /// The categories (in list order) and their tiles (in page order).
  final Map<SettingCategory, List<SettingTile<dynamic>>> map;

  /// Provides [map] to [child] and its descendants.
  const SettingsMap({super.key, required this.map, required super.child});

  /// The nearest [SettingsMap] above [context], or null.
  static SettingsMap? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsMap>();

  /// The nearest [SettingsMap] above [context]; asserts there is one.
  static SettingsMap of(BuildContext context) {
    final result = maybeOf(context);
    assert(result != null, 'No SettingsMap found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(SettingsMap oldWidget) => map != oldWidget.map;

  /// The tile [tileId] of category [categoryId]; throws when there is not
  /// exactly one.
  SettingTile<dynamic> tile(String categoryId, String tileId) => map.entries
      .singleWhere((entry) => entry.key.id == categoryId)
      .value
      .singleWhere((tile) => tile.id == tileId);

  /// The current value of a tile ([SettingTile.getValue]).
  dynamic getSettings(String categoryId, String tileId) =>
      tile(categoryId, tileId).getValue();

  /// Stores [value] for a tile ([SettingTile.setValue], so only for tiles with
  /// a key; [SettingsStorage] then notifies open pages).
  Future<bool> setSettings(String categoryId, String tileId, dynamic value) =>
      tile(categoryId, tileId).setValue(value);
}
