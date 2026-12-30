package flow.data

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MoreRepositoriesTest {
    private fun openDb() = FlowDatabase.open(
        java.nio.file.Files.createTempDirectory("flow-repo2")
            .resolve("flow.db").toAbsolutePath().toString(),
    )

    @Test
    fun notesRoundTripWithNotebookLink() {
        openDb().use { db ->
            val notebooks = NotebookRecordRepository(db)
            val notes = NoteRecordRepository(db)
            val notebookId = RecordIds.newId()
            notebooks.insert(NotebookRecord(notebookId, "Work"))
            val noteId = RecordIds.newId()
            notes.insert(
                NoteRecord(
                    id = noteId,
                    name = "Plan",
                    description = "Draft",
                    status = "open",
                    priority = 2,
                    notebookId = notebookId,
                ),
            )
            val loaded = notes.get(noteId)
            assertNotNull(loaded)
            assertEquals("Plan", loaded.name)
            assertEquals("Draft", loaded.description)
            assertEquals("open", loaded.status)
            assertEquals(2, loaded.priority)
            assertEquals(notebookId.toList(), loaded.notebookId!!.toList())

            notes.update(loaded.copy(name = "Plan B", priority = 0, notebookId = null))
            val updated = notes.get(noteId)
            assertNotNull(updated)
            assertEquals("Plan B", updated.name)
            assertNull(updated.notebookId)
        }
    }

    @Test
    fun labelsResourcesUsersGroupsRoundTrip() {
        openDb().use { db ->
            val labelId = RecordIds.newId()
            LabelRecordRepository(db).insert(LabelRecord(labelId, "urgent", color = 5))
            val label = LabelRecordRepository(db).get(labelId)
            assertNotNull(label)
            assertEquals("urgent", label.name)
            assertEquals(5, label.color)

            val resourceId = RecordIds.newId()
            ResourceRecordRepository(db).insert(ResourceRecord(resourceId, "Room 1", address = "Build A"))
            assertEquals("Room 1", ResourceRecordRepository(db).get(resourceId)!!.name)

            val userId = RecordIds.newId()
            UserRecordRepository(db).insert(UserRecord(userId, "Ada", "ada@example.test"))
            val user = UserRecordRepository(db).get(userId)
            assertNotNull(user)
            assertEquals("ada@example.test", user.email)
            assertNull(user.image)

            val groupId = RecordIds.newId()
            GroupRecordRepository(db).insert(GroupRecord(groupId, "Class 1"))
            assertEquals("Class 1", GroupRecordRepository(db).all().single().name)
        }
    }

    @Test
    fun connectorsLinkUnlinkAndCarryPermissions() {
        openDb().use { db ->
            val connectors = ConnectorRepository(db)
            val users = UserRecordRepository(db)
            val labels = LabelRecordRepository(db)
            val userId = RecordIds.newId()
            val labelId = RecordIds.newId()
            users.insert(UserRecord(userId, "Ada"))
            labels.insert(LabelRecord(labelId, "urgent"))

            // userLabels has a permission column, like the Dart definition.
            connectors.connect("userLabels", userId, labelId, permission = 1)
            assertTrue(connectors.isConnected("userLabels", userId, labelId))
            assertEquals(1, connectors.getPermission("userLabels", userId, labelId))
            assertEquals(listOf(labelId.toList()), connectors.itemsOf("userLabels", userId).map { it.toList() })
            assertEquals(listOf(userId.toList()), connectors.connectedOf("userLabels", labelId).map { it.toList() })

            // Connecting twice changes nothing.
            connectors.connect("userLabels", userId, labelId, permission = 0)
            assertEquals(1, connectors.itemsOf("userLabels", userId).size)

            connectors.disconnect("userLabels", userId, labelId)
            assertTrue(!connectors.isConnected("userLabels", userId, labelId))
        }
    }

    @Test
    fun deletingAUserCascadesToItsLinks() {
        openDb().use { db ->
            val connectors = ConnectorRepository(db)
            val users = UserRecordRepository(db)
            val notebooks = NotebookRecordRepository(db)
            val userId = RecordIds.newId()
            val notebookId = RecordIds.newId()
            users.insert(UserRecord(userId, "Ada"))
            notebooks.insert(NotebookRecord(notebookId, "Work"))
            connectors.connect("userNotebooks", userId, notebookId)
            assertEquals(1, connectors.itemsOf("userNotebooks", userId).size)

            users.delete(userId)
            // The link row is gone with the user; the notebook itself stays.
            assertTrue(!connectors.isConnected("userNotebooks", userId, notebookId))
            assertNotNull(NotebookRecordRepository(db).get(notebookId))
        }
    }
}
