/// Stable source key used for Skola24 provenance and scheduler state.
const String skola24SourceKey = 'skola24';

/// Host of the Skola24 school that Flow imports schedules for.
const String skola24Host = 'goteborgstekniskacollege.skola24.se';

/// Display name of the Skola24 school that Flow imports schedules for.
const String skola24SchoolName = 'Göteborgs Tekniska College';

/// How many weeks ahead of the current week are imported by default.
const int skola24DefaultWeeksAhead = 4;

/// How many weeks behind the current week are imported by default.
///
/// The past is kept so that alarms and the calendar still show what happened
/// after a schedule change.
const int skola24DefaultWeeksBehind = 1;
