# flow_gtc

Pure Dart models, parser, and HTTP clients for the legacy GTC provschema
service. The package has no Flutter dependency.

## What it does

- Parses the `provschema.asp` class list.
- Parses `kalender.asp` week tables, including Swedish dates and month labels.
- Preserves known, combined, and unknown activity categories.
- Extracts teachers and registration timestamps from legacy tooltip markup.
- Produces stable identities that do not change when a title, teacher, or
  category is corrected.
- Fetches the legacy HTML directly as ISO-8859-1 or reads the Flow proxy's
  JSON API.

## Parsing

```dart
import 'package:flow_gtc/flow_gtc.dart';

final schedule = parseGtcSchedule(html, 'In1');
if (!schedule.isValid) {
  print(schedule.validationError);
  return;
}

for (final item in schedule.items) {
  print('${item.date}: ${item.activity.typeLabels} ${item.activity.title}');
}
```

`parseGtcSchedule` is intentionally lenient at the API boundary: malformed
HTML produces a schedule with `isValid == false` and no items. Use
`parseGtcScheduleOrThrow` when malformed input should raise a
`GtcParseException`.

The upstream dates do not contain a year. Registration timestamps anchor the
schedule year when present. For an activity without a timestamp, pass a
`referenceDate`; the parser never reads the local clock. A structurally valid
schedule with no activities does not need a year anchor.

Activity identities use the registration timestamp plus the occurrence
ordinal when a timestamp exists. Otherwise they use the ISO week, weekday,
and occurrence ordinal. Duplicate identities are disambiguated within a
schedule. Descriptive corrections keep the identity stable, and timestamped
activities keep it when they move. Activities without a registration
timestamp use their parsed schedule position and can receive a new identity
after an upstream move. `GtcScheduleItem.upstreamId` is always the activity
identity; compare the item's `date` separately when movement needs to be
detected.

## Class codes and the shared client contract

Class codes contain one or more Unicode letters or numbers and are limited to
32 Unicode code points. Use `isValidGtcClassCode` for the canonical check;
`gtcClassCodePattern` and `maxGtcClassCodeLength` expose the same contract to
Flow and the proxy.

`GtcClient` and `ProxyGtcClient` implement `GtcScheduleClient`, which exposes
`fetchClasses()` and `fetchSchedule(String classCode)`. The direct concrete
client additionally supports the optional `referenceDate` argument. Both
clients throw `GtcParseException` for a malformed schedule. A structurally
valid empty schedule is returned normally and has no items.

## Fetching directly from GTC

```dart
final client = GtcClient();
try {
  final classes = await client.fetchClasses();
  final schedule = await client.fetchSchedule('In1');
} finally {
  client.close();
}
```

The direct client uses these canonical upstream URLs:

- `https://www.gtc.com/provschema/provschema.asp`
- `https://www.gtc.com/provschema/kalender.asp?klass={class}`

The response body is always decoded as Latin-1 because that is the encoding
used by the legacy service.

## Fetching through the proxy

```dart
final client = ProxyGtcClient(baseUrl: 'http://localhost:8080');
try {
  final classes = await client.fetchClasses();
  final schedule = await client.fetchSchedule('In1');
} finally {
  client.close();
}
```

When an application already has the exact API base, use the explicit
constructor so the route is not appended twice:

```dart
final client = ProxyGtcClient.forApiBase(
  baseUrl: 'https://example.test/api/gtc',
);
```

The proxy client reads:

- `GET /api/gtc/classes`
- `GET /api/gtc/schedules/{class}`

Transport failures are reported as `GtcException` subclasses:
`GtcHttpException`, `GtcTimeoutException`, and `GtcParseException`. For the
proxy's JSON error envelope, `GtcHttpException.errorCode` contains the
machine-readable code and `GtcHttpException.message` contains the upstream
message.

## JSON

`GtcClass`, `GtcActivity`, `GtcScheduleItem`, and `GtcSchedule` expose
`toJson` and `fromJson` methods. The representation is compatible with the
Flow proxy's JSON contract.

## Development

From this directory:

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
```
