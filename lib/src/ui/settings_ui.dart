import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../setting_tile.dart';
import '../settings_list.dart';
import '../settings_storage.dart';
import '../utils.dart';
import 'setting_tile_view.dart';
import 'settings_activity.dart';
import 'tile_logic.dart';

/// A UI framework that draws settings screens: the screen layout (category
/// list and pages) and, through [setTileBuilders], the widget builder of
/// every [SettingTileType].
///
/// The core package (`versi_tile_settings`) decides *what* to show: which tiles
/// are visible, each tile's current value, whether it is enabled, and what
/// happens when the user commits a new value ([SettingTile.modifyToValue] ->
/// [SettingTile.onChanged] -> [SettingsStorage]). A framework decides *how*
/// it looks, with the widgets of one design system.
///
/// ## Selecting a framework
///
/// Set [framework] once in `main()`, next to [SettingsStorage.instance]:
///
/// ```dart
/// import 'package:versi_tile_settings_material3/versi_tile_settings_material3.dart';
///
/// void main() {
///   SettingsUi.framework = MaterialSettingsUi(); // UI framework of the settings screens
///   runApp(const MyApp());
/// }
/// ```
///
/// ## Writing a framework
///
/// Extend this class (see the `versi_tile_settings_material` package):
///
/// * [buildLayout] gets the categories, the selected index, a `select`
///   callback and a builder for each category's page. It shows the category
///   list and the selected page (side by side on wide screens).
/// * [buildPage] gets the category (and, on a subcategory's page, its
///   parent) and its tiles, already built as [SettingTileView]s. It lays them
///   out (scrolling, maximum width, the category's floating action, a way
///   back to the parent).
/// * [setTileBuilders] sets [SettingTileType.builder] of every type to the
///   constructor of a [SettingTileWidget], which gets the tile, its value
///   converted to the type's value type, whether it is enabled, and an
///   `onChanged` callback that commits a new value (null while the tile is
///   disabled). The [SettingTileType.subcategory] row opens its category's
///   page: show [SettingsList.page] over the current page, then call
///   [SettingCategory.onTap].
///
/// Helpers shared by every framework: [SettingSliderLogic],
/// [SettingNumberFieldLogic], [settingChoicesWithValue],
/// [runSettingAction], [onPlatform] and [isDesktopPlatform].
abstract class SettingsUi {
  /// Const constructor for subclasses.
  const SettingsUi();

  static SettingsUi? _framework;

  /// The framework that draws every [SettingsActivity].
  ///
  /// Throws a [FlutterError] explaining how to set it when no framework was
  /// set.
  static SettingsUi get framework {
    final framework = _framework;
    if (framework != null) return framework;
    throw FlutterError.fromParts([
      ErrorSummary('No settings UI framework was selected.'),
      ErrorDescription(
        'versi_tile_settings only describes settings screens; a UI framework package draws them. '
        'Set SettingsUi.framework once before the first SettingsActivity is built.',
      ),
      ErrorHint(
        'Add the versi_tile_settings_material3 package and, in main():\n'
        '  SettingsUi.framework = MaterialSettingsUi();',
      ),
    ]);
  }

  /// Selects the framework of every settings screen and sets the tile
  /// builders ([setTileBuilders]).
  static set framework(SettingsUi ui) {
    _framework = ui;
    ui.setTileBuilders();
  }

  /// The selected [framework], or null when none was set.
  static SettingsUi? get maybeFramework => _framework;

  /// Forgets the selected [framework] and the tile builders (for tests).
  @visibleForTesting
  static void debugReset() {
    _framework = null;
    for (final type in SettingTileType.values) {
      type.builder = null;
    }
  }

  /// The whole screen: the category list and the selected category's page
  /// (side by side on wide screens, one at a time on narrow ones).
  ///
  /// Called by [SettingsActivity]:
  ///
  /// * [categories]: every category in list order, including hidden ones.
  ///   Show only those whose [SettingCategory.isVisible] is true; indices
  ///   refer to this list.
  /// * [selectedIndex]: index into [categories] of the selected category;
  ///   rebuild the list's selection from it.
  /// * [select]: call when the user picks category `index`. It updates
  ///   [selectedIndex] and runs [SettingCategory.onTap]; showing the page is
  ///   up to the layout.
  /// * [page]: the page of category `index` (a [SettingsCategoryPage] keyed
  ///   by the category's id). Build a new one when showing another category.
  /// * [categoryListWidth]: width of the category list beside the page on
  ///   wide screens.
  Widget buildLayout(
    BuildContext context, {
    required List<SettingCategory> categories,
    required ValueListenable<int> selectedIndex,
    required void Function(int index) select,
    required Widget Function(int index) page,
    required double categoryListWidth,
  });

  /// One category's page, called by [SettingsCategoryPage] and again
  /// whenever a value changes:
  ///
  /// * [category]: show its [SettingCategory.description] at the top and its
  ///   [SettingCategory.floatingAction] as a floating button.
  /// * [parent]: for a subcategory's page, the category it was opened from
  ///   (show a way back to it); null for a top-level category.
  /// * [tiles]: the visible tiles in page order, already built and keyed, in
  ///   a scrolling list centred within [maxWidth]. For a tile with
  ///   [SettingTile.showReset] (see [SettingTileView.tile]), add a reset
  ///   button that calls [SettingTile.reset], disabled while the tile is not
  ///   [SettingTileView.enabled] or [SettingTile.isAtDefault].
  /// * [reset]: with [SettingCategory.showReset], resets every tile of the
  ///   category and calls [SettingCategory.onReset]; show a reset button at
  ///   the end of the page that asks for confirmation first. Null otherwise.
  Widget buildPage(
    BuildContext context, {
    required SettingCategory category,
    SettingCategory? parent,
    required List<SettingTileView> tiles,
    required double maxWidth,
    Future<void> Function()? reset,
  });

  /// Sets [SettingTileType.builder] of every [SettingTileType]; called when
  /// this framework is selected ([framework]).
  ///
  /// ```dart
  /// @override
  /// void setTileBuilders() {
  ///   SettingTileType.toggle.builder = ToggleTile.new;
  ///   // ... one line per type
  /// }
  /// ```
  void setTileBuilders();
}
