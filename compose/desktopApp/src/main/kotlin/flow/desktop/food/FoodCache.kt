package flow.desktop.food

import java.io.File

class FoodCache(
    private val torslandaFile: File,
    private val lindholmenFile: File,
) {
    val torslandaMenu: FoodMenu? get() = if (torslandaFile.exists()) {
        try { FoodMenu.fromJson(torslandaFile.readText()) } catch (_: Exception) { null }
    } else null

    val lindholmenRestaurants: List<FoodRestaurant> get() = if (lindholmenFile.exists()) {
        try { FoodRestaurant.decode(lindholmenFile.readText()) } catch (_: Exception) { emptyList() }
    } else emptyList()

    fun saveTorslandaMenu(menu: FoodMenu) {
        try { torslandaFile.parentFile?.mkdirs(); torslandaFile.writeText(menu.toJsonString()) } catch (_: Exception) {}
    }

    fun saveLindholmenRestaurants(restaurants: List<FoodRestaurant>) {
        try { lindholmenFile.parentFile?.mkdirs(); lindholmenFile.writeText(FoodRestaurant.encodeList(restaurants)) } catch (_: Exception) {}
    }

    fun clear() { torslandaFile.delete(); lindholmenFile.delete() }

    companion object {
        fun defaultPaths(): Pair<File, File> {
            val baseDir = File(System.getProperty("java.io.tmpdir"), "flow-data")
            return Pair(File(baseDir, "food_menu_torslanda.json"), File(baseDir, "food_restaurants_lindholmen.json"))
        }
    }
}