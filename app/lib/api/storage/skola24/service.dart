import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flow/api/storage/skola24/constants.dart';
import 'package:flow/api/storage/skola24/selection.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:sqflite_common/sqlite_api.dart';

/// Persisted synchronization state for the active Skola24 selection.
final class Skola24SyncState {
  const Skola24SyncState({
    this.activeScope,
    this.lastAttempt,
    this.lastSuccess,
    this.retryCount = 0,
    this.nextRetry,
    this.lastError,
  });

  /// Selection whose schedule is currently installed in the local calendar.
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

  DateTime? get lastAttemptDate => _dateTime(lastAttempt);

  DateTime? get lastSuccessDate => _dateTime(lastSuccess);

  DateTime? get nextRetryDate => _dateTime(nextRetry);

  bool get hasSuccessfulSync => lastSuccess != null;

  Skola24SyncState copyWith({
    Object? activeScope = _notSet,
    Object? lastAttempt = _notSet,
    Object? lastSuccess = _notSet,
    int? retryCount,
    Object? nextRetry = _notSet,
    Object? lastError = _notSet,
  }) {
    return Skola24SyncState(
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

/// One lesson of the Skola24 timetable, as the schedule tab shows it.
///
/// This is the upstream schedule itself, not a local calendar item: the lesson
/// exists here without anything being written to the local calendar. The
/// upstream identity is carried along so reminders attached to a lesson survive
/// a re-fetch, which is what lets the schedule be read without importing it.
final class Skola24ScheduleLesson {
  const Skola24ScheduleLesson({
    required this.lessonGuid,
    required this.upstreamId,
    required this.name,
    required this.description,
    required this.location,
    required this.start,
    required this.end,
    this.color,
  });

  static Skola24ScheduleLesson fromEntry(_UpstreamEntry entry) =>
      Skola24ScheduleLesson(
        lessonGuid: entry.lessonGuid,
        upstreamId: entry.upstreamId,
        name: entry.name,
        description: entry.description,
        location: entry.location,
        start: entry.start,
        end: entry.end,
        color: entry.color,
      );

  /// Stable identity of the lesson in the upstream system.
  final String lessonGuid;

  /// Identity of this occurrence, stable while the lesson keeps its date.
  final String upstreamId;

  final String name;
  final String description;

  /// Room or location, when the school publishes one.
  final String location;

  final DateTime start;
  final DateTime end;

  /// Colour of the subject on the school's own timetable, as `#RRGGBB`.
  final String? color;
}

/// One calendar item imported from Skola24.
final class Skola24ManagedItem {
  const Skola24ManagedItem({
    required this.itemId,
    required this.name,
    required this.start,
    required this.scope,
    required this.lessonGuid,
  });

  final Uint8List itemId;
  final String name;
  final DateTime start;
  final String scope;

  /// Upstream identity of the lesson this item was imported from.
  ///
  /// Carried so reminders can be chosen per lesson, which is a question about
  /// the lesson rather than about one of its occurrences. Rows written before
  /// the snapshot existed hold an unknown guid, which never matches a choice
  /// the user has made and so falls back to the "every lesson" behaviour.
  final String lessonGuid;

  /// Base64 identifier that links [Alarm]s to this item.
  String get alarmEventId => base64Encode(itemId);

  static Skola24ManagedItem fromRow(Map<String, Object?> row) =>
      Skola24ManagedItem(
        itemId: row['itemId'] as Uint8List,
        name: (row['name'] as String?) ?? '',
        start: DateTime.fromMillisecondsSinceEpoch(
          ((row['start'] as int?) ?? 0) * 1000,
        ),
        scope: (row['scope'] as String?) ?? '',
        lessonGuid:
            _Skola24Snapshot.decode(row['snapshot'] as String?)?.lessonGuid ??
            '',
      );
}

/// Synchronizes Skola24 schedules into source-managed local calendar items.
///
/// Network access and schedule validation happen before the local database
/// transaction starts. A successful schedule is applied in one transaction so
/// that the active selection, its calendar items, and their provenance cannot
/// be observed in a partially updated state.
final class Skola24Service {
  Skola24Service(
    this.database, {
    required this.client,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Retry delays, in minutes, for consecutive failures.
  static const List<int> retryBackoffMinutes = <int>[1, 5, 15, 60];

  /// Version of the JSON snapshot stored with each managed item.
  static const int snapshotVersion = 1;

  final DatabaseService database;

  /// Client used to fetch classes and schedules.
  final skola24.Skola24ScheduleClient client;

  final DateTime Function() _now;

  Future<Skola24SyncState>? _activeSynchronization;

  /// Lessons of the most recent successful fetch, whether or not they were
  /// installed as calendar items.
  ///
  /// The schedule tab can show the timetable without importing it, and
  /// reminders need the same lessons. Both read this, so one fetch serves both
  /// instead of calling the API twice per synchronization.
  List<Skola24ScheduleLesson> _lastSchedule = const [];

  /// [ _lastSchedule], or an empty list before the first successful fetch.
  List<Skola24ScheduleLesson> get lastSchedule => _lastSchedule;
  String? _activeScope;

  /// Fetches the classes offered by the school.
  Future<List<skola24.Skola24Class>> fetchClasses() async {
    final scope = await _resolveScope();
    final unit = await _resolveUnit(scope);
    final classes = await client.fetchClasses(
      scope,
      skola24Host,
      unit.unitGuid,
    );
    return List<skola24.Skola24Class>.unmodifiable(classes);
  }

  /// Every calendar item currently imported from Skola24, for alarm
  /// management.
  Future<List<Skola24ManagedItem>> managedItems({String? scope}) async {
    final activeScope = scope ?? await getActiveScope();
    if (activeScope == null || activeScope.isEmpty) return const [];
    final rows = await database.db.rawQuery(
      '''
      SELECT calendarItems.id AS itemId,
             calendarItems.name AS name,
             calendarItems.start AS start,
             calendarItemSources.scope AS scope,
             calendarItemSources.snapshot AS snapshot
      FROM calendarItemSources
      INNER JOIN calendarItems ON calendarItems.id = calendarItemSources.itemId
      WHERE calendarItemSources.source = ? AND calendarItemSources.scope = ?
      ORDER BY calendarItems.start ASC
      ''',
      <Object?>[skola24SourceKey, activeScope],
    );
    return rows.map(Skola24ManagedItem.fromRow).toList(growable: false);
  }

  /// The scope of the selection that is currently installed.
  Future<String?> getActiveScope() async {
    final rows = await database.db.query(
      'sourceSyncStates',
      columns: const ['scope'],
      where: 'source = ?',
      whereArgs: const <Object?>[skola24SourceKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['scope'] as String?;
  }

  /// Gets the scheduler state for the active Skola24 selection.
  Future<Skola24SyncState> getState() async {
    final rows = await database.db.query(
      'sourceSyncStates',
      where: 'source = ?',
      whereArgs: const <Object?>[skola24SourceKey],
      limit: 1,
    );
    if (rows.isEmpty) return const Skola24SyncState();
    final row = rows.single;
    return Skola24SyncState(
      activeScope: row['scope'] as String?,
      lastAttempt: row['lastAttempt'] as int?,
      lastSuccess: row['lastSuccess'] as int?,
      retryCount: row['retryCount'] as int? ?? 0,
      nextRetry: row['nextRetry'] as int?,
      lastError: row['lastError'] as String?,
    );
  }

  /// Fetches, validates, and installs the schedule for [selection].
  ///
  /// Calls for the same selection share the active operation. A call for a
  /// different selection is rejected while another synchronization is running
  /// so that two schedules cannot be applied concurrently.
  /// Runs a synchronization, optionally skipping lessons the user excluded.
  ///
  /// A lesson the user hid is excluded three ways at once: it is left off the
  /// schedule tab, it is not written into the local calendar, and it raises no
  /// reminder. The [excludedLessonGuids] are the upstream lesson identifiers, so
  /// a hidden lesson stays hidden when the timetable is fetched again even
  /// though every occurrence has a new date.
  Future<Skola24SyncState> synchronize({
    required Skola24Selection selection,
    int weeksAhead = skola24DefaultWeeksAhead,
    int weeksBehind = skola24DefaultWeeksBehind,
    bool persist = true,
    Set<String> excludedLessonGuids = const {},
  }) {
    final requestedScope = _validatedScope(selection.scope);
    final active = _activeSynchronization;
    if (active != null) {
      if (_activeScope == requestedScope) return active;
      return Future<Skola24SyncState>.error(
        StateError(
          'A Skola24 synchronization for ${_activeScope ?? 'another selection'} '
          'is already running.',
        ),
        StackTrace.current,
      );
    }

    late final Future<Skola24SyncState> operation;
    _activeScope = requestedScope;
    operation =
        _performSynchronization(
          selection,
          requestedScope,
          weeksAhead: weeksAhead,
          weeksBehind: weeksBehind,
          persist: persist,
          excludedLessonGuids: excludedLessonGuids,
        ).whenComplete(() {
          if (identical(_activeSynchronization, operation)) {
            _activeSynchronization = null;
            _activeScope = null;
          }
        });
    _activeSynchronization = operation;
    return operation;
  }

  /// Fetches the schedule of [selection] for the week range around today,
  /// without writing anything to the local calendar.
  ///
  /// This is what the dedicated schedule tab shows, so the timetable can be
  /// read without the lessons being installed as ordinary calendar items.
  /// The returned lessons carry the stable upstream identity of each entry, so
  /// reminders attached to them survive a re-fetch.
  Future<List<Skola24ScheduleLesson>> fetchSchedule({
    required Skola24Selection selection,
    int weeksAhead = skola24DefaultWeeksAhead,
    int weeksBehind = skola24DefaultWeeksBehind,
  }) async {
    final entries = await _fetchEntries(
      selection,
      weeksAhead: weeksAhead,
      weeksBehind: weeksBehind,
    );
    final lessons = List<Skola24ScheduleLesson>.unmodifiable(
      entries.map(Skola24ScheduleLesson.fromEntry),
    );
    // The schedule tab reads this through [lastSchedule], and so do the
    // reminders when the lessons are not installed as calendar items. Leaving
    // it empty meant a tab refresh never fed the reminders, and the cache the
    // schedule tab consults could never be filled from here at all.
    _lastSchedule = lessons;
    return lessons;
  }

  /// Returns whether a synchronization is due for [scope].
  ///
  /// A pending retry gates automatic checks until
  /// [Skola24SyncState.nextRetry]. With no pending retry, a selection change,
  /// missing successful sync, or an elapsed interval makes the sync due.
  Future<bool> isDue({
    required String scope,
    required int intervalMinutes,
    DateTime? now,
  }) async {
    final requestedScope = _validatedScope(scope);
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

    final nextRetry = state.nextRetry;
    if (nextRetry != null) return currentMilliseconds >= nextRetry;

    if (state.activeScope != requestedScope) return true;

    final lastSuccess = state.lastSuccess;
    if (lastSuccess == null) return true;

    final elapsed = currentMilliseconds - lastSuccess;
    return elapsed >= intervalMinutes * Duration.millisecondsPerMinute;
  }

  /// Calculates the next retry time after [retryCount] prior failures.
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
    if (client case final skola24.CloseableSkola24ScheduleClient closeable) {
      closeable.close();
    }
  }

  /// Removes every Skola24-managed calendar item and clears the scheduler
  /// state.
  Future<void> clear() async {
    if (_activeSynchronization != null) {
      throw StateError('A Skola24 synchronization is already running.');
    }

    await database.db.transaction((txn) async {
      await txn.delete(
        'calendarItems',
        where:
            'id IN (SELECT itemId FROM calendarItemSources WHERE source = ?)',
        whereArgs: const <Object?>[skola24SourceKey],
      );
      await txn.delete(
        'calendarItemSources',
        where: 'source = ?',
        whereArgs: const <Object?>[skola24SourceKey],
      );
      await txn.delete(
        'sourceSyncStates',
        where: 'source = ?',
        whereArgs: const <Object?>[skola24SourceKey],
      );
    });
  }

  /// Reads the API scope from the widget page.
  Future<String> _resolveScope() =>
      client.fetchScope(skola24Host, skola24SchoolName);

  /// Resolves the guid of the school unit.
  ///
  /// The unit guid is stable for the school, so it is read from the API on
  /// every import rather than being stored in the settings. A proxy client
  /// holds the school configuration itself and does not expose the unit, so
  /// an empty list is accepted for it.
  Future<skola24.Skola24School> _resolveUnit(String scope) async {
    final units = await client.fetchUnits(scope, skola24Host);
    if (units.isEmpty) {
      if (_holdsSchoolConfiguration) {
        return const skola24.Skola24School(unitGuid: '', unitId: '');
      }
      throw const skola24.Skola24Exception(
        'Skola24 did not return a unit for the school.',
      );
    }
    return units.first;
  }

  /// The school year that covers [date].
  ///
  /// A proxy client holds the school configuration itself and does not expose
  /// the school years, so an empty list is accepted for it.
  Future<skola24.Skola24SchoolYear> _resolveSchoolYear(
    String scope,
    DateTime date,
  ) async {
    final years = await client.fetchSchoolYears(scope, skola24Host);
    if (years.isEmpty) {
      if (_holdsSchoolConfiguration) {
        return const skola24.Skola24SchoolYear(guid: '', name: '');
      }
      throw const skola24.Skola24Exception(
        'Skola24 did not return an active school year.',
      );
    }
    for (final year in years) {
      final from = year.from;
      final to = year.to;
      if (from != null &&
          to != null &&
          !date.isBefore(from) &&
          !date.isAfter(to)) {
        return year;
      }
    }
    return years.first;
  }

  /// Whether the configured client resolves the school configuration itself.
  ///
  /// A proxy client holds the scope, the unit, and the school year, so the
  /// import must not require them.
  bool get _holdsSchoolConfiguration => client.resolvesSchoolConfiguration;

  Future<Skola24SyncState> _performSynchronization(
    Skola24Selection selection,
    String requestedScope, {
    required int weeksAhead,
    required int weeksBehind,
    required bool persist,
    required Set<String> excludedLessonGuids,
  }) async {
    final attemptedAt = _now().millisecondsSinceEpoch;
    final List<_UpstreamEntry> entries;
    try {
      entries = await _fetchEntries(
        selection,
        weeksAhead: weeksAhead,
        weeksBehind: weeksBehind,
      );
      _validateEntries(entries);
      // Kept so the schedule tab and the reminders can read the same fetch
      // without asking the API again. This one keeps every lesson, hidden ones
      // included, so a lesson the user shows again appears without waiting for
      // the next fetch.
      _lastSchedule = List<Skola24ScheduleLesson>.unmodifiable(
        entries.map(Skola24ScheduleLesson.fromEntry),
      );
    } catch (error, stackTrace) {
      await _recordFailure(attemptedAt, error);
      Error.throwWithStackTrace(error, stackTrace);
    }

    try {
      // A lesson the user hid is taken out of the timetable before it reaches
      // the calendar. Anything a previous import installed for it then has no
      // entry to match, so the loop below deletes it and the lessons the user
      // stopped following do not linger in their calendar.
      final imported = excludedLessonGuids.isEmpty
          ? entries
          : entries
                .where(
                  (entry) => !excludedLessonGuids.contains(entry.lessonGuid),
                )
                .toList();
      // When the lessons are only shown on the schedule tab, nothing is
      // written to the local calendar; the fetch above is still what makes the
      // synchronization report success or failure.
      return await _applySchedule(
        requestedScope,
        imported,
        attemptedAt,
        persist: persist,
      );
    } catch (error, stackTrace) {
      await _recordFailure(attemptedAt, error);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<List<_UpstreamEntry>> _fetchEntries(
    Skola24Selection selection, {
    required int weeksAhead,
    required int weeksBehind,
  }) async {
    final today = _now();
    final from = today.subtract(Duration(days: 7 * weeksBehind));
    final to = today.add(Duration(days: 7 * weeksAhead));

    // The direct client needs the session scope, the school unit, and the
    // school year. The proxy client holds that configuration itself, so it
    // does not expose them.
    final apiScope = await _resolveScope();
    final unit = await _resolveUnit(apiScope);
    final schoolYear = await _resolveSchoolYear(apiScope, today);

    final String upstreamSelection;
    final skola24.Skola24SelectionType selectionType;
    if (selection.kind == Skola24SelectionKind.class_) {
      final guid = selection.classGuid;
      if (guid == null || guid.isEmpty) {
        throw const skola24.Skola24Exception(
          'The Skola24 class selection has no guid.',
        );
      }
      upstreamSelection = guid;
      selectionType = skola24.Skola24SelectionType.classGuid;
    } else {
      upstreamSelection = await client.fetchPersonSignature(
        apiScope,
        selection.scope,
      );
      selectionType = skola24.Skola24SelectionType.person;
    }

    final result = await client.fetchLessonsInRange(
      scope: apiScope,
      host: skola24Host,
      unitGuid: unit.unitGuid,
      schoolYearGuid: schoolYear.guid,
      selectionType: selectionType,
      selection: upstreamSelection,
      from: from,
      to: to,
    );

    if (result.validationMessages.isNotEmpty) {
      throw skola24.Skola24Exception(result.validationMessages.join(' '));
    }

    final entries = <_UpstreamEntry>[];
    for (final lesson in result.lessons) {
      if (skola24.isSkola24NonLesson(lesson)) continue;
      entries.add(_UpstreamEntry.fromLesson(lesson));
    }
    return entries;
  }

  void _validateEntries(List<_UpstreamEntry> entries) {
    final upstreamIds = <String>{};
    for (final entry in entries) {
      final upstreamId = entry.upstreamId.trim();
      if (upstreamId.isEmpty) {
        throw const skola24.Skola24Exception(
          'The Skola24 schedule contained a lesson without an identity.',
        );
      }
      if (!upstreamIds.add(upstreamId)) {
        throw skola24.Skola24Exception(
          'The Skola24 schedule contained duplicate lesson identities.',
        );
      }
    }
  }

  Future<Skola24SyncState> _applySchedule(
    String requestedScope,
    List<_UpstreamEntry> entries,
    int attemptedAt, {
    required bool persist,
  }) async {
    final successfulAt = _now().millisecondsSinceEpoch;

    late Skola24SyncState result;
    await database.db.transaction((txn) async {
      await _deleteOrphanedProvenance(txn);

      if (!persist) {
        // The schedule is read on its own tab, so the local calendar is left
        // untouched. Anything a previous import installed for this selection
        // is removed, otherwise the lessons would stay in the calendar after
        // the user turned the import off.
        // The calendar items are deleted before the provenance rows that identify
        // them, because the subquery below reads those rows.
        await txn.delete(
          'calendarItems',
          where:
              'id IN (SELECT itemId FROM calendarItemSources '
              'WHERE source = ?)',
          whereArgs: const <Object?>[skola24SourceKey],
        );
        await txn.delete(
          'calendarItemSources',
          where: 'source = ?',
          whereArgs: const <Object?>[skola24SourceKey],
        );
      } else {
        await _deleteOtherScopeItems(txn, requestedScope);
      }

      final existing = persist
          ? await _readScopeItems(txn, requestedScope)
          : const <_ManagedItem>[];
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
            whereArgs: <Object?>[item.itemId, skola24SourceKey, requestedScope],
          );
          await txn.delete(
            'calendarItems',
            where: 'id = ?',
            whereArgs: <Object?>[item.itemId],
          );
        }
      }
      await _deleteOrphanedProvenance(txn);

      // Without an import there are no local items to create or update; the
      // schedule state above is still written so the interval and the retry
      // behaviour are unchanged.
      if (persist) {
        for (final entry in entries) {
          final existingItem = matches[entry];
          if (existingItem == null) {
            await _insertItem(txn, requestedScope, entry);
          } else {
            await _updateItem(txn, requestedScope, entry, existingItem);
          }
        }
      }

      await txn.insert('sourceSyncStates', <String, Object?>{
        'source': skola24SourceKey,
        'scope': requestedScope,
        'lastAttempt': attemptedAt,
        'lastSuccess': successfulAt,
        'retryCount': 0,
        'nextRetry': null,
        'lastError': null,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      result = Skola24SyncState(
        activeScope: requestedScope,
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
        whereArgs: const <Object?>[skola24SourceKey],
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
        'source': skola24SourceKey,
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
             calendarItems.color AS color,
             calendarItems.start AS start,
             calendarItems.end AS end,
             calendarItemSources.upstreamId AS upstreamId,
             calendarItemSources.snapshot AS snapshot
      FROM calendarItemSources
      INNER JOIN calendarItems ON calendarItems.id = calendarItemSources.itemId
      WHERE calendarItemSources.source = ? AND calendarItemSources.scope = ?
      ORDER BY calendarItemSources.upstreamId ASC
      ''',
      <Object?>[skola24SourceKey, scope],
    );
    return rows.map(_ManagedItem.fromRow).toList();
  }

  Future<void> _deleteOrphanedProvenance(DatabaseExecutor txn) async {
    await txn.delete(
      'calendarItemSources',
      where:
          'source = ? AND NOT EXISTS (SELECT 1 FROM calendarItems '
          'WHERE calendarItems.id = calendarItemSources.itemId)',
      whereArgs: const <Object?>[skola24SourceKey],
    );
  }

  Future<void> _deleteOtherScopeItems(
    DatabaseExecutor txn,
    String retainedScope,
  ) async {
    final rows = await txn.rawQuery(
      'SELECT itemId, scope FROM calendarItemSources '
      'WHERE source = ? AND scope != ?',
      <Object?>[skola24SourceKey, retainedScope],
    );
    for (final row in rows) {
      await txn.delete(
        'calendarItemSources',
        where: 'itemId = ? AND source = ? AND scope = ?',
        whereArgs: <Object?>[row['itemId'], skola24SourceKey, row['scope']],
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

    // The same lesson can occur on several days of a week. The upstream
    // identity is stable, but an entry that changed its weekday keeps its
    // identity while its date changes. Match on the identity and then on the
    // closest date so that a moved lesson keeps its local edits.
    final candidates = existing
        .where(
          (item) =>
              !used.contains(item) &&
              item.snapshot?.lessonGuid == entry.lessonGuid,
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

    final contentCandidates = existing
        .where(
          (item) =>
              !used.contains(item) &&
              item.snapshot?.name == entry.name &&
              item.snapshot?.description == entry.description &&
              item.snapshot?.startTime == entry.startTime &&
              item.snapshot?.endTime == entry.endTime,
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
    String? color,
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
      // The Skola24 timetable lists the lessons, so every imported item is a
      // lesson.
      'category': CalendarItemCategory.lesson.name,
      'color': color ?? entry.color,
      'repeatType': 'daily',
      'interval': 1,
      'variation': 0,
      'count': 0,
      'until': null,
      'exceptions': null,
    });
    await txn.insert('calendarItemSources', <String, Object?>{
      'itemId': itemId,
      'source': skola24SourceKey,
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
    // A colour the user picked is kept as long as the upstream colour did not
    // change, exactly like the other reconciled fields.
    final color = previous != null && previous.color == entry.color
        ? existing.color
        : entry.color;
    final dateMoved = previous != null
        ? previous.date != entry.dateKey
        : !_isSameLocalDate(existing.start, entry.date);

    if (dateMoved) {
      await txn.delete(
        'calendarItemSources',
        where: 'itemId = ? AND source = ? AND scope = ?',
        whereArgs: <Object?>[existing.itemId, skola24SourceKey, scope],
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
        color: color,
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
        'category': CalendarItemCategory.lesson.name,
        'color': color,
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
      whereArgs: <Object?>[existing.itemId, skola24SourceKey, scope],
    );
  }

  static String _validatedScope(String scope) {
    final normalized = scope.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(scope, 'scope', 'Must not be empty.');
    }
    if (normalized.runes.length > 128) {
      throw ArgumentError.value(
        scope,
        'scope',
        'Must be at most 128 characters.',
      );
    }
    return normalized;
  }

  static String _describeError(Object error) {
    if (error case final skola24.Skola24Exception exception) {
      return exception.message;
    }
    return error.toString();
  }
}

/// One lesson prepared for storage in the local calendar.
final class _UpstreamEntry {
  const _UpstreamEntry({
    required this.lessonGuid,
    required this.upstreamId,
    required this.date,
    required this.name,
    required this.description,
    required this.location,
    required this.status,
    required this.start,
    required this.end,
    required this.startTime,
    required this.endTime,
    this.color,
  });

  factory _UpstreamEntry.fromLesson(skola24.Skola24Lesson lesson) {
    final date = DateTime(
      lesson.start.year,
      lesson.start.month,
      lesson.start.day,
    );
    final name = lesson.name ?? '';
    final description = _buildDescription(lesson);
    return _UpstreamEntry(
      lessonGuid: lesson.guidId,
      upstreamId: '${lesson.guidId}@${_formatDate(date)}',
      date: date,
      name: name,
      description: description,
      location: lesson.location ?? '',
      status: 'confirmed',
      start: lesson.start,
      end: lesson.end,
      startTime: _formatTime(lesson.start),
      endTime: _formatTime(lesson.end),
      color: lesson.color,
    );
  }

  final String lessonGuid;
  final String upstreamId;
  final DateTime date;
  final String name;
  final String description;
  final String location;
  final String status;
  final DateTime start;
  final DateTime end;
  final String startTime;
  final String endTime;
  final String? color;

  String get dateKey => _formatDate(date);

  String get snapshot => _Skola24Snapshot(
    lessonGuid: lessonGuid,
    date: dateKey,
    name: name,
    description: description,
    location: location,
    status: status,
    startTime: startTime,
    endTime: endTime,
    color: color,
  ).encode();

  /// Builds the description of an imported lesson.
  ///
  /// The teacher and the room are listed on their own lines when the school
  /// provided them.
  static String _buildDescription(skola24.Skola24Lesson lesson) {
    final lines = <String>[];
    final teacher = lesson.teacher;
    final location = lesson.location;
    if (teacher != null && teacher.isNotEmpty) lines.add(teacher);
    if (location != null && location.isNotEmpty) lines.add(location);
    return lines.join('\n');
  }

  static String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

/// The source values of an imported lesson.
///
/// The snapshot lets the importer tell a local edit apart from an upstream
/// change. A field whose upstream value did not change keeps the local value.
final class _Skola24Snapshot {
  const _Skola24Snapshot({
    required this.lessonGuid,
    required this.date,
    required this.name,
    required this.description,
    required this.location,
    required this.status,
    required this.startTime,
    required this.endTime,
    this.color,
  });

  static _Skola24Snapshot? decode(String? value) {
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map) return null;
      final json = Map<String, dynamic>.from(decoded);
      if (json['version'] != Skola24Service.snapshotVersion) return null;
      final lessonGuid = json['lessonGuid'];
      final date = json['date'];
      final name = json['name'];
      final description = json['description'];
      final location = json['location'];
      final status = json['status'];
      final startTime = json['startTime'];
      final endTime = json['endTime'];
      final color = json['color'];
      if (lessonGuid is! String ||
          date is! String ||
          name is! String ||
          description is! String ||
          location is! String ||
          status is! String ||
          startTime is! String ||
          endTime is! String) {
        return null;
      }
      return _Skola24Snapshot(
        lessonGuid: lessonGuid,
        date: date,
        name: name,
        description: description,
        location: location,
        status: status,
        startTime: startTime,
        endTime: endTime,
        // A snapshot written before the colour existed simply has none.
        color: color is String ? color : null,
      );
    } on FormatException {
      return null;
    }
  }

  final String lessonGuid;
  final String date;
  final String name;
  final String description;
  final String location;
  final String status;
  final String startTime;
  final String endTime;
  final String? color;

  String encode() => jsonEncode(<String, Object?>{
    'version': Skola24Service.snapshotVersion,
    'lessonGuid': lessonGuid,
    'date': date,
    'name': name,
    'description': description,
    'location': location,
    'status': status,
    'startTime': startTime,
    'endTime': endTime,
    'color': color,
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
    this.color,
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
      snapshot: _Skola24Snapshot.decode(row['snapshot'] as String?),
      color: row['color'] as String?,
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
  final _Skola24Snapshot? snapshot;
  final String? color;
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
