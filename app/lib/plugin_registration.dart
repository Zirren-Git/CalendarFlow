/// Registers the platform plugins that have no native library for the C++
/// registrant to hook.
///
/// A plugin whose pubspec declares `dartPluginClass` instead of `pluginClass`
/// runs entirely in Dart. Flutter's `generated_plugin_registrant.cc` registers
/// native plugins, so a Dart-only plugin is never reached by it: the method
/// channel it answers on has no handler, and the first call that uses it fails
/// with a `MissingPluginException` before the first frame is drawn.
///
/// `shared_preferences` is the one that matters here, because `main` reads it
/// before `runApp`: an unregistered implementation takes the app down with a
/// blank window and nothing to explain it, which reads as a softlock.
///
/// The implementation is chosen per platform by the export below, because the
/// Windows plugins import `dart:io` and cannot be compiled for the web, and
/// because Android and iOS register through the engine instead.
library;

export 'plugin_registration_stub.dart'
    if (dart.library.js_interop) 'plugin_registration_stub.dart'
    if (dart.library.io) 'plugin_registration_io.dart';