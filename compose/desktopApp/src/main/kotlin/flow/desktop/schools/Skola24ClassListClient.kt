package flow.desktop.schools

import java.util.concurrent.TimeUnit
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody

/// One school unit and one class as the Skola24 API reports them, mirroring
/// the Dart `Skola24School` and `Skola24Class`.
data class Skola24School(
    val unitGuid: String,
    val unitId: String,
)

data class Skola24Class(
    val groupGuid: String,
    val groupName: String,
)

class Skola24Exception(message: String) : Exception(message)

/// Fetches the Skola24 class list, the part of the Dart `flow_skola24`
/// package the onboarding picker needs.
///
/// The chain mirrors the Dart service: read the API scope from the school's
/// widget page, resolve the school unit, then ask for the class selection.
/// The lesson importer from the Dart package is not ported here; only the
/// class list is, because that is what the class picker shows.
object Skola24ClassListClient {
    const val BASE_URL = "https://web.skola24.se"
    const val HOST = "goteborgstekniskacollege.skola24.se"
    const val SCHOOL_NAME = "Göteborgs Tekniska College"

    private val json = Json { ignoreUnknownKeys = true }
    private val client = OkHttpClient.Builder()
        .callTimeout(20, TimeUnit.SECONDS)
        .build()

    fun fetchClasses(): List<Skola24Class> {
        val scope = fetchScope()
        val units = fetchUnits(scope)
        if (units.isEmpty()) {
            throw Skola24Exception("Skola24 did not return a unit for the school.")
        }
        return fetchClassesForUnit(scope, units.first().unitGuid)
    }

    /// Reads the `scope` attribute of the `<nova-widget>` element on the
    /// school's widget page; every API call must send it in `X-Scope`.
    fun fetchScope(): String {
        val url = "$BASE_URL/timetable/timetable-viewer/$HOST/$SCHOOL_NAME/"
        val request = Request.Builder().url(url).build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) {
                throw Skola24Exception(
                    "Could not read the Skola24 widget page (HTTP ${response.code}).",
                )
            }
            val html = response.body?.string() ?: ""
            val match = Regex("<nova-widget[^>]*\\bscope=\"([^\"]+)\"", RegexOption.IGNORE_CASE)
                .find(html)
            val scope = match?.groupValues?.get(1)
            if (scope.isNullOrEmpty()) {
                throw Skola24Exception("The Skola24 widget page did not contain a scope.")
            }
            return scope
        }
    }

    /// The school units that can be rendered, under
    /// `getTimetableViewerUnitsResponse.units`.
    fun fetchUnits(scope: String): List<Skola24School> {
        val body = """{"getTimetableViewerUnitsRequest":{"hostName":"$HOST"}}"""
        val data = post("api/services/skola24/get/timetable/viewer/units", scope, body)
        val response = data["getTimetableViewerUnitsResponse"]?.jsonObject ?: return emptyList()
        val units = response["units"]?.jsonArray ?: return emptyList()
        return units.mapNotNull { schoolFromJson(it.jsonObject) }
    }

    /// Every class offered by one unit, under `classes`.
    fun fetchClassesForUnit(scope: String, unitGuid: String): List<Skola24Class> {
        val body = """{"hostName":"$HOST","unitGuid":"$unitGuid","filters":{"class":true,"course":false,"group":false,"period":false,"room":false,"resource":false,"student":false,"subject":false,"teacher":false}}"""
        val data = post("api/get/timetable/selection", scope, body)
        val classes = data["classes"]?.jsonArray ?: return emptyList()
        return classes.mapNotNull { classFromJson(it.jsonObject) }
    }

    /// Mirrors the Dart `_post`: JSON body, the four request headers the
    /// widget sends, and the `{data: ...}` envelope with its error surface.
    private fun post(path: String, scope: String, body: String): JsonObject {
        val request = Request.Builder()
            .url("$BASE_URL/$path")
            .header("Content-Type", "application/json")
            .header("Accept", "application/json, text/javascript, */*; q=0.01")
            .header("X-Requested-With", "XMLHttpRequest")
            .header("X-Scope", scope)
            .post(body.toRequestBody("application/json".toMediaType()))
            .build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) {
                throw Skola24Exception("Skola24 call $path failed (HTTP ${response.code}).")
            }
            val text = response.body?.string()
                ?: throw Skola24Exception("Skola24 call $path did not return JSON.")
            val decoded = runCatching { json.parseToJsonElement(text).jsonObject }
                .getOrElse { throw Skola24Exception("Skola24 call $path did not return JSON.") }
            val data = decoded["data"]?.jsonObject
                ?: throw Skola24Exception("Skola24 call $path returned no data.")
            return data
        }
    }

    private fun schoolFromJson(json: JsonObject): Skola24School? {
        val guid = json["unitGuid"]?.let { (it as? kotlinx.serialization.json.JsonPrimitive)?.content }
        val id = json["unitId"]?.let { (it as? kotlinx.serialization.json.JsonPrimitive)?.content }
        if (guid.isNullOrEmpty() || id.isNullOrEmpty()) return null
        return Skola24School(unitGuid = guid, unitId = id)
    }

    private fun classFromJson(json: JsonObject): Skola24Class? {
        val guid = json["groupGuid"]?.let { (it as? kotlinx.serialization.json.JsonPrimitive)?.content }
        val name = json["groupName"]?.let { (it as? kotlinx.serialization.json.JsonPrimitive)?.content }
        if (guid.isNullOrEmpty() || name.isNullOrEmpty()) return null
        return Skola24Class(groupGuid = guid, groupName = name)
    }
}
