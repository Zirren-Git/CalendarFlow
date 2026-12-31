package flow.desktop.food

import java.util.regex.Pattern

enum class SchoolLocation { TORSLANDA, LINDHOLMEN; companion object { val FALLBACK: SchoolLocation = LINDHOLMEN } }

fun locationLabel(location: SchoolLocation): String = when (location) {
    SchoolLocation.TORSLANDA -> "Torslanda"
    SchoolLocation.LINDHOLMEN -> "Lindholmen"
}

private val torslandaRooms = setOf("p", "t", "tb", "danicas")

private fun _tokensOf(room: String): List<String> {
    val folded = room.lowercase().replace('å', 'a').replace('ä', 'a').replace('ö', 'o').replace('é', 'e').replace('ü', 'u')
    val pattern = Pattern.compile("[a-z]+|[0-9]+")
    val matcher = pattern.matcher(folded)
    val tokens = mutableListOf<String>()
    while (matcher.find()) tokens.add(matcher.group())
    return tokens
}

fun locationForRoom(room: String?): SchoolLocation? {
    if (room == null) return null
    val tokens = _tokensOf(room)
    if (tokens.isEmpty()) return null
    if (tokens.any { it == "torslanda" || it == "volvo" }) return SchoolLocation.TORSLANDA
    if (tokens.contains("lindholmen")) return SchoolLocation.LINDHOLMEN
    if (tokens.any { torslandaRooms.contains(it) }) return SchoolLocation.TORSLANDA
    return null
}

fun placesOfDay(rooms: Iterable<String?>): List<SchoolLocation> {
    val places = mutableListOf<SchoolLocation>()
    val seen = mutableSetOf<SchoolLocation>()
    for (room in rooms) {
        val place = locationForRoom(room) ?: SchoolLocation.FALLBACK
        if (seen.add(place)) places.add(place)
    }
    return places
}