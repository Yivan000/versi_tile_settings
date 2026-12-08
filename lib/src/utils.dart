import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Return a value depending on the platform.
///
/// [all] is used for every platform without its own value. On the web the
/// operating system is not considered; [web] (or [all]) is returned.
///
/// ```dart
/// final density = onPlatform(
///   all: VisualDensity.standard,
///   windows: VisualDensity.compact,
///   macos: VisualDensity.compact,
///   linux: VisualDensity.compact,
/// );
/// ```
///
/// Tests can force a platform with [debugOnPlatformOverride].
T onPlatform<T>({
  required T all,
  T? web,
  T? android,
  T? ios,
  T? windows,
  T? macos,
  T? linux,
  T? fuchsia,
}) =>
    switch (debugOnPlatformOverride ?? (kIsWeb ? 'web' : Platform.operatingSystem)) {
      'web' => web ?? all,
      'android' => android ?? all,
      'ios' => ios ?? all,
      'windows' => windows ?? all,
      'macos' => macos ?? all,
      'linux' => linux ?? all,
      'fuchsia' => fuchsia ?? all,
      _ => all,
    };

/// Makes [onPlatform] act as if running on this platform (`'web'`,
/// `'android'`, `'ios'`, `'windows'`, `'macos'`, `'linux'` or `'fuchsia'`).
/// Null (the default) uses the real platform. For tests only; reset it in a
/// tear-down.
@visibleForTesting
String? debugOnPlatformOverride;

/// Whether the app runs on a desktop operating system (Windows, macOS or
/// Linux, not the web): pointer and keyboard first, dense layouts.
bool get isDesktopPlatform => onPlatform(all: false, windows: true, macos: true, linux: true);

/// Decimals for axis labels so ticks stay distinct when zoomed in: 2 below a
/// visible [span] of 2, 1 below 20, else 0.
int tickDecimals(double span) => span < 2 ? 2 : (span < 20 ? 1 : 0);

/// [value] with at most [maxFractionDigits] decimals and no trailing zeros
/// (`5.0` → `5`, `0.25` → `0.25`).
String formatSettingNumber(double value, {int maxFractionDigits = 6}) {
  final text = value.toStringAsFixed(maxFractionDigits);
  return text.contains('.')
      ? text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : text;
}
