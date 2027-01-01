package flow.android

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
import flow.alarms.AlarmStore
import java.io.File

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // One store for the app; the file lives in the app's private dir.
        val store = AlarmStore(File(filesDir, "alarms.json"))
        setContent {
            MaterialTheme {
                AlarmScreen(store)
            }
        }
    }
}
