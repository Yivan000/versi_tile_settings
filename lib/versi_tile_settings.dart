/// Declarative settings screens, independent of any UI framework.
///
/// Describe a screen as `Map<SettingCategory, List<SettingTile>>` and give it
/// to [SettingsActivity]. Every row is a [SettingTile] whose
/// [SettingTile.type] picks one of the built-in kinds in [SettingTileType];
/// there is no free-form widget tile.
///
/// Two things are set once in `main()`:
///
/// * [SettingsStorage.instance]: where tiles with a [SettingTile.key] keep
///   their values (for example [SharedPreferencesSettingsStorage]);
/// * [SettingsUi.framework]: the UI framework that draws the screens (for
///   example `MaterialSettingsUi()` from `versi_tile_settings_material3`).
///
/// ```dart
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   SettingsStorage.instance =
///       SharedPreferencesSettingsStorage(await SharedPreferences.getInstance());
///   SettingsUi.framework = MaterialSettingsUi(); // UI framework of the settings screens
///   runApp(const MyApp());
/// }
/// ```
///
/// Each [SettingTileType] draws its tiles with [SettingTileType.build],
/// using the builder the selected framework set for it. To write a
/// framework, extend [SettingsUi].
library;

export 'src/setting_tile.dart';
export 'src/settings_list.dart';
export 'src/settings_storage.dart';
export 'src/ui/setting_tile_view.dart';
export 'src/ui/settings_activity.dart';
export 'src/ui/settings_ui.dart';
export 'src/ui/tile_logic.dart';
export 'src/utils.dart';
