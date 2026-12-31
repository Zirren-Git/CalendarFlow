package flow.desktop.food

import java.time.Instant

data class FoodState(
    val torslandaMenu: FoodMenu? = null,
    val lindholmenRestaurants: List<FoodRestaurant> = emptyList(),
    val homeCampus: SchoolLocation = SchoolLocation.TORSLANDA,
    val loading: Boolean = false,
    val errorMessage: String? = null,
    val loadedAt: Instant? = null,
) {
    val hasData: Boolean get() = torslandaMenu != null || lindholmenRestaurants.isNotEmpty()
}