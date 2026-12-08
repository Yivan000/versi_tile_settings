import 'package:flutter/widgets.dart';

import '../setting_tile.dart';
import '../settings_list.dart';
import '../settings_storage.dart';
import 'setting_tile_view.dart';
import 'settings_ui.dart';
import 'tile_logic.dart';

/// A settings screen: the categories on the left, the selected category's
/// tiles on the right (one pane at a time on narrow screens).
///
/// The screen is described by [settings]; the selected UI framework
/// ([SettingsUi.framework]) draws it. Rebuild the screen (for example from a
/// `Consumer` or `ListenableBuilder`) with new categories whenever
/// screen-owned values change; open pages keep their state because they are
/// keyed by category id.
///
/// ```dart
/// SettingsActivity(
///   settings: [
///     SettingCategory(id: 'camera1', title: 'Camera 1', icon: Icons.camera_alt, tiles: [
///       SettingTile.heading('camera1Image', title: 'Image'),
///       SettingTile<double>(
///         type: .decimalSlider,
///         id: 'camera1Exposure',
///         key: 'camera1Exposure',
///         title: 'Exposure',
///         defaultval: 10,
///         min: 1,
///         max: 50,
///         unit: 'ms',
///       ),
///       SettingTile.subcategory(SettingCategory(
///         id: 'camera1Advanced',
///         title: 'Advanced',
///         tiles: [...],
///       )),
///     ]),
///     SettingCategory(id: 'about', title: 'About', tiles: [
///       SettingTile.description('aboutText', subtitle: 'Version 1.0'),
///     ]),
///   ],
/// )
/// ```
///
/// Put it in a page that provides the framework's ambient widgets (for the
/// Material 3 framework: below a `MaterialApp`, for example as a
/// `Scaffold`'s body).
class SettingsActivity extends StatefulWidget {
  /// Creates a settings screen.
  const SettingsActivity({
    super.key,
    required this.settings,
    this.defaultCategoryIndex = 0,
    this.categoryListWidth = 200,
    this.maxPageWidth = 800,
  });

  /// The categories, in list order. Their subcategories are opened from
  /// rows on their pages ([SettingTile.subcategory]).
  final List<SettingCategory> settings;

  /// Index into [settings] of the category selected first. Changing it
  /// selects that category.
  final int defaultCategoryIndex;

  /// Width of the category list on wide screens.
  final double categoryListWidth;

  /// Maximum width of a page's content; wider panes centre it.
  final double maxPageWidth;

  @override
  State<SettingsActivity> createState() => _SettingsActivityState();
}

class _SettingsActivityState extends State<SettingsActivity> {
  late final ValueNotifier<int> _currentCategoryIndex;

  @override
  void initState() {
    super.initState();
    _currentCategoryIndex = ValueNotifier<int>(widget.defaultCategoryIndex);
  }

  @override
  void didUpdateWidget(covariant SettingsActivity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.defaultCategoryIndex != widget.defaultCategoryIndex) {
      _currentCategoryIndex.value = widget.defaultCategoryIndex;
    }
  }

  @override
  void dispose() {
    _currentCategoryIndex.dispose();
    super.dispose();
  }

  void _select(int index) {
    _currentCategoryIndex.value = index;
    widget.settings[index].onTap();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsList(
      settings: widget.settings,
      maxPageWidth: widget.maxPageWidth,
      child: Builder(
        builder: (context) {
          final scope = SettingsList.of(context);
          return SettingsUi.framework.buildLayout(
            context,
            categories: widget.settings,
            selectedIndex: _currentCategoryIndex,
            select: _select,
            page: (index) => scope.page(widget.settings[index]),
            categoryListWidth: widget.categoryListWidth,
          );
        },
      ),
    );
  }
}

/// One category's or subcategory's page. Reads its tiles from the nearest
/// [SettingsList], so it shows the screen's latest tiles after every
/// rebuild of the screen, and rebuilds when [SettingsStorage.instance]
/// changes.
///
/// It leaves out invisible and advanced tiles and tiles whose prerequisite
/// hides them, builds a keyed [SettingTileView] for each of the others, and
/// hands them to [SettingsUi.buildPage]. Create it with [SettingsList.page].
class SettingsCategoryPage extends StatefulWidget {
  /// The page of category [categoryId].
  const SettingsCategoryPage({
    super.key,
    required this.categoryId,
    this.maxWidth = 800,
  });

  /// Id of the category or subcategory in the nearest [SettingsList].
  final String categoryId;

  /// Maximum width of the page's content.
  final double maxWidth;

  @override
  State<SettingsCategoryPage> createState() => _SettingsCategoryPageState();
}

class _SettingsCategoryPageState extends State<SettingsCategoryPage> {
  @override
  void initState() {
    super.initState();
    SettingsStorage.instance.addListener(_storageChanged);
  }

  @override
  void dispose() {
    SettingsStorage.instance.removeListener(_storageChanged);
    super.dispose();
  }

  void _storageChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = SettingsList.of(context);
    final category = scope.category(widget.categoryId);
    return SettingsUi.framework.buildPage(
      context,
      category: category,
      parent: scope.parentOf(category),
      tiles: [
        for (final tile in category.tiles)
          if (tile.isVisible && !tile.isAdvanced) ?_view(context, tile),
      ],
      maxWidth: widget.maxWidth,
      reset: category.showReset
          ? () async {
              await resetSettingTiles(category.allTiles);
              category.onReset?.call();
            }
          : null,
    );
  }

  /// [tile]'s view, or null when its unmet prerequisite hides it.
  SettingTileView<T>? _view<T>(BuildContext context, SettingTile<T> tile) {
    final prerequisiteMet = tile.isEnabled(context);
    final hidden = tile.prerequisiteHiddenStatus;
    if (!prerequisiteMet && hidden == SettingPrerequisiteHiddenStatus.gone) {
      return null;
    }
    return SettingTileView<T>(
      key: ValueKey((tile.type, tile.id)),
      tile: tile,
      prerequisiteMet:
          prerequisiteMet || hidden != SettingPrerequisiteHiddenStatus.disabled,
      onStored: () {
        if (mounted) setState(() {});
      },
    );
  }
}
