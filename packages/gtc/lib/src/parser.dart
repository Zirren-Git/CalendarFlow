/// Parser for the legacy GTC provschema HTML pages.
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'class_code.dart';
import 'date_time.dart';
import 'exceptions.dart';
import 'models.dart';

/// Parses class links from a GTC `provschema.asp` page.
///
/// Both relative and absolute links are accepted. Query parameter order does
/// not matter, and duplicate class codes are collapsed while preserving the
/// first upstream display name.
List<GtcClass> parseGtcClassList(String html) {
  final document = html_parser.parse(html);
  final classes = <GtcClass>[];
  final seenCodes = <String>{};

  for (final anchor in document.querySelectorAll('a[href]')) {
    final href = anchor.attributes['href'];
    if (href == null) continue;
    final code = _classCodeFromHref(href);
    if (code == null || !isValidGtcClassCode(code) || !seenCodes.add(code)) {
      continue;
    }
    // GTC decorates the class name with a trailing arrow (for example
    // `T1cs>`) to mark it as a link. Only the class name itself is useful,
    // so strip the decoration before exposing it.
    final displayName = _normalizeWhitespace(
      anchor.text.replaceAll(
        RegExp(r'[>\u00bb\u203a\u279c\u2192]+\s*$'),
        '',
      ),
    );
    classes.add(
      GtcClass(
        code: code,
        displayName: displayName.isEmpty ? code : displayName,
      ),
    );
  }
  return List<GtcClass>.unmodifiable(classes);
}

/// Parses a GTC `kalender.asp` schedule page.
///
/// The upstream page does not state a calendar year. When activities contain
/// registration timestamps, those timestamps provide a deterministic year
/// anchor. For a schedule without any registration timestamps, pass
/// [referenceDate] so the parser can select the matching ISO week-year. The
/// parser never consults the local clock.
///
/// Malformed or truncated documents return a schedule with `isValid == false`.
/// A structurally complete schedule with no activities is valid and has an
/// empty item list. An invalid [classCode] throws [ArgumentError] before the
/// document is parsed.
GtcSchedule parseGtcSchedule(
  String html,
  String classCode, {
  DateTime? referenceDate,
}) {
  _validateScheduleClassCode(classCode);
  try {
    final document = html_parser.parse(html);
    final parsedRows = _parseRows(document);
    final rows = parsedRows.rows;
    if (rows == null) {
      return _invalidSchedule(
        classCode,
        parsedRows.error ??
            'The schedule does not contain any recognizable week rows.',
      );
    }

    final validationError = _validateRowShape(rows);
    if (validationError != null) {
      return _invalidSchedule(classCode, validationError);
    }

    final hasActivities = rows.any(
      (row) => row.cells.any((cell) => cell.blocks.isNotEmpty),
    );
    final yearResolution = _resolveScheduleYear(
      rows,
      referenceDate: referenceDate,
      requireActivities: hasActivities,
    );
    if (yearResolution.error != null) {
      return _invalidSchedule(classCode, yearResolution.error!);
    }

    final items = <GtcScheduleItem>[];
    if (hasActivities) {
      final assignedDates = yearResolution.dates!;
      final assignedYears = yearResolution.isoWeekYears!;
      for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
        final row = rows[rowIndex];
        final rowDates = assignedDates[rowIndex];
        for (var cellIndex = 0; cellIndex < row.cells.length; cellIndex++) {
          final cell = row.cells[cellIndex];
          final date = rowDates[cellIndex];
          for (var ordinal = 0; ordinal < cell.blocks.length; ordinal++) {
            final block = cell.blocks[ordinal];
            final identity = block.registrationTimestamp == null
                ? _isoWeekIdentity(
                    isoWeekYear: assignedYears[rowIndex],
                    isoWeek: row.week,
                    weekday: cell.weekday,
                    ordinal: ordinal,
                  )
                : _registrationIdentity(
                    timestamp: block.registrationTimestamp!,
                    ordinal: ordinal,
                  );
            items.add(
              GtcScheduleItem(
                date: date,
                activity: GtcActivity(
                  id: identity,
                  title: block.title,
                  type: block.types.first,
                  combinedTypes: List<GtcActivityType>.unmodifiable(
                    block.types.skip(1),
                  ),
                  teacher: block.teacher,
                  registrationTimestamp: block.registrationTimestamp,
                ),
              ),
            );
          }
        }
      }
    }

    final uniqueItems = _ensureUniqueActivityIds(items);
    uniqueItems.sort(_compareScheduleItems);
    return GtcSchedule(
      clazz: GtcClass(code: classCode, displayName: classCode),
      items: List<GtcScheduleItem>.unmodifiable(uniqueItems),
    );
  } on FormatException catch (error) {
    return _invalidSchedule(
      classCode,
      'The schedule could not be parsed: ${error.message}',
    );
  }
}

/// Parses a schedule and throws [GtcParseException] when it is malformed.
GtcSchedule parseGtcScheduleOrThrow(
  String html,
  String classCode, {
  DateTime? referenceDate,
}) {
  final schedule = parseGtcSchedule(
    html,
    classCode,
    referenceDate: referenceDate,
  );
  if (!schedule.isValid) {
    throw GtcParseException(
      'The GTC schedule for $classCode is malformed.',
      classCode: classCode,
      validationError: schedule.validationError,
    );
  }
  return schedule;
}

/// Stateful parser facade for applications that want to supply one reference
/// date for all schedules.
final class GtcScheduleParser {
  /// Creates a parser.
  const GtcScheduleParser({this.referenceDate});

  /// Optional deterministic year anchor for schedules without timestamps.
  final DateTime? referenceDate;

  /// Parses a schedule.
  GtcSchedule parse(String html, String classCode) =>
      parseGtcSchedule(html, classCode, referenceDate: referenceDate);

  /// Parses a schedule and throws when it is malformed.
  GtcSchedule parseOrThrow(String html, String classCode) =>
      parseGtcScheduleOrThrow(html, classCode, referenceDate: referenceDate);
}

void _validateScheduleClassCode(String classCode) {
  if (!isValidGtcClassCode(classCode)) {
    throw ArgumentError.value(
      classCode,
      'classCode',
      'Must contain only Unicode letters or numbers and be at most '
          '$maxGtcClassCodeLength Unicode code points.',
    );
  }
}

String? _classCodeFromHref(String href) {
  final uri = Uri.tryParse(href);
  if (uri != null) {
    try {
      final value = uri.queryParameters['klass'];
      if (value != null && value.isNotEmpty) return value;
    } on FormatException {
      // Fall through to the more forgiving manual extraction below.
    }
  }

  final match = RegExp(
    r'(?:^|[?&])klass=([^&#]+)',
    caseSensitive: false,
  ).firstMatch(href);
  if (match == null) return null;
  try {
    return Uri.decodeQueryComponent(match.group(1)!);
  } on FormatException {
    return match.group(1);
  }
}

_RowsParseResult _parseRows(Document document) {
  final rows = <_RawRow>[];
  for (final rowElement in document.querySelectorAll('tr')) {
    final anchor = _weekAnchor(rowElement);
    if (anchor == null) continue;

    final weekMatch = RegExp(
      r'v\.(\d{1,2})(?!\d)',
      caseSensitive: false,
    ).firstMatch(anchor.text);
    if (weekMatch == null) continue;
    final week = int.parse(weekMatch.group(1)!);
    if (week < 1 || week > 53) {
      return _RowsParseResult(
        error: 'The schedule contains an invalid ISO week: $week.',
      );
    }

    final dateCells = rowElement.children
        .where((child) => child.localName == 'td')
        .where(_isDateCell)
        .toList(growable: false);
    if (dateCells.length != 7) {
      return _RowsParseResult(
        error:
            'Week $week contains ${dateCells.length} date cells instead of seven.',
      );
    }

    final cells = <_RawCell>[];
    for (var index = 0; index < dateCells.length; index++) {
      final cell = dateCells[index];
      final dateMatch = _datePattern.firstMatch(cell.text);
      if (dateMatch == null) {
        return _RowsParseResult(
          error: 'Week $week contains a cell without a valid date.',
        );
      }
      final weekdayName = dateMatch.group(1)!;
      final day = int.parse(dateMatch.group(2)!);
      final month = int.parse(dateMatch.group(3)!);
      final weekday = _weekdayNumber(weekdayName);
      if (weekday == null || weekday != index + 1) {
        return _RowsParseResult(
          error:
              'Week $week has a date whose weekday does not match its column.',
        );
      }
      if (month < 1 || month > 12 || day < 1 || day > 31) {
        return _RowsParseResult(
          error: 'Week $week contains an invalid calendar date.',
        );
      }

      final monthLabel = _extractMonthLabel(cell);
      if (monthLabel != null) {
        final labelMonth = _monthNumber(monthLabel);
        if (labelMonth == null) {
          return _RowsParseResult(
            error: 'The schedule contains an unknown month label.',
          );
        }
        if (labelMonth != month) {
          return _RowsParseResult(
            error: 'The month label $monthLabel does not match ${day}/$month.',
          );
        }
      }

      final blocks = _parseActivityBlocks(cell);
      if (blocks == null) {
        return _RowsParseResult(
          error: 'An activity in week $week could not be parsed.',
        );
      }
      cells.add(
        _RawCell(month: month, day: day, weekday: weekday, blocks: blocks),
      );
    }
    rows.add(_RawRow(week: week, cells: cells));
  }
  return _RowsParseResult(rows: rows);
}

bool _isDateCell(Element cell) {
  final width = int.tryParse(cell.attributes['width']?.trim() ?? '');
  final valign = cell.attributes['valign']?.trim().toLowerCase();
  return width == 250 && valign == 'top';
}

String? _extractMonthLabel(Element cell) {
  for (final span in cell.querySelectorAll('span')) {
    final classes = span.attributes['class']?.toLowerCase() ?? '';
    if (classes.split(RegExp(r'\s+')).contains('headmanad')) {
      return span.text.trim();
    }
  }
  return null;
}

Element? _weekAnchor(Element row) {
  for (final anchor in row.querySelectorAll('a')) {
    if (RegExp(
      r'v\.\d{1,2}(?!\d)',
      caseSensitive: false,
    ).hasMatch(anchor.text)) {
      return anchor;
    }
  }
  return null;
}

List<_RawBlock>? _parseActivityBlocks(Element cell) {
  final nodes = cell.nodes.toList(growable: false);
  final headingIndexes = <int>[];
  for (var index = 0; index < nodes.length; index++) {
    final node = nodes[index];
    if (node is Element && _isActivityHeading(node)) headingIndexes.add(index);
  }

  final blocks = <_RawBlock>[];
  if (headingIndexes.isEmpty) {
    final block = _parseActivityBlock(nodes);
    if (block == null) return null;
    if (block.hasContent) blocks.add(block);
    return blocks;
  }

  final firstHeading = headingIndexes.first;
  if (firstHeading > 0) {
    final beforeHeading = nodes.take(firstHeading).toList(growable: false);
    final unknown = _parseActivityBlock(beforeHeading);
    if (unknown == null) return null;
    if (unknown.hasContent) blocks.add(unknown);
  }

  for (
    var headingIndex = 0;
    headingIndex < headingIndexes.length;
    headingIndex++
  ) {
    final start = headingIndexes[headingIndex] + 1;
    final end = headingIndex + 1 < headingIndexes.length
        ? headingIndexes[headingIndex + 1]
        : nodes.length;
    final segment = nodes.sublist(start, end);
    final heading = nodes[headingIndexes[headingIndex]];
    final block = _parseActivityBlock(
      segment,
      heading: heading is Element ? heading : null,
    );
    if (block == null) return null;
    blocks.add(block);
  }
  return blocks;
}

_RawBlock? _parseActivityBlock(List<Node> nodes, {Element? heading}) {
  final types = heading == null
      ? const <GtcActivityType>[GtcActivityType.unknown]
      : _typesFromHeading(heading);
  final title = _collectTitle(nodes);
  final teacher = _collectTeacher(nodes);
  final timestampResult = _collectRegistrationTimestamp(nodes);
  if (timestampResult.invalid) return null;

  return _RawBlock(
    types: types.isEmpty
        ? const <GtcActivityType>[GtcActivityType.unknown]
        : types,
    title: title,
    teacher: teacher,
    registrationTimestamp: timestampResult.timestamp,
  );
}

bool _isActivityHeading(Element element) {
  final classes = element.attributes['class']?.toLowerCase() ?? '';
  if (element.localName == 'span' &&
      (classes.contains('normalröd') ||
          classes.contains('normalgrön') ||
          classes.contains('normalblå'))) {
    return true;
  }
  if (element.localName == 'b' || element.localName == 'strong') {
    final text = _normalizeWhitespace(element.text);
    return text.isNotEmpty && !_datePattern.hasMatch(text);
  }
  return false;
}

List<GtcActivityType> _typesFromHeading(Element heading) {
  final text = _normalizeWhitespace(heading.text);
  final matches = <_LabelMatch>[];
  for (final type in GtcActivityType.values) {
    if (!type.isKnown) continue;
    final pattern = RegExp(
      '${RegExp.escape(type.label)}\\b',
      caseSensitive: false,
    );
    for (final match in pattern.allMatches(text)) {
      matches.add(_LabelMatch(match.start, match.end, type));
    }
  }
  matches.sort((left, right) => left.start.compareTo(right.start));

  final types = <GtcActivityType>[];
  final occupied = <int>{};
  for (final match in matches) {
    if (occupied.any((index) => index >= match.start && index < match.end)) {
      continue;
    }
    for (var index = match.start; index < match.end; index++) {
      occupied.add(index);
    }
    if (!types.contains(match.type)) types.add(match.type);
  }

  final remainder = _removeRanges(text, occupied).trim();
  if (remainder.isNotEmpty && !_isOnlyPunctuation(remainder)) {
    types.add(GtcActivityType.unknownLabel(remainder));
  }

  if (types.isEmpty) {
    final classType = GtcActivityType.fromHtmlClasses(
      heading.attributes['class'],
    );
    if (classType != GtcActivityType.unknown) types.add(classType);
  }
  return types;
}

String _collectTitle(List<Node> nodes) {
  final buffer = StringBuffer();
  for (final node in nodes) {
    _collectVisibleText(node, buffer);
  }

  final lines = buffer
      .toString()
      .split('\n')
      .map(_normalizeWhitespace)
      .where((line) => line.isNotEmpty)
      .map((line) => line.replaceFirst(_datePattern, '').trim())
      .where((line) => line.isNotEmpty)
      .where((line) => !line.toLowerCase().startsWith('registreringstidpunkt'))
      .toList(growable: false);
  return lines.join(' ');
}

void _collectVisibleText(Node node, StringBuffer buffer) {
  if (node is Text) {
    buffer.write(node.data.replaceAll('\u00a0', ' '));
    buffer.write('\n');
    return;
  }
  if (node is! Element) return;
  if (_isExcludedTextElement(node)) return;
  if (node.localName == 'br') {
    buffer.write('\n');
    return;
  }
  for (final child in node.nodes) {
    _collectVisibleText(child, buffer);
  }
}

bool _isExcludedTextElement(Element element) {
  if (element.localName == 'script' || element.localName == 'style') {
    return true;
  }
  if (element.localName == 'i' || element.localName == 'img') {
    return true;
  }
  final classes = element.attributes['class']?.toLowerCase() ?? '';
  final classNames = classes.split(RegExp(r'\s+'));
  if (classNames.contains('headmanad') ||
      classNames.contains('tooltip') ||
      classNames.contains('tooltiptext')) {
    return true;
  }
  return false;
}

String? _collectTeacher(List<Node> nodes) {
  final teachers = <String>[];
  final seen = <Element>{};
  for (final node in nodes) {
    if (node is! Element) continue;
    final italics = <Element>[
      if (node.localName == 'i') node,
      ...node.querySelectorAll('i'),
    ];
    for (final italic in italics) {
      if (!seen.add(italic)) continue;
      final text = _normalizeWhitespace(italic.text);
      if (text.isNotEmpty && !teachers.contains(text)) teachers.add(text);
    }
  }
  return teachers.isEmpty ? null : teachers.join(', ');
}

({DateTime? timestamp, bool invalid}) _collectRegistrationTimestamp(
  List<Node> nodes,
) {
  final text = nodes.map((node) => node.text).join(' ');
  final match = _registrationPattern.firstMatch(text);
  if (match == null) {
    final hasLabel = text.toLowerCase().contains('registreringstidpunkt');
    return (timestamp: null, invalid: hasLabel);
  }
  final raw = match.group(1)!;
  final parsed = tryParseGtcDateTime(raw);
  if (parsed == null) return (timestamp: null, invalid: true);
  return (timestamp: parsed, invalid: false);
}

String? _validateRowShape(List<_RawRow> rows) {
  if (rows.isEmpty) {
    return 'The schedule does not contain any recognizable week rows.';
  }
  final seenWeeks = <int>{};
  for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
    final row = rows[rowIndex];
    if (!seenWeeks.add(row.week)) {
      return 'The schedule contains a duplicate week number.';
    }
    if (row.cells.length != 7) {
      return 'Week ${row.week} does not contain seven dates.';
    }
    if (rowIndex > 0) {
      final previous = rows[rowIndex - 1];
      if (row.week < previous.week &&
          !_isYearRollover(previous.week, row.week)) {
        return 'The schedule contains an invalid week sequence.';
      }
    }
  }
  return null;
}

({List<List<DateTime>>? dates, List<int>? isoWeekYears, String? error})
_resolveScheduleYear(
  List<_RawRow> rows, {
  DateTime? referenceDate,
  required bool requireActivities,
}) {
  final registrations = <DateTime>[];
  for (final row in rows) {
    for (final cell in row.cells) {
      for (final block in cell.blocks) {
        final timestamp = block.registrationTimestamp;
        if (timestamp != null) registrations.add(timestamp);
      }
    }
  }

  final candidateBases = <int>{};
  if (referenceDate != null) {
    final referenceYear = _isoWeekYear(referenceDate);
    candidateBases.addAll(<int>[
      referenceYear - 2,
      referenceYear - 1,
      referenceYear,
      referenceYear + 1,
      referenceYear + 2,
    ]);
  }
  if (registrations.isNotEmpty) {
    final years = registrations.map((value) => value.year);
    final minimum = years.reduce((left, right) => left < right ? left : right);
    final maximum = years.reduce((left, right) => left > right ? left : right);
    for (var year = minimum - 2; year <= maximum + 2; year++) {
      candidateBases.add(year);
    }
  }

  if (candidateBases.isEmpty) {
    if (!requireActivities) {
      final structuralBase = _firstStructurallyValidBase(rows);
      if (structuralBase == null) {
        return (
          dates: null,
          isoWeekYears: null,
          error: 'The schedule dates do not match a valid ISO week sequence.',
        );
      }
      final assignment = _assignDates(rows, structuralBase);
      return (
        dates: assignment.dates,
        isoWeekYears: assignment.isoWeekYears,
        error: null,
      );
    }
    return (
      dates: null,
      isoWeekYears: null,
      error: 'The schedule year is ambiguous because no activity has a registration timestamp; provide a reference date.',
    );
  }

  _YearCandidate? best;
  for (final base in candidateBases) {
    final assignment = _assignDates(rows, base);
    final assignedDates = assignment.dates;
    final assignedYears = assignment.isoWeekYears;
    if (assignedDates == null || assignedYears == null) continue;

    var validRegistrations = 0;
    var invalidRegistrations = 0;
    var registrationDistance = 0;
    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      for (
        var cellIndex = 0;
        cellIndex < rows[rowIndex].cells.length;
        cellIndex++
      ) {
        final cell = rows[rowIndex].cells[cellIndex];
        final eventDate = assignedDates[rowIndex][cellIndex];
        for (final block in cell.blocks) {
          final timestamp = block.registrationTimestamp;
          if (timestamp == null) continue;
          final delta = _utcDate(eventDate)
              .difference(_utcDate(timestamp))
              .inDays;
          if (delta >= -1 && delta <= 366) {
            validRegistrations++;
          } else {
            invalidRegistrations++;
          }
          registrationDistance += delta.abs();
        }
      }
    }

    var referenceDistance = 0;
    var referenceInside = false;
    if (referenceDate != null) {
      final dates = assignedDates.expand((row) => row).toList();
      final first = dates.reduce(
        (left, right) => left.isBefore(right) ? left : right,
      );
      final last = dates.reduce(
        (left, right) => left.isAfter(right) ? left : right,
      );
      final reference = _utcDate(referenceDate);
      if (reference.isBefore(_utcDate(first))) {
        referenceDistance = _utcDate(first).difference(reference).inDays;
      } else if (reference.isAfter(_utcDate(last))) {
        referenceDistance = reference.difference(_utcDate(last)).inDays;
      } else {
        referenceInside = true;
      }
    }

    final candidate = _YearCandidate(
      base: base,
      assignment: assignment,
      validRegistrations: validRegistrations,
      invalidRegistrations: invalidRegistrations,
      registrationDistance: registrationDistance,
      referenceInside: referenceInside,
      referenceDistance: referenceDistance,
      referenceYear: referenceDate == null ? null : _isoWeekYear(referenceDate),
    );
    if (best == null || _isBetterYearCandidate(candidate, best)) {
      best = candidate;
    }
  }

  if (best == null) {
    return (
      dates: null,
      isoWeekYears: null,
      error: 'The schedule dates do not match a valid ISO week sequence.',
    );
  }
  return (
    dates: best.assignment.dates,
    isoWeekYears: best.assignment.isoWeekYears,
    error: null,
  );
}

int? _firstStructurallyValidBase(List<_RawRow> rows) {
  for (var year = 2000; year <= 2099; year++) {
    final assignment = _assignDates(rows, year);
    if (assignment.dates != null) return year;
  }
  return null;
}

_DateAssignment _assignDates(List<_RawRow> rows, int firstIsoWeekYear) {
  final dates = <List<DateTime>>[];
  final isoWeekYears = <int>[];
  var isoWeekYear = firstIsoWeekYear;
  for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
    final row = rows[rowIndex];
    if (rowIndex > 0) {
      final previous = rows[rowIndex - 1];
      if (row.week <= previous.week) {
        if (!_isYearRollover(previous.week, row.week)) {
          return const _DateAssignment(dates: null, isoWeekYears: null);
        }
        isoWeekYear++;
      }
    }
    if (row.week == 53 && !_hasIsoWeek53(isoWeekYear)) {
      return const _DateAssignment(dates: null, isoWeekYears: null);
    }
    final rowDates = <DateTime>[];
    for (final cell in row.cells) {
      final date = _dateFromIsoWeek(
        isoWeekYear: isoWeekYear,
        week: row.week,
        weekday: cell.weekday,
      );
      if (date.month != cell.month || date.day != cell.day) {
        return const _DateAssignment(dates: null, isoWeekYears: null);
      }
      rowDates.add(date);
    }
    dates.add(rowDates);
    isoWeekYears.add(isoWeekYear);
  }
  return _DateAssignment(dates: dates, isoWeekYears: isoWeekYears);
}

bool _hasIsoWeek53(int year) =>
    DateTime.utc(year, 12, 31).weekday == DateTime.thursday;

bool _isYearRollover(int previousWeek, int currentWeek) =>
    currentWeek == 1 && previousWeek >= 51;

bool _isBetterYearCandidate(_YearCandidate candidate, _YearCandidate current) {
  if (candidate.validRegistrations != current.validRegistrations) {
    return candidate.validRegistrations > current.validRegistrations;
  }
  if (candidate.invalidRegistrations != current.invalidRegistrations) {
    return candidate.invalidRegistrations < current.invalidRegistrations;
  }
  if (candidate.registrationDistance != current.registrationDistance) {
    return candidate.registrationDistance < current.registrationDistance;
  }
  if (candidate.referenceInside != current.referenceInside) {
    return candidate.referenceInside;
  }
  if (candidate.referenceDistance != current.referenceDistance) {
    return candidate.referenceDistance < current.referenceDistance;
  }
  final candidateReferenceYear = candidate.referenceYear;
  if (candidateReferenceYear != null) {
    final currentReferenceYear = current.referenceYear;
    if (currentReferenceYear != null) {
      final candidateDistance = (candidate.base - candidateReferenceYear).abs();
      final currentDistance = (current.base - currentReferenceYear).abs();
      if (candidateDistance != currentDistance) {
        return candidateDistance < currentDistance;
      }
    }
  }
  return candidate.base < current.base;
}

DateTime _dateFromIsoWeek({
  required int isoWeekYear,
  required int week,
  required int weekday,
}) {
  final januaryFourth = DateTime.utc(isoWeekYear, 1, 4);
  final firstWeekMonday = januaryFourth.subtract(
    Duration(days: januaryFourth.weekday - 1),
  );
  final date = firstWeekMonday.add(
    Duration(days: (week - 1) * 7 + weekday - 1),
  );
  return DateTime(date.year, date.month, date.day);
}

int _isoWeekYear(DateTime value) {
  final date = DateTime.utc(value.year, value.month, value.day);
  final thursday = date.add(Duration(days: 4 - date.weekday));
  return thursday.year;
}

DateTime _utcDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

int _compareScheduleItems(GtcScheduleItem left, GtcScheduleItem right) {
  final dateComparison = left.date.compareTo(right.date);
  if (dateComparison != 0) return dateComparison;
  return _identityOrdinal(left.activity.id)
      .compareTo(_identityOrdinal(right.activity.id));
}

int _identityOrdinal(String identity) {
  final separator = identity.lastIndexOf('|');
  if (separator < 0 || separator == identity.length - 1) return 0;
  return int.tryParse(identity.substring(separator + 1)) ?? 0;
}

String _registrationIdentity({
  required DateTime timestamp,
  required int ordinal,
}) {
  return 'registered:'
      '${timestamp.year.toString().padLeft(4, '0')}-'
      '${timestamp.month.toString().padLeft(2, '0')}-'
      '${timestamp.day.toString().padLeft(2, '0')}T'
      '${timestamp.hour.toString().padLeft(2, '0')}:'
      '${timestamp.minute.toString().padLeft(2, '0')}:'
      '${timestamp.second.toString().padLeft(2, '0')}'
      '|$ordinal';
}

String _isoWeekIdentity({
  required int isoWeekYear,
  required int isoWeek,
  required int weekday,
  required int ordinal,
}) =>
    'week:${isoWeekYear.toString().padLeft(4, '0')}-'
    'W${isoWeek.toString().padLeft(2, '0')}-'
    '$weekday|$ordinal';

List<GtcScheduleItem> _ensureUniqueActivityIds(List<GtcScheduleItem> items) {
  final counts = <String, int>{};
  for (final item in items) {
    counts.update(item.activity.id, (count) => count + 1, ifAbsent: () => 1);
  }
  if (counts.values.every((count) => count == 1)) return items;

  final occurrences = <String, int>{};
  return <GtcScheduleItem>[
    for (final item in items)
      if (counts[item.activity.id] == 1)
        item
      else
        GtcScheduleItem(
          date: item.date,
          activity: GtcActivity(
            id:
                '${item.activity.id}@'
                '${occurrences.update(item.activity.id, (count) => count + 1, ifAbsent: () => 1)}',
            title: item.activity.title,
            type: item.activity.type,
            combinedTypes: item.activity.combinedTypes,
            teacher: item.activity.teacher,
            registrationTimestamp: item.activity.registrationTimestamp,
          ),
        ),
  ];
}

GtcSchedule _invalidSchedule(String classCode, String reason) => GtcSchedule(
  clazz: GtcClass(code: classCode, displayName: classCode),
  items: const <GtcScheduleItem>[],
  isValid: false,
  validationError: reason,
);

final RegExp _datePattern = RegExp(
  r'(Mån|Tis|Ons|Tor|Fre|Lör|Sön|Mon|Tue|Wed|Thu|Fri|Sat|Sun)'
  r'\s*(\d{1,2})\s*/\s*(\d{1,2})',
  caseSensitive: false,
);

final RegExp _registrationPattern = RegExp(
  r'Registreringstidpunkt\s*:\s*'
  r'(\d{4}-\d{2}-\d{2}(?:[ T]\d{2}:\d{2}(?::\d{2})?)?)',
  caseSensitive: false,
);

const Map<String, int> _weekdays = <String, int>{
  'mån': 1,
  'tis': 2,
  'ons': 3,
  'tor': 4,
  'fre': 5,
  'lör': 6,
  'sön': 7,
  'mon': 1,
  'tue': 2,
  'wed': 3,
  'thu': 4,
  'fri': 5,
  'sat': 6,
  'sun': 7,
};

const Map<String, int> _months = <String, int>{
  'januari': 1,
  'februari': 2,
  'mars': 3,
  'april': 4,
  'maj': 5,
  'juni': 6,
  'juli': 7,
  'augusti': 8,
  'september': 9,
  'oktober': 10,
  'november': 11,
  'december': 12,
  'january': 1,
  'february': 2,
  'march': 3,
  'may': 5,
  'june': 6,
  'july': 7,
  'august': 8,
  'october': 10,
};

int? _weekdayNumber(String value) => _weekdays[value.toLowerCase()];

int? _monthNumber(String value) => _months[value.toLowerCase()];

String _normalizeWhitespace(String value) =>
    value.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

String _removeRanges(String value, Set<int> removedIndexes) {
  final buffer = StringBuffer();
  for (var index = 0; index < value.length; index++) {
    if (!removedIndexes.contains(index)) buffer.write(value[index]);
  }
  return buffer.toString();
}

bool _isOnlyPunctuation(String value) =>
    value.replaceAll(RegExp(r'[\s\-–—:;/,().+&!?]'), '').isEmpty;

final class _RowsParseResult {
  const _RowsParseResult({this.rows, this.error});

  final List<_RawRow>? rows;
  final String? error;
}

final class _RawRow {
  const _RawRow({required this.week, required this.cells});

  final int week;
  final List<_RawCell> cells;
}

final class _RawCell {
  const _RawCell({
    required this.month,
    required this.day,
    required this.weekday,
    required this.blocks,
  });

  final int month;
  final int day;
  final int weekday;
  final List<_RawBlock> blocks;
}

final class _RawBlock {
  const _RawBlock({
    required this.types,
    required this.title,
    required this.teacher,
    required this.registrationTimestamp,
  });

  final List<GtcActivityType> types;
  final String title;
  final String? teacher;
  final DateTime? registrationTimestamp;

  bool get hasContent =>
      title.isNotEmpty || teacher != null || registrationTimestamp != null;
}

final class _LabelMatch {
  const _LabelMatch(this.start, this.end, this.type);

  final int start;
  final int end;
  final GtcActivityType type;
}

final class _YearCandidate {
  const _YearCandidate({
    required this.base,
    required this.assignment,
    required this.validRegistrations,
    required this.invalidRegistrations,
    required this.registrationDistance,
    required this.referenceInside,
    required this.referenceDistance,
    required this.referenceYear,
  });

  final int base;
  final _DateAssignment assignment;
  final int validRegistrations;
  final int invalidRegistrations;
  final int registrationDistance;
  final bool referenceInside;
  final int referenceDistance;
  final int? referenceYear;
}

final class _DateAssignment {
  const _DateAssignment({required this.dates, required this.isoWeekYears});

  final List<List<DateTime>>? dates;
  final List<int>? isoWeekYears;
}
