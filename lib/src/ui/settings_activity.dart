import 'package:flutter/widgets.dart';

import '../setting_tile.dart';
import '../settings_map.dart';
import '../settings_storage.dart';
import 'setting_tile_view.dart';
import 'settings_ui.dart';
import 'tile_logic.dart';

/// A settings screen: the categories on the left, the selected category's
/// tiles on the right (one pane at a time on narrow screens).
///
/// The screen is described by [settingsMap]; the selected UI framework
/// ([SettingsUi.framework]) draws it. Rebuild the screen (for example from a
/// `Consumer` or `ListenableBuilder`) with a new map whenever screen-owned
/// values change; the selected category survives because categories compare
/// by id.
///
/// ```dart
/// SettingsActivity(
///   settingsMap: {
///     SettingCategory(id: 'camera1', title: 'Camera 1', icon: Icons.camera_alt): [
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
///     ],
///     SettingCategory(id: 'about', title: 'About'): [
///       SettingTile.description('aboutText', subtitle: 'Version 1.0'),
///     ],
///   },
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
    required this.settingsMap,
    this.defaultCategoryIndex = 0,
    this.categoryListWidth = 200,
    this.maxPageWidth = 800,
  });

  /// The categories (in list order) and each category's tiles (in page
  /// order).
  final Map<SettingCategory, List<SettingTile>> settingsMap;

  /// Index into [settingsMap] of the category selected first. Changing it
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

  Widget _page(int index) {
    final category = widget.settingsMap.keys.elementAt(index);
    return SettingsCategoryPage(
      key: ValueKey(category.id),
      categoryId: category.id,
      maxWidth: widget.maxPageWidth,
    );
  }

  void _select(int index) {
    _currentCategoryIndex.value = index;
    widget.settingsMap.keys.elementAt(index).onTap();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsMap(
      map: widget.settingsMap,
      child: Builder(
        builder: (context) => SettingsUi.framework.buildLayout(
          context,
          SettingsLayoutDetails(
            categories: widget.settingsMap.keys.toList(),
            selectedIndex: _currentCategoryIndex,
            select: _select,
            buildPage: _page,
            categoryListWidth: widget.categoryListWidth,
          ),
        ),
      ),
    );
  }
}

/// One category's page. Reads its tiles from the nearest [SettingsMap], so it
/// shows the screen's latest tiles after every rebuild of the screen, and
/// rebuilds when [SettingsStorage.instance] changes.
///
/// It leaves out invisible and advanced tiles and tiles whose prerequisite
/// hides them, builds a [SettingTileView] for each of the others, and hands
/// them to [SettingsUi.buildPage]. [SettingsActivity] creates these through
/// [SettingsLayoutDetails.buildPage].
class SettingsCategoryPage extends StatefulWidget {
  /// The page of category [categoryId].
  const SettingsCategoryPage({super.key, required this.categoryId, this.maxWidth = 800});

  /// Id of the category in the nearest [SettingsMap].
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
    final entry = SettingsMap.of(context).map.entries.firstWhere(
      (entry) => entry.key.id == widget.categoryId,
    );
    final tiles = <SettingsPageTile>[
      for (final tile in entry.value)
        if (tile.isVisible &&
            !tile.isAdvanced &&
            (tile.isEnabled(context) || tile.prerequisiteHiddenStatus != SettingPrerequisiteHiddenStatus.gone))
          _pageTile(context, tile),
    ];
    return SettingsUi.framework.buildPage(
      context,
      SettingsPageDetails(
        category: entry.key,
        tiles: tiles,
        maxWidth: widget.maxWidth,
        reset: entry.key.showReset
            ? () async {
                await resetSettingTiles(entry.value);
                entry.key.onReset?.call();
              }
            : null,
      ),
    );
  }

  SettingsPageTile _pageTile(BuildContext context, SettingTile tile) {
    final prerequisiteMet =
        tile.isEnabled(context) || tile.prerequisiteHiddenStatus != SettingPrerequisiteHiddenStatus.disabled;
    return (
      tile: tile,
      enabled: tile.enabled && prerequisiteMet,
      child: KeyedSubtree(
        key: ValueKey((widget.categoryId, tile.type, tile.id)),
        child: SettingTileView(
          tile: tile,
          prerequisiteMet: prerequisiteMet,
          onStored: () {
            if (mounted) setState(() {});
          },
        ),
      ),
    );
  }
}
