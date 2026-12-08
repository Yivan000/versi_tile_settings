# versi_tile_settings

Declarative settings screens for Flutter. You describe a screen as data
(categories of typed `SettingTile`s); a pluggable UI framework draws it and
a pluggable storage keeps the values.

```
versi_tile_settings/         core: model, storage, SettingsActivity, framework interface
  lib/
    versi_tile_settings.dart the single library to import
    src/setting_tile.dart    SettingCategory, SettingTile, SettingTileType (with its widget builder),
                             SettingTileWidget (mixin of tile widgets), SettingAction, ...
    src/settings_storage.dart SettingsStorage, MemorySettingsStorage, SharedPreferencesSettingsStorage
    src/settings_list.dart   SettingsList (lookups by id, subcategory pages)
    src/utils.dart           onPlatform, isDesktopPlatform, tickDecimals, formatSettingNumber
    src/ui/                  UI plumbing shared by every framework
      settings_ui.dart       SettingsUi (framework: layout, page, setTileBuilders)
      settings_activity.dart SettingsActivity, SettingsCategoryPage
      setting_tile_view.dart SettingTileView (value reading, commit chain)
      tile_logic.dart        SettingSliderLogic, SettingNumberFieldLogic, choice helpers, runSettingAction
```

The core depends only on `flutter` (widgets layer, no Material/Cupertino) and
`shared_preferences`. Everything that looks like a design system lives in a
framework package such as `versi_tile_settings_material`.

## Setup in `main()`

Two global settings, once, before the first screen is built:

```dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:versi_tile_settings_material/versi_tile_settings_material.dart'; // re-exports versi_tile_settings

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Where tiles with a `key` keep their values.
  SettingsStorage.instance = SharedPreferencesSettingsStorage(await SharedPreferences.getInstance());
  SettingsUi.framework = MaterialSettingsUi(); // UI framework of the settings screens
  runApp(const MyApp());
}
```

* Without `SettingsStorage.instance`, values live in a `MemorySettingsStorage`
  (lost on exit; handy in tests).
* Without `SettingsUi.framework`, the first `SettingsActivity` throws a
  `FlutterError` that explains how to set one.
* Selecting a framework sets every `SettingTileType`'s widget builder. To
  change how one type looks, set its builder afterwards:
  `SettingTileType.toggle.builder = MyToggle.new;` (see below).

## A screen

`SettingsActivity` takes its `settings` as a `List<SettingCategory>`, usually built inline in a
`build` method. Categories become the list on the left; each category's
`tiles` are its page.

```dart
class CameraSettingsScreen extends StatelessWidget {
  const CameraSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SettingsActivity(
        settings: const [
          SettingCategory(
            id: 'camera1',
            title: 'Camera 1',
            icon: Icons.camera_alt,
            description: 'Exposure and focus of the left camera.',
            tiles: [
              SettingTile.heading('camera1Image', title: 'Image'),
              SettingTile<double>(
                type: .decimalSlider,
                id: 'camera1Exposure',
                key: 'camera1Exposure',
                title: 'Exposure',
                defaultval: 10,
                min: 1,
                max: 50,
                step: 0.5,
                unit: 'ms',
              ),
              SettingTile<bool>(
                type: .toggle,
                id: 'camera1AutoFocus',
                key: 'camera1AutoFocus',
                title: 'Auto focus',
                defaultval: true,
              ),
            ],
          ),
          SettingCategory(
            id: 'about',
            title: 'About',
            icon: Icons.info_outline,
            tiles: [SettingTile.description('aboutVersion', title: 'Version', subtitle: '1.0.0')],
          ),
        ],
      ),
    );
  }
}
```

Pages are keyed by category id, so rebuilding the categories on every build
keeps open pages and their state.

### Subcategories

A `SettingTile.subcategory` is a row on a page that opens another
`SettingCategory`'s page (with a way back to the parent). It sits among the
other tiles in page order, and subcategories nest to any depth:

```dart
SettingCategory(id: 'camera1', title: 'Camera 1', tiles: [
  const SettingTile.heading('camera1Image', title: 'Image'),
  ...,
  SettingTile.subcategory(
    const SettingCategory(
      id: 'camera1Advanced',
      title: 'Advanced',
      icon: Icons.tune,
      description: 'Sensor timing and HDR.',
      tiles: [...],
    ),
    subtitle: 'Sensor timing, HDR',
  ),
]),
```

The row takes the category's id, title and icon. Like any tile it can be
hidden (`isVisible`), disabled (`enabled`) or depend on a prerequisite. A
category's "Reset to defaults" button also resets its subcategories' tiles.

### Id convention

Ids are camelCase and *start with their category's id*: category `camera1`,
tiles `camera1Exposure`, `camera1AutoFocus`, subcategory `camera1Advanced`.
Ids must be unique on a screen, across all categories and subcategories;
they keep each tile's widget state across rebuilds and are how prerequisites
and `SettingsList.of(context).getSettings(id)` find tiles. When a tile is key-stored, using the id as the key is a good
default.

## Value ownership

Every tile with a value is one of:

| Kind | How | Reads | On change |
|---|---|---|---|
| **Key-stored** | non-empty `key` | `SettingsStorage.instance[key]`, else `defaultval` | stored when `onChanged` returns `true` (the default) |
| **Screen-owned** | no `key` | `defaultval` (pass the current value on every build) | your `onChanged` updates your state |
| **Live** | `listenable` + `read` | `read()`, rebuilt when `listenable` notifies | as above |

The commit chain for every edit is:
`modifyToValue` (optional mapping) → `onChanged(value)` → if it returned
`true` and the tile has a `key`, `SettingsStorage.instance.set(key, value)`.

```dart
// Key-stored, with validation in onChanged: return false to refuse.
SettingTile<double>(
  type: .decimalSlider,
  id: 'camera1Gain',
  key: 'camera1Gain',
  defaultval: 1,
  min: 0,
  max: 8,
  onChanged: (v) async => await backend.setGain(v as double), // true = store it
)

// Screen-owned: the screen keeps the value and rebuilds with the new one.
SettingTile<String>(
  type: .dropdown,
  id: 'camera1Mode',
  title: 'Mode',
  defaultval: state.mode,
  choices: const {'auto': 'Automatic', 'manual': 'Manual'},
  onChanged: (v) {
    state.setMode(v as String); // notifies, the screen rebuilds
    return false;               // nothing to store
  },
)
```

Storage notifies listeners on every write, so open pages show values written
elsewhere (for example a "Reset" button that writes several keys).

## Live tiles

For values that change often (camera frames, status lamps), give the tile a
`listenable` and a `read` function. Only that tile rebuilds when the
listenable notifies; the rest of the page does not.

```dart
SettingTile<SettingImageBytes?>(
  type: .image,
  id: 'camera1Preview',
  defaultval: null,
  listenable: camera.frames,          // a ChangeNotifier / ValueNotifier
  read: () => camera.frames.value,    // the latest JPEG bytes
  aspectRatio: 4 / 3,
  placeholder: 'No frame yet',
),
SettingTile<String>(
  type: .keyValue,
  id: 'camera1Status',
  title: 'Status',
  defaultval: '',
  listenable: connection,
  read: () => connection.label,
  readIcon: () => connection.isUp ? Icons.circle : Icons.circle_outlined,
  readColor: () => connection.isUp ? Colors.green : Colors.red,
),
```

## Disabled tiles

`enabled: false` shows a tile greyed out and read-only (frameworks get no
commit callback), for example while the device that owns the value is not
connected:

```dart
SettingTile<bool>(type: .toggle, id: 'camera1Lights', title: 'Lights',
    defaultval: state.lights, enabled: state.connected, onChanged: ...)
```

`SettingTile.buttons(id, actions, enabled: false)` disables all its buttons.

## Prerequisites

A tile can depend on another tile's bool value, on any page of the screen:

```dart
const SettingTile<double>(
  type: .decimalSlider,
  id: 'camera1FocusDistance',
  key: 'camera1FocusDistance',
  defaultval: 30,
  prerequisiteId: 'camera1AutoFocus',
  prerequisiteIsInversed: true,                      // enabled while auto focus is OFF
  prerequisiteHiddenStatus: .disabled,               // or .gone to hide it, .nothing to ignore
)
```

## Field resets: `revision`

Text and number fields keep the user's typing while it differs from the
value (so a rebuild does not overwrite half-typed text). After a "Revert" or
"Reset", bump `revision` to make the field show its value again, even when
the value did not change:

```dart
SettingTile<double?>(
  type: .numberField,
  id: 'zone1Start',
  title: 'Start',
  unit: 'mm',
  min: 0,
  max: 300,
  defaultval: draft.start,
  revision: draft.revision, // draft.revert() increments it
  onChanged: (v) { draft.start = v as double?; return false; },
)
```

## Actions and floating actions

```dart
SettingTile.buttons('camera1Actions', [
  SettingAction(label: 'Calibrate', icon: Icons.tune, style: .filled, onPressed: calibrate),
  SettingAction(
    label: 'Reset',
    style: .destructive,
    onPressed: reset,
    confirm: const SettingConfirmation(title: 'Reset camera 1?', message: 'All values return to defaults.'),
  ),
]),
SettingTile.message('camera1Unsaved', 'Unsaved changes', severity: .warning,
    actions: [SettingAction(label: 'Revert', style: .text, onPressed: revert)]),
```

A category's `floatingAction` stays visible while its page scrolls (for
example "Apply"); a null `onPressed` shows it disabled:

```dart
SettingCategory(
  id: 'zones',
  title: 'Zones',
  floatingAction: SettingAction(label: 'Apply', icon: Icons.check,
      onPressed: draft.isDirty ? draft.apply : null, busy: draft.isSending),
)
```

## Reset buttons

A tile with `showReset: true` gets a reset button beside it; a category with
`showReset: true` gets a "Reset to defaults" button at the end of its page
(with a confirmation), and `onReset` for anything else the screen keeps:

```dart
SettingCategory(id: 'time', title: 'Time', showReset: true, onReset: model.resetTimeFilters, tiles: [
  const SettingTile<int?>(type: .integerField, id: 'timeMaxDays', key: 'timeMaxDays',
      title: 'Most days a week', defaultval: 5, showReset: true),
]),
```

Both call `SettingTile.reset()`: `onChanged` hears `defaultval` (so
screen-owned values and backend settings follow) and the stored value is
removed. Tiles without a value (headings, buttons, ...), live tiles (`read`)
and disabled tiles are not reset; a tile's button is greyed out while
`isAtDefault`. `resetSettingTiles(tiles)` does the same from code.

## Custom choice widgets

`choiceBuilder` draws each choice of a choice tile as any widget: the
drop-down items (and the selected item), radio list rows, segment labels and
chip labels. It gets the choice's value and its label from `choices`, which
still lists the values in order:

```dart
SettingTile<String>(type: .dropdown, id: 'subjectPick', key: 'subjectPick', title: 'Subject',
    defaultval: 'any',
    choices: {'any': 'Any', for (final code in offerings.keys) code: code},
    choiceBuilder: (context, value, label) =>
        value == 'any' ? Text(label) : SubjectText(offering: offerings[value]!));
```

## Tile types

`SettingTileType` documents the value type and fields of each type. Small
examples (the `.name` shorthand needs Dart 3.10+; use
`SettingTileType.name` otherwise):

```dart
// Layout ------------------------------------------------------------------
const SettingTile.heading('page1Section', title: 'Section');
const SettingTile.description('page1Help', title: 'Note', subtitle: 'Longer help text.');
const SettingTile.message('page1Error', 'Not connected', severity: .error);
const SettingTile<String>(type: .keyValue, id: 'page1Fps', title: 'Frame rate', defaultval: '30 fps');
const SettingTile<void>(type: .table, id: 'page1Table', defaultval: null,
    rows: [['Zone', 'Start', 'End'], ['1', '0', '40']], columnFlex: [2, 1, 1]);
const SettingTile<String>(type: .code, id: 'page1Json', defaultval: '{"a": 1}');
const SettingTile<void>(type: .legend, id: 'page1Legend', defaultval: null,
    legend: [SettingLegendEntry('Good', Colors.green), SettingLegendEntry('Fit', Colors.blue, shape: .line)]);
const SettingTile<List<String>>(type: .formula, id: 'page1Formula', defaultval: [r'F = \tfrac12 \rho v^2 C_d A']);

// Values ------------------------------------------------------------------
const SettingTile<bool>(type: .toggle, id: 'page1On', key: 'page1On', defaultval: false);
const SettingTile<String>(type: .text, id: 'page1Url', key: 'page1Url', defaultval: '', hint: 'ws://host:8000',
    applyLabel: 'Apply');
const SettingTile<double?>(type: .numberField, id: 'page1Height', defaultval: 5, min: 0, max: 10, unit: 'mm');
const SettingTile<int?>(type: .integerField, id: 'page1Units', key: 'page1Units', defaultval: 3, min: 1, max: 30);
const SettingTile<String>(type: .dropdown, id: 'page1Model', key: 'page1Model', defaultval: 'a',
    choices: {'a': 'Model A', 'b': 'Model B'});
const SettingTile<String>(type: .segmentedChoice, id: 'page1Side', key: 'page1Side', defaultval: 'left',
    choices: {'left': 'Left', 'right': 'Right'});
const SettingTile<String>(type: .choiceChips, id: 'page1Size', key: 'page1Size', defaultval: 's',
    choices: {'s': 'Small', 'm': 'Medium', 'l': 'Large'});
const SettingTile<List<String>>(type: .multiChoice, id: 'page1Days', key: 'page1Days', defaultval: ['mon'],
    minSelected: 1, choices: {'mon': 'Mon', 'tue': 'Tue'});
const SettingTile<List<String>>(type: .textChips, id: 'page1Rooms', key: 'page1Rooms', defaultval: [],
    hint: 'Room code');
const SettingTile<String?>(type: .radioList, id: 'page1Plan', key: 'page1Plan', defaultval: null,
    choices: {'a': 'Plan A'}, choiceSubtitles: {'a': 'The cheap one'});
const SettingTile<int>(type: .integerSlider, id: 'page1Count', key: 'page1Count', defaultval: 3, min: 1, max: 10);
const SettingTile<double>(type: .decimalSlider, id: 'page1Delay', key: 'page1Delay', defaultval: 10,
    min: 0, max: 50, step: 0.5, fractionDigits: 1, unit: 'ms');
const SettingTile<double>(type: .percentageSlider, id: 'page1Mix', key: 'page1Mix', defaultval: 0.5);
const SettingTile<SettingTimeRange>(type: .timeRange, id: 'page1Hours', key: 'page1Hours',
    defaultval: SettingTimeRange(7 * 60 + 30, 21 * 60)); // 07:30-21:00, stored as text

// Visuals -----------------------------------------------------------------
SettingTile<SettingImageBytes?>(type: .image, id: 'page1Photo', defaultval: bytes, painter: (context) => Boxes(...));
SettingTile<List<SettingImageBytes?>>(type: .imageGallery, id: 'page1Cams', defaultval: [a, b],
    images: const [SettingImage(title: 'Camera 1'), SettingImage(title: 'Camera 2', aspectRatio: 16 / 9)]);
SettingTile<void>(type: .canvas, id: 'page1Plot', defaultval: null, aspectRatio: 2, painter: (context) => MyPainter());
SettingTile<void>(type: .lineChart, id: 'page1Chart', defaultval: null,
    chart: SettingLineChart(bounds: const Rect.fromLTRB(0, 0, 100, 1), xTitle: 'ms', yTitle: 'm',
        series: [SettingChartSeries(label: 'Fall', points: points)]));
```

Sliders call `onChanging` with every value while dragging and `onChanged`
once on release; the value beside a slider can be clicked to type an exact
number (Enter applies, Escape cancels).

## Writing another UI framework (for example Fluent UI)

Each `SettingTileType` draws its tiles with `build`, which calls the
`builder` the selected framework set for that type: the constructor of a
widget that mixes in `SettingTileWidget`. A framework is a class that
extends `SettingsUi`: it draws the layout and pages and, in
`setTileBuilders`, sets one builder per type. The core does the bookkeeping
(visible tiles, values, prerequisites, the commit chain); the framework only
draws.

1. Create a package (for example `versi_tile_settings_fluent`), with a dependency
   on `versi_tile_settings` and on `fluent_ui`.
2. Write one widget per tile type that mixes in `SettingTileWidget<V>`
   (`V` is the type's value type: `bool` for toggles, the slider position
   `double` for sliders, `void` for headings). It takes the five fields in
   its constructor, so the constructor tear-off is the type's builder:

   ```dart
   class FluentToggleTile extends StatelessWidget with SettingTileWidget<bool> {
     const FluentToggleTile({super.key, required this.tile, required this.value, required this.enabled,
         this.onChanged, this.onChanging});

     @override
     final SettingTile tile;
     @override
     final bool value;
     @override
     final bool enabled;
     @override
     final ValueChanged<bool>? onChanged; // null while disabled
     @override
     final ValueChanged<bool>? onChanging;

     @override
     Widget build(BuildContext context) =>
         ToggleSwitch(checked: value, onChanged: onChanged, content: Text(tile.title));
   }
   ```

   A slider widget (`SettingTileWidget<double>`) uses
   `SettingSliderLogic(tile)` for its range, divisions and label, and passes
   the raw position to `onChanging` / `onChanged` (the core rounds or snaps
   it).

3. Extend `SettingsUi`: the layout, the page, and one builder per type:

   ```dart
   class FluentSettingsUi extends SettingsUi {
     @override
     Widget buildLayout(BuildContext context,
             {required List<SettingCategory> categories, required ValueListenable<int> selectedIndex,
              required void Function(int index) select, required Widget Function(int index) page,
              required double categoryListWidth}) =>
         NavigationView(/* panes from categories, selectedIndex, select, page */);

     @override
     Widget buildPage(BuildContext context,
             {required SettingCategory category, SettingCategory? parent,
              required List<SettingTileView> tiles, required double maxWidth,
              Future<void> Function()? reset}) =>
         ScaffoldPage.scrollable(children: tiles /* + category.description, floatingAction, back to parent */);

     @override
     void setTileBuilders() {
       SettingTileType.toggle.builder = FluentToggleTile.new;
       SettingTileType.integerSlider.builder = FluentSliderTile.new;
       SettingTileType.decimalSlider.builder = FluentSliderTile.new;
       SettingTileType.percentageSlider.builder = FluentSliderTile.new;
       // ... one line per SettingTileType (heading, numberField, ...)
       // The subcategory row pushes SettingsList.of(context).page(tile.category!)
       // over the current page, then calls tile.category!.onTap().
     }
   }
   ```

4. Reuse the shared helpers so every framework behaves the same:
   `SettingSliderLogic` (range, divisions, labels, parsing typed values),
   `SettingNumberFieldLogic` (error messages, helper text),
   `settingChoicesWithValue`, `settingMultiChoiceToggled`,
   `settingMultiChoiceCanToggle`, `runSettingAction` (pass your dialog),
   `onPlatform` / `isDesktopPlatform`.
5. Export one library that re-exports `package:versi_tile_settings/versi_tile_settings.dart`.
6. Select it in `main()`: `SettingsUi.framework = FluentSettingsUi();`.

`test/versi_tile_settings_test.dart` contains a minimal text-only framework that
shows the whole interface in one place. A type without a builder throws a
`FlutterError` naming the type.
