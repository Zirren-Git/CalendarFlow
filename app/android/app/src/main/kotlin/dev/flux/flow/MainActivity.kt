package dev.flux.flow

import android.os.Handler
import android.os.Looper
import dev.flux.flow.widgets.FlowWidgetProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The Flutter entry point, which also carries the widget bridge.
 *
 * The home-screen widgets draw native views, so they cannot render Flutter UI
 * and cannot ask the Flutter side anything when they update. The whole bridge
 * is therefore the other way round: the application writes a snapshot to its
 * files directory, and this channel tells Android to redraw.
 */
class MainActivity : FlutterActivity() {
    private val widgetChannel = "dev.flux.flow/widgets"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // The snapshot has changed; the provider re-reads it.
                    "refresh" -> {
                        // The widget manager may be called from any thread,
                        // but the provider's own broadcast is posted on the
                        // main looper, so keep to it.
                        Handler(Looper.getMainLooper()).post {
                            FlowWidgetProvider.requestUpdate(applicationContext)
                        }
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}