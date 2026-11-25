import 'dart:typed_data';

import 'package:sqflite_common/sqlite_api.dart';

import '../../../services/database.dart';

/// Records the relationship between a local calendar item and a remote
/// source. The provenance row is removed automatically when the calendar item
/// is deleted.
class CalendarItemSourceConnector with TableService {
  static const String tableName = 'calendarItemSources';

  @override
  Future<void> create(DatabaseExecutor db, [String name = tableName]) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $name (
        itemId BLOB(16) NOT NULL PRIMARY KEY,
        source TEXT NOT NULL,
        scope TEXT NOT NULL,
        upstreamId TEXT NOT NULL,
        snapshot TEXT,
        FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
        UNIQUE (source, scope, upstreamId)
      )
    ''');
  }

  Future<List<CalendarItemSourceRecord>> getItems(
    DatabaseExecutor db, {
    required String source,
    String? scope,
  }) async {
    final where = scope == null
        ? 'source = ?'
        : 'source = ? AND scope = ?';
    final args = scope == null ? [source] : [source, scope];
    final rows = await db.query(
      tableName,
      where: where,
      whereArgs: args,
      orderBy: 'itemId ASC',
    );
    return rows.map(CalendarItemSourceRecord.fromRow).toList();
  }

  Future<CalendarItemSourceRecord?> getByUpstreamId(
    DatabaseExecutor db, {
    required String source,
    required String scope,
    required String upstreamId,
  }) async {
    final rows = await db.query(
      tableName,
      where: 'source = ? AND scope = ? AND upstreamId = ?',
      whereArgs: [source, scope, upstreamId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return CalendarItemSourceRecord.fromRow(rows.first);
  }

  Future<void> upsert(
    DatabaseExecutor db, {
    required Uint8List itemId,
    required String source,
    required String scope,
    required String upstreamId,
    String? snapshot,
  }) async {
    await db.insert(
      tableName,
      {
        'itemId': itemId,
        'source': source,
        'scope': scope,
        'upstreamId': upstreamId,
        'snapshot': snapshot,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> delete(
    DatabaseExecutor db, {
    required Uint8List itemId,
    required String source,
    required String scope,
  }) {
    return db.delete(
      tableName,
      where: 'itemId = ? AND source = ? AND scope = ?',
      whereArgs: [itemId, source, scope],
    );
  }
}

class CalendarItemSourceRecord {
  final Uint8List itemId;
  final String source;
  final String scope;
  final String upstreamId;
  final String? snapshot;

  const CalendarItemSourceRecord({
    required this.itemId,
    required this.source,
    required this.scope,
    required this.upstreamId,
    this.snapshot,
  });

  factory CalendarItemSourceRecord.fromRow(Map<String, Object?> row) {
    return CalendarItemSourceRecord(
      itemId: row['itemId']! as Uint8List,
      source: row['source']! as String,
      scope: row['scope']! as String,
      upstreamId: row['upstreamId']! as String,
      snapshot: row['snapshot'] as String?,
    );
  }
}

/// Persists scheduler state for a source independently of the source data.
class SourceSyncStateConnector with TableService {
  static const String tableName = 'sourceSyncStates';

  @override
  Future<void> create(DatabaseExecutor db, [String name = tableName]) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $name (
        source TEXT NOT NULL PRIMARY KEY,
        scope TEXT,
        lastAttempt INTEGER,
        lastSuccess INTEGER,
        retryCount INTEGER NOT NULL DEFAULT 0,
        nextRetry INTEGER,
        lastError TEXT
      )
    ''');
  }

  Future<SourceSyncStateRecord?> get(
    DatabaseExecutor db, {
    required String source,
  }) async {
    final rows = await db.query(
      tableName,
      where: 'source = ?',
      whereArgs: [source],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SourceSyncStateRecord.fromRow(rows.first);
  }

  Future<void> upsert(
    DatabaseExecutor db, {
    required String source,
    String? scope,
    int? lastAttempt,
    int? lastSuccess,
    int retryCount = 0,
    int? nextRetry,
    String? lastError,
  }) async {
    await db.insert(
      tableName,
      {
        'source': source,
        'scope': scope,
        'lastAttempt': lastAttempt,
        'lastSuccess': lastSuccess,
        'retryCount': retryCount,
        'nextRetry': nextRetry,
        'lastError': lastError,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

class SourceSyncStateRecord {
  final String source;
  final String? scope;
  final int? lastAttempt;
  final int? lastSuccess;
  final int retryCount;
  final int? nextRetry;
  final String? lastError;

  const SourceSyncStateRecord({
    required this.source,
    this.scope,
    this.lastAttempt,
    this.lastSuccess,
    this.retryCount = 0,
    this.nextRetry,
    this.lastError,
  });

  factory SourceSyncStateRecord.fromRow(Map<String, Object?> row) {
    return SourceSyncStateRecord(
      source: row['source']! as String,
      scope: row['scope'] as String?,
      lastAttempt: row['lastAttempt'] as int?,
      lastSuccess: row['lastSuccess'] as int?,
      retryCount: row['retryCount'] as int? ?? 0,
      nextRetry: row['nextRetry'] as int?,
      lastError: row['lastError'] as String?,
    );
  }

  DateTime? get lastAttemptAt => lastAttempt == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(lastAttempt!);
  DateTime? get lastSuccessAt => lastSuccess == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(lastSuccess!);
  DateTime? get nextRetryAt =>
      nextRetry == null ? null : DateTime.fromMillisecondsSinceEpoch(nextRetry!);
}
