import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'settings_list.dart';
import 'settings_storage.dart';
import 'ui/settings_activity.dart';
import 'ui/setting_tile_view.dart';
import 'ui/settings_ui.dart';
import 'ui/tile_logic.dart';
import 'utils.dart';

/// An icon that draws nothing (a space character).
///
/// It is the default [SettingCategory.icon] and [SettingTile.icon]; renderers
/// treat it as "no icon" and leave the icon's space out.
const kEmptyIcon = IconData(0x0020);

/// A page of [tiles]: an entry in the category list on the left of a
/// [SettingsActivity] ([SettingsActivity.settings]), or a subcategory
/// opened from a row on its parent's page ([SettingTile.subcategory]).
///
/// ```dart
/// SettingsActivity(settings: [
///   SettingCategory(
///     id: 'camera1',
///     title: 'Camera 1',
///     icon: Icons.camera_alt,
///     description: 'Exposure and focus of the left camera.',
///     tiles: [
///       SettingTile<double>(type: .decimalSlider, id: 'camera1Exposure', ...),
///       SettingTile.subcategory(SettingCategory(
///         id: 'camera1Advanced',
///         title: 'Advanced',
///         tiles: [...],
///       )),
///     ],
///   ),
/// ])
/// ```
class SettingCategory {
  /// Unique id of the category within its screen (for example `camera1`).
  ///
  /// Tiles of this category use it as the prefix of their ids
  /// (`camera1Exposure`); a subcategory's id starts with its parent's
  /// (`camera1Advanced`). It keys the category's page, so the page keeps its
  /// state when the screen rebuilds.
  final String id;

  /// The page's tiles, in page order. A [SettingTile.subcategory] among them
  /// is a row that opens a subcategory's page.
  final List<SettingTile> tiles;

  /// Icon shown before [title] in the category list and on a subcategory's
  /// row. [kEmptyIcon] (the default) shows none.
  final IconData icon;

  /// Called after the user opens this category (after its page is shown).
  final void Function() onTap;

  /// False hides the category from the list. Its page can still be the first
  /// one shown through [SettingsActivity.defaultCategoryIndex]. To hide a
  /// subcategory, hide its row ([SettingTile.isVisible]).
  final bool isVisible;

  /// Name in the category list (or on a subcategory's row) and at the top
  /// of the page. Defaults to [id].
  final String title;

  /// Shown under the category's title at the top of its page.
  final String? description;

  /// A floating button on the category's page (for example "Apply"), which
  /// stays visible while the page scrolls. Its [SettingAction.onPressed]
  /// being null shows it disabled.
  final SettingAction? floatingAction;

  /// Shows a "Reset to defaults" button at the end of the page, which (after
  /// a confirmation) resets every tile of the category and of its
  /// subcategories ([SettingTile.reset] of each tile with a value, without
  /// [SettingTile.read], that is enabled) and then calls [onReset].
  final bool showReset;

  /// Called after the category's reset button reset its tiles: reset
  /// anything else the screen keeps for this category.
  final void Function()? onReset;

  /// Creates a category; [title] defaults to [id].
  const SettingCategory({
    required this.id,
    this.tiles = const [],
    this.icon = kEmptyIcon,
    this.onTap = _noop,
    this.isVisible = true,
    String? title,
    this.description,
    this.floatingAction,
    this.showReset = false,
    this.onReset,
  }) : title = title ?? id;

  /// [tiles], each followed by the tiles of the subcategory it opens (all
  /// the way down), in page order.
  Iterable<SettingTile> get allTiles sync* {
    for (final tile in tiles) {
      yield tile;
      final subcategory = tile.category;
      if (subcategory != null) yield* subcategory.allTiles;
    }
  }

  /// The subcategories that [tiles] open (all the way down).
  Iterable<SettingCategory> get subcategories sync* {
    for (final tile in tiles) {
      final subcategory = tile.category;
      if (subcategory == null) continue;
      yield subcategory;
      yield* subcategory.subcategories;
    }
  }

  @override
  String toString() => 'SettingCategory($id)';
}

/// How a [SettingTile] is shown and edited.
///
/// Each type documents the value ([SettingTile.defaultval] /
/// [SettingTile.getValue]) it expects and the [SettingTile] fields it reads.
/// [V] is the value type of the type's widget ([SettingTileWidget.value]):
/// the tile's value ([SettingTile.getValue]) as it is, except that sliders
/// get the slider position as a double (an [integerSlider]'s int too), and
/// `void` for types without a value.
///
/// ## Drawing a tile
///
/// Each type draws its tiles with [build], which calls the builder the
/// selected UI framework set for the type ([builder]): the constructor of a
/// [SettingTileWidget]. A framework sets one builder per type in
/// [SettingsUi.setTileBuilders]:
///
/// ```dart
/// SettingTileType.toggle.builder = ToggleTile.new;
/// ```
enum SettingTileType<T> {
  // ---------------------------------------------------------------- layout
  /// Small capitals section label ([SettingTile.title]). With
  /// [SettingTile.onTap] it is a tappable row instead (with
  /// [SettingTile.subtitle]). No value.
  heading<void>(),

  /// A paragraph of body text: [SettingTile.title] (optional bold lead) and
  /// [SettingTile.subtitle] (muted text; coloured by [SettingTile.severity]
  /// when it is not [SettingSeverity.info]). No value.
  description<void>(),

  /// A coloured banner: [SettingTile.title] with [SettingTile.severity],
  /// optional [SettingTile.subtitle], [SettingTile.icon] (a severity icon by
  /// default) and [SettingTile.actions] on its right. No value.
  message<void>(),

  /// A read-only "label: value" row. Value: String. [SettingTile.icon] and
  /// [SettingTile.color] mark it; with [SettingTile.listenable], use
  /// [SettingTile.readIcon] / [SettingTile.readColor] for a live status lamp.
  keyValue<String?>(),

  /// A read-only table. [SettingTile.rows]; the first row is the header when
  /// [SettingTile.hasHeaderRow]. [SettingTile.columnFlex] sets column widths.
  /// The first column is aligned to the start, the others to the end.
  table<void>(),

  /// Monospace, selectable text. Value: String.
  code<String>(),

  /// Colour keys for a chart or an image overlay: [SettingTile.legend].
  legend<void>(),

  /// LaTeX formulas, one per line. Value: `List<String>`.
  formula<List<String>>(),

  /// A row that opens the page of a subcategory ([SettingTile.category]):
  /// its [SettingCategory.icon], [SettingTile.title] and
  /// [SettingTile.subtitle]. The framework shows the page from
  /// [SettingsList.page] (with a way back to the parent page) and then calls
  /// [SettingCategory.onTap]. Create it with [SettingTile.subcategory]. No
  /// value.
  subcategory<void>(),

  // ---------------------------------------------------------------- values
  /// On / off switch. Value: bool. [SettingTile.icon] is shown before it.
  toggle<bool>(),

  /// Free text field. Value: String. [SettingTile.hint],
  /// [SettingTile.validator], [SettingTile.errorText], [SettingTile.unit]
  /// (a suffix). With [SettingTile.applyLabel] the value is only committed by
  /// that button or Enter; otherwise every valid keystroke commits.
  text<String>(),

  /// Numeric field. Value: double (or null while there is none). Range from
  /// [SettingTile.min] / [SettingTile.max], [SettingTile.unit],
  /// [SettingTile.hint]. Commits every valid keystroke (or only on Enter /
  /// focus loss with [SettingTile.commitOnSubmit]); invalid or empty text
  /// commits `null`, so the screen knows the field is not usable.
  numberField<double?>(),

  /// Whole-number field. Value: int (or null while there is none). Like
  /// [numberField] ([SettingTile.min] / [SettingTile.max], [SettingTile.unit],
  /// [SettingTile.hint], [SettingTile.commitOnSubmit]), but only whole
  /// numbers are valid.
  integerField<int?>(),

  /// Drop-down list. Value: String, one of [SettingTile.choices] (a value
  /// that is not a choice is shown as itself).
  dropdown<String?>(),

  /// Segmented button. Value: String, one of [SettingTile.choices].
  segmentedChoice<String?>(),

  /// One of many chips (wraps onto several lines). Value: String, one of
  /// [SettingTile.choices].
  choiceChips<String?>(),

  /// Any number of chips. Value: `List<String>` of [SettingTile.choices] keys,
  /// in the order of the choices. [SettingTile.minSelected] chips stay
  /// selected.
  multiChoice<List<String>>(),

  /// A text field whose entries become removable chips: Enter (or the add
  /// button) adds the text as a chip, a chip's delete button removes it.
  /// Value: `List<String>` in the order added; empty text and duplicates are
  /// not added. [SettingTile.hint] is the field's placeholder.
  textChips<List<String>>(),

  /// A list of choices with a check on the selected one and an optional line
  /// each ([SettingTile.choiceSubtitles]). Value: String? (none selected).
  radioList<String?>(),

  /// Slider of whole numbers between [SettingTile.min] (default 0) and
  /// [SettingTile.max] (default 100). Value: int.
  integerSlider<double>(),

  /// Slider of decimals between [SettingTile.min] (default 0) and
  /// [SettingTile.max] (default 100), in [SettingTile.step]s (continuous
  /// without), shown with [SettingTile.fractionDigits] and
  /// [SettingTile.unit]. Value: double.
  decimalSlider<double>(),

  /// Slider from 0 % to 100 % in 1 % steps. Value: double 0..1.
  percentageSlider<double>(),

  /// A start and an end time of day, typed as 24-hour `HH:MM` (also `HHMM`
  /// or `H`), with a picker. Value: [SettingTimeRange]; it is stored as text
  /// (`08:00-17:00`). A range may pass midnight (`22:00-06:00`).
  timeRange<SettingTimeRange>(),

  // ---------------------------------------------------------------- actions
  /// One or more buttons in a row: [SettingTile.actions]. No value.
  buttons<void>(),

  // ---------------------------------------------------------------- visuals
  /// An encoded image (PNG/JPEG bytes) at [SettingTile.aspectRatio], with an
  /// optional [SettingTile.painter] drawn on top. Value: Uint8List? (null
  /// shows [SettingTile.placeholder]). Use [SettingTile.listenable] for a
  /// live feed so only this tile repaints.
  image<SettingImageBytes?>(),

  /// Several images side by side (stacked on narrow pages, below
  /// [SettingTile.minGalleryWidth]): [SettingTile.images]. Value:
  /// `List<Uint8List?>`, one per image (use [SettingTile.listenable] and
  /// [SettingTile.read] for live feeds).
  imageGallery<List<SettingImageBytes?>>(),

  /// A drawing: [SettingTile.painter] at [SettingTile.aspectRatio]. No value.
  canvas<void>(),

  /// A zoomable line chart: [SettingTile.chart]. No value.
  lineChart<void>();

  static final Map<SettingTileType, Function> _builders = {};

  /// Whether a builder was set (by selecting a framework,
  /// [SettingsUi.framework]).
  bool get hasBuilder => _builders.containsKey(this);

  /// Sets how tiles of this type are drawn: usually the constructor of a
  /// [SettingTileWidget]. A UI framework sets it for every type in
  /// [SettingsUi.setTileBuilders]; set it afterwards to change one type.
  ///
  /// There is no getter: [build] draws a tile with it. (Reading it through
  /// `tile.type`, whose static type is `SettingTileType<dynamic>`, would fail
  /// Dart's covariance check.)
  set builder(SettingTileBuilder<T>? builder) =>
      builder == null ? _builders.remove(this) : _builders[this] = builder;

  /// Whether tiles of this type have a value (false for headings, buttons,
  /// charts and the other `void` types, which get no commit callbacks).
  bool get hasValue => switch (this) {
    heading ||
    description ||
    message ||
    table ||
    legend ||
    subcategory ||
    buttons ||
    canvas ||
    lineChart => false,
    _ => true,
  };

  /// Whether this is one of the three slider types, whose [build] callbacks
  /// take the slider position (see [SettingSliderLogic]).
  bool get isSlider =>
      this == integerSlider ||
      this == decimalSlider ||
      this == percentageSlider;

  /// The widget of [tile] with the stored [value], drawn by [builder].
  ///
  /// [onChanged] commits a new value and [onChanging] reports one while a
  /// slider is dragged; both are left out while the tile is disabled and for
  /// types without a value ([hasValue]). For
  /// sliders they get the value of the slider position
  /// ([SettingSliderLogic.output]).
  ///
  /// [SettingTileView] calls this; call it yourself only to draw a tile
  /// without the value reading and commit chain of [SettingTileView].
  Widget build(
    SettingTile tile, {
    required Object? value,
    required bool enabled,
    void Function(Object?)? onChanged,
    void Function(Object?)? onChanging,
  }) {
    final builder = _builders[this] as SettingTileBuilder<T>?;
    if (builder == null) {
      throw FlutterError.fromParts([
        ErrorSummary('No widget builder for SettingTileType.$name.'),
        ErrorHint(
          'Select a UI framework once in main(), for example:\n'
          '  SettingsUi.framework = MaterialSettingsUi();',
        ),
      ]);
    }
    final logic = isSlider ? SettingSliderLogic(tile) : null;
    void Function(T)? callback(void Function(Object?)? report) =>
        !enabled || !hasValue || report == null
        ? null
        : (T next) =>
              report(logic == null ? next : logic.output(next as double));
    return builder(
      tile: tile,
      // Sliders work on a double position, also for integerSlider tiles.
      value:
          (isSlider ? (value as num?)?.toDouble() ?? tile.min ?? 0 : value)
              as T,
      enabled: enabled,
      onChanged: callback(onChanged),
      onChanging: callback(onChanging),
    );
  }
}

/// Creates the widget of one tile of a [SettingTileType] (see
/// [SettingTileType.builder]): usually the constructor of a widget that mixes
/// in [SettingTileWidget], for example `ToggleTile.new`.
typedef SettingTileBuilder<T> = Widget Function({
  required SettingTile tile,
  required T value,
  required bool enabled,
  void Function(T)? onChanged,
  void Function(T)? onChanging,
});

/// A widget that draws one tile of a [SettingTileType] whose value type is
/// [V]: what every framework's tile widget receives from
/// [SettingTileType.build].
///
/// Declare the five fields as final fields and take them in the constructor,
/// so the constructor tear-off is a [SettingTileBuilder]:
///
/// ```dart
/// class ToggleTile extends StatelessWidget with SettingTileWidget<bool> {
///   const ToggleTile({super.key, required this.tile, required this.value, required this.enabled,
///       this.onChanged, this.onChanging});
///
///   @override
///   final SettingTile tile;
///   @override
///   final bool value;
///   @override
///   final bool enabled;
///   @override
///   final ValueChanged<bool>? onChanged;
///   @override
///   final ValueChanged<bool>? onChanging;
///
///   @override
///   Widget build(BuildContext context) =>
///       SwitchListTile(title: Text(tile.title), value: value, onChanged: onChanged);
/// }
///
/// SettingTileType.toggle.builder = ToggleTile.new;
/// ```
///
/// `V` is `void` for types without a value.
mixin SettingTileWidget<T> on Widget {
  /// The tile description (title, subtitle, choices, range, ...).
  SettingTile get tile;

  /// The tile's current value ([SettingTile.getValue], converted to [V]).
  /// For live tiles ([SettingTile.listenable]) the widget is built again
  /// with each new value. Sliders: the slider position.
  T get value;

  /// [SettingTile.enabled] and the tile's prerequisite is met. Show the tile
  /// greyed out and ignore input when false.
  bool get enabled;

  /// Commits a new value: runs [SettingTile.modifyToValue],
  /// [SettingTile.onChanged] and stores it when that returns true. Null while
  /// the tile is disabled and for types without a value. Sliders: pass the
  /// slider position (it is rounded or snapped to the step first).
  void Function(T)? get onChanged;

  /// Sliders: reports a position while dragging ([SettingTile.onChanging]);
  /// null while disabled or when the tile has no [SettingTile.onChanging].
  void Function(T)? get onChanging;
}

/// Builds the widget of one choice of a choice tile
/// ([SettingTile.choiceBuilder]) from its [value] and its [label].
typedef SettingChoiceBuilder = Widget Function(
  BuildContext context,
  String value,
  String label,
);

/// How serious a [SettingTileType.message] or [SettingTileType.description]
/// is; picks its colour (and the message's default icon).
enum SettingSeverity {
  /// Neutral information (secondary colours).
  info,

  /// Something worked or is ready (primary colours).
  success,

  /// Something needs attention (tertiary colours).
  warning,

  /// Something failed or blocks the user (error colors).
  error,
}

/// The look of a [SettingAction] button, from most to least emphasis.
enum SettingActionStyle {
  /// The main action of a group (a filled button).
  filled,

  /// A secondary but important action (a tonal / accent-light button).
  tonal,

  /// An ordinary action (an outlined button). The default.
  outlined,

  /// A low-emphasis action (a text button).
  text,

  /// An action that loses data (an error-coloured text button with a warning
  /// icon when it has none). Pair it with [SettingAction.confirm].
  destructive,
}

/// A button: in a [SettingTileType.buttons] or [SettingTileType.message]
/// tile, or a category's [SettingCategory.floatingAction].
///
/// ```dart
/// SettingAction(
///   label: 'Reset',
///   icon: Icons.restart_alt,
///   style: .destructive,
///   onPressed: resetAll,
///   confirm: SettingConfirmation(
///     title: 'Reset all settings?',
///     message: 'This cannot be undone.',
///   ),
/// )
/// ```
class SettingAction {
  /// Text on the button.
  final String label;

  /// Icon before [label]; none when null (except [SettingActionStyle.destructive]).
  final IconData? icon;

  /// Runs when the button is pressed (after [confirm], if set). Null disables
  /// the button.
  final VoidCallback? onPressed;

  /// The look of the button.
  final SettingActionStyle style;

  /// Shows a spinner in place of the icon (for example while a request
  /// started by this button is running).
  final bool busy;

  /// Ask before [onPressed] runs; cancelling skips it.
  final SettingConfirmation? confirm;

  /// Shown when the pointer hovers over (or long-presses) the button.
  final String? tooltip;

  /// Creates a button description.
  const SettingAction({
    required this.label,
    this.icon,
    this.onPressed,
    this.style = SettingActionStyle.outlined,
    this.busy = false,
    this.confirm,
    this.tooltip,
  });
}

/// A dialog that asks before a [SettingAction] runs.
class SettingConfirmation {
  /// Dialog title (a question, for example "Reset all settings?").
  final String title;

  /// Dialog body explaining what will happen.
  final String message;

  /// Label of the button that runs the action.
  final String confirmLabel;

  /// Label of the button that closes the dialog without running the action.
  final String cancelLabel;

  /// Creates a confirmation dialog description.
  const SettingConfirmation({
    required this.title,
    required this.message,
    this.confirmLabel = 'OK',
    this.cancelLabel = 'Cancel',
  });
}

/// The mark drawn before a [SettingLegendEntry]'s label.
enum SettingLegendShape {
  /// A circle outline (for example a detection ring on an image).
  ring,

  /// A filled circle (the default).
  dot,

  /// A short solid line (a chart series).
  line,

  /// A short dashed line (a dashed chart series or a marker).
  dashedLine,
}

/// One colour key of a [SettingTileType.legend] tile.
class SettingLegendEntry {
  /// What the colour means.
  final String label;

  /// The colour of the mark.
  final Color color;

  /// The mark's shape.
  final SettingLegendShape shape;

  /// Creates a legend entry, a dot by default.
  const SettingLegendEntry(
    this.label,
    this.color, {
    this.shape = SettingLegendShape.dot,
  });
}

/// One line of a [SettingLineChart].
class SettingChartSeries {
  /// Name of the series (shown in the default tooltip).
  final String label;

  /// The points in data coordinates, in order of x.
  final List<Offset> points;

  /// Line colour; null picks one from the theme by the series index.
  final Color? color;

  /// Dash pattern (painted, gap, painted, ... in logical pixels); null draws a
  /// solid line.
  final List<int>? dashArray;

  /// Line width in logical pixels.
  final double width;

  /// Creates a chart series.
  const SettingChartSeries({
    required this.label,
    required this.points,
    this.color,
    this.dashArray,
    this.width = 2,
  });
}

/// A labelled horizontal line across a [SettingLineChart] at [y].
class SettingChartMarker {
  /// Height of the line in data coordinates.
  final double y;

  /// Text drawn at the right end of the line.
  final String label;

  /// Line and label colour; null uses the theme's tertiary colour.
  final Color? color;

  /// Creates a marker line.
  const SettingChartMarker(this.y, this.label, {this.color});
}

/// The data of a [SettingTileType.lineChart] tile ([SettingTile.chart]).
///
/// The chart zooms and pans within [bounds] (mouse wheel, pinch, drag and
/// toolbar buttons, depending on the framework).
///
/// ```dart
/// SettingLineChart(
///   bounds: Rect.fromLTRB(0, 0, 100, 1),
///   xTitle: 'Time (ms)',
///   yTitle: 'Height (m)',
///   series: [SettingChartSeries(label: 'Fall', points: points)],
///   markers: [SettingChartMarker(0.12, 'Jet bar')],
/// )
/// ```
class SettingLineChart {
  /// The lines.
  final List<SettingChartSeries> series;

  /// Labelled horizontal lines.
  final List<SettingChartMarker> markers;

  /// Full data range: Rect.fromLTRB(minX, minY, maxX, maxY).
  final Rect bounds;

  /// Title under the x axis.
  final String xTitle;

  /// Title beside the y axis.
  final String yTitle;

  /// Height of the plot in logical pixels.
  final double height;

  /// Tick label of a y value (for example to show depth as positive).
  /// [view] is the visible range, to pick the number of decimals as it zooms
  /// (see [tickDecimals]).
  final String Function(double y, Rect view)? yTickLabel;

  /// Tooltip line of one point of series index i. Null shows the series
  /// label and the point.
  final String Function(int series, Offset point)? tooltip;

  /// Creates chart data.
  const SettingLineChart({
    required this.series,
    required this.bounds,
    this.markers = const [],
    this.xTitle = '',
    this.yTitle = '',
    this.height = 220,
    this.yTickLabel,
    this.tooltip,
  });
}

/// One image of a [SettingTileType.imageGallery] ([SettingTile.images]).
class SettingImage {
  /// Shown above the image.
  final String title;

  /// Width / height of the image box (match the image to avoid distortion).
  final double aspectRatio;

  /// Drawn over the image (for example detection boxes), in the box's size.
  final CustomPainter Function(BuildContext context)? painter;

  /// Text shown while the image's bytes are null.
  final String placeholder;

  /// Creates a gallery image description.
  const SettingImage({
    required this.title,
    this.aspectRatio = 4 / 3,
    this.painter,
    this.placeholder = 'No image',
  });
}

/// One row of a settings page: what it shows, where its value lives and what
/// happens when the user changes it.
///
/// [type] picks the renderer (see [SettingTileType] for the value type and
/// the fields each type reads); there is no free-form widget tile.
///
/// ## Where the value lives
///
/// * **Key-stored**: with a non-empty [key], the value is read from
///   [SettingsStorage.instance] ([defaultval] until something is stored) and
///   written there when [onChanged] returns `true`.
/// * **Screen-owned**: without a [key], [getValue] returns [defaultval], so
///   the screen passes its current value as [defaultval] on every build and
///   updates its own state in [onChanged].
/// * **Live**: with [listenable] and [read], only this tile rebuilds when
///   [listenable] notifies, showing [read]'s value (camera frames, status
///   lamps).
///
/// ```dart
/// // Key-stored: kept in SettingsStorage under 'camera1Exposure'.
/// SettingTile<double>(
///   type: .decimalSlider,
///   id: 'camera1Exposure',
///   key: 'camera1Exposure',
///   title: 'Exposure',
///   defaultval: 10,
///   min: 1,
///   max: 50,
///   step: 0.5,
///   unit: 'ms',
/// )
///
/// // Screen-owned: the screen keeps the value and rebuilds.
/// SettingTile<bool>(
///   type: .toggle,
///   id: 'camera1Enabled',
///   title: 'Enabled',
///   defaultval: state.camera1Enabled,
///   onChanged: (v) {
///     setState(() => state.camera1Enabled = v as bool);
///     return false; // nothing to store
///   },
/// )
/// ```
///
/// Tile ids are camelCase and start with their category's id
/// (`camera1Exposure` in category `camera1`), so they are unique on a screen.
class SettingTile<T> {
  /// The renderer; see [SettingTileType] for the value type it expects.
  final SettingTileType type;

  /// Unique id on the screen, camelCase and prefixed with the category's id
  /// (for example `camera1Exposure`). Used to keep each tile's widget state
  /// across rebuilds and by prerequisites ([prerequisiteId]).
  final String id;

  /// Storage key ([SettingsStorage.instance]); empty keeps no value and
  /// [getValue] returns [defaultval] (the screen owns the value).
  final String key;

  /// The value shown until one is stored under [key]; without a [key], the
  /// value itself.
  final T defaultval;

  /// Label of the tile. Defaults to [id] (renderers that show an optional
  /// title skip it then; see [hasOwnTitle]).
  final String title;

  /// A second line under [title] (help text, or the helper text of fields).
  final String? subtitle;

  /// Icon of the tile ([SettingTileType.toggle], [SettingTileType.keyValue],
  /// [SettingTileType.message]); [kEmptyIcon] shows none.
  final IconData icon;

  /// Colour of [icon] ([SettingTileType.keyValue]).
  final Color? color;

  /// False shows the tile greyed out and read-only (for example while the
  /// value's owner is not connected).
  final bool enabled;

  /// False leaves the tile out of the page.
  final bool isVisible;

  /// True leaves the tile out of the page (reserved for an "advanced"
  /// section).
  final bool isAdvanced;

  /// False hides the editing control (switch, slider, drop-down) and shows
  /// only the title and subtitle.
  final bool showIndicator;

  /// Id of the prerequisite tile: another tile on the screen (in any
  /// category or subcategory) whose bool value enables this one.
  final String? prerequisiteId;

  /// True enables this tile while the prerequisite is false instead.
  final bool prerequisiteIsInversed;

  /// What happens to this tile while its prerequisite is not met.
  final SettingPrerequisiteHiddenStatus prerequisiteHiddenStatus;

  /// Called with each new value (after [modifyToValue]). Return `true` to
  /// store it under [key] (ignored without one), `false` to keep the current
  /// value. May be async. The default accepts every value.
  final FutureOr<bool> Function(T value) onChanged;

  /// Shows a reset button beside the tile, which [reset]s it to
  /// [defaultval]. Disabled while the tile is disabled or already at its
  /// default ([isAtDefault]). Only for types with a value
  /// ([SettingTileType.hasValue]) and tiles without [read].
  final bool showReset;

  /// Sliders: called with every value while dragging; [onChanged] runs once
  /// on release.
  final void Function(T value)? onChanging;

  /// Maps the edited value before [onChanged] and storage (for example to
  /// round or convert units).
  final FutureOr<T> Function(T value)? modifyToValue;

  /// [SettingTileType.heading]: makes it a tappable row.
  final void Function(BuildContext context)? onTap;

  /// Rebuild only this tile when it notifies, reading its value from [read]
  /// (live feeds such as camera images or status lamps).
  final Listenable? listenable;

  /// The tile's current value; replaces [key] and [defaultval] when set.
  final T Function()? read;

  /// With [listenable]: the icon at each rebuild (a status lamp that changes
  /// shape, not only its text).
  final IconData Function()? readIcon;

  /// With [listenable]: the colour of the icon at each rebuild.
  final Color? Function()? readColor;

  // Choices ---------------------------------------------------------------

  /// Choice tiles: value (stored) to label (shown), in display order.
  final Map<String, String> choices;

  /// [SettingTileType.radioList]: a second line under a choice, by value.
  final Map<String, String> choiceSubtitles;

  /// Choice tiles: builds the widget shown for a choice instead of its
  /// label text: the drop-down items (and the selected item), radio list
  /// rows, segment labels and chip labels. Gets the choice's value and its
  /// label from [choices]. Null shows the label as text.
  ///
  /// ```dart
  /// choiceBuilder: (context, value, label) =>
  ///     value == 'any' ? Text(label) : SubjectText(offering: offerings[value]!),
  /// ```
  final SettingChoiceBuilder? choiceBuilder;

  /// [SettingTileType.multiChoice]: the user cannot deselect below this many.
  final int minSelected;

  // Numbers ---------------------------------------------------------------

  /// Lowest value of sliders and number fields (sliders: default 0).
  final double? min;

  /// Highest value of sliders and number fields (sliders: default 100).
  final double? max;

  /// [SettingTileType.decimalSlider]: values snap to min + n * step;
  /// continuous when null.
  final double? step;

  /// Unit shown after the value (sliders) or as the field suffix.
  final String? unit;

  /// [SettingTileType.decimalSlider]: decimals shown in the value label.
  final int fractionDigits;

  // Text and number fields ------------------------------------------------

  /// Placeholder text of an empty field.
  final String? hint;

  /// An error shown under the field (for example from the server), when the
  /// field has no error of its own.
  final String? errorText;

  /// Text fields: returns an error message for invalid text (not committed),
  /// or null. Number fields: runs after the range check.
  final String? Function(String text)? validator;

  /// [SettingTileType.text]: label of an apply button; the value is then
  /// only committed by that button or Enter.
  final String? applyLabel;

  /// [SettingTileType.numberField]: commit only on Enter or when the field
  /// loses focus, not on every keystroke.
  final bool commitOnSubmit;

  /// Text and number fields keep the user's typing while it differs from the
  /// value. Change [revision] (for example on "Revert" or "Reset") to make
  /// the field show its value again, even an invalid text for the same value.
  final int revision;

  // Messages, buttons -----------------------------------------------------

  /// Colour (and default icon) of messages and descriptions.
  final SettingSeverity severity;

  /// Buttons of [SettingTileType.buttons] and [SettingTileType.message].
  final List<SettingAction> actions;

  // Tables, legends -------------------------------------------------------

  /// [SettingTileType.table]: the cells, row by row.
  final List<List<String>> rows;

  /// [SettingTileType.table]: the first row of [rows] is a bold header.
  final bool hasHeaderRow;

  /// [SettingTileType.table]: relative column widths (default all 1).
  final List<int>? columnFlex;

  /// [SettingTileType.legend]: the colour keys.
  final List<SettingLegendEntry> legend;

  // Visuals ---------------------------------------------------------------

  /// [SettingTileType.image] and [SettingTileType.canvas]: width / height.
  final double aspectRatio;

  /// Drawn over the image ([SettingTileType.image]) or as the drawing
  /// ([SettingTileType.canvas]); called on every build of the tile.
  final CustomPainter Function(BuildContext context)? painter;

  /// [SettingTileType.image]: text shown while there is no image.
  final String placeholder;

  /// [SettingTileType.lineChart]: the chart data.
  final SettingLineChart? chart;

  /// [SettingTileType.imageGallery]: one description per image.
  final List<SettingImage> images;

  /// [SettingTileType.imageGallery]: below this width the images stack.
  final double minGalleryWidth;

  // subcategories --------------------------------------------------------

  /// [SettingTileType.subcategory]: the category whose page the row opens.
  final SettingCategory? category;

  static FutureOr<bool> _accept(_) => true;

  /// Creates a tile of any [type]; see [SettingTileType] for the fields each
  /// type reads. [title] defaults to [id].
  const SettingTile({
    required this.type,
    required this.id,
    this.key = '',
    required this.defaultval,
    String? title,
    this.subtitle,
    this.icon = kEmptyIcon,
    this.color,
    this.enabled = true,
    this.isVisible = true,
    this.isAdvanced = false,
    this.showIndicator = true,
    this.prerequisiteId,
    this.prerequisiteIsInversed = false,
    this.prerequisiteHiddenStatus = SettingPrerequisiteHiddenStatus.disabled,
    this.onChanged = _accept,
    this.showReset = false,
    this.onChanging,
    this.modifyToValue,
    this.onTap,
    this.listenable,
    this.read,
    this.readIcon,
    this.readColor,
    this.choices = const {},
    this.choiceSubtitles = const {},
    this.choiceBuilder,
    this.minSelected = 0,
    this.min,
    this.max,
    this.step,
    this.unit,
    this.fractionDigits = 1,
    this.hint,
    this.errorText,
    this.validator,
    this.applyLabel,
    this.commitOnSubmit = false,
    this.revision = 0,
    this.severity = SettingSeverity.info,
    this.actions = const [],
    this.rows = const [],
    this.hasHeaderRow = true,
    this.columnFlex,
    this.legend = const [],
    this.aspectRatio = 4 / 3,
    this.painter,
    this.placeholder = 'No image',
    this.chart,
    this.images = const [],
    this.minGalleryWidth = 700,
    this.category,
  }) : title = title ?? id;

  // Convenience constructors for tiles that only show something --------------

  /// A section label ([SettingTileType.heading]); [title] defaults to [id].
  const SettingTile.heading(String id, {String? title})
    : this._display(SettingTileType.heading, id, title ?? id, null);

  /// A paragraph ([SettingTileType.description]): optional bold [title] and
  /// muted [subtitle], coloured by [severity].
  const SettingTile.description(
    String id, {
    String? title,
    String? subtitle,
    SettingSeverity severity = SettingSeverity.info,
    bool isVisible = true,
  }) : this._display(
         SettingTileType.description,
         id,
         title ?? '',
         subtitle,
         severity: severity,
         isVisible: isVisible,
       );

  /// A coloured banner ([SettingTileType.message]) with [text], an optional
  /// [subtitle] and [actions].
  const SettingTile.message(
    String id,
    String text, {
    String? subtitle,
    SettingSeverity severity = SettingSeverity.info,
    List<SettingAction> actions = const [],
    bool isVisible = true,
  }) : this._display(
         SettingTileType.message,
         id,
         text,
         subtitle,
         severity: severity,
         actions: actions,
         isVisible: isVisible,
       );

  /// A row of buttons ([SettingTileType.buttons]); [enabled] false disables
  /// all of them.
  const SettingTile.buttons(
    String id,
    List<SettingAction> actions, {
    bool isVisible = true,
    bool enabled = true,
  }) : this._display(
         SettingTileType.buttons,
         id,
         id,
         null,
         actions: actions,
         isVisible: isVisible,
         enabled: enabled,
       );

  /// A row that opens [category]'s page ([SettingTileType.subcategory]),
  /// with the category's id, title and icon. Like any tile it can be hidden
  /// ([isVisible]), disabled ([enabled]) or depend on a prerequisite.
  SettingTile.subcategory(
    SettingCategory category, {
    String? subtitle,
    bool isVisible = true,
    bool enabled = true,
    String? prerequisiteId,
    bool prerequisiteIsInversed = false,
    SettingPrerequisiteHiddenStatus prerequisiteHiddenStatus =
        SettingPrerequisiteHiddenStatus.disabled,
  }) : this._display(
         SettingTileType.subcategory,
         category.id,
         category.title,
         subtitle,
         icon: category.icon,
         isVisible: isVisible,
         enabled: enabled,
         prerequisiteId: prerequisiteId,
         prerequisiteIsInversed: prerequisiteIsInversed,
         prerequisiteHiddenStatus: prerequisiteHiddenStatus,
         category: category,
       );

  const SettingTile._display(
    this.type,
    this.id,
    this.title,
    this.subtitle, {
    this.severity = SettingSeverity.info,
    this.actions = const [],
    this.isVisible = true,
    this.enabled = true,
    this.icon = kEmptyIcon,
    this.prerequisiteId,
    this.prerequisiteIsInversed = false,
    this.prerequisiteHiddenStatus = SettingPrerequisiteHiddenStatus.disabled,
    this.category,
  }) : key = '',
       defaultval = null as T,
       color = null,
       isAdvanced = false,
       showIndicator = true,
       onChanged = _accept,
       showReset = false,
       onChanging = null,
       modifyToValue = null,
       onTap = null,
       listenable = null,
       read = null,
       readIcon = null,
       readColor = null,
       choices = const {},
       choiceSubtitles = const {},
       choiceBuilder = null,
       minSelected = 0,
       min = null,
       max = null,
       step = null,
       unit = null,
       fractionDigits = 1,
       hint = null,
       errorText = null,
       validator = null,
       applyLabel = null,
       commitOnSubmit = false,
       revision = 0,
       rows = const [],
       hasHeaderRow = true,
       columnFlex = null,
       legend = const [],
       aspectRatio = 4 / 3,
       painter = null,
       placeholder = 'No image',
       chart = null,
       images = const [],
       minGalleryWidth = 700;

  /// Whether [title] was given (it is not empty and not just the [id]).
  /// Renderers whose title is optional show it only then.
  bool get hasOwnTitle => title.isNotEmpty && title != id;

  /// The tile's current value: [read] when set, else the value stored under
  /// [key], else [defaultval].
  ///
  /// A stored int is read back as a double for a double tile (and the
  /// reverse), so changing a slider's type keeps its value.
  T getValue() {
    if (read != null) return read!();
    if (key.isEmpty) return defaultval;
    final stored = SettingsStorage.instance.get(key);
    if (stored == null) {
      return defaultval; // nothing stored (also for nullable T)
    }
    if (stored is T) return stored as T;
    // Time ranges are stored as text (`08:00-17:00`).
    if (stored is String && defaultval is SettingTimeRange) {
      return (SettingTimeRange.tryParse(stored) ?? defaultval) as T;
    }
    // Stored ints read back for double tiles (and the reverse) after a type change.
    if (stored is num && null is! T) {
      if (defaultval is double) return stored.toDouble() as T;
      if (defaultval is int) return stored.round() as T;
    }
    return defaultval;
  }

  /// Whether [reset] can change this tile: its type has a value and it is
  /// not a live tile ([read]).
  bool get canReset => type.hasValue && read == null;

  /// Whether [getValue] equals [defaultval] (lists element by element).
  bool get isAtDefault {
    final value = getValue();
    final initial = defaultval;
    if (value is List && initial is List) return listEquals(value, initial);
    return value == initial;
  }

  /// Puts the tile back to [defaultval]: [onChanged] hears [defaultval]
  /// (so screen-owned values and backend settings follow), then the stored
  /// value under [key] is removed when it returns true. Does nothing when
  /// [canReset] is false.
  ///
  /// The tile's reset button ([showReset]) and its category's reset button
  /// ([SettingCategory.showReset]) call this.
  Future<void> reset() async {
    if (!canReset) return;
    if (await onChanged(defaultval)) await setValue(null);
  }

  /// Stores [value] under [key] (null removes it). Does nothing and returns
  /// true without a key.
  Future<bool> setValue(T? value) async {
    if (key.isEmpty) return true;
    return SettingsStorage.instance.set(key, value);
  }

  /// Runs the commit chain for [value]: [modifyToValue], then [onChanged],
  /// then [setValue] when that returns true. Returns whether it was stored.
  ///
  /// [SettingTileView] calls this. It takes [Object?] and runs inside the
  /// tile, where `T` is the tile's own value type: reading [onChanged] or
  /// [modifyToValue] through a `SettingTile<dynamic>` (any tile from a
  /// `List<SettingTile>`) fails Dart's covariance check.
  Future<bool> commit(Object? value) async {
    var next = value as T;
    if (modifyToValue != null) next = await modifyToValue!(next);
    if (!await onChanged(next)) return false;
    await setValue(next);
    return true;
  }

  /// [onChanging] taking [Object?] (see [commit] for why), or null without
  /// one.
  void Function(Object?)? get reportChanging {
    final report = onChanging;
    return report == null ? null : (value) => report(value as T);
  }

  /// Whether this tile's prerequisite (another tile's bool) is met. True
  /// without a prerequisite. Needs a [SettingsList] above [context] when
  /// there is one (every [SettingsActivity] provides it).
  bool isEnabled(BuildContext context) {
    final id = prerequisiteId;
    if (id == null) return true;
    return inverseIf(
      SettingsList.of(context).getSettings(id) == true,
      condition: prerequisiteIsInversed,
    );
  }

  @override
  String toString() => 'SettingTile<$T>(${type.name} $id)';
}

void _noop() {}

/// Returns `!value` when [condition] is true, else [value].
bool inverseIf(bool value, {required bool condition}) =>
    condition ? !value : value;

/// What happens to a tile whose prerequisite
/// ([SettingTile.prerequisiteId]) is not met.
enum SettingPrerequisiteHiddenStatus {
  /// Shown greyed out and read-only (the default).
  disabled,

  /// Left out of the page.
  gone,

  /// Shown and editable as usual (the prerequisite is informational).
  nothing,
}

/// A start and an end time of day: the value of a
/// [SettingTileType.timeRange] tile.
///
/// Times are minutes since midnight (0 to 1439). [toString] and [tryParse]
/// use `HH:MM-HH:MM`, which is how storage keeps it.
///
/// ```dart
/// const office = SettingTimeRange(8 * 60, 17 * 60); // 08:00-17:00
/// office.contains(12 * 60); // true
/// ```
@immutable
class SettingTimeRange {
  /// The range from [start] to [end], in minutes since midnight.
  const SettingTimeRange(this.start, this.end)
    : assert(start >= 0 && start < minutesPerDay),
      assert(end >= 0 && end < minutesPerDay);

  /// Minutes in a day.
  static const minutesPerDay = 24 * 60;

  /// 00:00 to 23:59.
  static const allDay = SettingTimeRange(0, minutesPerDay - 1);

  /// Start time, in minutes since midnight.
  final int start;

  /// End time, in minutes since midnight. Before [start] when the range
  /// passes midnight.
  final int end;

  /// Whether [minutes] (since midnight) is within the range, ends included.
  bool contains(int minutes) => start <= end
      ? minutes >= start && minutes <= end
      : minutes >= start || minutes <= end;

  /// This range with a new [start] and/or [end].
  SettingTimeRange copyWith({int? start, int? end}) =>
      SettingTimeRange(start ?? this.start, end ?? this.end);

  /// A time of day typed as `HH:MM`, `H:MM`, `HHMM`, `HMM`, `HH` or `H`
  /// (also with `.` or `h` instead of `:`), in minutes since midnight; null
  /// when it is not a valid 24-hour time.
  static int? parseTime(String text) {
    final match = RegExp(r'^(\d{1,2})(?:[:.h]?(\d{2}))?$')
        .firstMatch(text.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2) ?? '0');
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// [minutes] since midnight as `HH:MM`.
  static String formatTime(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  /// The range of `HH:MM-HH:MM` text (each time as [parseTime] accepts), or
  /// null.
  static SettingTimeRange? tryParse(String text) {
    final parts = text.split('-');
    if (parts.length != 2) return null;
    final start = parseTime(parts[0]), end = parseTime(parts[1]);
    return start == null || end == null ? null : SettingTimeRange(start, end);
  }

  @override
  bool operator ==(Object other) =>
      other is SettingTimeRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '${formatTime(start)}-${formatTime(end)}';
}

/// Encoded image bytes (PNG/JPEG) for [SettingTileType.image] and
/// [SettingTileType.imageGallery].
typedef SettingImageBytes = Uint8List;
