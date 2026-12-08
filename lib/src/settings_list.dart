import 'package:flutter/widgets.dart';

import 'setting_tile.dart';
import 'settings_storage.dart';
import 'ui/settings_activity.dart';

/// The settings screen's categories, for lookups by id (tile prerequisites,
/// subcategory pages) from anywhere below [SettingsActivity].
///
/// [SettingsActivity] puts one above its pages; read it with
/// [SettingsList.of]:
///
/// ```dart
/// final exposure = SettingsList.of(context).getSettings('camera1Exposure');
/// ```
///
/// Tile ids are unique on the screen, so a tile is found by its id alone,
/// whichever category or subcategory it is in.
class SettingsList extends InheritedWidget {
  /// Provides [settings] to [child] and its descendants.
  const SettingsList({
    super.key,
    required this.settings,
    this.maxPageWidth = 800,
    required super.child,
  });

  /// The screen's categories, in list order ([SettingsActivity.settings]).
  final List<SettingCategory> settings;

  /// Maximum width of a page's content ([SettingsActivity.maxPageWidth]).
  final double maxPageWidth;

  /// The nearest [SettingsList] above [context], or null.
  static SettingsList? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsList>();

  /// The nearest [SettingsList] above [context]; asserts there is one.
  static SettingsList of(BuildContext context) {
    final result = maybeOf(context);
    assert(result != null, 'No SettingsList found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(SettingsList oldWidget) =>
      settings != oldWidget.settings ||
      maxPageWidth != oldWidget.maxPageWidth;

  /// Every category and subcategory on the screen.
  Iterable<SettingCategory> get allCategories sync* {
    for (final category in settings) {
      yield category;
      yield* category.subcategories;
    }
  }

  /// The category or subcategory [id]; throws when there is not exactly
  /// one.
  SettingCategory category(String id) =>
      allCategories.where((category) => category.id == id).single;

  /// The category whose [SettingCategory.tiles] open [category]'s page, or
  /// null for a top-level category.
  SettingCategory? parentOf(SettingCategory category) {
    for (final parent in allCategories) {
      if (parent.tiles.any((tile) => tile.category?.id == category.id)) {
        return parent;
      }
    }
    return null;
  }

  /// The tile [id], in any category or subcategory; throws when there is
  /// not exactly one.
  SettingTile<dynamic> tile(String id) => [
    for (final category in settings) ...category.allTiles,
  ].where((tile) => tile.id == id).single;

  /// The current value of a tile ([SettingTile.getValue]).
  dynamic getSettings(String id) => tile(id).getValue();

  /// Stores [value] for a tile ([SettingTile.setValue], so only for tiles with
  /// a key; [SettingsStorage] then notifies open pages).
  Future<bool> setSettings(String id, dynamic value) =>
      tile(id).setValue(value);

  /// The page of [category] (a [SettingsCategoryPage] keyed by its id). A
  /// framework shows it when the user opens a category or a subcategory's
  /// row ([SettingTileType.subcategory]).
  Widget page(SettingCategory category) => SettingsCategoryPage(
    key: ValueKey(category.id),
    categoryId: category.id,
    maxWidth: maxPageWidth,
  );
}
