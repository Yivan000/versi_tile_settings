import 'dart:async';

import '../setting_tile.dart';
import '../utils.dart';

/// Range, steps, labels and typed-value parsing of the slider types
/// ([SettingTileType.integerSlider], [SettingTileType.decimalSlider],
/// [SettingTileType.percentageSlider]), so every framework's slider behaves
/// the same.
///
/// The slider itself works on a double position between [min] and [max];
/// [output] turns a position into the value the tile commits.
class SettingSliderLogic<T> {
  /// The maths of [tile]'s slider.
  const SettingSliderLogic(this.tile);

  /// The slider tile.
  final SettingTile<T> tile;

  /// Whether the value is an int ([SettingTileType.integerSlider]).
  bool get isInteger => tile.type == SettingTileType.integerSlider;

  /// Whether the value is a fraction shown as a percentage
  /// ([SettingTileType.percentageSlider]).
  bool get isPercent => tile.type == SettingTileType.percentageSlider;

  /// Lowest position: 0 for percentages, else [SettingTile.min] (default 0).
  double get min => isPercent ? 0 : (tile.min ?? 0);

  /// Highest position: 1 for percentages, else [SettingTile.max] (default 100).
  double get max => isPercent ? 1 : (tile.max ?? 100);

  /// Number of discrete steps, or null for a continuous slider.
  int? get divisions {
    if (isPercent) return 100;
    final range = max - min;
    if (range <= 0) return null;
    if (isInteger) return range.round().clamp(1, 100000);
    final step = tile.step;
    return step == null || step <= 0
        ? null
        : (range / step).round().clamp(1, 100000);
  }

  /// [position] clamped to [min]..[max].
  double clamp(double position) => position.clamp(min, max).toDouble();

  /// The value committed for slider [position]: an int for integer sliders,
  /// whole percents for percentage sliders, snapped to [SettingTile.step]
  /// for decimal sliders.
  T output(double position) {
    if (isInteger) return position.round() as T;
    if (isPercent) return ((position * 100).round() / 100) as T;
    final step = tile.step;
    return (step == null || step <= 0
            ? position
            : min + ((position - min) / step).round() * step)
        as T;
  }

  /// The value shown beside the slider, with its unit (`42%`, `10.5 ms`).
  String label(double position) {
    if (isPercent) return '${(position * 100).round()}%';
    final text = isInteger
        ? position.round().toString()
        : position.toStringAsFixed(tile.fractionDigits);
    return tile.unit == null ? text : '$text ${tile.unit}';
  }

  /// The number to put in the field when the user starts typing a value
  /// (percent for percentage sliders, no unit).
  String editText(double position) {
    if (isPercent) return '${(position * 100).round()}';
    return isInteger
        ? '${position.round()}'
        : position.toStringAsFixed(tile.fractionDigits);
  }

  /// Suffix of the typing field: `%` or [SettingTile.unit].
  String? get editSuffix => isPercent ? '%' : tile.unit;

  /// Whether the typing field must accept a minus sign.
  bool get signed => min < 0;

  /// The slider position of typed [text] (accepts `%` and a decimal comma),
  /// clamped to the range; null when it is not a number.
  double? parseTyped(String text) {
    final typed = double.tryParse(
      text.trim().replaceAll('%', '').replaceAll(',', '.'),
    );
    if (typed == null || !typed.isFinite) return null;
    return clamp(isPercent ? typed / 100 : typed);
  }
}

/// Validation and help text of a [SettingTileType.numberField] or
/// [SettingTileType.integerField], so every framework's number field shows
/// the same messages.
class SettingNumberFieldLogic<T> {
  /// The rules of [tile]'s field.
  const SettingNumberFieldLogic(this.tile);

  /// The number field tile.
  final SettingTile<T> tile;

  /// Whether only whole numbers are valid ([SettingTileType.integerField]).
  bool get isInteger => tile.type == SettingTileType.integerField;

  String _range() => [
    if (tile.min != null) formatSettingNumber(tile.min!),
    if (tile.max != null) formatSettingNumber(tile.max!),
  ].join(' to ');

  /// Why [text] is not a usable value (not a number, out of range, or the
  /// tile's [SettingTile.validator]), or null when it is.
  String? error(String text) {
    final value = double.tryParse(text.trim());
    final min = tile.min, max = tile.max;
    final noun = isInteger ? 'a whole number' : 'a number';
    if (value == null ||
        !value.isFinite ||
        (isInteger && int.tryParse(text.trim()) == null)) {
      return min != null && max != null
          ? 'Enter $noun from ${_range()}'
          : 'Enter $noun';
    }
    if ((min != null && value < min) || (max != null && value > max)) {
      return min != null && max != null
          ? 'Enter a value from ${_range()}'
          : min != null
          ? 'At least ${formatSettingNumber(min)}'
          : 'At most ${formatSettingNumber(max!)}';
    }
    return tile.validator?.call(text);
  }

  /// The value of [text] (an int for [isInteger], else a double), or null
  /// when it is not valid (see [error]).
  num? parse(String text) {
    if (error(text) != null) return null;
    return isInteger ? int.parse(text.trim()) : double.parse(text.trim());
  }

  /// The field's text for [value] (empty for null).
  String format(num? value) =>
      value == null ? '' : formatSettingNumber(value.toDouble());

  /// Helper line under the field: the subtitle and the range (`0–10`).
  String? get helperText {
    final min = tile.min, max = tile.max;
    final range = (min != null && max != null)
        ? '${formatSettingNumber(min)}–${formatSettingNumber(max)}'
        : null;
    final helper = [?tile.subtitle, ?range].join('  ·  ');
    return helper.isEmpty ? null : helper;
  }

  /// Whether the keyboard must offer a minus sign.
  bool get signed => tile.min == null || tile.min! < 0;
}

/// [SettingTile.choices] plus [value] when it is not one of them (shown as
/// itself), so a stale stored value is still visible.
Map<String, String> settingChoicesWithValue(SettingTile tile, String? value) =>
    {
      ...tile.choices,
      if (value != null && !tile.choices.containsKey(value)) value: value,
    };

/// [SettingTileType.multiChoice]: whether the chip [key] can change, given
/// the [selected] keys ([SettingTile.minSelected] keeps the last ones).
bool settingMultiChoiceCanToggle(
  SettingTile tile,
  List<String> selected,
  String key,
) => !(selected.length <= tile.minSelected && selected.contains(key));

/// [SettingTileType.multiChoice]: [selected] with [key] turned [on] or off,
/// in the order of [SettingTile.choices].
List<String> settingMultiChoiceToggled(
  SettingTile tile,
  List<String> selected,
  String key,
  bool on,
) {
  final next = {...selected};
  on ? next.add(key) : next.remove(key);
  return [
    for (final k in tile.choices.keys)
      if (next.contains(k)) k,
  ];
}

/// [SettingTileType.textChips]: [chips] with [text] (trimmed) added at the
/// end, or null when there is nothing to add (empty text or a chip that is
/// already there).
List<String>? settingTextChipsAdded(List<String> chips, String text) {
  final chip = text.trim();
  return chip.isEmpty || chips.contains(chip) ? null : [...chips, chip];
}

/// Runs [action]: first asks [confirm] (a framework's dialog) when
/// [SettingAction.confirm] is set, and skips the action unless it returns
/// true.
Future<void> runSettingAction(
  SettingAction action,
  FutureOr<bool?> Function(SettingConfirmation confirmation) confirm,
) async {
  final confirmation = action.confirm;
  if (confirmation != null && await confirm(confirmation) != true) return;
  action.onPressed?.call();
}

/// Resets [tiles] to their defaults ([SettingTile.reset]): each tile that
/// [SettingTile.canReset] and is [SettingTile.enabled], one after another.
/// A category's reset button ([SettingCategory.showReset]) runs this on all
/// of the category's tiles, including hidden ones.
Future<void> resetSettingTiles(Iterable<SettingTile> tiles) async {
  for (final tile in tiles) {
    if (tile.canReset && tile.enabled) await tile.reset();
  }
}
