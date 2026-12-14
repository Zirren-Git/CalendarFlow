/// Platform-specific hooks for Skola24 background synchronization.
///
/// Desktop and web use the foreground scheduler in the app. Android and iOS
/// additionally register the native Workmanager task implemented in
/// `background_io.dart`.
library;

export 'background_stub.dart' if (dart.library.io) 'background_io.dart';
