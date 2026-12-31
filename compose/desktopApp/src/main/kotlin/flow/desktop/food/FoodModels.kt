package flow.desktop.food

import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.serializer
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters

private val json = Json { ignoreUnknownKeys = true }

@Serializable
data class FoodDish(
    val title: String = "",
    val description: String? = null,
    val category: String = "",
) {
    val isDishOfTheDay: Boolean get() = category.lowercase().replace(Regex("\\s+"), " ").trim() == "dish of the day"

    companion object {
        fun fromJson(jsonString: String): FoodDish = json.decodeFromString<FoodDish>(jsonString)
        fun fromJsonElement(element: JsonElement): FoodDish = json.decodeFromJsonElement(serializer<FoodDish>(), element)
    }

    fun toJsonString(): String = json.encodeToString(this)
    fun toJsonElement(): JsonElement = json.encodeToJsonElement(serializer<FoodDish>(), this)
}

@Serializable
data class FoodMenuDay(
    val weekday: Int = 1,
    val dishes: List<FoodDish> = emptyList(),
    val isToday: Boolean = false,
) {
    val dishesOfTheDay: List<FoodDish> get() = dishes.filter { it.isDishOfTheDay }

    companion object {
        fun fromJson(jsonString: String): FoodMenuDay = json.decodeFromString<FoodMenuDay>(jsonString)
        fun fromJsonElement(element: JsonElement): FoodMenuDay = json.decodeFromJsonElement(serializer<FoodMenuDay>(), element)
    }

    fun toJsonString(): String = json.encodeToString(this)
    fun toJsonElement(): JsonElement = json.encodeToJsonElement(serializer<FoodMenuDay>(), this)
}

@Serializable
data class FoodMenu(
    val campus: Int = 0,
    val isoWeek: Int = 1,
    val isoWeekYear: Int = 1970,
    val days: List<FoodMenuDay> = emptyList(),
    val fetchedAt: Instant = Instant.EPOCH,
) {
    val monday: LocalDate get() = _isoWeekMonday(isoWeek, isoWeekYear)

    fun coversWeekOf(date: Instant): Boolean {
        val today = date.atZone(ZoneOffset.UTC).toLocalDate()
        val mondayOfWeek = today.minus((today.dayOfWeek.value - 1).toLong(), ChronoUnit.DAYS)
        return mondayOfWeek == monday
    }

    fun dayFor(date: Instant): FoodMenuDay? {
        val weekday = date.atZone(ZoneOffset.UTC).dayOfWeek.value
        for (day in days) if (day.weekday == weekday) return day
        return null
    }

    companion object {
        fun fromJson(jsonString: String): FoodMenu = json.decodeFromString<FoodMenu>(jsonString)
        fun fromJsonElement(element: JsonElement): FoodMenu = json.decodeFromJsonElement(serializer<FoodMenu>(), element)
    }

    fun toJsonString(): String = json.encodeToString(this)
    fun toJsonElement(): JsonElement = json.encodeToJsonElement(serializer<FoodMenu>(), this)

    private fun _isoWeekMonday(week: Int, weekYear: Int): LocalDate {
        val fourthOfJanuary = LocalDate.of(weekYear, 1, 4)
        val firstMonday = fourthOfJanuary.with(TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY))
        return firstMonday.plusDays((week - 1) * 7L)
    }
}

@Serializable
data class FoodRestaurant(
    val id: Int = 0,
    val name: String = "",
    val latitude: Double = 0.0,
    val longitude: Double = 0.0,
    val rating: Double = 0.0,
    val campus: Int = SchoolLocation.LINDHOLMEN.ordinal,
) {
    companion object {
        const val TORSLANDA_LONGITUDE_LIMIT = 11.90
        fun campusForLongitude(longitude: Double): SchoolLocation = if (longitude < TORSLANDA_LONGITUDE_LIMIT) SchoolLocation.TORSLANDA else SchoolLocation.LINDHOLMEN
        fun fromJson(jsonString: String): FoodRestaurant = json.decodeFromString<FoodRestaurant>(jsonString)
        fun fromJsonElement(element: JsonElement): FoodRestaurant = json.decodeFromJsonElement(serializer<FoodRestaurant>(), element)
        fun encodeList(restaurants: List<FoodRestaurant>): String = json.encodeToString(serializer<List<FoodRestaurant>>(), restaurants)
        fun decode(source: String?): List<FoodRestaurant> {
            if (source.isNullOrEmpty()) return emptyList()
            return try { json.decodeFromString(serializer<List<FoodRestaurant>>(), source) } catch (_: Exception) { emptyList() }
        }
        fun compareByName(left: FoodRestaurant, right: FoodRestaurant): Int {
            val c = left.name.lowercase().compareTo(right.name.lowercase())
            if (c != 0) return c
            return left.id.compareTo(right.id)
        }
    }

    fun toJsonString(): String = json.encodeToString(this)
    fun toJsonElement(): JsonElement = json.encodeToJsonElement(serializer<FoodRestaurant>(), this)
    fun walkingDirectionsUrl(): String =
        "https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude&travelmode=walking"
}

fun decodeFoodMenu(source: String?): FoodMenu? {
    if (source.isNullOrEmpty()) return null
    return try { json.decodeFromString<FoodMenu>(source) } catch (_: Exception) { null }
}