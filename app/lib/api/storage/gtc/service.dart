import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:sqflite_common/sqlite_api.dart';

/// Stable source key used for GTC provenance and scheduler state.
const String gtcSourceKey = 'gtc';

/// Persisted synchronization state for the active GTC class.
final class GtcSyncState {
  const GtcSyncState({
    this.activeScope,
    this.lastAttempt,
    this.lastSuccess,
    this.retryCount = 0,
    this.nextRetry,
    this.lastError,
  });

  /// Class whose schedule is currently installed in the local calendar.
  final String? activeScope;

  /// Time of the most recent synchronization attempt, in milliseconds since
  /// epoch.
  final int? lastAttempt;

  /// Time of the most recent successful synchronization, in milliseconds since
  /// epoch.
  final int? lastSuccess;

  /// Number of consecutive failed attempts.
  final int retryCount;

  /// Earliest time at which another attempt should be made, in milliseconds
  /// since epoch.
  final int? nextRetry;

  /// Description of the most recent failure.
  final String? lastError;

  /// Compatibility alias for callers that refer to the active scope as a
  /// class code.
  String? get classCode => activeScope;

  DateTime? get lastAttemptDate => _dateTime(lastAttempt);

  DateTime? get lastSuccessDate => _dateTime(lastSuccess);

  DateTime? get nextRetryDate => _dateTime(nextRetry);

  bool get hasSuccessfulSync => lastSuccess != null;

  GtcSyncState copyWith({
    Object? activeScope = _notSet,
    Object? lastAttempt = _notSet,
    Object? lastSuccess = _notSet,
    int? retryCount,
    Object? nextRetry = _notSet,
    Object? lastError = _notSet,
  }) {
    return GtcSyncState(
      activeScope: identical(activeScope, _notSet)
          ? this.activeScope
          : activeScope as String?,
      lastAttempt: identical(lastAttempt, _notSet)
          ? this.lastAttempt
          : lastAttempt as int?,
      lastSuccess: identical(lastSuccess, _notSet)
          ? this.lastSuccess
          : lastSuccess as int?,
      retryCount: retryCount ?? this.retryCount,
      nextRetry: identical(nextRetry, _notSet)
          ? this.nextRetry
          : nextRetry as int?,
      lastError: identical(lastError, _notSet)
          ? this.lastError
          : lastError as String?,
    );
  }

  static DateTime? _dateTime(int? value) =>
      value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
}

const Object _notSet = Object();

/// One calendar item imported from GTC.
final class GtcManagedItem {
  const GtcManagedItem({
    required this.itemId,
    required this.name,
    required this.start,
    required this.scope,
  });

  final Uint8List itemId;
  final String name;
  final DateTime start;
  final String scope;

  /// Base64 identifier that links [Alarm]s to this item.
  String get alarmEventId => base64Encode(itemId);

  static GtcManagedItem fromRow(Map<String, Object?> row) => GtcManagedItem(
    itemId: row['itemId'] as Uint8List,
    name: (row['name'] as String?) ?? '',
    start: DateTime.fromMillisecondsSinceEpoch(
      ((row['start'] as int?) ?? 0) * 1000,
    ),
    scope: (row['scope'] as String?) ?? '',
  );
}

/// Synchronizes GTC schedules into source-managed local calendar items.
///
/// Network access and schedule validation happen before the local database
/// transaction starts. A successful schedule is applied in one transaction so
/// that the active class, its calendar items, and their provenance cannot be
/// observed in a partially updated state.
final class GtcService {
  GtcService(this.database, {required this.client, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// Retry delays, in minutes, for consecutive failures.
  static const List<int> retryBackoffMinutes = <int>[1, 5, 15, 60];

  /// Version of the JSON snapshot stored with each managed item.
  static const int snapshotVersion = 2;

  final DatabaseService database;

  /// Client used to fetch classes and schedules.
  final gtc.GtcScheduleClient client;

  final DateTime Function() _now;

  Future<GtcSyncState>? _activeSynchronization;
  String? _activeClassCode;

  /// The tests of the last successful fetch, grouped per day.
  ///
  /// The tests tab reads this instead of fetching again. One fetch served the
  /// tab, and a tab visit or a rebuild re-read it, so the school site was hit
  /// on every visit. Mirrors lastSchedule on the Skola24 service.
  List<GtcTestDay> _lastTests = const [];
  String? _lastTestsClassCode;

  /// The tests of the last successful fetch for [classCode].
  ///
  /// Returns an empty list when the last fetch was for a different class, so
  /// a class change can never show the previous class's tests.
  List<GtcTestDay> lastTests(String classCode) =>
      _lastTestsClassCode == classCode ? _lastTests : const [];

  /// Fetches the classes offered by GTC.
  Future<List<gtc.GtcClass>> fetchClasses() async {
    final classes = await client.fetchClasses();
    return List<gtc.GtcClass>.unmodifiable(classes);
  }

  /// Every calendar item currently imported from GTC, for alarm management.
  ///
  /// Items are read outside a transaction so callers can look at the result
  /// after [synchronize] has finished.
  Future<List<GtcManagedItem>> managedItems({String? scope}) async {
    final activeScope = scope ?? await getActiveScope();
    if (activeScope == null || activeScope.isEmpty) return const [];
    final rows = await database.db.rawQuery(
      '''
      SELECT calendarItems.id AS itemId,
             calendarItems.name AS name,
             calendarItems.start AS start,
             calendarItemSources.scope AS scope
      FROM calendarItemSources
      INNER JOIN calendarItems ON calendarItems.id = calendarItemSources.itemId
      WHERE calendarItemSources.source = ? AND calendarItemSources.scope = ?
      ORDER BY calendarItems.start ASC
      ''',
      <Object?>[gtcSourceKey, activeScope],
    );
    return rows.map(GtcManagedItem.fromRow).toList(growable: false);
  }

  Future<String?> getActiveScope() async {
    final rows = await database.db.query(
      'sourceSyncStates',
      columns: const ['scope'],
      where: 'source = ?',
      whereArgs: const <Object?>[gtcSourceKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['scope'] as String?;
  }

  /// Gets the scheduler state for the active GTC class.
  Future<GtcSyncState> getState() async {
    final rows = await database.db.query(
      'sourceSyncStates',
      where: 'source = ?',
      whereArgs: const <Object?>[gtcSourceKey],
      limit: 1,
    );
    if (rows.isEmpty) return const GtcSyncState();
    final row = rows.single;
    return GtcSyncState(
      activeScope: row['scope'] as String?,
      lastAttempt: row['lastAttempt'] as int?,
      lastSuccess: row['lastSuccess'] as int?,
      retryCount: row['retryCount'] as int? ?? 0,
      nextRetry: row['nextRetry'] as int?,
      lastError: row['lastError'] as String?,
    );
  }

  /// Fetches, validates, and installs the schedule for [classCode].
  ///
  /// Calls for the same class share the active operation. A call for a
  /// different class is rejected while another synchronization is running so
  /// that two schedules cannot be applied concurrently.
  /// Reads the tests of [classCode] for the tests tab, without writing anything
  /// to the local calendar.
  ///
  /// The upstream schedule has no time of day, so the tests come back grouped
  /// by calendar date rather than laid out on a time grid.
  Future<List<GtcTestDay>> fetchTests({required String classCode}) async {
    final requestedClass = _validatedClassCode(classCode);
    final schedule = await client.fetchSchedule(requestedClass);
    _validateSchedule(schedule, requestedClass);
    final days = groupGtcTestsByDay(schedule.items.map(GtcTest.fromItem));
    _lastTests = List<GtcTestDay>.unmodifiable(days);
    _lastTestsClassCode = requestedClass;
    return days;
  }

  /// Runs a synchronization, optionally skipping tests the user excluded.
  ///
  /// An excluded test is left off its tab, is not written into the calendar and
  /// raises no reminder, as one list rather than three. The
  /// [excludedActivityIds] are the upstream activity identifiers, so an
  /// excluded test stays excluded when the schedule is fetched again.
  ///
  /// With [persist] off, nothing is written to the local calendar and anything
  /// a previous import installed is removed. That is the state when the tests
  /// have a tab of their own and the user has not asked for them to also live
  /// in the calendar: the fetch still runs, so the interval and the retry
  /// behaviour are unchanged, it simply produces no calendar items.
  Future<GtcSyncState> synchronize({
    required String classCode,
    Set<String> excludedActivityIds = const {},
    bool persist = true,
  }) {
    final requestedClass = _validatedClassCode(classCode);
    final active = _activeSynchronization;
    if (active != null) {
      if (_activeClassCode == requestedClass) return active;
      return Future<GtcSyncState>.error(
        StateError(
          'A GTC synchronization for ${_activeClassCode ?? 'another class'} '
          'is already running.',
        ),
        StackTrace.current,
      );
    }

    late final Future<GtcSyncState> operation;
    _activeClassCode = requestedClass;
    operation =
        _performSynchronization(
          requestedClass,
          excludedActivityIds: excludedActivityIds,
          persist: persist,
        ).whenComplete(() {
          if (identical(_activeSynchronization, operation)) {
            _activeSynchronization = null;
            _activeClassCode = null;
          }
        });
    _activeSynchronization = operation;
    return operation;
  }

  /// Returns whether a synchronization is due for [classCode].
  ///
  /// A pending retry gates automatic checks until [GtcSyncState.nextRetry].
  /// With no pending retry, a class change, missing successful sync, or an
  /// elapsed interval makes the sync due.
  Future<bool> isDue({
    required String classCode,
    required int intervalMinutes,
    DateTime? now,
  }) async {
    final requestedClass = _validatedClassCode(classCode);
    if (intervalMinutes <= 0) {
      throw ArgumentError.value(
        intervalMinutes,
        'intervalMinutes',
        'Must be greater than zero.',
      );
    }

    final state = await getState();
    final current = now ?? _now();
    final currentMilliseconds = current.millisecondsSinceEpoch;

    // A pending retry gates automatic checks for every scope. A user-initiated
    // class change still starts immediately because the controller calls
    // `synchronize` directly rather than relying on this due check.
    final nextRetry = state.nextRetry;
    if (nextRetry != null) return currentMilliseconds >= nextRetry;

    if (state.activeScope != requestedClass) return true;

    final lastSuccess = state.lastSuccess;
    if (lastSuccess == null) return true;

    final elapsed = currentMilliseconds - lastSuccess;
    return elapsed >= intervalMinutes * Duration.millisecondsPerMinute;
  }

  /// Calculates the next retry time after [retryCount] prior failures.
  ///
  /// The backoff sequence is 1, 5, 15, and 60 minutes. Further failures keep
  /// using the final delay.
  DateTime calculateNextRetry(int retryCount, {DateTime? from}) {
    if (retryCount < 0) {
      throw ArgumentError.value(
        retryCount,
        'retryCount',
        'Must not be negative.',
      );
    }
    final index = retryCount >= retryBackoffMinutes.length
        ? retryBackoffMinutes.length - 1
        : retryCount;
    final delay = Duration(minutes: retryBackoffMinutes[index]);
    return (from ?? _now()).add(delay);
  }

  /// Releases resources owned by the configured client, when supported.
  void close() {
    if (client case final gtc.CloseableGtcScheduleClient closeable) {
      closeable.close();
    }
  }

  /// Removes every GTC-managed calendar item and clears GTC scheduler state.
  ///
  /// Calendar items without GTC provenance are never removed.
  Future<void> clear() async {
    if (_activeSynchronization != null) {
      throw StateError('A GTC synchronization is already running.');
    }

    await database.db.transaction((txn) async {
      await txn.delete(
        'calendarItems',
        where:
            'id IN (SELECT itemId FROM calendarItemSources WHERE source = ?)',
        whereArgs: const <Object?>[gtcSourceKey],
      );
      // Cascades normally remove these rows with their calendar items. The
      // explicit delete also keeps `clear()` correct on connections where
      // foreign-key enforcement is unavailable or was disabled externally.
      await txn.delete(
        'calendarItemSources',
        where: 'source = ?',
        whereArgs: const <Object?>[gtcSourceKey],
      );
      await txn.delete(
        'sourceSyncStates',
        where: 'source = ?',
        whereArgs: const <Object?>[gtcSourceKey],
      );
    });
  }

  Future<GtcSyncState> _performSynchronization(
    String requestedClass, {
    required Set<String> excludedActivityIds,
    required bool persist,
  }) async {
    final attemptedAt = _now().millisecondsSinceEpoch;
    final gtc.GtcSchedule schedule;
    try {
      schedule = await client.fetchSchedule(requestedClass);
      _validateSchedule(schedule, requestedClass);
    } catch (error, stackTrace) {
      await _recordFailure(attemptedAt, error);
      Error.throwWithStackTrace(error, stackTrace);
    }

    try {
      // A test the user excluded is taken out of the schedule before it reaches
      // the calendar. Anything a previous import installed for it then has no
      // entry to match, so it is deleted and the tests the user stopped
      // following do not linger in their calendar.
      final imported = excludedActivityIds.isEmpty
          ? schedule
          : gtc.GtcSchedule(
              clazz: schedule.clazz,
              items: schedule.items
                  .where(
                    (item) => !excludedActivityIds.contains(item.activity.id),
                  )
                  .toList(growable: false),
            );
      return await _applySchedule(
        requestedClass,
        imported,
        attemptedAt,
        persist: persist,
      );
    } catch (error, stackTrace) {
      await _recordFailure(attemptedAt, error);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  void _validateSchedule(gtc.GtcSchedule schedule, String requestedClass) {
    if (!schedule.isValid) {
      throw gtc.GtcParseException(
        'The GTC schedule did not pass structural validation.',
        classCode: requestedClass,
        validationError: schedule.validationError,
      );
    }
    if (schedule.classCode.trim() != requestedClass) {
      throw gtc.GtcParseException(
        'The GTC schedule class did not match the requested class.',
        classCode: requestedClass,
        validationError:
            'Expected $requestedClass, received ${schedule.classCode}.',
      );
    }

    final upstreamIds = <String>{};
    for (final item in schedule.items) {
      final upstreamId = item.upstreamId.trim();
      if (upstreamId.isEmpty) {
        throw gtc.GtcParseException(
          'The GTC schedule contained an activity without an identity.',
          classCode: requestedClass,
          validationError: 'Every scheduled activity must have a non-empty ID.',
        );
      }
      if (!upstreamIds.add(upstreamId)) {
        throw gtc.GtcParseException(
          'The GTC schedule contained duplicate activity identities.',
          classCode: requestedClass,
          validationError:
              'The activity ID "$upstreamId" occurs more than once.',
        );
      }
    }
  }

  Future<GtcSyncState> _applySchedule(
    String requestedClass,
    gtc.GtcSchedule schedule,
    int attemptedAt, {
    required bool persist,
  }) async {
    final successfulAt = _now().millisecondsSinceEpoch;
    final entries = schedule.items.map(_UpstreamEntry.fromItem).toList();

    late GtcSyncState result;
    await database.db.transaction((txn) async {
      await _deleteOrphanedProvenance(txn);

      if (!persist) {
        // The tests are read on a tab of their own, so nothing is written to
        // the local calendar. Anything a previous import installed is removed,
        // otherwise the tests would stay in the calendar after the user asked
        // for the tab to be the only place they appear.
        await txn.delete(
          'calendarItems',
          where:
              'id IN (SELECT itemId FROM calendarItemSources '
              'WHERE source = ?)',
          whereArgs: const <Object?>[gtcSourceKey],
        );
        await txn.delete(
          'calendarItemSources',
          where: 'source = ?',
          whereArgs: const <Object?>[gtcSourceKey],
        );
      } else {
        // A successful refresh represents exactly one active class. Remove any
        // entries left by another scope before applying the requested schedule.
        await _deleteOtherScopeItems(txn, requestedClass);
      }

      if (persist) {
        final existing = await _readScopeItems(txn, requestedClass);
        final used = <_ManagedItem>{};
        final matches = <_UpstreamEntry, _ManagedItem?>{};

        for (final entry in entries) {
          final match = _findMatch(entry, existing, used);
          if (match != null) used.add(match);
          matches[entry] = match;
        }

        for (final item in existing) {
          if (!used.contains(item)) {
            await txn.delete(
              'calendarItemSources',
              where: 'itemId = ? AND source = ? AND scope = ?',
              whereArgs: <Object?>[item.itemId, gtcSourceKey, requestedClass],
            );
            await txn.delete(
              'calendarItems',
              where: 'id = ?',
              whereArgs: <Object?>[item.itemId],
            );
          }
        }
        // Foreign keys normally remove provenance together with its calendar
        // item. Repeat the cleanup explicitly so a connection with foreign-key
        // enforcement disabled cannot retain a conflicting upstream identity.
        await _deleteOrphanedProvenance(txn);

        for (final entry in entries) {
          final existingItem = matches[entry];
          if (existingItem == null) {
            await _insertItem(txn, requestedClass, entry);
          } else {
            await _updateItem(txn, requestedClass, entry, existingItem);
          }
        }
      }

      await txn.insert('sourceSyncStates', <String, Object?>{
        'source': gtcSourceKey,
        'scope': requestedClass,
        'lastAttempt': attemptedAt,
        'lastSuccess': successfulAt,
        'retryCount': 0,
        'nextRetry': null,
        'lastError': null,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      result = GtcSyncState(
        activeScope: requestedClass,
        lastAttempt: attemptedAt,
        lastSuccess: successfulAt,
      );
    });
    return result;
  }

  Future<void> _recordFailure(int attemptedAt, Object error) async {
    await database.db.transaction((txn) async {
      final rows = await txn.query(
        'sourceSyncStates',
        where: 'source = ?',
        whereArgs: const <Object?>[gtcSourceKey],
        limit: 1,
      );
      final previous = rows.isEmpty ? null : rows.single;
      final activeScope = previous?['scope'] as String?;
      final lastSuccess = previous?['lastSuccess'] as int?;
      final previousRetryCount = previous?['retryCount'] as int? ?? 0;
      final retryCount = previousRetryCount + 1;
      final nextRetry = calculateNextRetry(
        previousRetryCount,
        from: _now(),
      ).millisecondsSinceEpoch;

      await txn.insert('sourceSyncStates', <String, Object?>{
        'source': gtcSourceKey,
        'scope': activeScope,
        'lastAttempt': attemptedAt,
        'lastSuccess': lastSuccess,
        'retryCount': retryCount,
        'nextRetry': nextRetry,
        'lastError': _describeError(error),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<_ManagedItem>> _readScopeItems(
    DatabaseExecutor txn,
    String scope,
  ) async {
    final rows = await txn.rawQuery(
      '''
      SELECT calendarItems.id AS itemId,
             calendarItems.name AS name,
             calendarItems.description AS description,
             calendarItems.location AS location,
             calendarItems.status AS status,
             calendarItems.category AS category,
             calendarItems.start AS start,
             calendarItems.end AS end,
             calendarItemSources.upstreamId AS upstreamId,
             calendarItemSources.snapshot AS snapshot
      FROM calendarItemSources
      INNER JOIN calendarItems ON calendarItems.id = calendarItemSources.itemId
      WHERE calendarItemSources.source = ? AND calendarItemSources.scope = ?
      ORDER BY calendarItemSources.upstreamId ASC
      ''',
      <Object?>[gtcSourceKey, scope],
    );
    return rows.map(_ManagedItem.fromRow).toList();
  }

  Future<void> _deleteOrphanedProvenance(DatabaseExecutor txn) async {
    await txn.delete(
      'calendarItemSources',
      where:
          'source = ? AND NOT EXISTS (SELECT 1 FROM calendarItems '
          'WHERE calendarItems.id = calendarItemSources.itemId)',
      whereArgs: const <Object?>[gtcSourceKey],
    );
  }

  Future<void> _deleteOtherScopeItems(
    DatabaseExecutor txn,
    String retainedScope,
  ) async {
    final rows = await txn.rawQuery(
      'SELECT itemId, scope FROM calendarItemSources '
      'WHERE source = ? AND scope != ?',
      <Object?>[gtcSourceKey, retainedScope],
    );
    for (final row in rows) {
      await txn.delete(
        'calendarItemSources',
        where: 'itemId = ? AND source = ? AND scope = ?',
        whereArgs: <Object?>[row['itemId'], gtcSourceKey, row['scope']],
      );
      await txn.delete(
        'calendarItems',
        where: 'id = ?',
        whereArgs: <Object?>[row['itemId']],
      );
    }
  }

  _ManagedItem? _findMatch(
    _UpstreamEntry entry,
    List<_ManagedItem> existing,
    Set<_ManagedItem> used,
  ) {
    for (final item in existing) {
      if (!used.contains(item) && item.upstreamId == entry.upstreamId) {
        return item;
      }
    }

    final candidates = existing
        .where(
          (item) =>
              !used.contains(item) &&
              item.snapshot?.activityId == entry.activityId,
        )
        .toList();
    if (candidates.isNotEmpty) {
      if (candidates.length == 1) return candidates.single;
      candidates.sort((left, right) {
        final leftDistance = _dateDistance(left.snapshot?.date, entry.date);
        final rightDistance = _dateDistance(right.snapshot?.date, entry.date);
        final comparison = leftDistance.compareTo(rightDistance);
        return comparison != 0
            ? comparison
            : left.upstreamId.compareTo(right.upstreamId);
      });
      return candidates.first;
    }

    // Older GTC activities without registration timestamps derive their
    // identity from schedule position. If such an activity moves, the
    // upstream identity changes even though its source values did not. Match
    // the unchanged source values so local edits and provenance survive.
    final contentCandidates = existing
        .where(
          (item) =>
              !used.contains(item) &&
              item.snapshot?.name == entry.name &&
              item.snapshot?.description == entry.description,
        )
        .toList();
    if (contentCandidates.isEmpty) return null;
    if (contentCandidates.length == 1) return contentCandidates.single;
    contentCandidates.sort((left, right) {
      final leftDistance = _dateDistance(left.snapshot?.date, entry.date);
      final rightDistance = _dateDistance(right.snapshot?.date, entry.date);
      final comparison = leftDistance.compareTo(rightDistance);
      return comparison != 0
          ? comparison
          : left.upstreamId.compareTo(right.upstreamId);
    });
    return contentCandidates.first;
  }

  Future<void> _insertItem(
    DatabaseExecutor txn,
    String scope,
    _UpstreamEntry entry, {
    String? name,
    String? description,
    String? location,
    String? status,
    CalendarItemCategory? category,
  }) async {
    final itemId = createUniqueUint8List();
    await txn.insert('calendarItems', <String, Object?>{
      'runtimeType': 'FixedCalendarItem',
      'id': itemId,
      'name': name ?? entry.name,
      'description': description ?? entry.description,
      'location': location ?? entry.location,
      'eventId': null,
      'start': entry.start.millisecondsSinceEpoch ~/ 1000,
      'end': entry.end.millisecondsSinceEpoch ~/ 1000,
      'status': status ?? entry.status,
      // The GTC schedule lists the examinations, so every imported item is an
      // exam.
      'category': entry.category.name,
      'repeatType': 'daily',
      'interval': 1,
      'variation': 0,
      'count': 0,
      'until': null,
      'exceptions': null,
    });
    await txn.insert('calendarItemSources', <String, Object?>{
      'itemId': itemId,
      'source': gtcSourceKey,
      'scope': scope,
      'upstreamId': entry.upstreamId,
      'snapshot': entry.snapshot,
    });
  }

  Future<void> _updateItem(
    DatabaseExecutor txn,
    String scope,
    _UpstreamEntry entry,
    _ManagedItem existing,
  ) async {
    final previous = existing.snapshot;
    final name = previous != null && previous.name == entry.name
        ? existing.name
        : entry.name;
    final description =
        previous != null && previous.description == entry.description
        ? existing.description
        : entry.description;
    final location = previous != null && previous.location == entry.location
        ? existing.location
        : entry.location;
    final status = previous != null && previous.status == entry.status
        ? existing.status
        : entry.status;
    // The category belongs to the import, not to the user, so it is rewritten
    // on every refresh. An event written before the category existed is
    // repaired by the next sync instead of staying uncategorised until its
    // date moves.
    final category = previous != null && previous.category == entry.category
        ? (existing.category ?? entry.category)
        : entry.category;
    final dateMoved = previous != null
        ? previous.date != entry.dateKey
        : !_isSameLocalDate(existing.start, entry.date);

    if (dateMoved) {
      await txn.delete(
        'calendarItemSources',
        where: 'itemId = ? AND source = ? AND scope = ?',
        whereArgs: <Object?>[existing.itemId, gtcSourceKey, scope],
      );
      await txn.delete(
        'calendarItems',
        where: 'id = ?',
        whereArgs: <Object?>[existing.itemId],
      );
      await _insertItem(
        txn,
        scope,
        entry,
        name: name,
        description: description,
        location: location,
        status: status,
        category: category,
      );
      return;
    }

    final preserveLocalDate = previous?.date == entry.dateKey;
    final start = preserveLocalDate
        ? (existing.start ?? entry.start)
        : entry.start;
    final end = preserveLocalDate ? (existing.end ?? entry.end) : entry.end;
    await txn.update(
      'calendarItems',
      <String, Object?>{
        'runtimeType': 'FixedCalendarItem',
        'name': name,
        'description': description,
        'location': location,
        'eventId': null,
        'start': start.millisecondsSinceEpoch ~/ 1000,
        'end': end.millisecondsSinceEpoch ~/ 1000,
        'status': status,
        'category': category.name,
        'repeatType': 'daily',
        'interval': 1,
        'variation': 0,
        'count': 0,
        'until': null,
        'exceptions': null,
      },
      where: 'id = ?',
      whereArgs: <Object?>[existing.itemId],
    );
    await txn.update(
      'calendarItemSources',
      <String, Object?>{
        'upstreamId': entry.upstreamId,
        'snapshot': entry.snapshot,
      },
      where: 'itemId = ? AND source = ? AND scope = ?',
      whereArgs: <Object?>[existing.itemId, gtcSourceKey, scope],
    );
  }

  static String _validatedClassCode(String classCode) {
    final normalized = classCode.trim();
    if (!gtc.isValidGtcClassCode(normalized)) {
      throw ArgumentError.value(
        classCode,
        'classCode',
        'Must contain only Unicode letters or numbers and be at most '
            '${gtc.maxGtcClassCodeLength} characters.',
      );
    }
    return normalized;
  }

  static String _describeError(Object error) {
    if (error case final gtc.GtcException exception) return exception.message;
    return error.toString();
  }
}

/// One test of the GTC schedule, as the tests tab shows it.
///
/// The upstream schedule carries no time of day, only the calendar date, so a
/// test is a whole-day entry: the tab lists the tests of a day rather than
/// placing them at an hour the way the lesson timetable does.
final class GtcTest {
  const GtcTest({
    required this.activityId,
    required this.upstreamId,
    required this.date,
    required this.name,
    required this.description,
    this.teacher,
  });

  /// Parsed identity of the activity upstream, stable while it keeps its
  /// registration timestamp. Used to key the excluded and muted choices.
  final String activityId;

  /// Identity of this occurrence, stable while it keeps its date.
  final String upstreamId;

  final DateTime date;
  final String name;
  final String description;

  /// Teacher reported for the test, when GTC supplies one.
  ///
  /// The smart matcher compares this with the lesson teacher, so a test written
  /// by a specific teacher is suggested with the lessons that teacher gives.
  final String? teacher;

  factory GtcTest.fromItem(gtc.GtcScheduleItem item) => GtcTest(
    activityId: item.activity.id,
    upstreamId: item.upstreamId,
    date: DateTime(item.date.year, item.date.month, item.date.day),
    name: item.activity.title,
    description: item.activity.buildDescription(),
    teacher: item.activity.teacher,
  );
}

/// Groups tests by their calendar date, oldest day first and oldest test first
/// within each day, so the tests tab reads as a plain list of days.
List<GtcTestDay> groupGtcTestsByDay(Iterable<GtcTest> tests) {
  final byDay = <DateTime, List<GtcTest>>{};
  for (final test in tests) {
    byDay.putIfAbsent(test.date, () => <GtcTest>[]).add(test);
  }
  return byDay.entries
      .map((entry) => GtcTestDay(date: entry.key, tests: entry.value))
      .toList()
    ..sort((left, right) => left.date.compareTo(right.date));
}

/// The tests of one day, oldest first within the day.
final class GtcTestDay {
  const GtcTestDay({required this.date, required this.tests});

  final DateTime date;
  final List<GtcTest> tests;
}

/// The days the tests tab lists, from the whole fetched timetable.
///
/// The upstream schedule carries no time of day, so a test is a whole-day
/// entry and a day is either ahead of the user or behind them. A day that is
/// over is left out unless the user chose to see what already happened, which
/// is what [showPast] records. Today is never left out: a test due today is
/// still ahead of them for the whole of the day.
List<GtcTestDay> visibleGtcTestDays(
  List<GtcTestDay> days, {
  required bool showPast,
  required DateTime now,
}) {
  if (showPast) return days;
  final today = DateTime(now.year, now.month, now.day);
  return days.where((day) => !day.date.isBefore(today)).toList();
}

final class _UpstreamEntry {
  const _UpstreamEntry({
    required this.activityId,
    required this.upstreamId,
    required this.date,
    required this.name,
    required this.description,
  });

  factory _UpstreamEntry.fromItem(gtc.GtcScheduleItem item) {
    final date = DateTime(item.date.year, item.date.month, item.date.day);
    final description = item.activity.buildDescription();
    return _UpstreamEntry(
      activityId: item.activity.id,
      upstreamId: item.upstreamId,
      date: date,
      name: item.activity.title,
      description: description,
    );
  }

  final String activityId;
  final String upstreamId;
  final DateTime date;
  final String name;
  final String description;

  /// The GTC schedule lists the examinations, so every imported entry is an
  /// exam.
  CalendarItemCategory get category => CalendarItemCategory.exam;

  String get location => 'GTC';

  String get status => 'confirmed';

  DateTime get start => DateTime(date.year, date.month, date.day);

  DateTime get end => DateTime(date.year, date.month, date.day, 23, 59);

  String get dateKey => _formatDate(date);

  String get snapshot => _GtcSnapshot(
    activityId: activityId,
    date: dateKey,
    name: name,
    description: description,
    location: location,
    status: status,
    category: category,
  ).encode();

  static String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

final class _GtcSnapshot {
  const _GtcSnapshot({
    required this.activityId,
    required this.date,
    required this.name,
    required this.description,
    required this.location,
    required this.status,
    this.category = CalendarItemCategory.exam,
  });

  static _GtcSnapshot? decode(String? value) {
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map) return null;
      final json = Map<String, dynamic>.from(decoded);
      final version = json['version'];
      if (version != 1 && version != GtcService.snapshotVersion) return null;
      final activityId = json['activityId'];
      final date = json['date'];
      final name = json['name'];
      final description = json['description'];
      if (activityId is! String ||
          date is! String ||
          name is! String ||
          description is! String) {
        return null;
      }

      final location = version == 1 ? 'GTC' : json['location'];
      final status = version == 1 ? 'confirmed' : json['status'];
      if (location is! String || status is! String) return null;

      // A snapshot written before the category existed describes an exam,
      // because the GTC import only ever carried examinations.
      final category = json['category'] is String
          ? _decodeCategory(json['category'])
          : CalendarItemCategory.exam;

      return _GtcSnapshot(
        activityId: activityId,
        date: date,
        name: name,
        description: description,
        location: location,
        status: status,
        category: category,
      );
    } on FormatException {
      return null;
    }
  }

  final String activityId;
  final String date;
  final String name;
  final String description;
  final String location;
  final String status;

  /// The category this entry belongs to.
  final CalendarItemCategory category;

  String encode() => jsonEncode(<String, Object?>{
    'version': GtcService.snapshotVersion,
    'activityId': activityId,
    'date': date,
    'name': name,
    'description': description,
    'location': location,
    'status': status,
    'category': category.name,
  });
}

final class _ManagedItem {
  const _ManagedItem({
    required this.itemId,
    required this.name,
    required this.description,
    required this.location,
    required this.status,
    required this.start,
    required this.end,
    required this.upstreamId,
    required this.snapshot,
    this.category,
  });

  factory _ManagedItem.fromRow(Map<String, Object?> row) {
    final startSeconds = row['start'] as int?;
    final endSeconds = row['end'] as int?;
    return _ManagedItem(
      itemId: row['itemId']! as Uint8List,
      name: row['name']! as String,
      description: row['description']! as String,
      location: row['location']! as String,
      status: row['status']! as String,
      start: startSeconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(startSeconds * 1000),
      end: endSeconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(endSeconds * 1000),
      upstreamId: row['upstreamId']! as String,
      snapshot: _GtcSnapshot.decode(row['snapshot'] as String?),
      category: row['category'] is String
          ? _decodeCategory(row['category'])
          : null,
    );
  }

  final Uint8List itemId;
  final String name;
  final String description;
  final String location;
  final String status;
  final DateTime? start;
  final DateTime? end;
  final String upstreamId;
  final _GtcSnapshot? snapshot;

  /// The category currently stored for this item, or null when the column is
  /// absent from the row.
  final CalendarItemCategory? category;
}

bool _isSameLocalDate(DateTime? left, DateTime right) =>
    left != null &&
    left.year == right.year &&
    left.month == right.month &&
    left.day == right.day;

int _dateDistance(String? left, DateTime right) {
  if (left == null) return 1 << 30;
  final parsed = DateTime.tryParse(left);
  if (parsed == null) return 1 << 30;
  return parsed.difference(right).inDays.abs();
}

/// Reads a stored category, falling back to no category for a value this build
/// does not know.
CalendarItemCategory _decodeCategory(Object? value) {
  if (value is! String) return CalendarItemCategory.none;
  for (final category in CalendarItemCategory.values) {
    if (category.name == value) return category;
  }
  return CalendarItemCategory.none;
}
