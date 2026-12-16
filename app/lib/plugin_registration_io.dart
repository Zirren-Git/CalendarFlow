import 'dart:io';

import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';

/// Registers the plugins Windows needs named by hand.
///
/// Called once, from `main`, before anything reads preferences or asks for a
/// directory. `shared_preferences` and `path_provider` are the reason the call
/// exists: both answer on Windows only when this app registers their
/// implementations itself, and `main` uses them before `runApp`, so an
/// unregistered one fails there instead of failing where the user can see why.
///
/// A plugin whose pubspec declares `dartPluginClass` instead of `pluginClass`
/// has no native library for Flutter's generated `generated_plugin_registrant.cc`
/// to hook, so without this call the method channels they answer on have no
/// handler and the first call that uses one throws.
///
/// Guarded by the platform rather than imported unconditionally, because this
/// library is compiled for Android and iOS too and both packages are
/// Windows-only.
void registerPlatformPlugins() {
  if (!Platform.isWindows) return;
  SharedPreferencesWindows.registerWith();
  PathProviderWindows.registerWith();
}