import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';

import 'database_stub.dart'
    if (dart.library.js_interop) 'database_html.dart'
    if (dart.library.io) 'database_desktop.dart'
    as desktop;
import 'database_stub.dart'
    if (dart.library.io) 'database_mobile.dart'
    as mobile;

Future<Database> openDatabase({
  String name = 'flow',
  int? version,
  FutureOr<void> Function(Database, int, int)? onUpgrade,
  FutureOr<void> Function(Database, int)? onCreate,
}) {
  if (kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return desktop.openDatabase(
      name: name,
      onUpgrade: onUpgrade,
      onCreate: onCreate,
      version: version,
    );
  } else {
    return mobile.openDatabase(
      name: name,
      onUpgrade: onUpgrade,
      onCreate: onCreate,
      version: version,
    );
  }
}

Future<Uint8List> exportDatabase(Database database) {
  if (kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return desktop.exportDatabase(database);
  } else {
    return mobile.exportDatabase(database);
  }
}
