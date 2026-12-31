package flow.desktop.schools

import java.net.URI
import java.net.URLDecoder
import java.util.concurrent.TimeUnit
import okhttp3.OkHttpClient
import okhttp3.Request
import org.jsoup.Jsoup

/// One class advertised by GTC, mirroring the Dart `GtcClass`.
data class GtcClass(
    val code: String,
    val displayName: String,
)

class GtcException(message: String) : Exception(message)

/// Fetches the GTC class list, the part of the Dart `flow_gtc` package the
/// onboarding picker needs.
///
/// GTC is a legacy ASP service: the class list lives in an HTML page served
/// as Latin-1, and the client parses it with jsoup. The schedule parser from
/// the Dart package is not ported here; only the class list is, because that
/// is what the class picker shows.
object GtcClassListClient {
    const val BASE_URL = "https://www.gtc.com/provschema"

    private val client = OkHttpClient.Builder()
        .callTimeout(20, TimeUnit.SECONDS)
        .build()

    fun fetchClasses(): List<GtcClass> {
        val request = Request.Builder().url("$BASE_URL/provschema.asp").build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) {
                throw GtcException("GTC returned HTTP ${response.code}.")
            }
            val bytes = response.body?.bytes() ?: ByteArray(0)
            return parseClassList(String(bytes, Charsets.ISO_8859_1))
        }
    }

    /// Mirrors the Dart `parseGtcClassList`: every anchor whose href carries
    /// a valid `klass` parameter becomes one class, duplicates collapse on
    /// the first display name, and the trailing arrow GTC adds to link text
    /// is stripped.
    fun parseClassList(html: String): List<GtcClass> {
        val document = Jsoup.parse(html)
        val classes = mutableListOf<GtcClass>()
        val seenCodes = mutableSetOf<String>()
        for (anchor in document.select("a[href]")) {
            val code = classCodeFromHref(anchor.attr("href")) ?: continue
            if (!isValidClassCode(code) || !seenCodes.add(code)) continue
            val name = anchor.text()
                .replace(Regex("[>\\u00BB\\u203A\\u279C\\u2192]+\\s*$"), "")
                .replace(Regex("\\s+"), " ")
                .trim()
            classes.add(GtcClass(code = code, displayName = name.ifEmpty { code }))
        }
        return classes
    }

    /// Mirrors the Dart `_classCodeFromHref`: the parsed `klass` query
    /// parameter first, then a forgiving regex for hrefs a URI parser rejects.
    fun classCodeFromHref(href: String): String? {
        runCatching {
            val query = URI(href).query
            if (query != null) {
                for (part in query.split("&")) {
                    if (part.startsWith("klass=")) {
                        val value = part.substringAfter("klass=")
                        if (value.isNotEmpty()) {
                            return URLDecoder.decode(value, "UTF-8")
                        }
                    }
                }
            }
        }
        val match = Regex("(?:^|[?&])klass=([^&#]+)", RegexOption.IGNORE_CASE)
            .find(href) ?: return null
        val raw = match.groupValues[1]
        return runCatching { URLDecoder.decode(raw, "UTF-8") }.getOrDefault(raw)
    }

    /// Mirrors the Dart `isValidGtcClassCode`: letters and numbers only, at
    /// most 32 code points.
    fun isValidClassCode(code: String): Boolean =
        code.codePointCount(0, code.length) <= 32 &&
            Regex("^[\\p{L}\\p{N}]+$").matches(code)
}
