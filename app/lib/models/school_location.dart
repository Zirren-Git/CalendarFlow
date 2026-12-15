/// Which campus a student is at, read from the room the timetable gives them.
library;

/// The campuses the timetable can place the user at.
enum SchoolLocation {
  /// Volvo Torslanda, the main campus.
  torslanda,

  /// Lindholmen, the campus across the river.
  lindholmen;

  /// The campus used when a room says nothing recognisable.
  ///
  /// Lindholmen, because the school's own list treats anything that is not one
  /// of the named Torslanda rooms as Lindholmen, so a new or renamed room is
  /// Lindholmen far more often than it is Torslanda.
  static const SchoolLocation fallback = SchoolLocation.lindholmen;
}

/// Room codes the school publishes for Torslanda.
///
/// The mapping is by room code rather than by room name, because the code is
/// the only part of a timetable entry that is stable from week to week: a
/// subject name changes, a teacher changes, a room code does not. Anything not
/// in this set is Lindholmen, which is the school's own rule for the rooms it
/// does not name.
const Set<String> _torslandaRooms = <String>{
  'p',
  't',
  'tb',
  'danicas',
};

/// The campus the user is at for [room], or null when it says nothing.
///
/// The room string is what the school timetable publishes, so it is compared
/// in a way that survives the variations of that source: casing, punctuation,
/// and a code that arrives attached to the rest of the room name, such as
/// `Torslanda P`, `P 2`, or `P2`. Matching is done on whole tokens rather than
/// on a substring, so a room called `Picadeli` is not read as the Torslanda
/// room `P`.
SchoolLocation? locationForRoom(String? room) {
  if (room == null) return null;
  final tokens = _tokensOf(room);
  if (tokens.isEmpty) return null;

  // An explicit campus name wins, whatever the room code is, because the
  // school names the campus in the room string for the rooms it wants
  // disambiguated.
  if (tokens.any((token) => token == 'torslanda' || token == 'volvo')) {
    return SchoolLocation.torslanda;
  }
  if (tokens.contains('lindholmen')) return SchoolLocation.lindholmen;

  if (tokens.any(_torslandaRooms.contains)) {
    return SchoolLocation.torslanda;
  }
  return null;
}

/// The campuses the user is at across one day, in the order they are at them.
///
/// The rooms are given in the order the day's lessons happen, because the
/// question the answer addresses is which campus the user is on at the start of
/// the day and which they are on by the end. A day that never leaves one campus
/// therefore returns one entry, and a day that crosses the river returns two,
/// even if it crosses back again in between.
List<SchoolLocation> placesOfDay(Iterable<String?> rooms) {
  final places = <SchoolLocation>[];
  final seen = <SchoolLocation>{};
  for (final room in rooms) {
    final place = locationForRoom(room) ?? SchoolLocation.fallback;
    // Each campus once, in the order the day reaches it. The consumer reads
    // the first and the last entry, so a day that crosses the river and comes
    // back must keep both campuses rather than list every run: otherwise it
    // reads as starting and ending where it started.
    if (seen.add(place)) places.add(place);
  }
  return List<SchoolLocation>.unmodifiable(places);
}

/// The campus name as the school writes it, for a tab label or a card.
String locationLabel(SchoolLocation location) => switch (location) {
  SchoolLocation.torslanda => 'Torslanda',
  SchoolLocation.lindholmen => 'Lindholmen',
};

/// Splits a room string into lowercase words, dropping punctuation.
///
/// Swedish characters are folded rather than dropped, so a room written `Linn\u00e9s`
/// becomes `linnas` and can still be compared against a published room code.
/// Folding does not put a room on a campus by itself, because `linnas` is not a
/// code the school publishes for Torslanda.
///
/// A room written with no separator, such as `P2`, is split so that the letter
/// and the number both become tokens.
List<String> _tokensOf(String room) {
  final folded = room
      .toLowerCase()
      .replaceAll('\u00e5', 'a')
      .replaceAll('\u00e4', 'a')
      .replaceAll('\u00f6', 'o')
      .replaceAll('\u00e9', 'e')
      .replaceAll('\u00fc', 'u');
  // Letters and digits are separate runs, so P2 is the tokens p and 2
  // rather than one token p2 that matches neither the room code nor any room
  // the school names. Whole tokens are compared, so p2 would otherwise fall
  // through to the campus it does not name.
  return RegExp(r'[a-z]+|[0-9]+')
      .allMatches(folded)
      .map((match) => match.group(0)!)
      .toList(growable: false);
}