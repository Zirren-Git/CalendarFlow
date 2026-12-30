package flow.desktop.notes

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import flow.core.DesignPalette
import flow.data.NoteRecord
import flow.desktop.theme.PlannerSpacing

/// Simple notes list screen.
///
/// Shows all notes from the database with a title and description.
/// The list updates when the holder refreshes.
@Composable
fun NotesScreen(holder: NotesHolder, design: DesignPalette) {
    val notes = holder.notes
    val scheme = MaterialTheme.colorScheme
    val primary = Color(design.primary.toLong())

    Surface(modifier = Modifier.fillMaxSize(), color = scheme.background) {
        Column(Modifier.fillMaxSize()) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .background(primary)
                    .padding(PlannerSpacing.L),
                verticalArrangement = Arrangement.Center,
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(
                    "Notes",
                    style = MaterialTheme.typography.headlineMedium.copy(
                        fontWeight = FontWeight.Bold,
                    ),
                    color = Color.White,
                )
            }
            if (notes.isEmpty()) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .padding(32.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        "No notes yet.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = scheme.onSurfaceVariant,
                    )
                }
            } else {
                LazyColumn(
                    Modifier.padding(PlannerSpacing.M),
                    verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
                ) {
                    items(notes) { note ->
                        NoteItem(note, holder, primary)
                    }
                }
            }
        }
    }
}

@Composable
private fun NoteItem(note: NoteRecord, holder: NotesHolder, primary: Color) {
    val scheme = MaterialTheme.colorScheme
    Column(
        Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.surface)
            .padding(PlannerSpacing.M),
    ) {
        Text(
            note.name.ifBlank { "(untitled)" },
            style = MaterialTheme.typography.bodyLarge,
            fontWeight = FontWeight.SemiBold,
        )
        val description = note.description?.trim().orEmpty()
        if (description.isNotEmpty()) {
            Text(
                description,
                style = MaterialTheme.typography.bodyMedium,
                color = scheme.onSurfaceVariant,
                maxLines = 2,
            )
        }
    }
}