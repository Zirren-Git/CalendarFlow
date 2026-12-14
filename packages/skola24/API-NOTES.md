# Skola24 timetable viewer API — verified notes

All findings below were verified against the live site on 2026-11-25 with the
built-in browser (DevTools network capture) and re-verified from a plain
HTTP client (curl) that only uses the documented steps.

Widget page (the URL the user gives):

    https://web.skola24.se/timetable/timetable-viewer/<host>/<school>/

Example:

    https://web.skola24.se/timetable/timetable-viewer/goteborgstekniskacollege.skola24.se/G%C3%B6teborgs%20Tekniska%20College/

The HTML contains the widget element:

    <nova-widget identifier="..." entry="..." scope="8a22163c-8662-4535-9050-bc5e1923df48" ...>

## Session setup (required)

1. `GET` the widget page. Keep the cookies (`ASP.NET_SessionId`, `s24_tenant`,
   `TS01...`) and parse the `scope` attribute of `<nova-widget>`.
2. Every API call sends `X-Scope: <scope>` and `Content-Type: application/json`.
   Without the header the server answers with an HTML error page; with a
   wrong/unknown scope it answers `500`.

The API answers JSON. Bodies are posted as JSON.

## Endpoints

All are `POST https://web.skola24.se/api/...` with the `X-Scope` header.

### get/active/school/years

Body:

    {"hostName":"<host>","checkSchoolYearsFeatures":false}

Response `data.activeSchoolYears[]` = `{guid, name, from, to}`.

### get/timetable/selection

Body:

    {"hostName":"<host>","unitGuid":"<unitGuid>","filters":{...}}

`filters` is a map of the lists to return (`class`, `course`, `group`,
`period`, `room`, `resource`, `student`, `subject`, `teacher`; all booleans).

Response `data.classes[]` = `{groupGuid, groupName, selectableBy}` — the class
list. `student`, `teacher`, and `room` return empty for this school for an
anonymous visitor (the units endpoint reports `students: false`).

### get/timetable/render/key

Body: `null`. Response `data.key`.

The key is short-lived and single-use: fetch it immediately before the render
call.

### render/timetable

Body:

    {
      "renderKey": "<key>",
      "host": "<host>",
      "unitGuid": "<unitGuid>",
      "schoolYear": "<guid from active/school/years>",
      "startDate": null,
      "endDate": null,
      "scheduleDay": 0,
      "blackAndWhite": false,
      "width": 1000,
      "height": 800,
      "selectionType": <0 for a class, 4 for a personal ID>,
      "selection": "<class groupGuid> or <encrypted signature>",
      "showHeader": false,
      "periodText": "",
      "week": <ISO week number>,
      "year": <year>,
      "privateFreeTextMode": null,
      "privateSelectionMode": false,
      "customerKey": "",
      "personalTimetable": false
    }

Response `data`:

* `lessonInfo[]` — the semantic lesson list, the recommended parse target:
  `{guidId, texts: [name, teacher, location], timeStart: "HH:mm:ss",
  timeEnd: "HH:mm:ss", dayOfWeekNumber: 1..5, blockName}`.
* `textList` / `boxList` / `lineList` — positional rendering data (only needed
  if a pixel layout is wanted).
* `metadata[]` — `{schoolName, lastPublished}`.

`data.lessonInfo` is `null` and `validation` holds a message when the
selection is unknown (for example `"Felaktigt ID"` for an unknown personal ID).

### encrypt/signature (personal schedule by ID)

Body:

    {"signature":"<the ID the user typed>"}

Response `data.signature` = an encrypted token.

Then render with `selectionType: 4` and `selection` set to that token.

Verified behaviour: the ID is honored — different IDs return different
schedules, and an unknown ID returns the validation message `"Felaktigt ID"`.

## Week and year

`week`/`year` select one week. `scheduleDay: 0` renders the whole week;
`scheduleDay: 1..5` renders a single day.