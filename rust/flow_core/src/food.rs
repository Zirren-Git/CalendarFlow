//! Canteen menu sources, ported from `app/lib/api/storage/food/client.dart`
//! and `app/lib/models/food_menu.dart`.
//!
//! Torslanda's page is built by the "castit" plugin: one `<section>` per day
//! and a separate one for the week's specials, with `data-sv`/`data-en` pairs
//! so the menu can be read in the user's language without a second request.
//! Lindholmen's page is a Leaflet map whose restaurants arrive as a JSON
//! array inside a `<script>` tag.

use chrono::{Datelike, Duration, NaiveDate, Utc};
use regex::Regex;
use roxmltree::Document;
use serde_json::Value;

/// Which campus a student is at, read from the room the timetable gives them.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SchoolLocation {
    /// Volvo Torslanda, the main campus.
    Torslanda = 0,
    /// Lindholmen, the campus across the river.
    Lindholmen = 1,
}

/// The page that publishes Torslanda's canteen menu.
pub const TORSLANDA_MENU_URL: &str = "https://www.nordrest.se/restaurang/restaurang-traffpunkten";
/// The page that publishes the Lindholmen restaurants and their map.
pub const LINDHOLMEN_RESTAURANTS_URL: &str = "https://mat.oscarj.se/";

/// One dish on one day, with the heading it is served under.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FoodDish {
    pub title: String,
    /// How the dish is prepared, when the source publishes it.
    pub description: String,
    /// The heading the dish sits under on the canteen's own page.
    pub category: String,
}

impl FoodDish {
    /// Whether this is the dish the user asked to see.
    ///
    /// Compared with the whitespace collapsed, because the canteen writes the
    /// heading as `DIsh of the day` on some days and `Dish of the day` on others.
    pub fn is_dish_of_the_day(&self) -> bool {
        collapse_whitespace(&self.category.to_lowercase()) == "dish of the day"
    }
}

/// One day of one canteen's menu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FoodMenuDay {
    /// ISO weekday: 1 is Monday through 7 is Sunday.
    pub weekday: i32,
    /// Every dish the canteen published for this day, in source order.
    pub dishes: Vec<FoodDish>,
    /// Whether the canteen's own page marks this day as today.
    pub is_today: bool,
}

impl FoodMenuDay {
    /// The dishes of this day that are the day's dish.
    pub fn dishes_of_the_day(&self) -> Vec<&FoodDish> {
        self.dishes.iter().filter(|d| d.is_dish_of_the_day()).collect()
    }
}

/// A whole week of one canteen's menu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FoodMenu {
    /// Which campus this menu is for, as a [`SchoolLocation`].
    pub campus: SchoolLocation,
    /// ISO week number the menu covers.
    pub iso_week: i32,
    /// ISO week-year, which can differ from the calendar year at New Year.
    pub iso_week_year: i32,
    /// The days the canteen published, Monday first.
    pub days: Vec<FoodMenuDay>,
    /// When this menu was fetched, epoch milliseconds.
    pub fetched_at: i64,
}

impl FoodMenu {
    /// The Monday of the week this menu covers.
    pub fn monday(&self) -> NaiveDate {
        iso_week_monday(self.iso_week, self.iso_week_year)
    }

    /// Whether this menu is for the week `date` falls in.
    pub fn covers_week_of(&self, date: NaiveDate) -> bool {
        iso_week_monday_of_date(date) == self.monday()
    }

    /// The day of this menu that `date` falls on, or `None`.
    pub fn day_for(&self, date: NaiveDate) -> Option<&FoodMenuDay> {
        let weekday = date.weekday().number_from_monday() as i32;
        self.days.iter().find(|d| d.weekday == weekday)
    }
}

/// A restaurant on the Lindholmen map.
#[derive(Debug, Clone, PartialEq)]
pub struct FoodRestaurant {
    /// Identifier the source uses for this restaurant, used to build links.
    pub id: i64,
    pub name: String,
    pub latitude: f64,
    pub longitude: f64,
    /// Rating out of five, or 0 when the source has none for it.
    pub rating: f64,
    /// The campus this restaurant sits on.
    pub campus: SchoolLocation,
}

impl FoodRestaurant {
    /// Longitude in degrees west of which a restaurant belongs to the Volvo
    /// Cars campus in Torslanda rather than to the Lindholmen side.
    pub const TORSLANDA_LONGITUDE_LIMIT: f64 = 11.90;

    /// The campus `longitude` falls on.
    pub fn campus_for_longitude(longitude: f64) -> SchoolLocation {
        if longitude < Self::TORSLANDA_LONGITUDE_LIMIT {
            SchoolLocation::Torslanda
        } else {
            SchoolLocation::Lindholmen
        }
    }

    /// Google Maps walking directions to this restaurant.
    pub fn walking_directions_url(&self) -> String {
        let destination = format!("{:.6},{:.6}", self.latitude, self.longitude);
        let encoded: String = destination
            .chars()
            .map(|c| match c {
                ',' => "%2C".to_string(),
                _ => c.to_string(),
            })
            .collect();
        format!(
            "https://www.google.com/maps/dir/?api=1&destination={encoded}&travelmode=walking"
        )
    }
}

/// The ISO week and week-year of `date`, Monday first.
pub fn iso_week_of_date(date: NaiveDate) -> (i32, i32) {
    let thursday = date + Duration::days(4 - date.weekday().num_days_from_monday() as i64);
    let january4 = NaiveDate::from_ymd_opt(thursday.year(), 1, 4).unwrap();
    let first_monday = january4 - Duration::days(january4.weekday().num_days_from_monday() as i64);
    let week = (thursday - first_monday).num_days() / 7 + 1;
    (week as i32, thursday.year())
}

fn iso_week_monday_of_date(date: NaiveDate) -> NaiveDate {
    date - Duration::days(date.weekday().num_days_from_monday() as i64)
}

/// The Monday of ISO week `week` of `week_year`.
fn iso_week_monday(week: i32, week_year: i32) -> NaiveDate {
    let january4 = NaiveDate::from_ymd_opt(week_year, 1, 4).unwrap();
    let first_monday = january4 - Duration::days(january4.weekday().num_days_from_monday() as i64);
    first_monday + Duration::weeks((week - 1) as i64)
}

/// Collapses runs of whitespace, like the Dart `_collapseWhitespace`.
fn collapse_whitespace(value: &str) -> String {
    let re = Regex::new(r"\s+").unwrap();
    re.replace_all(&value.replace('\u{00a0}', " "), " ").trim().to_string()
}

// ---------------------------------------------------------------------------
// roxmltree helpers
// ---------------------------------------------------------------------------

fn has_class(el: roxmltree::Node, class: &str) -> bool {
    el.attribute("class")
        .map(|c| c.split_whitespace().any(|token| token == class))
        .unwrap_or(false)
}

fn find_by_class<'a, 'b>(el: roxmltree::Node<'a, 'b>, class: &str) -> Option<roxmltree::Node<'a, 'b>> {
    el.descendants().find(|n| n.is_element() && has_class(*n, class))
}

fn find_all_by_class<'a, 'b>(el: roxmltree::Node<'a, 'b>, class: &str) -> Vec<roxmltree::Node<'a, 'b>> {
    el.descendants().filter(|n| n.is_element() && has_class(*n, class)).collect()
}

/// The visible text of an element, whitespace collapsed.
fn text_of(el: roxmltree::Node) -> String {
    let mut out = String::new();
    for node in el.descendants().filter(|n| n.is_text()) {
        out.push_str(node.text().unwrap_or("").trim_start_matches('\u{00a0}'));
        out.push(' ');
    }
    collapse_whitespace(&out)
}

/// The text of `el` in `language_code`, falling back to whatever it has.
///
/// The page publishes `data-sv` and `data-en` on each i18n span, so the right
/// one is taken when it exists and the visible text is the fallback.
fn localized_text(el: Option<roxmltree::Node>, language_code: &str) -> String {
    let Some(el) = el else { return String::new() };
    let attr = if language_code == "en" { "data-en" } else { "data-sv" };
    if let Some(own) = el.attribute(attr) {
        let own = collapse_whitespace(own);
        if !own.is_empty() {
            return own;
        }
    }
    if let Some(span) = find_by_class(el, "castit-i18n") {
        if let Some(nested) = span.attribute(attr) {
            let nested = collapse_whitespace(nested);
            if !nested.is_empty() {
                return nested;
            }
        }
        let text = text_of(span);
        if !text.is_empty() {
            return text;
        }
    }
    text_of(el)
}

/// The weekday a day section is for, read from its title.
///
/// The title carries the weekday in both Swedish and English, so the section
/// is read in whichever of the two it has rather than in the requested
/// language: the weekday is a label for the day, not content the user reads.
fn weekday_from_title(title: roxmltree::Node) -> Option<i32> {
    for span in find_all_by_class(title, "castit-i18n") {
        for attr in ["data-sv", "data-en"] {
            if let Some(label) = span.attribute(attr) {
                if let Some(day) = weekday_from_label(label) {
                    return Some(day);
                }
            }
        }
    }
    None
}

fn weekday_from_label(label: &str) -> Option<i32> {
    let normalized = collapse_whitespace(label).to_lowercase();
    let day = match normalized.as_str() {
        "mandag" | "monday" => 1,
        "tisdag" | "tuesday" => 2,
        "onsdag" | "wednesday" => 3,
        "torsdag" | "thursday" => 4,
        "fredag" | "friday" => 5,
        "lordag" | "saturday" => 6,
        "sondag" | "sunday" => 7,
        _ => return None,
    };
    Some(day)
}

/// Parses the Torslanda canteen page into a menu.
///
/// Returns `None` when the page holds no day at all, which is how a page that
/// has changed its markup shows up rather than as a wrong menu.
pub fn parse_torslanda_menu(
    html: &str,
    language_code: &str,
    iso_week: i32,
    iso_week_year: i32,
) -> Option<FoodMenu> {
    let document = Document::parse(html).ok()?;
    let root = document.root_element();
    let mut days: Vec<FoodMenuDay> = Vec::new();

    for section in root
        .descendants()
        .filter(|n| n.is_element() && has_class(*n, "castit-day"))
    {
        // The week's specials are not a day: they are a column of dishes that
        // run across the week.
        if has_class(section, "castit-week-specials-column") {
            continue;
        }
        let Some(title) = find_by_class(section, "castit-day__title") else {
            continue;
        };
        let Some(weekday) = weekday_from_title(title) else {
            continue;
        };
        let is_today = find_by_class(section, "castit-day__badge").is_some();

        let mut dishes = Vec::new();
        for wrap in find_all_by_class(section, "castit-dish-wrap") {
            let header = find_by_class(wrap, "castit-dish-header");
            let category = localized_text(header, language_code);
            let Some(dish_el) = find_by_class(wrap, "castit-dish") else {
                continue;
            };
            let title = localized_text(
                find_by_class(dish_el, "castit-dish__title"),
                language_code,
            );
            if title.is_empty() {
                continue;
            }
            let description =
                localized_text(find_by_class(dish_el, "castit-dish__desc"), language_code);
            dishes.push(FoodDish {
                title,
                description,
                category,
            });
        }

        days.push(FoodMenuDay { weekday, dishes, is_today });
    }

    if days.is_empty() {
        return None;
    }
    days.sort_by_key(|d| d.weekday);

    Some(FoodMenu {
        campus: SchoolLocation::Torslanda,
        iso_week,
        iso_week_year,
        days,
        fetched_at: Utc::now().timestamp_millis(),
    })
}

/// Parses the Lindholmen page into its restaurants.
///
/// The page is a single Leaflet map whose restaurants arrive as a JavaScript
/// array in a `<script>` tag. The array is well-formed JSON, so it is read
/// directly rather than through the DOM.
pub fn parse_lindholmen_restaurants(html: &str) -> Vec<FoodRestaurant> {
    let re = Regex::new(r"(?s)const\s+markers\s*=\s*(\[.*?\]);").unwrap();
    let Some(caps) = re.captures(html) else {
        return Vec::new();
    };
    let decoded: Value = match serde_json::from_str(caps.get(1).unwrap().as_str()) {
        Ok(value) => value,
        Err(_) => return Vec::new(),
    };
    let mut restaurants = Vec::new();
    if let Some(entries) = decoded.as_array() {
        for entry in entries {
            let Some(name) = entry.get("name").and_then(Value::as_str) else {
                continue;
            };
            if name.is_empty() {
                continue;
            }
            let (Some(lat), Some(lng)) = (
                entry.get("lat").and_then(Value::as_f64),
                entry.get("lng").and_then(Value::as_f64),
            ) else {
                continue;
            };
            restaurants.push(FoodRestaurant {
                id: entry.get("id").and_then(Value::as_i64).unwrap_or(0),
                name: name.to_string(),
                latitude: lat,
                longitude: lng,
                rating: entry.get("rating").and_then(Value::as_f64).unwrap_or(0.0),
                campus: FoodRestaurant::campus_for_longitude(lng),
            });
        }
    }
    restaurants.sort_by(|a, b| {
        a.name
            .to_lowercase()
            .cmp(&b.name.to_lowercase())
            .then(a.id.cmp(&b.id))
    });
    restaurants
}
// ---------------------------------------------------------------------------
// HTTP
// ---------------------------------------------------------------------------

/// Anything that can go wrong while reading a canteen page.
#[derive(Debug, PartialEq, Eq)]
pub enum FoodError {
    /// The page answered with a non-200 status.
    Http(u16),
    /// The page held no menu.
    NoMenu,
    /// The HTTP layer failed.
    Transport(String),
}

impl std::fmt::Display for FoodError {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        match self {
            FoodError::Http(code) => write!(f, "The page returned {code}."),
            FoodError::NoMenu => write!(f, "Ingen lunchmeny just nu. Restaurangen serverar catering."),
            FoodError::Transport(msg) => write!(f, "Canteen transport failed: {msg}"),
        }
    }
}

impl std::error::Error for FoodError {}

type FoodResult<T> = Result<T, FoodError>;

async fn get_text(client: &reqwest::Client, url: &str) -> FoodResult<String> {
    let response = client
        .get(url)
        .send()
        .await
        .map_err(|e| FoodError::Transport(e.to_string()))?;
    let status = response.status().as_u16();
    if status != 200 {
        return Err(FoodError::Http(status));
    }
    response
        .text()
        .await
        .map_err(|e| FoodError::Transport(e.to_string()))
}

/// Fetches and parses Torslanda's menu for `language_code`.
pub async fn fetch_torslanda_menu(
    client: &reqwest::Client,
    language_code: &str,
) -> FoodResult<FoodMenu> {
    let html = get_text(client, TORSLANDA_MENU_URL).await?;
    let today = Utc::now().date_naive();
    let (week, week_year) = iso_week_of_date(today);
    parse_torslanda_menu(&html, language_code, week, week_year).ok_or(FoodError::NoMenu)
}

/// Fetches and parses the Lindholmen restaurant list.
pub async fn fetch_lindholmen_restaurants(client: &reqwest::Client) -> FoodResult<Vec<FoodRestaurant>> {
    let html = get_text(client, LINDHOLMEN_RESTAURANTS_URL).await?;
    Ok(parse_lindholmen_restaurants(&html))
}

#[cfg(test)]
mod tests {
    use super::*;

    const DAY_TITLE_SV: &str = r#"<span class="castit-i18n" data-sv="Måndag" data-en="Monday"></span>"#;
    const DAY_TITLE_EN: &str = r#"<span class="castit-i18n" data-sv="Torsdag" data-en="Thursday"></span>"#;

    fn dish(category_sv: &str, title: &str, desc: &str) -> String {
        format!(
            r#"<div class="castit-dish-wrap"><div class="castit-dish-header" data-sv="{category_sv}" data-en="{category_sv}"></div><div class="castit-dish"><span class="castit-dish__title" data-sv="{title}" data-en="{title}"></span><span class="castit-dish__desc" data-sv="{desc}" data-en="{desc}"></span></div></div>"#
        )
    }

    #[test]
    fn torslanda_menu_reads_days_dishes_and_specials() {
        let html = format!(
            r#"<html><body>
            <section class="castit-day"><h2 class="castit-day__title">{DAY_TITLE_SV}</h2>
              <span class="castit-day__badge">I dag</span>
              {dish1}
            </section>
            <section class="castit-day castit-week-specials-column"><h2 class="castit-day__title">Specials</h2>{dish2}</section>
            <section class="castit-day"><h2 class="castit-day__title">{DAY_TITLE_EN}</h2>{dish3}</section>
            </body></html>"#,
            dish1 = dish("Dish of the day", "Köttbullar", "Med gräddsås"),
            dish2 = dish("Veckans special", "Lax", "Rökt"),
            dish3 = dish("Grönt", "Vegetarisk taco", ""),
        );
        let menu = parse_torslanda_menu(&html, "sv", 35, 2026).unwrap();
        assert_eq!(menu.campus, SchoolLocation::Torslanda);
        assert_eq!(menu.iso_week, 35);
        assert_eq!(menu.days.len(), 2);
        let monday = &menu.days[0];
        assert_eq!(monday.weekday, 1);
        assert!(monday.is_today);
        assert_eq!(monday.dishes.len(), 1);
        assert_eq!(monday.dishes[0].title, "Köttbullar");
        assert_eq!(monday.dishes[0].description, "Med gräddsås");
        assert_eq!(monday.dishes[0].category, "Dish of the day");
        assert_eq!(monday.dishes_of_the_day().len(), 1);
        let thursday = &menu.days[1];
        assert_eq!(thursday.weekday, 4);
        assert!(!thursday.is_today);
        // The specials column is not a day.
        assert!(menu.days.iter().all(|d| d.dishes.iter().all(|x| x.title != "Lax")));
    }

    #[test]
    fn torslanda_reads_english_labels() {
        let html = format!(
            r#"<section class="castit-day"><h2 class="castit-day__title">{DAY_TITLE_EN}</h2>{}</section>"#,
            dish("Green", "Taco", "")
        );
        let menu = parse_torslanda_menu(&html, "en", 35, 2026).unwrap();
        assert_eq!(menu.days[0].weekday, 4);
        assert_eq!(menu.days[0].dishes[0].title, "Taco");
    }

    #[test]
    fn torslanda_without_days_is_none() {
        assert!(parse_torslanda_menu("<html></html>", "sv", 1, 2026).is_none());
    }

    #[test]
    fn lindholmen_parses_marker_array() {
        let html = r#"<html><script>const markers = [
            {"id": 2, "name": "Zeta", "lat": 57.6, "lng": 11.95, "rating": 4.5},
            {"id": 1, "name": "Alpha", "lat": 57.7, "lng": 11.85, "rating": 0},
            {"id": 3, "name": "", "lat": 1.0, "lng": 2.0},
            {"id": 4, "name": "NoCoord"}
        ];</script></html>"#;
        let restaurants = parse_lindholmen_restaurants(html);
        assert_eq!(restaurants.len(), 2);
        // Sorted by name: Alpha (Torslanda by longitude) then Zeta.
        assert_eq!(restaurants[0].name, "Alpha");
        assert_eq!(restaurants[0].campus, SchoolLocation::Torslanda);
        assert_eq!(restaurants[1].name, "Zeta");
        assert_eq!(restaurants[1].campus, SchoolLocation::Lindholmen);
        assert_eq!(restaurants[1].rating, 4.5);
    }

    #[test]
    fn lindholmen_without_markers_is_empty() {
        assert!(parse_lindholmen_restaurants("<html>nope</html>").is_empty());
        assert!(parse_lindholmen_restaurants("<html>const markers = [broken;</html>").is_empty());
    }

    #[test]
    fn directions_url_encodes_comma() {
        let r = FoodRestaurant {
            id: 1,
            name: "X".into(),
            latitude: 57.6,
            longitude: 11.95,
            rating: 0.0,
            campus: SchoolLocation::Lindholmen,
        };
        assert!(r.walking_directions_url().contains("destination=57.600000%2C11.950000"));
    }

    #[test]
    fn menu_week_helpers() {
        let menu = FoodMenu {
            campus: SchoolLocation::Torslanda,
            iso_week: 35,
            iso_week_year: 2026,
            days: vec![FoodMenuDay { weekday: 1, dishes: vec![], is_today: false }],
            fetched_at: 0,
        };
        let monday = NaiveDate::from_ymd_opt(2026, 8, 24).unwrap();
        assert_eq!(menu.monday(), monday);
        assert!(menu.covers_week_of(NaiveDate::from_ymd_opt(2026, 8, 28).unwrap()));
        assert!(!menu.covers_week_of(NaiveDate::from_ymd_opt(2026, 8, 31).unwrap()));
        assert!(menu.day_for(NaiveDate::from_ymd_opt(2026, 8, 24).unwrap()).is_some());
        assert!(menu.day_for(NaiveDate::from_ymd_opt(2026, 8, 30).unwrap()).is_none());
    }
}