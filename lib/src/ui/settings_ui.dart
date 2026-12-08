import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../setting_tile.dart';
import '../settings_storage.dart';
import '../utils.dart';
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
/// Extend this class (see the `versi_tile_settings_material3` package):
///
/// * [buildLayout] gets a [SettingsLayoutDetails]: the categories, the
///   selected index, a `select` callback and a builder for each category's
///   page. It shows the category list and the selected page (side by side on
///   wide screens).
/// * [buildPage] gets a [SettingsPageDetails]: the category and its tiles,
///   already built. It lays them out (scrolling, maximum width, the
///   category's floating action).
/// * [setTileBuilders] sets [SettingTileType.builder] of every type to the
///   constructor of a [SettingTileWidget], which gets the tile, its value
///   converted to the type's value type, whether it is enabled, and an
///   `onChanged` callback that commits a new value (null while the tile is
///   disabled).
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
  /// Show only the categories whose [SettingCategory.isVisible] is true, and
  /// call [SettingsLayoutDetails.select] when the user picks one. Rebuild the
  /// list's selection from [SettingsLayoutDetails.selectedIndex].
  Widget buildLayout(BuildContext context, SettingsLayoutDetails details);

  /// One category's page: [SettingsPageDetails.tiles] in a scrolling list no
  /// wider than [SettingsPageDetails.maxWidth], the category's description
  /// and floating action. Called again whenever a value changes.
  Widget buildPage(BuildContext context, SettingsPageDetails details);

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

/// What [SettingsUi.buildLayout] needs to draw a settings screen.
@immutable
class SettingsLayoutDetails {
  /// Creates layout details (built by [SettingsActivity]).
  const SettingsLayoutDetails({
    required this.categories,
    required this.selectedIndex,
    required this.select,
    required this.buildPage,
    required this.categoryListWidth,
  });

  /// Every category in list order, including hidden ones (skip those whose
  /// [SettingCategory.isVisible] is false; indices refer to this list).
  final List<SettingCategory> categories;

  /// Index into [categories] of the selected category.
  final ValueListenable<int> selectedIndex;

  /// Call when the user picks category [index]: updates [selectedIndex] and
  /// runs [SettingCategory.onTap]. Showing the page is up to the layout.
  final void Function(int index) select;

  /// The page of category [index] (a [SettingsCategoryPage] keyed by the
  /// category's id). Build a new one when showing another category.
  final Widget Function(int index) buildPage;

  /// Width of the category list beside the page on wide screens.
  final double categoryListWidth;
}

/// One tile on a page ([SettingsPageDetails.tiles]): the tile, whether it
/// is enabled (with its prerequisite), and its widget, already built and
/// keyed.
typedef SettingsPageTile = ({SettingTile tile, bool enabled, Widget child});

/// What [SettingsUi.buildPage] needs to draw one category's page.
@immutable
class SettingsPageDetails {
  /// Creates page details (built by [SettingsCategoryPage]).
  const SettingsPageDetails({required this.category, required this.tiles, required this.maxWidth, this.reset});

  /// The category; show its [SettingCategory.description] at the top and its
  /// [SettingCategory.floatingAction] as a floating button.
  final SettingCategory category;

  /// The visible tiles in page order. Show each [SettingsPageTile.child];
  /// for a tile with [SettingTile.showReset], add a reset button that calls
  /// [SettingTile.reset] (disabled while the tile is not enabled or
  /// [SettingTile.isAtDefault]).
  final List<SettingsPageTile> tiles;

  /// The page's maximum content width; centre the tiles within it.
  final double maxWidth;

  /// With [SettingCategory.showReset]: resets every tile of the category and
  /// calls [SettingCategory.onReset]. Show a reset button at the end of the
  /// page that asks for confirmation first. Null otherwise.
  final Future<void> Function()? reset;
}
