/// Domain models used by the GTC schedule parser, clients, and proxy API.
///
/// The old GTC pages are week-oriented and do not include an explicit year in
/// every date cell. The parser therefore keeps upstream identity separate
/// from mutable descriptive and scheduling fields such as title, teacher,
/// category, and date.
library;

import 'class_code.dart';
import 'date_time.dart';

/// A category shown above an activity in a GTC schedule.
///
/// Known categories are [exam], [submission], [presentation], and [thesis].
/// An unknown heading is retained as an instance whose [label] contains the
/// original text (for example, `Laboration`) instead of being discarded.
final class GtcActivityType {
  const GtcActivityType._(this.name, this.label, {this.isKnown = true});

  /// A scheduled examination (`Prov`).
  static const GtcActivityType exam = GtcActivityType._('exam', 'Prov');

  /// A submission (`Inlämning`).
  static const GtcActivityType submission = GtcActivityType._(
    'submission',
    'Inlämning',
  );

  /// A presentation (`Presentation`).
  static const GtcActivityType presentation = GtcActivityType._(
    'presentation',
    'Presentation',
  );

  /// An essay-writing activity (`Uppsatsskrivning`).
  static const GtcActivityType thesis = GtcActivityType._(
    'thesis',
    'Uppsatsskrivning',
  );

  /// The fallback category used when no category could be identified.
  static const GtcActivityType unknown = GtcActivityType._(
    'unknown',
    '',
    isKnown: false,
  );

  /// All built-in category values.
  static const List<GtcActivityType> values = <GtcActivityType>[
    exam,
    submission,
    presentation,
    thesis,
    unknown,
  ];

  /// Stable machine-readable category name.
  final String name;

  /// Human-readable Swedish category label.
  final String label;

  /// Whether this is one of the categories understood by GTC.
  final bool isKnown;

  /// Parses a known Swedish label.
  ///
  /// Unknown, non-empty labels are preserved through [unknownLabel].
  static GtcActivityType fromLabel(String label) {
    final normalized = label.trim();
    final known = tryFromLabel(normalized);
    return known ?? unknownLabel(normalized);
  }

  /// Parses a known Swedish label, returning `null` for unknown labels.
  static GtcActivityType? tryFromLabel(String label) {
    final normalized = label.trim();
    for (final type in values) {
      if (type.isKnown &&
          type.label.toLowerCase() == normalized.toLowerCase()) {
        return type;
      }
    }
    return null;
  }

  /// Creates an unknown category while retaining its original label.
  static GtcActivityType unknownLabel(String label) {
    final normalized = label.trim();
    return normalized.isEmpty
        ? unknown
        : GtcActivityType._('unknown', normalized, isKnown: false);
  }

  /// Finds a built-in category from its machine-readable name.
  static GtcActivityType? tryFromName(String name) {
    final normalized = name.trim().toLowerCase();
    for (final type in values) {
      if (type.name.toLowerCase() == normalized) return type;
    }
    return null;
  }

  /// Infers a category from the legacy color class on a heading.
  static GtcActivityType fromHtmlClasses(String? classAttribute) {
    final classes = classAttribute?.toLowerCase() ?? '';
    if (classes.contains('normalröd')) return exam;
    if (classes.contains('normalgrön')) return submission;
    if (classes.contains('normalblå')) return presentation;
    return unknown;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GtcActivityType &&
          name == other.name &&
          label == other.label &&
          isKnown == other.isKnown;

  @override
  int get hashCode => Object.hash(name, label, isKnown);

  @override
  String toString() => label.isEmpty ? name : label;
}

/// A class (course group) offered by GTC.
final class GtcClass {
  /// Creates a class entry.
  const GtcClass({required this.code, required this.displayName});

  /// Stable class code used in upstream URLs.
  final String code;

  /// Text displayed by GTC for the class.
  final String displayName;

  /// Serializes this class for the proxy JSON API.
  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'displayName': displayName,
  };

  /// Deserializes a class from the proxy JSON API.
  factory GtcClass.fromJson(Map<String, dynamic> json) {
    final code = json['code'];
    final displayName = json['displayName'];
    if (code is! String || !isValidGtcClassCode(code)) {
      throw const FormatException('A GTC class must have a valid code.');
    }
    if (displayName is! String) {
      throw const FormatException('A GTC class must have a display name.');
    }
    return GtcClass(code: code, displayName: displayName);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GtcClass &&
          code == other.code &&
          displayName == other.displayName;

  @override
  int get hashCode => Object.hash(code, displayName);

  @override
  String toString() => 'GtcClass($code, $displayName)';
}

/// One activity occurrence in a GTC schedule.
///
/// [id] is an upstream identity and must not be derived from mutable display
/// fields. [type] is the primary category and [combinedTypes] contains any
/// additional categories in source order.
final class GtcActivity {
  /// Creates an activity.
  GtcActivity({
    required this.id,
    required this.title,
    this.type = GtcActivityType.unknown,
    List<GtcActivityType> combinedTypes = const <GtcActivityType>[],
    this.teacher,
    this.registrationTimestamp,
  }) : _combinedTypes = List<GtcActivityType>.unmodifiable(combinedTypes);

  /// Parsed identity of this upstream occurrence.
  final String id;

  /// Activity title shown after the category heading.
  final String title;

  /// Primary activity category.
  final GtcActivityType type;

  final List<GtcActivityType> _combinedTypes;

  /// Additional categories shown in the same heading.
  ///
  /// The exposed list is read-only and cannot be changed through this
  /// activity.
  List<GtcActivityType> get combinedTypes => _combinedTypes;

  /// Teacher or responsible staff member, when supplied by GTC.
  final String? teacher;

  /// Time at which the occurrence was registered upstream.
  final DateTime? registrationTimestamp;

  /// All categories in source order.
  List<GtcActivityType> get types => List<GtcActivityType>.unmodifiable(
    <GtcActivityType>[type, ...combinedTypes],
  );

  /// All category labels in source order.
  List<String> get typeLabels => types
      .map((category) => category.label)
      .where((label) => label.isNotEmpty)
      .toList(growable: false);

  /// Serializes this activity using the proxy API representation.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'type': type.name,
    'typeLabel': type.label,
    'teacher': teacher,
    'registrationTimestamp': registrationTimestamp?.toIso8601String(),
    'categories': typeLabels,
    'combinedTypes': <String>[
      for (final category in combinedTypes) category.label,
    ],
  };

  /// Deserializes an activity from the proxy API representation.
  ///
  /// Both the current `categories` representation and the older `type` plus
  /// `combinedTypes` representation are accepted.
  factory GtcActivity.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('A GTC activity must have a non-empty id.');
    }
    if (title is! String) {
      throw const FormatException('A GTC activity must have a title.');
    }

    final type = _activityTypeFromJson(
      name: json['type'],
      label: json['typeLabel'],
    );
    final combined = <GtcActivityType>[];
    final combinedJson = json['combinedTypes'];
    if (combinedJson != null) {
      if (combinedJson is! List) {
        throw const FormatException(
          'A GTC activity combinedTypes value must be a list.',
        );
      }
      for (final value in combinedJson) {
        if (value is! String) {
          throw const FormatException(
            'A GTC activity combined category must be a string.',
          );
        }
        combined.add(_activityTypeFromCategory(value));
      }
    }

    final categories = <GtcActivityType>[];
    final categoriesJson = json['categories'];
    if (categoriesJson != null) {
      if (categoriesJson is! List) {
        throw const FormatException(
          'A GTC activity categories value must be a list.',
        );
      }
      for (final value in categoriesJson) {
        if (value is! String) {
          throw const FormatException(
            'A GTC activity category must be a string.',
          );
        }
        categories.add(_activityTypeFromCategory(value));
      }
    }

    final allTypes = categories.isNotEmpty
        ? categories
        : <GtcActivityType>[type, ...combined];
    final uniqueTypes = <GtcActivityType>[];
    for (final category in allTypes) {
      if (!uniqueTypes.contains(category)) uniqueTypes.add(category);
    }
    if (uniqueTypes.isEmpty) uniqueTypes.add(GtcActivityType.unknown);

    final teacher = json['teacher'];
    if (teacher != null && teacher is! String) {
      throw const FormatException('A GTC activity teacher must be a string.');
    }
    final registrationTimestamp = _dateTimeFromJson(
      json['registrationTimestamp'],
      field: 'registrationTimestamp',
    );

    return GtcActivity(
      id: id,
      title: title,
      type: uniqueTypes.first,
      combinedTypes: List<GtcActivityType>.unmodifiable(uniqueTypes.skip(1)),
      teacher: teacher as String?,
      registrationTimestamp: registrationTimestamp,
    );
  }

  /// Human-readable description combining category, title, teacher, and time.
  String buildDescription() {
    final parts = <String>[];
    for (final category in types) {
      if (category.label.isNotEmpty && !parts.contains(category.label)) {
        parts.add(category.label);
      }
    }
    if (title.isNotEmpty) parts.add(title);
    if (teacher != null && teacher!.isNotEmpty) parts.add('Lärare: $teacher');
    final timestamp = registrationTimestamp;
    if (timestamp != null) {
      parts.add('Registreringstidpunkt: ${_formatTimestamp(timestamp)}');
    }
    return parts.join('\n');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GtcActivity &&
          id == other.id &&
          title == other.title &&
          type == other.type &&
          _listEquals(combinedTypes, other.combinedTypes) &&
          teacher == other.teacher &&
          registrationTimestamp == other.registrationTimestamp;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    type,
    Object.hashAll(combinedTypes),
    teacher,
    registrationTimestamp,
  );

  @override
  String toString() => 'GtcActivity($id, $title)';
}

/// An activity occurrence on a specific calendar date.
final class GtcScheduleItem {
  /// Creates a dated schedule occurrence.
  const GtcScheduleItem({required this.date, required this.activity});

  /// Calendar date of the occurrence.
  final DateTime date;

  /// Activity occurring on [date].
  final GtcActivity activity;

  /// Stable parsed identity of the activity at this occurrence.
  ///
  /// Descriptive corrections do not change this identity. Activities with a
  /// registration timestamp also retain it when the occurrence moves. Older
  /// activities without a registration timestamp use their parsed schedule
  /// position and can receive a new identity after an upstream move. Compare
  /// [date] separately when movement needs to be detected.
  String get upstreamId => activity.id;

  /// Serializes this item using the proxy API representation.
  Map<String, Object?> toJson() => <String, Object?>{
    'date': date.toIso8601String(),
    'activity': activity.toJson(),
  };

  /// Deserializes an item from the proxy API representation.
  factory GtcScheduleItem.fromJson(Map<String, dynamic> json) {
    final date = _dateTimeFromJson(json['date'], field: 'date');
    if (date == null) {
      throw const FormatException('A GTC schedule item must have a date.');
    }
    final activityJson = json['activity'];
    if (activityJson is! Map) {
      throw const FormatException('A GTC schedule item must have an activity.');
    }
    return GtcScheduleItem(
      date: date,
      activity: GtcActivity.fromJson(Map<String, dynamic>.from(activityJson)),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GtcScheduleItem &&
          date == other.date &&
          activity == other.activity;

  @override
  int get hashCode => Object.hash(date, activity);

  @override
  String toString() => 'GtcScheduleItem($date, $activity)';
}

/// A complete schedule for one class.
final class GtcSchedule {
  /// Creates a schedule.
  ///
  /// Either [clazz] or [classCode] may be supplied. When only [classCode] is
  /// supplied, a class with that code and display name is created.
  GtcSchedule({
    GtcClass? clazz,
    String? classCode,
    required List<GtcScheduleItem> items,
    this.isValid = true,
    this.validationError,
  }) : clazz =
           clazz ??
           GtcClass(code: classCode ?? '', displayName: classCode ?? ''),
       items = List<GtcScheduleItem>.unmodifiable(items);

  /// Class represented by this schedule.
  final GtcClass clazz;

  /// Chronologically ordered schedule occurrences.
  final List<GtcScheduleItem> items;

  /// Whether the source document passed structural validation.
  ///
  /// A structurally valid schedule may legitimately have no items.
  final bool isValid;

  /// Human-readable validation failure, when [isValid] is false.
  final String? validationError;

  /// Stable class code for this schedule.
  String get classCode => clazz.code;

  /// Stable upstream identity for the schedule as a whole.
  String get upstreamId => 'schedule:$classCode';

  /// Serializes this schedule using the proxy API representation.
  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'classCode': classCode,
      'items': <Map<String, Object?>>[for (final item in items) item.toJson()],
    };
    // Valid schedules retain the compact proxy representation. Invalid
    // schedules include enough state to round-trip a parser failure.
    if (!isValid) {
      json['isValid'] = false;
      json['validationError'] = validationError;
    }
    return json;
  }

  /// Deserializes a schedule from the proxy API representation.
  factory GtcSchedule.fromJson(Map<String, dynamic> json) {
    final classCode = json['classCode'];
    if (classCode is! String || !isValidGtcClassCode(classCode)) {
      throw const FormatException(
        'A GTC schedule must have a valid class code.',
      );
    }
    final itemsJson = json['items'];
    if (itemsJson is! List) {
      throw const FormatException('A GTC schedule must have an items list.');
    }
    final items = <GtcScheduleItem>[];
    for (final value in itemsJson) {
      if (value is! Map) {
        throw const FormatException('A GTC schedule item must be an object.');
      }
      items.add(GtcScheduleItem.fromJson(Map<String, dynamic>.from(value)));
    }
    final isValid = json['isValid'];
    if (isValid != null && isValid is! bool) {
      throw const FormatException(
        'A GTC schedule isValid value must be boolean.',
      );
    }
    final validationError = json['validationError'];
    if (validationError != null && validationError is! String) {
      throw const FormatException(
        'A GTC schedule validationError value must be a string.',
      );
    }
    return GtcSchedule(
      clazz: GtcClass(code: classCode, displayName: classCode),
      items: items,
      isValid: isValid is bool ? isValid : true,
      validationError: validationError is String ? validationError : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GtcSchedule &&
          clazz == other.clazz &&
          _listEquals(items, other.items) &&
          isValid == other.isValid &&
          validationError == other.validationError;

  @override
  int get hashCode =>
      Object.hash(clazz, Object.hashAll(items), isValid, validationError);

  @override
  String toString() => 'GtcSchedule($classCode, ${items.length} items)';
}

GtcActivityType _activityTypeFromCategory(String value) {
  final byLabel = GtcActivityType.tryFromLabel(value);
  if (byLabel != null) return byLabel;
  return GtcActivityType.tryFromName(value) ?? GtcActivityType.fromLabel(value);
}

GtcActivityType _activityTypeFromJson({Object? name, Object? label}) {
  final normalizedName = name is String ? name : '';
  final normalizedLabel = label is String ? label.trim() : '';

  if (normalizedLabel.isNotEmpty) {
    return GtcActivityType.fromLabel(normalizedLabel);
  }

  if (normalizedName.isNotEmpty) {
    final byName = GtcActivityType.tryFromName(normalizedName);
    if (byName != null) return byName;
  }
  return GtcActivityType.unknown;
}

DateTime? _dateTimeFromJson(Object? value, {required String field}) {
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('The GTC $field must be an ISO-8601 string.');
  }
  final parsed = tryParseGtcDateTime(value);
  if (parsed == null) {
    throw FormatException('The GTC $field is not a valid ISO-8601 value.');
  }
  return parsed;
}

String _formatTimestamp(DateTime value) {
  final local = value.isUtc ? value.toLocal() : value;
  final date =
      '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
  final time =
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
  return '$date $time';
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) return true;
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
