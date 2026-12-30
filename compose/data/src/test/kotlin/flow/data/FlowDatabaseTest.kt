package flow.data

import java.nio.file.Files
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class FlowDatabaseTest {
    private fun tempPath() =
        Files.createTempDirectory("flow-db").resolve("flow.db").toAbsolutePath().toString()

    private fun randomId(): ByteArray = ByteArray(16) { it.toByte() }

    @Test
    fun freshCreateBuildsEveryTableAtVersion8() {
        FlowDatabase.open(tempPath()).use { db ->
            assertEquals(Schema.allTableNames, db.tableNames())
            assertEquals(8, db.userVersion())
        }
    }

    @Test
    fun foreignKeysAreEnforcedAndCascade() {
        val path = tempPath()
        FlowDatabase.open(path).use { db ->
            // A calendar item must point at an event that exists.
            assertFailsWith<Exception> {
                db.connection.prepareStatement(
                    "INSERT INTO calendarItems (id, name, eventId) VALUES (?, 'x', ?)",
                ).use { statement ->
                    statement.setBytes(1, randomId())
                    statement.setBytes(2, randomId())
                    statement.executeUpdate()
                }
            }
            val eventId = randomId()
            db.connection.prepareStatement(
                "INSERT INTO events (id, name) VALUES (?, 'meeting')",
            ).use { statement ->
                statement.setBytes(1, eventId)
                statement.executeUpdate()
            }
            val itemId = randomId()
            db.connection.prepareStatement(
                "INSERT INTO calendarItems (id, name, eventId) VALUES (?, 'standup', ?)",
            ).use { statement ->
                statement.setBytes(1, itemId)
                statement.setBytes(2, eventId)
                statement.executeUpdate()
            }
            // Deleting the event takes its items with it.
            db.connection.prepareStatement("DELETE FROM events WHERE id = ?").use {
                it.setBytes(1, eventId)
                it.executeUpdate()
            }
            val countStatement = db.connection.prepareStatement(
                "SELECT COUNT(*) FROM calendarItems",
            )
            val countRows = countStatement.executeQuery()
            assertTrue(countRows.next())
            assertEquals(0, countRows.getInt(1))
            countRows.close()
            countStatement.close()
        }
    }

    @Test
    fun dataSurvivesReopen() {
        val path = tempPath()
        FlowDatabase.open(path).use { db ->
            db.connection.prepareStatement(
                "INSERT INTO labels (id, name) VALUES (?, 'urgent')",
            ).use { statement ->
                statement.setBytes(1, randomId())
                statement.executeUpdate()
            }
        }
        FlowDatabase.open(path).use { db ->
            assertEquals(8, db.userVersion())
            val labelStatement = db.connection.prepareStatement("SELECT name FROM labels")
            val rows = labelStatement.executeQuery()
            assertTrue(rows.next())
            assertEquals("urgent", rows.getString(1))
            rows.close()
            labelStatement.close()
        }
    }

    @Test
    fun anOldVersionUpgradesThroughTheChain() {
        val path = tempPath()
        // Create at the current schema, then claim it is version 7: the
        // version 8 step must run and leave the database at version 8.
        java.sql.DriverManager.getConnection("jdbc:sqlite:$path").use { raw ->
            raw.createStatement().execute("PRAGMA user_version = 7")
        }
        FlowDatabase.open(path).use { db ->
            assertEquals(8, db.userVersion())
            // The version 8 backfill touched calendarItems without error.
            assertEquals(Schema.allTableNames, db.tableNames())
        }
    }
}
