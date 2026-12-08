import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:versi_tile_settings/versi_tile_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:versi_tile_settings/src/utils.dart';


/// A framework that draws nothing but text and records what each builder
/// received, to test the dispatch without any design system.
class _RecordingUi extends SettingsUi {
  /// The last widget built for each tile id.
  final details = <String, SettingTileWidget<dynamic>>{};
  final built = <SettingTileType, int>{};
  ({List<SettingCategory> categories, ValueListenable<int> selectedIndex, void Function(int) select})? layout;
  final pages = <({
    SettingCategory category,
    SettingCategory? parent,
    List<SettingTileView> tiles,
    double maxWidth,
    Future<void> Function()? reset,
  })>[];

  /// A page shown instead of the selected category's (a subcategory's page,
  /// as a framework shows it when its row is tapped).
  final opened = ValueNotifier<Widget?>(null);

  void _record(SettingTileWidget<dynamic> tile) {
    details[tile.tile.id] = tile;
    built.update(tile.tile.type, (n) => n + 1, ifAbsent: () => 1);
  }

  @override
  Widget buildLayout(
    BuildContext context, {
    required List<SettingCategory> categories,
    required ValueListenable<int> selectedIndex,
    required void Function(int index) select,
    required Widget Function(int index) page,
    required double categoryListWidth,
  }) {
    layout = (categories: categories, selectedIndex: selectedIndex, select: select);
    return ValueListenableBuilder<int>(
      valueListenable: selectedIndex,
      builder: (context, index, _) => ValueListenableBuilder<Widget?>(
        valueListenable: opened,
        builder: (context, open, _) => open ?? page(index),
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context, {
    required SettingCategory category,
    SettingCategory? parent,
    required List<SettingTileView> tiles,
    required double maxWidth,
    Future<void> Function()? reset,
  }) {
    pages.add((category: category, parent: parent, tiles: tiles, maxWidth: maxWidth, reset: reset));
    return Column(children: tiles);
  }

  @override
  void setTileBuilders() {
    // One line per type, so each tear-off gets the type's value type.
    SettingTileType.heading.builder = _RecordedTile.new;
    SettingTileType.description.builder = _RecordedTile.new;
    SettingTileType.message.builder = _RecordedTile.new;
    SettingTileType.keyValue.builder = _RecordedTile.new;
    SettingTileType.table.builder = _RecordedTile.new;
    SettingTileType.code.builder = _RecordedTile.new;
    SettingTileType.legend.builder = _RecordedTile.new;
    SettingTileType.formula.builder = _RecordedTile.new;
    SettingTileType.subcategory.builder = _RecordedTile.new;
    SettingTileType.toggle.builder = _RecordedTile.new;
    SettingTileType.text.builder = _RecordedTile.new;
    SettingTileType.numberField.builder = _RecordedTile.new;
    SettingTileType.integerField.builder = _RecordedTile.new;
    SettingTileType.dropdown.builder = _RecordedTile.new;
    SettingTileType.segmentedChoice.builder = _RecordedTile.new;
    SettingTileType.choiceChips.builder = _RecordedTile.new;
    SettingTileType.multiChoice.builder = _RecordedTile.new;
    SettingTileType.textChips.builder = _RecordedTile.new;
    SettingTileType.radioList.builder = _RecordedTile.new;
    SettingTileType.integerSlider.builder = _RecordedTile.new;
    SettingTileType.decimalSlider.builder = _RecordedTile.new;
    SettingTileType.percentageSlider.builder = _RecordedTile.new;
    SettingTileType.timeRange.builder = _RecordedTile.new;
    SettingTileType.buttons.builder = _RecordedTile.new;
    SettingTileType.image.builder = _RecordedTile.new;
    SettingTileType.imageGallery.builder = _RecordedTile.new;
    SettingTileType.canvas.builder = _RecordedTile.new;
    SettingTileType.lineChart.builder = _RecordedTile.new;
  }
}

/// Text "id=value", recorded in the selected [_RecordingUi].
class _RecordedTile<T> extends StatelessWidget with SettingTileWidget<T> {
  const _RecordedTile({
    required this.tile,
    required this.value,
    required this.enabled,
    this.onChanged,
    this.onChanging,
  });

  @override
  final SettingTile tile;
  @override
  final T value;
  @override
  final bool enabled;
  @override
  final ValueChanged<T>? onChanged;
  @override
  final ValueChanged<T>? onChanging;

  @override
  Widget build(BuildContext context) {
    (SettingsUi.framework as _RecordingUi)._record(this);
    return Text('${tile.id}=$value');
  }
}

Future<void> _pump(WidgetTester tester, List<SettingCategory> categories) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SettingsActivity(settings: categories),
    ),
  );
}

void main() {
  late MemorySettingsStorage storage;
  late _RecordingUi ui;
  setUp(() {
    SettingsStorage.instance = storage = MemorySettingsStorage();
    SettingsUi.framework = ui = _RecordingUi();
  });

  group('storage', () {
    test('memory storage stores, removes and notifies', () async {
      var notified = 0;
      storage.addListener(() => notified++);
      expect(await storage.set('a', 1), isTrue);
      expect(storage.get('a'), 1);
      expect(storage.containsKey('a'), isTrue);
      await storage.set('a', null);
      expect(storage.containsKey('a'), isFalse);
      expect(notified, 2);
    });

    test('shared preferences storage keeps the supported types', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SharedPreferencesSettingsStorage(await SharedPreferences.getInstance());
      var notified = 0;
      prefs.addListener(() => notified++);
      await prefs.set('s', 'text');
      await prefs.set('b', true);
      await prefs.set('i', 3);
      await prefs.set('d', 2.5);
      await prefs.set('l', ['x', 'y']);
      expect([prefs.get('s'), prefs.get('b'), prefs.get('i'), prefs.get('d'), prefs.get('l')], [
        'text',
        true,
        3,
        2.5,
        ['x', 'y'],
      ]);
      await prefs.set('s', null);
      expect(prefs.containsKey('s'), isFalse);
      expect(() => prefs.set('m', {'no': 'maps'}), throwsArgumentError);
      expect(notified, 6);
    });
  });

  group('model', () {
    test('getValue reads storage, falls back to defaultval and converts numbers', () async {
      const tile = SettingTile<double>(type: SettingTileType.decimalSlider, id: 'x', key: 'xKey', defaultval: 1.5);
      expect(tile.getValue(), 1.5);
      await storage.set('xKey', 4); // an int stored by an older integer slider
      expect(tile.getValue(), 4.0);
      expect(await tile.setValue(2.5), isTrue);
      expect(storage.get('xKey'), 2.5);

      const owned = SettingTile<String>(type: SettingTileType.text, id: 'name', defaultval: 'screen');
      expect(owned.getValue(), 'screen');
      expect(await owned.setValue('ignored'), isTrue);
      expect(storage.containsKey(''), isFalse);

      final live = SettingTile<int>(type: SettingTileType.integerSlider, id: 'n', defaultval: 0, read: () => 7);
      expect(live.getValue(), 7);
    });

    test('titles default to the id', () {
      expect(const SettingTile<bool>(type: SettingTileType.toggle, id: 'a', defaultval: false).hasOwnTitle, isFalse);
      expect(const SettingTile.heading('a', title: 'A').hasOwnTitle, isTrue);
      expect(const SettingTile.description('a').hasOwnTitle, isFalse);
      expect(const SettingCategory(id: 'c').title, 'c');
    });
  });

  group('utils', () {
    tearDown(() => debugOnPlatformOverride = null);

    test('onPlatform picks the platform value or all', () {
      debugOnPlatformOverride = 'windows';
      expect(onPlatform(all: 'all', windows: 'win'), 'win');
      expect(onPlatform(all: 'all', linux: 'linux'), 'all');
      expect(isDesktopPlatform, isTrue);
      debugOnPlatformOverride = 'android';
      expect(onPlatform(all: 1, android: 2, ios: 3), 2);
      expect(isDesktopPlatform, isFalse);
      debugOnPlatformOverride = 'web';
      expect(onPlatform(all: 'all', web: 'web', windows: 'win'), 'web');
      expect(isDesktopPlatform, isFalse);
    });

    test('number helpers', () {
      expect(tickDecimals(1), 2);
      expect(tickDecimals(10), 1);
      expect(tickDecimals(100), 0);
      expect(formatSettingNumber(5), '5');
      expect(formatSettingNumber(0.25), '0.25');
      expect(formatSettingNumber(-1.50), '-1.5');
    });
  });

  group('tile logic', () {
    test('slider logic rounds, snaps and parses typed values', () {
      const decimal = SettingSliderLogic(
        SettingTile<double>(type: SettingTileType.decimalSlider, id: 'd', defaultval: 0, min: 0, max: 50, step: 0.5, unit: 'ms'),
      );
      expect(decimal.divisions, 100);
      expect(decimal.output(23.3), 23.5);
      expect(decimal.label(10), '10.0 ms');
      expect(decimal.parseTyped('999'), 50);
      expect(decimal.parseTyped('12,5'), 12.5);
      expect(decimal.parseTyped('abc'), isNull);

      const integer = SettingSliderLogic(SettingTile<int>(type: SettingTileType.integerSlider, id: 'i', defaultval: 0, max: 10));
      expect(integer.output(3.6), 4);
      expect(integer.divisions, 10);

      const percent = SettingSliderLogic(SettingTile<double>(type: SettingTileType.percentageSlider, id: 'p', defaultval: 0));
      expect(percent.max, 1);
      expect(percent.label(0.426), '43%');
      expect(percent.parseTyped('40%'), 0.4);
      expect(percent.editSuffix, '%');
    });

    test('number field logic explains invalid text', () {
      const logic = SettingNumberFieldLogic(
        SettingTile<double?>(type: SettingTileType.numberField, id: 'n', defaultval: null, min: 0, max: 10, subtitle: 'Help'),
      );
      expect(logic.error('5'), isNull);
      expect(logic.parse('5'), 5);
      expect(logic.error('12'), 'Enter a value from 0 to 10');
      expect(logic.error('x'), 'Enter a number from 0 to 10');
      expect(logic.parse('x'), isNull);
      expect(logic.helperText, 'Help  ·  0–10');
      const atLeast = SettingNumberFieldLogic(SettingTile<double?>(type: SettingTileType.numberField, id: 'm', defaultval: null, min: 1));
      expect(atLeast.error('0'), 'At least 1');
    });

    test('choice helpers', () {
      const tile = SettingTile<List<String>>(
        type: SettingTileType.multiChoice,
        id: 'c',
        defaultval: [],
        minSelected: 1,
        choices: {'a': 'A', 'b': 'B', 'c': 'C'},
      );
      expect(settingMultiChoiceToggled(tile, ['c'], 'a', true), ['a', 'c']);
      expect(settingMultiChoiceCanToggle(tile, ['c'], 'c'), isFalse);
      expect(settingMultiChoiceCanToggle(tile, ['c'], 'a'), isTrue);
      expect(settingChoicesWithValue(tile, 'old'), {'a': 'A', 'b': 'B', 'c': 'C', 'old': 'old'});
    });

    test('runSettingAction asks first when confirm is set', () async {
      var ran = 0;
      final action = SettingAction(
        label: 'Go',
        onPressed: () => ran++,
        confirm: const SettingConfirmation(title: 'Sure?', message: ''),
      );
      await runSettingAction(action, (_) => false);
      expect(ran, 0);
      await runSettingAction(action, (_) => true);
      expect(ran, 1);
      await runSettingAction(SettingAction(label: 'Now', onPressed: () => ran++), (_) => fail('no dialog'));
      expect(ran, 2);
    });
  });

  group('time ranges, whole numbers and chips', () {
    test('times parse in several spellings and format as HH:MM', () {
      expect(SettingTimeRange.parseTime('08:30'), 8 * 60 + 30);
      expect(SettingTimeRange.parseTime('830'), 8 * 60 + 30);
      expect(SettingTimeRange.parseTime('1730'), 17 * 60 + 30);
      expect(SettingTimeRange.parseTime('9'), 9 * 60);
      expect(SettingTimeRange.parseTime('7.05'), 7 * 60 + 5);
      expect(SettingTimeRange.parseTime('24:00'), isNull);
      expect(SettingTimeRange.parseTime('12:60'), isNull);
      expect(SettingTimeRange.parseTime('noon'), isNull);
      expect(SettingTimeRange.formatTime(65), '01:05');
      const office = SettingTimeRange(8 * 60, 17 * 60);
      expect('$office', '08:00-17:00');
      expect(SettingTimeRange.tryParse('08:00-17:00'), office);
      expect(SettingTimeRange.tryParse('08:00'), isNull);
      expect(office.contains(12 * 60), isTrue);
      expect(office.contains(18 * 60), isFalse);
      const night = SettingTimeRange(22 * 60, 6 * 60); // passes midnight
      expect(night.contains(23 * 60), isTrue);
      expect(night.contains(5 * 60), isTrue);
      expect(night.contains(12 * 60), isFalse);
    });

    test('time ranges are stored as text and read back', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      SettingsStorage.instance = SharedPreferencesSettingsStorage(prefs);
      const tile = SettingTile<SettingTimeRange>(
        type: SettingTileType.timeRange,
        id: 'hours',
        key: 'hours',
        defaultval: SettingTimeRange.allDay,
      );
      expect(tile.getValue(), SettingTimeRange.allDay);
      await tile.setValue(const SettingTimeRange(9 * 60, 18 * 60 + 30));
      expect(prefs.getString('hours'), '09:00-18:30');
      expect(tile.getValue(), const SettingTimeRange(9 * 60, 18 * 60 + 30));
      await prefs.setString('hours', 'garbage');
      expect(tile.getValue(), SettingTimeRange.allDay);
    });

    test('integer fields accept whole numbers only', () {
      const logic = SettingNumberFieldLogic(
        SettingTile<int?>(type: SettingTileType.integerField, id: 'n', defaultval: null, min: 1, max: 9),
      );
      expect(logic.isInteger, isTrue);
      expect(logic.parse('4'), 4);
      expect(logic.parse('4'), isA<int>());
      expect(logic.error('4.5'), 'Enter a whole number from 1 to 9');
      expect(logic.error('12'), 'Enter a value from 1 to 9');
      expect(logic.parse('4.5'), isNull);
    });

    test('chips are added trimmed, once', () {
      expect(settingTextChipsAdded(['a'], ' b '), ['a', 'b']);
      expect(settingTextChipsAdded(['a'], 'a'), isNull);
      expect(settingTextChipsAdded(['a'], '   '), isNull);
    });

    testWidgets('the new types reach their builders with their value types', (tester) async {
      await _pump(tester, const [
        SettingCategory(
          id: 'page',
          tiles: [
            SettingTile<int?>(type: SettingTileType.integerField, id: 'pageInt', defaultval: 3),
            SettingTile<List<String>>(type: SettingTileType.textChips, id: 'pageChips', defaultval: ['x']),
            SettingTile<SettingTimeRange>(
              type: SettingTileType.timeRange,
              id: 'pageHours',
              defaultval: SettingTimeRange.allDay,
            ),
          ],
        ),
      ]);
      expect(ui.details['pageInt'], isA<SettingTileWidget<int?>>());
      expect(ui.details['pageChips'], isA<SettingTileWidget<List<String>>>());
      expect(ui.details['pageHours']!.value, SettingTimeRange.allDay);
    });
  });

  group('reset', () {
    test('a stored tile goes back to its default and onChanged hears it', () async {
      final seen = <Object?>[];
      final tile = SettingTile<int>(
        type: SettingTileType.integerSlider,
        id: 'n',
        key: 'n',
        defaultval: 5,
        onChanged: (v) {
          seen.add(v);
          return true;
        },
      );
      await tile.setValue(8);
      expect(tile.isAtDefault, isFalse);
      await tile.reset();
      expect(storage.containsKey('n'), isFalse);
      expect(tile.getValue(), 5);
      expect(tile.isAtDefault, isTrue);
      expect(seen, [5]);
    });

    test('screen-owned tiles reset through onChanged; live and valueless tiles cannot', () async {
      Object? screen;
      final owned = SettingTile<List<String>>(
        type: SettingTileType.textChips,
        id: 'chips',
        defaultval: const ['a'],
        onChanged: (v) {
          screen = v;
          return false;
        },
      );
      await owned.reset();
      expect(screen, ['a']);
      expect(owned.isAtDefault, isTrue); // lists compare element by element
      expect(SettingTile<int>(type: SettingTileType.integerSlider, id: 'l', defaultval: 0, read: () => 3).canReset, isFalse);
      expect(const SettingTile.heading('h').canReset, isFalse);
    });

    test('resetting a list of tiles skips disabled ones', () async {
      const on = SettingTile<bool>(type: SettingTileType.toggle, id: 'on', key: 'on', defaultval: false);
      const locked = SettingTile<bool>(type: SettingTileType.toggle, id: 'locked', key: 'locked', defaultval: false, enabled: false);
      await on.setValue(true);
      await locked.setValue(true);
      await resetSettingTiles([on, locked]);
      expect(on.getValue(), isFalse);
      expect(locked.getValue(), isTrue);
    });

    testWidgets('pages get tile entries and a category reset only with showReset', (tester) async {
      var resets = 0;
      await _pump(tester, [
        SettingCategory(
          id: 'page',
          showReset: true,
          onReset: () => resets++,
          tiles: [
            const SettingTile<bool>(type: SettingTileType.toggle, id: 'pageOn', key: 'pageOn', defaultval: false, showReset: true),
            const SettingTile<bool>(type: SettingTileType.toggle, id: 'pageHidden', key: 'pageHidden', defaultval: false, isVisible: false),
            SettingTile.subcategory(
              const SettingCategory(
                id: 'pageMore',
                tiles: [SettingTile<bool>(type: SettingTileType.toggle, id: 'pageMoreOn', key: 'pageMoreOn', defaultval: false)],
              ),
            ),
          ],
        ),
      ]);
      final page = ui.pages.last;
      expect(page.tiles.map((view) => view.tile.id), ['pageOn', 'pageMore']);
      expect(page.tiles.first.enabled, isTrue);
      await storage.set('pageOn', true);
      await storage.set('pageHidden', true);
      await storage.set('pageMoreOn', true);
      await page.reset!();
      expect(storage.containsKey('pageOn'), isFalse);
      expect(storage.containsKey('pageHidden'), isFalse); // hidden tiles of the category reset too
      expect(storage.containsKey('pageMoreOn'), isFalse); // and its subcategories' tiles
      expect(resets, 1);

      await _pump(tester, const [SettingCategory(id: 'other')]);
      expect(ui.pages.last.reset, isNull);
    });
  });

  group('framework selection', () {
    testWidgets('a clear error when no framework is set', (tester) async {
      SettingsUi.debugReset();
      expect(SettingsUi.maybeFramework, isNull);
      await _pump(tester, const [SettingCategory(id: 'page')]);
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect('$error', contains('SettingsUi.framework = MaterialSettingsUi()'));
    });

    testWidgets('selecting a framework sets every tile builder; one type can be replaced', (tester) async {
      expect(SettingTileType.values.every((type) => type.hasBuilder), isTrue);
      SettingTileType.heading.builder = ({required tile, required value, required enabled, onChanged, onChanging}) =>
          Text('custom ${tile.id}');
      await _pump(tester, const [SettingCategory(id: 'page', tiles: [SettingTile.heading('pageTitle')])]);
      expect(find.text('custom pageTitle'), findsOneWidget);
      expect(ui.details, isEmpty);
      SettingsUi.debugReset();
      expect(SettingTileType.values.every((type) => !type.hasBuilder), isTrue);
    });
  });

  group('dispatch', () {
    testWidgets('each type reaches its builder with a converted value', (tester) async {
      await _pump(tester, const [
        SettingCategory(
          id: 'page',
          tiles: [
            SettingTile.heading('pageHeading'),
            SettingTile<bool>(type: SettingTileType.toggle, id: 'pageToggle', defaultval: true),
            SettingTile<double?>(type: SettingTileType.numberField, id: 'pageNumber', defaultval: null),
            SettingTile<List<String>>(type: SettingTileType.multiChoice, id: 'pageChips', defaultval: ['a']),
            SettingTile<int>(type: SettingTileType.integerSlider, id: 'pageInt', defaultval: 3),
            SettingTile<double>(type: SettingTileType.percentageSlider, id: 'pagePercent', defaultval: 0.5),
            SettingTile<String>(type: SettingTileType.code, id: 'pageCode', defaultval: 'x = 1'),
          ],
        ),
      ]);
      expect(ui.details['pageToggle']!.value, isTrue);
      expect(ui.details['pageNumber']!.value, isNull);
      expect(ui.details['pageChips']!.value, ['a']);
      expect(ui.details['pageInt'], isA<SettingTileWidget<double>>());
      expect(ui.details['pageInt']!.value, 3.0);
      expect(ui.details['pageCode']!.value, 'x = 1');
      expect(ui.details['pageHeading']!.onChanged, isNull);
      expect(ui.built[SettingTileType.percentageSlider], 1);
    });

    testWidgets('commits run modifyToValue, onChanged and storage', (tester) async {
      final seen = <Object?>[];
      await _pump(tester, [
        SettingCategory(
          id: 'page',
          tiles: [
            SettingTile<int>(
              type: SettingTileType.integerSlider,
              id: 'pageCount',
              key: 'pageCount',
              defaultval: 0,
              max: 10,
              modifyToValue: (v) async => (v as int) * 10,
              onChanged: (v) {
                seen.add(v);
                return true;
              },
            ),
            SettingTile<bool>(
              type: SettingTileType.toggle,
              id: 'pageLocked',
              key: 'pageLocked',
              defaultval: false,
              onChanged: (_) => false,
            ),
          ],
        ),
      ]);
      final slider = ui.details['pageCount']! as SettingTileWidget<double>;
      slider.onChanged!(3.6); // rounded to 4 by the slider logic, then modified
      await tester.pump();
      expect(seen, [40]);
      expect(storage.get('pageCount'), 40);
      await tester.pump();
      expect(find.text('pageCount=40.0'), findsOneWidget); // the page rebuilt

      (ui.details['pageLocked']! as SettingTileWidget<bool>).onChanged!(true);
      await tester.pump();
      expect(storage.containsKey('pageLocked'), isFalse);
    });

    testWidgets('disabled tiles get no commit callbacks', (tester) async {
      await _pump(tester, [
        SettingCategory(
          id: 'page',
          tiles: [
            SettingTile<double>(
              type: SettingTileType.decimalSlider,
              id: 'pageSlider',
              defaultval: 1,
              enabled: false,
              onChanging: (_) {},
            ),
          ],
        ),
      ]);
      final d = ui.details['pageSlider']!;
      expect(d.enabled, isFalse);
      expect(d.onChanged, isNull);
      expect(d.onChanging, isNull);
    });

    testWidgets('prerequisites disable or hide tiles', (tester) async {
      await storage.set('pageMaster', false);
      await _pump(tester, const [
        SettingCategory(
          id: 'page',
          tiles: [
            SettingTile<bool>(type: SettingTileType.toggle, id: 'pageMaster', key: 'pageMaster', defaultval: false),
            SettingTile<bool>(
              type: SettingTileType.toggle,
              id: 'pageGreyed',
              defaultval: false,
              prerequisiteId: 'pageMaster',
            ),
            SettingTile<bool>(
              type: SettingTileType.toggle,
              id: 'pageGone',
              defaultval: false,
              prerequisiteId: 'pageMaster',
              prerequisiteHiddenStatus: SettingPrerequisiteHiddenStatus.gone,
            ),
            SettingTile<bool>(
              type: SettingTileType.toggle,
              id: 'pageInverse',
              defaultval: false,
              prerequisiteId: 'pageMaster',
              prerequisiteIsInversed: true,
            ),
            SettingTile<bool>(type: SettingTileType.toggle, id: 'pageHidden', defaultval: false, isVisible: false),
          ],
        ),
      ]);
      expect(ui.details['pageGreyed']!.enabled, isFalse);
      expect(find.textContaining('pageGone'), findsNothing);
      expect(ui.details['pageInverse']!.enabled, isTrue);
      expect(find.textContaining('pageHidden'), findsNothing);

      await storage.set('pageMaster', true); // the open page follows storage
      await tester.pump();
      expect(ui.details['pageGreyed']!.enabled, isTrue);
      expect(find.textContaining('pageGone'), findsOneWidget);
      expect(ui.details['pageInverse']!.enabled, isFalse);
    });

    testWidgets('live tiles rebuild alone from their listenable', (tester) async {
      final feed = ValueNotifier<String>('idle');
      addTearDown(feed.dispose);
      await _pump(tester, [
        SettingCategory(
          id: 'page',
          tiles: [
            const SettingTile.heading('pageHeading'),
            SettingTile<String>(
              type: SettingTileType.keyValue,
              id: 'pageStatus',
              defaultval: '',
              listenable: feed,
              read: () => feed.value,
            ),
          ],
        ),
      ]);
      expect(find.text('pageStatus=idle'), findsOneWidget);
      final headings = ui.built[SettingTileType.heading];
      feed.value = 'running';
      await tester.pump();
      expect(find.text('pageStatus=running'), findsOneWidget);
      expect(ui.built[SettingTileType.heading], headings); // the rest of the page did not rebuild
    });

    testWidgets('layout selects categories and runs onTap', (tester) async {
      var tapped = 0;
      await _pump(tester, [
        const SettingCategory(id: 'first', tiles: [SettingTile.heading('firstHeading')]),
        SettingCategory(
          id: 'second',
          onTap: () => tapped++,
          description: 'Second page',
          tiles: const [SettingTile.heading('secondHeading')],
        ),
      ]);
      expect(ui.layout!.categories.map((c) => c.id), ['first', 'second']);
      expect(find.text('firstHeading=null'), findsOneWidget);
      ui.layout!.select(1);
      await tester.pump();
      expect(tapped, 1);
      expect(ui.layout!.selectedIndex.value, 1);
      expect(find.text('secondHeading=null'), findsOneWidget);
      expect(ui.pages.last.category.description, 'Second page');
      expect(ui.pages.last.maxWidth, 800);
      expect(ui.pages.last.parent, isNull);
    });
  });

  group('subcategories', () {
    final advanced = SettingCategory(
      id: 'cameraAdvanced',
      title: 'Advanced',
      description: 'Sensor timing',
      tiles: [
        const SettingTile<bool>(type: SettingTileType.toggle, id: 'cameraAdvancedHdr', key: 'hdr', defaultval: false),
        SettingTile.subcategory(
          const SettingCategory(
            id: 'cameraAdvancedDebug',
            tiles: [SettingTile<bool>(type: SettingTileType.toggle, id: 'cameraAdvancedDebugLog', defaultval: false)],
          ),
        ),
      ],
    );
    final camera = SettingCategory(
      id: 'camera',
      title: 'Camera',
      tiles: [
        const SettingTile.heading('cameraImage'),
        SettingTile.subcategory(advanced, subtitle: 'Timing and HDR'),
        const SettingTile<bool>(
          type: SettingTileType.toggle,
          id: 'cameraTonemap',
          defaultval: false,
          prerequisiteId: 'cameraAdvancedHdr', // a tile on the subcategory's page
        ),
      ],
    );

    test('a subcategory tile takes the category\'s id, title and icon and has no value', () {
      final row = camera.tiles[1];
      expect(row.type, SettingTileType.subcategory);
      expect(row.id, 'cameraAdvanced');
      expect(row.title, 'Advanced');
      expect(row.subtitle, 'Timing and HDR');
      expect(row.category, same(advanced));
      expect(row.canReset, isFalse);
      expect(camera.subcategories.map((c) => c.id), ['cameraAdvanced', 'cameraAdvancedDebug']);
      expect(camera.allTiles.map((t) => t.id), [
        'cameraImage',
        'cameraAdvanced',
        'cameraAdvancedHdr',
        'cameraAdvancedDebug',
        'cameraAdvancedDebugLog',
        'cameraTonemap',
      ]);
    });

    testWidgets('the row is a tile on the parent page; its page opens with the parent', (tester) async {
      await _pump(tester, [camera]);
      expect(find.text('cameraAdvanced=null'), findsOneWidget);
      expect(ui.details['cameraAdvanced']!.onChanged, isNull);

      final scope = SettingsList.of(tester.element(find.text('cameraAdvanced=null')));
      expect(scope.category('cameraAdvancedDebug').tiles.single.id, 'cameraAdvancedDebugLog');
      expect(scope.parentOf(advanced)?.id, 'camera');
      ui.opened.value = scope.page(advanced);
      await tester.pump();
      expect(find.text('cameraAdvancedHdr=false'), findsOneWidget);
      expect(ui.pages.last.category.description, 'Sensor timing');
      expect(ui.pages.last.parent?.id, 'camera');
      expect(ui.pages.last.tiles.map((view) => view.tile.id), ['cameraAdvancedHdr', 'cameraAdvancedDebug']);
    });

    testWidgets('prerequisites find tiles in subcategories by id', (tester) async {
      await _pump(tester, [camera]);
      expect(ui.details['cameraTonemap']!.enabled, isFalse);
      await storage.set('hdr', true);
      await tester.pump();
      expect(ui.details['cameraTonemap']!.enabled, isTrue);
      expect(SettingsList.of(tester.element(find.text('cameraTonemap=false'))).getSettings('cameraAdvancedHdr'), isTrue);
    });
  });
}
