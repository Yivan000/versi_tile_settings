import 'package:flutter/widgets.dart';

import '../setting_tile.dart';

/// Shows one [SettingTile] with [SettingTileType.build] of its
/// [SettingTile.type].
///
/// This is the glue every framework shares:
///
/// * reads the value ([SettingTile.getValue]), and with
///   [SettingTile.listenable] rebuilds only this tile when it notifies;
/// * works out whether the tile is enabled ([SettingTile.enabled] and
///   [prerequisiteMet]);
/// * commits new values: [SettingTile.modifyToValue], then
///   [SettingTile.onChanged], then [SettingTile.setValue] when that returns
///   true, then [onStored].
///
/// [SettingsCategoryPage] builds one per visible tile; use it directly only
/// to show a tile outside a [SettingsActivity].
class SettingTileView extends StatelessWidget {
  /// Shows [tile].
  const SettingTileView({
    super.key,
    required this.tile,
    this.prerequisiteMet = true,
    this.onStored,
  });

  /// The tile to show.
  final SettingTile tile;

  /// False greys the tile out (its prerequisite tile is off).
  final bool prerequisiteMet;

  /// Called after a new value was stored under the tile's key.
  final VoidCallback? onStored;

  @override
  Widget build(BuildContext context) {
    final listenable = tile.listenable;
    if (listenable == null) return _build(context, tile.getValue());
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) => _build(context, tile.getValue()),
    );
  }

  /// Runs the commit chain for [next] (see the class documentation).
  Future<void> _commit(dynamic next) async {
    if (tile.modifyToValue != null) next = await tile.modifyToValue!(next);
    if (await tile.onChanged(next)) {
      await tile.setValue(next);
      onStored?.call();
    }
  }

  Widget _build(BuildContext context, dynamic value) => tile.type.build(
    tile,
    value: value,
    enabled: tile.enabled && prerequisiteMet,
    onChanged: _commit,
    onChanging: tile.onChanging,
  );
}
