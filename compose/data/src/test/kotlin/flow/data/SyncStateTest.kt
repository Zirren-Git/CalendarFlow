package flow.data

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class SyncStateTest {
    private fun openDb() = FlowDatabase.open(
        java.nio.file.Files.createTempDirectory("flow-sync")
            .resolve("flow.db").toAbsolutePath().toString(),
    )

    @Test
    fun stateRoundTripsAndReplaces() {
        openDb().use { db ->
            val repo = SourceSyncStateRepository(db)
            assertNull(repo.get("gtc"))
            repo.upsert(
                SourceSyncStateRecord(
                    source = "gtc",
                    scope = "class-1",
                    lastAttempt = 100L,
                    lastSuccess = 90L,
                    retryCount = 2,
                    nextRetry = 200L,
                    lastError = "timeout",
                ),
            )
            val loaded = repo.get("gtc")
            assertEquals(
                SourceSyncStateRecord("gtc", "class-1", 100L, 90L, 2, 200L, "timeout"),
                loaded,
            )
            // A second upsert replaces the row, like the Dart conflict algorithm.
            repo.upsert(SourceSyncStateRecord(source = "gtc", lastSuccess = 150L))
            val replaced = repo.get("gtc")
            assertEquals(150L, replaced?.lastSuccess)
            assertEquals(0, replaced?.retryCount)
            assertNull(replaced?.lastError)
            assertEquals(1, repo.allCount(db))
        }
    }

    private fun SourceSyncStateRepository.allCount(db: FlowDatabase): Int =
        db.connection.createStatement().use { statement ->
            statement.executeQuery("SELECT COUNT(*) FROM sourceSyncStates").use { rows ->
                rows.next()
                rows.getInt(1)
            }
        }
}
