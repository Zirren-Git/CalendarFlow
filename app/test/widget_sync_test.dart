import 'dart:io';

import 'package:flow/widgets/snapshot.dart';
import 'package:flow/widgets/widget_sync.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The two things [WidgetSync.publish] has to get right.
///
/// The provider reads the snapshot from another process, so the file has to
/// appear complete rather than in pieces, and a burst of writes has to land in
/// the order it was called even when one of them fails along the way.
void main() {
  late Directory directory;
  late _CountingChannel channel;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('flow-widget-sync-');
    channel = _CountingChannel();
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  WidgetSync sync() =>
      WidgetSync(channel: channel, directoryResolver: () async => directory);

  File snapshotFile() => File('${directory.path}/$widgetSnapshotFileName');

  group('the snapshot file', () {
    test('is written where the provider reads it, complete', () async {
      final snapshot = WidgetSnapshot(
        generatedAt: DateTime(2026, 11, 29, 12),
        nextEvent: WidgetEntry(
          title: 'Mote',
          start: DateTime(2026, 11, 29, 13),
        ),
      );

      await sync().publish(snapshot);

      final restored = WidgetSnapshot.decode(
        await snapshotFile().readAsString(),
      );
      expect(restored, isNotNull);
      expect(restored!.nextEvent?.title, 'Mote');
    });

    test('leaves no write in progress behind the real one', () async {
      await sync().publish(
        WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 12)),
      );

      final leftovers = await directory
          .list()
          .where((entity) => entity.path.endsWith('.tmp'))
          .toList();
      expect(
        leftovers,
        isEmpty,
        reason:
            'a temporary file that survived the write would be a lie about '
            'what the widgets are showing',
      );
    });

    test('replaces the earlier snapshot rather than appending to it', () async {
      await sync().publish(
        WidgetSnapshot(
          generatedAt: DateTime(2026, 11, 29, 12),
          nextEvent: WidgetEntry(
            title: 'Old',
            start: DateTime(2026, 11, 29, 13),
          ),
        ),
      );
      await sync().publish(
        WidgetSnapshot(
          generatedAt: DateTime(2026, 11, 30, 12),
          nextEvent: WidgetEntry(
            title: 'New',
            start: DateTime(2026, 11, 30, 13),
          ),
        ),
      );

      final restored = WidgetSnapshot.decode(
        await snapshotFile().readAsString(),
      );
      expect(restored!.nextEvent?.title, 'New');
      expect(restored.generatedAt, DateTime(2026, 11, 30, 12));
    });
  });

  group('concurrent writes', () {
    test(
      'writes are serialised, so the last one called is the one on disk',
      () async {
        // One writer is what the application has: a single WidgetSync whose
        // publish is queued, so several cubits changing at once produce one
        // ordered chain of writes rather than several files racing.
        final writer = sync();

        await Future.wait([
          for (var index = 1; index <= 6; index++)
            writer.publish(
              WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, index)),
            ),
        ]);

        final restored = WidgetSnapshot.decode(
          await snapshotFile().readAsString(),
        );
        expect(restored!.generatedAt, DateTime(2026, 11, 29, 6));
        expect(restored.generatedAt, writer.last!.generatedAt);
      },
    );

    test('a failed write does not drop the queued one after it', () async {
      // The channel is what fails, which is the realistic failure: the widgets
      // are a view of cached data, so a redraw request that cannot be delivered
      // is not worth losing the snapshot over.
      channel.failNext = true;
      final writer = sync();

      final failing = writer.publish(
        WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 1)),
      );
      final following = writer.publish(
        WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 2)),
      );

      // The first write's failure reaches its own caller.
      await expectLater(failing, throwsA(isA<PlatformException>()));
      // The second one still happens, because it was queued behind a write
      // whose failure is its own business.
      await expectLater(following, completes);
      expect(
        WidgetSnapshot.decode(await snapshotFile().readAsString())!.generatedAt,
        DateTime(2026, 11, 29, 2),
      );
    });

    test('the last write is on disk when the futures resolve', () async {
      final writer = sync();
      await Future.wait([
        writer.publish(WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 1))),
        writer.publish(WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 2))),
        writer.publish(WidgetSnapshot(generatedAt: DateTime(2026, 11, 29, 3))),
      ]);

      expect(writer.last?.generatedAt, DateTime(2026, 11, 29, 3));
      expect(
        WidgetSnapshot.decode(await snapshotFile().readAsString())!.generatedAt,
        DateTime(2026, 11, 29, 3),
      );
      expect(channel.calls.length, 3);
    });
  });
}

/// A channel that records its calls and can be told to fail the next one.
class _CountingChannel extends MethodChannel {
  final List<String> calls = [];
  bool failNext = false;

  _CountingChannel() : super('dev.flux.flow/widgets-test');

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    calls.add(method);
    if (failNext) {
      failNext = false;
      throw PlatformException(code: 'widget-refresh', message: 'refused');
    }
    return null;
  }
}
