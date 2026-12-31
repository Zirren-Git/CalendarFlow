package flow.desktop.food

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.hairlineOn
import java.awt.Desktop
import java.net.URI
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter

// The screen is presentation only: it reads the cached JSON files once and
// keeps every bit of state (which campus tab is open) in composition, so
// screens never own data or fetching logic. There is no network here on
// purpose: the user asked for cached data plus Google Maps links only.

/// The food screen. Reads the cached Torslanda menu and restaurant list from
/// disk, splits them into the two campus tabs, and opens Google Maps walking
/// directions when a restaurant is tapped.
@Composable
fun FoodScreen(design: DesignPalette) {
    val scheme = MaterialTheme.colorScheme
    val accent = Color(design.primary.toLong())

    // Read the cache once per composition entry, not per recomposition:
    // disk reads do not belong inside the render pass.
    val cache = remember {
        val (menuFile, restaurantsFile) = FoodCache.defaultPaths()
        FoodCache(menuFile, restaurantsFile)
    }
    val menu = remember(cache) { cache.torslandaMenu }
    val restaurants = remember(cache) {
        cache.lindholmenRestaurants.sortedWith(compareBy<FoodRestaurant> { it.name.lowercase() }.thenBy { it.id })
    }

    var tab by remember { mutableStateOf(SchoolLocation.TORSLANDA) }
    val tabRestaurants = restaurants.filter {
        it.campus == tab.ordinal
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(PlannerSpacing.XL),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.L),
    ) {
        Text(
            "Food",
            style = MaterialTheme.typography.headlineMedium.copy(
                fontWeight = FontWeight.Bold,
                letterSpacing = (-0.6).sp,
            ),
        )

        // Campus tabs as pill buttons, the segmented-control language the
        // Flutter page uses: accent wash plus accent edge when selected,
        // card background plus hairline edge when not.
        Row(horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.S)) {
            for (location in listOf(SchoolLocation.TORSLANDA, SchoolLocation.LINDHOLMEN)) {
                val selected = tab == location
                Surface(
                    shape = RoundedCornerShape(PlannerSpacing.PillRadius),
                    color = if (selected) accent.copy(alpha = 0.18f) else scheme.surfaceVariant,
                    border = BorderStroke(
                        1.dp,
                        if (selected) accent else hairlineOn(scheme.background),
                    ),
                    modifier = Modifier
                        .clip(RoundedCornerShape(PlannerSpacing.PillRadius))
                        .clickable { tab = location },
                ) {
                    Text(
                        locationLabel(location),
                        style = MaterialTheme.typography.labelLarge.copy(
                            fontWeight = FontWeight.SemiBold,
                        ),
                        color = if (selected) accent else scheme.onSurfaceVariant,
                        modifier = Modifier.padding(
                            horizontal = 14.dp,
                            vertical = PlannerSpacing.S,
                        ),
                    )
                }
            }
        }

        if (tab == SchoolLocation.TORSLANDA) {
            TorslandaTab(menu, tabRestaurants, accent)
        } else {
            RestaurantList(tabRestaurants)
        }
    }
}

/// The Torslanda tab: the campus restaurants on top, then the week's menu.
@Composable
private fun TorslandaTab(menu: FoodMenu?, restaurants: List<FoodRestaurant>, accent: Color) {
    val scheme = MaterialTheme.colorScheme

    if (menu == null && restaurants.isEmpty()) {
        EmptyMessage("No menu or restaurant data cached yet.")
        return
    }

    if (restaurants.isNotEmpty()) {
        RestaurantList(restaurants)
    }

    if (menu != null) {
        Text(
            "Menu for week ${menu.isoWeek}",
            style = MaterialTheme.typography.titleMedium.copy(
                fontWeight = FontWeight.SemiBold,
            ),
        )
        Text(
            "Updated: " + menu.fetchedAt.atZone(ZoneId.systemDefault())
                .format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")),
            style = MaterialTheme.typography.bodySmall,
            color = scheme.onSurfaceVariant,
        )
        // A menu the canteen has not refreshed for the current week is still
        // worth showing, but saying so is what stops a user being surprised
        // by last week's lunch.
        if (!menu.coversWeekOf(Instant.now())) {
            Text(
                "This menu is from a previous week.",
                style = MaterialTheme.typography.bodySmall,
                color = scheme.error,
            )
        }

        val daysWithDishes = menu.days.filter { it.dishesOfTheDay.isNotEmpty() }
        if (daysWithDishes.isEmpty()) {
            EmptyMessage("No dish of the day on this menu.")
        } else {
            for (day in daysWithDishes) {
                DayCard(day, menu, accent)
            }
        }
    }
}

/// The restaurant rows for one campus. Tapping a row opens Google Maps
/// walking directions in the desktop browser or Maps app.
@Composable
private fun RestaurantList(restaurants: List<FoodRestaurant>) {
    if (restaurants.isEmpty()) {
        EmptyMessage("No restaurants cached for this campus.")
        return
    }

    Text(
        "${restaurants.size} restaurants",
        style = MaterialTheme.typography.titleMedium.copy(
            fontWeight = FontWeight.SemiBold,
        ),
    )
    for (restaurant in restaurants) {
        RestaurantTile(restaurant)
    }
}

/// One day of the menu, with its dish of the day. Today's card carries the
/// accent wash; other days keep the plain card surface behind a hairline.
@Composable
private fun DayCard(day: FoodMenuDay, menu: FoodMenu, accent: Color) {
    val scheme = MaterialTheme.colorScheme
    val date = menu.monday.plusDays((day.weekday - 1).toLong())
    val isToday = date == LocalDate.now()

    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(PlannerSpacing.CardRadius),
        color = if (isToday) accent.copy(alpha = 0.14f) else scheme.surfaceVariant,
        border = BorderStroke(
            1.dp,
            hairlineOn(if (isToday) scheme.background else scheme.surfaceVariant),
        ),
    ) {
        Column(
            Modifier.padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    date.format(DateTimeFormatter.ofPattern("EEEE")),
                    style = MaterialTheme.typography.titleSmall.copy(
                        fontWeight = FontWeight.SemiBold,
                    ),
                    color = if (isToday) accent else scheme.onSurface,
                )
                Spacer(Modifier.width(PlannerSpacing.S))
                Text(
                    date.format(DateTimeFormatter.ofPattern("d MMM")),
                    style = MaterialTheme.typography.bodySmall,
                    color = scheme.onSurfaceVariant,
                )
                if (isToday) {
                    Spacer(Modifier.weight(1f))
                    Surface(
                        shape = RoundedCornerShape(PlannerSpacing.PillRadius),
                        color = accent,
                    ) {
                        Text(
                            "Today",
                            style = MaterialTheme.typography.labelSmall,
                            color = scheme.onPrimary,
                            modifier = Modifier.padding(
                                horizontal = PlannerSpacing.S,
                                vertical = 2.dp,
                            ),
                        )
                    }
                }
            }
            Spacer(Modifier.height(PlannerSpacing.XS))
            for (dish in day.dishesOfTheDay) {
                Text(
                    dish.title,
                    style = MaterialTheme.typography.titleSmall,
                    color = scheme.onSurface,
                )
                val description = dish.description?.trim().orEmpty()
                if (description.isNotEmpty()) {
                    Text(
                        description,
                        style = MaterialTheme.typography.bodySmall,
                        color = scheme.onSurfaceVariant,
                    )
                }
            }
        }
    }
}

/// One restaurant row: an initial-letter avatar, the name, and the rating
/// when the source has one. The whole row opens Google Maps walking
/// directions, because the Directions API would need an API key this app
/// does not have and should not embed.
@Composable
private fun RestaurantTile(restaurant: FoodRestaurant) {
    val scheme = MaterialTheme.colorScheme

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(PlannerSpacing.M))
            .clickable { openWalkingDirections(restaurant) },
        shape = RoundedCornerShape(PlannerSpacing.M),
        color = Color.Transparent,
    ) {
        Row(
            Modifier.padding(vertical = PlannerSpacing.S),
            horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                Modifier
                    .width(40.dp)
                    .height(40.dp)
                    .clip(RoundedCornerShape(PlannerSpacing.M))
                    .background(scheme.primary.copy(alpha = 0.18f)),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    restaurant.name.firstOrNull()?.uppercaseChar()?.toString() ?: "?",
                    style = MaterialTheme.typography.labelLarge,
                    color = scheme.primary,
                )
            }
            Column(Modifier.weight(1f)) {
                Text(
                    restaurant.name,
                    style = MaterialTheme.typography.bodyLarge,
                    color = scheme.onSurface,
                )
                Text(
                    if (restaurant.rating > 0) {
                        String.format("%.1f", restaurant.rating) + " â˜…"
                    } else {
                        "Not rated"
                    },
                    style = MaterialTheme.typography.bodySmall,
                    color = scheme.onSurfaceVariant,
                )
            }
        }
    }
}

/// The centred, muted message the Flutter page shows when there is nothing
/// to display.
@Composable
private fun EmptyMessage(message: String) {
    val scheme = MaterialTheme.colorScheme
    Box(
        Modifier
            .fillMaxWidth()
            .padding(PlannerSpacing.XXL),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            message,
            style = MaterialTheme.typography.bodyMedium,
            color = scheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
    }
}

/// Opens Google Maps' walking directions in the desktop browser or the
/// Maps app. A failed launch is swallowed: a missing browser is not worth
/// crashing the window over.
private fun openWalkingDirections(restaurant: FoodRestaurant) {
    try {
        if (Desktop.isDesktopSupported()) {
            Desktop.getDesktop().browse(URI(restaurant.walkingDirectionsUrl()))
        }
    } catch (_: Exception) {
    }
}