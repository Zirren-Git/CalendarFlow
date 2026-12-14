# flow_skola24

Client and models for the Skola24 schedule viewer
(`https://web.skola24.se/timetable/timetable-viewer/...`).

The API was reverse-engineered from the live site; the verified request and
response contract is documented in [API-NOTES.md](API-NOTES.md).

## Usage

```dart
import 'package:flow_skola24/flow_skola24.dart';

final client = Skola24Client();

// 1. Establish a session scope from the widget page.
final scope = await client.fetchScope(
  'goteborgstekniskacollege.skola24.se',
  'Göteborgs Tekniska College',
);

// 2. Resolve the school year and the class list.
final years = await client.fetchSchoolYears(scope, host);
final classes = await client.fetchClasses(scope, host, unitGuid);

// 3. Render one week of a class schedule.
final schedule = await client.fetchLessons(
  scope: scope,
  host: host,
  unitGuid: unitGuid,
  schoolYearGuid: years.first.guid,
  selectionType: Skola24SelectionType.classGuid,
  selection: classGroupGuid,
  week: 48,
  year: 2026,
);

for (final lesson in schedule.lessons) {
  print('${lesson.name} ${lesson.teacher} ${lesson.location}');
}

// 4. Or render one person's schedule by ID.
final signature = await client.fetchPersonSignature(scope, 'some-id');
final personSchedule = await client.fetchLessons(
  scope: scope,
  host: host,
  unitGuid: unitGuid,
  schoolYearGuid: years.first.guid,
  selectionType: Skola24SelectionType.person,
  selection: signature,
  week: 48,
  year: 2026,
);

client.close();
```

## Selection types

| `Skola24SelectionType` | API `selectionType` | `selection` value |
|---|---|---|
| `classGuid` | `0` | the class `groupGuid` from `fetchClasses` |
| `person` | `4` | the encrypted signature from `fetchPersonSignature` |

## Proxy client

Browser clients cannot call the Skola24 API directly because it does not send
CORS headers. The `ProxySkola24Client` talks to the Flow proxy instead:

```dart
final client = ProxySkola24Client.forApiBase(
  baseUrl: 'https://proxy.example.com/api/skola24',
);

final classes = await client.fetchClasses('scope', host, unitGuid);
final lessons = await client.fetchLessonsInRange(
  scope: 'scope',
  host: host,
  unitGuid: unitGuid,
  schoolYearGuid: schoolYearGuid,
  selectionType: Skola24SelectionType.classGuid,
  selection: classGroupGuid,
  from: DateTime(2026, 11, 23),
  to: DateTime(2026, 12, 6),
);
```

The proxy holds the school configuration and encrypts the personal ID, so the
browser never learns the upstream selection format. The proxy renders one week
at a time; `fetchLessonsInRange` requests every ISO week of the range.

A client that holds the school configuration itself reports that with
`resolvesSchoolConfiguration`. Callers use the flag to decide whether the
scope, the school unit, and the school year have to be resolved first. The
direct `Skola24Client` returns `false`, and `ProxySkola24Client` returns
`true`.

## Lesson colours

Skola24 paints every subject in its own colour, so a lesson of Matematik is
not the same colour as a lesson of Fysik. The colour lives in the `boxList` of
the render response, where each box of `type: "Lesson"` carries a `bColor` and
the `lessonGuids` it covers. `Skola24Lesson.fromJson` takes the map that
`Skola24RenderColors.fromJson` builds from it, and `Skola24Lesson.color` holds
the result as `#RRGGBB`.

```dart
final result = await client.fetchLessons(
  scope: scope,
  host: host,
  unitGuid: unitGuid,
  schoolYearGuid: schoolYearGuid,
  selectionType: Skola24SelectionType.classGuid,
  selection: classGroupGuid,
  week: 48,
  year: 2026,
);

for (final lesson in result.lessons) {
  print('${lesson.name} is painted ${lesson.color}');
}
```

A malformed colour is dropped rather than guessed at, so a colour the caller
cannot use is reported as null instead of being rendered as an arbitrary
colour.

## Errors

`fetchLessons` reports upstream problems through
`Skola24RenderResult.validationMessages` instead of throwing, so callers can
show the site's own message (for example `Felaktigt ID`). Network and session
problems throw `Skola24Exception`.

## Status

Verified against the live school on 2026-11-25 by tests that call the real
API. Four of those tests exercise the class flow, the personal-ID flow, an
unknown ID, and a date range.