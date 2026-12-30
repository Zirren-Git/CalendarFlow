package flow.data

/**
 * The sync scheduler state, ported from the Dart `SourceSyncStateConnector`.
 * One row per source: when an import last tried and last succeeded, how many
 * retries it has burned, when the next retry is due, and the last error.
 * The sync client reads and writes this to survive restarts and failures.
 */
data class SourceSyncStateRecord(
    val source: String,
    val scope: String? = null,
    val lastAttempt: Long? = null,
    val lastSuccess: Long? = null,
    val retryCount: Int = 0,
    val nextRetry: Long? = null,
    val lastError: String? = null,
)

class SourceSyncStateRepository(private val db: FlowDatabase) {

    /** The stored state of one source, or null when it never synced. */
    fun get(source: String): SourceSyncStateRecord? =
        db.connection.prepareStatement(
            "SELECT source, scope, lastAttempt, lastSuccess, retryCount, nextRetry, lastError " +
                "FROM sourceSyncStates WHERE source = ? LIMIT 1",
        ).use { statement ->
            statement.setString(1, source)
            statement.executeQuery().use { rows ->
                if (!rows.next()) return null
                SourceSyncStateRecord(
                    source = rows.getString("source"),
                    scope = rows.getStringOrNull("scope"),
                    lastAttempt = rows.getLongOrNull("lastAttempt"),
                    lastSuccess = rows.getLongOrNull("lastSuccess"),
                    retryCount = rows.getInt("retryCount"),
                    nextRetry = rows.getLongOrNull("nextRetry"),
                    lastError = rows.getStringOrNull("lastError"),
                )
            }
        }

    /** Stores the state of one source, replacing whatever it had. */
    fun upsert(record: SourceSyncStateRecord) {
        db.connection.prepareStatement(
            "INSERT OR REPLACE INTO sourceSyncStates " +
                "(source, scope, lastAttempt, lastSuccess, retryCount, nextRetry, lastError) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?)",
        ).use { statement ->
            statement.setString(1, record.source)
            statement.setString(2, record.scope)
            if (record.lastAttempt == null) statement.setNull(3, java.sql.Types.INTEGER)
            else statement.setLong(3, record.lastAttempt)
            if (record.lastSuccess == null) statement.setNull(4, java.sql.Types.INTEGER)
            else statement.setLong(4, record.lastSuccess)
            statement.setInt(5, record.retryCount)
            if (record.nextRetry == null) statement.setNull(6, java.sql.Types.INTEGER)
            else statement.setLong(6, record.nextRetry)
            statement.setString(7, record.lastError)
            statement.executeUpdate()
        }
    }
}
