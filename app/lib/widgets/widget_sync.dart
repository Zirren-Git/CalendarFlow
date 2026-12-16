import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'snapshot.dart';

/// Name of the file the Android widget provider reads.
///
/// It lives in the application support directory, which on Android is the same
/// directory the Kotlin side reaches with `context.filesDir`.
const widgetSnapshotFileName = 'widget_snapshot.json';

/// Writes the widget snapshot and asks Android to redraw.
///
/// The home-screen widgets render native Android views, so this is the whole
/// of the bridge: a file the provider can read and a channel message that
/// wakes it. One write serves every widget, so a change that affects two of
/// them still costs a single write and a single refresh.
class WidgetSync {
  WidgetSync({MethodChannel? channel, this.directoryResolver})
    : _channel = channel ?? const MethodChannel('dev.flux.flow/widgets');

  final MethodChannel _channel;

  /// Where the snapshot is written. Defaults to the application support
  /// directory, which on Android is the same directory `context.filesDir`
  /// reaches; a test injects a temporary one, because a plain unit test has no
  /// platform channels to resolve it through.
  final Future<Directory> Function()? directoryResolver;

  Future<Directory> _snapshotDirectory() async => directoryResolver != null
      ? directoryResolver!()
      : getApplicationSupportDirectory();

  /// The snapshot as it is on disk, or null before the first write.
  WidgetSnapshot? _last;

  /// Guards against two overlapping writes landing in the wrong order, which
  /// could leave an older snapshot on top of a newer one.
  Future<void>? _pending;

  /// The snapshot currently on disk, if this process wrote it.
  WidgetSnapshot? get last => _last;

  /// Writes [snapshot] and asks Android to redraw its widgets.
  ///
  /// Writing is serialised so concurrent callers cannot interleave, and the
  /// channel call is best-effort: the widgets are a view of cached data, so a
  /// platform that does not implement the channel is not an error.
  ///
  /// The queue swallows the failure of an earlier write rather than chaining on
  /// it, because a `then` callback is skipped entirely when the write before it
  /// fails, which would silently drop a newer snapshot that has not been written
  /// yet. Every queued write runs in order, and each caller only ever sees its
  /// own outcome.
  Future<void> publish(WidgetSnapshot snapshot) async {
    final previous = _pending;
    final result = previous != null
        ? (() async {
            await previous.then((_) {}, onError: (_) {});
            return _write(snapshot);
          })()
        : _write(snapshot);
    _pending = result;
    try {
      await result;
      _last = snapshot;
    } finally {
      // Only the newest queued write clears the queue. An earlier write
      // finishing late must not wipe the future a newer write is still chained
      // to, or the two would then run concurrently.
      if (identical(_pending, result)) _pending = null;
    }
  }

  Future<void> _write(WidgetSnapshot snapshot) async {
    final directory = await _snapshotDirectory();
    final file = File('${directory.path}/$widgetSnapshotFileName');
    // The snapshot is written to a temporary file and then renamed over the
    // real one, so the widget provider opening it mid-write sees either the
    // previous snapshot in full or the new one in full, and never a truncated
    // half. A plain write in place replaces the bytes as it goes, which a
    // concurrent reader would see as a shorter file.
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(snapshot.encode(), flush: true);
    await temporary.rename(file.path);
    // The refresh is a nudge for a platform that draws home-screen widgets.
    // Android is the only one that implements the channel, so everywhere else
    // the call throws, and that must not fail the write: the snapshot is on
    // disk and the in-app preview reads it from there. Before this, launching
    // on Windows printed "the snapshot could not be written" on every start
    // even though it had been written.
    try {
      await _channel.invokeMethod<void>('refresh');
    } on MissingPluginException {
      // No widget on this platform, so nothing to tell.
    }
  }

  /// Asks Android to redraw without writing, for the moment the widget appears.
  Future<void> refresh() async {
    await _channel.invokeMethod<void>('refresh');
  }

  /// Reads the snapshot back, as the Android side would.
  ///
  /// Used by the tests to check the round trip, and by the app to show what
  /// the widgets will see.
  Future<WidgetSnapshot?> readBack() async {
    final directory = await _snapshotDirectory();
    final file = File('${directory.path}/$widgetSnapshotFileName');
    if (!await file.exists()) return null;
    return WidgetSnapshot.decode(await file.readAsString());
  }
}
