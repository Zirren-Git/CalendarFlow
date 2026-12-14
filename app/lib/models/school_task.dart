import 'dart:convert';

/// The kind of school item a task is attached to.
enum SchoolLinkKind { none, lesson, test }

/// One preparation task or reminder attached to the school timetable.
///
/// The link is stored by upstream id rather than by a database id, because a
/// lesson or test can be re-fetched while the task stays the same. The title is
/// kept as a fallback for the moment the schedule is not loaded, and for tasks
/// whose upstream entry has disappeared.
class SchoolTask {
  const SchoolTask({
    required this.id,
    required this.title,
    this.notes = '',
    this.dueAt,
    this.done = false,
    this.linkKind = SchoolLinkKind.none,
    this.linkId = '',
    this.linkTitle = '',
    this.createdAt,
  });

  final String id;
  final String title;
  final String notes;
  final DateTime? dueAt;
  final bool done;

  /// Which upstream kind this task belongs to.
  final SchoolLinkKind linkKind;

  /// Upstream lesson guid or test activity id, or an empty string for manual.
  final String linkId;

  /// Cached title of the linked item, used before the schedule is loaded.
  final String linkTitle;

  final DateTime? createdAt;

  bool get isLinked => linkKind != SchoolLinkKind.none && linkId.isNotEmpty;

  SchoolTask copyWith({
    String? title,
    String? notes,
    DateTime? dueAt,
    bool clearDue = false,
    bool? done,
    SchoolLinkKind? linkKind,
    String? linkId,
    String? linkTitle,
  }) => SchoolTask(
    id: id,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    dueAt: clearDue ? null : (dueAt ?? this.dueAt),
    done: done ?? this.done,
    linkKind: linkKind ?? this.linkKind,
    linkId: linkId ?? this.linkId,
    linkTitle: linkTitle ?? this.linkTitle,
    createdAt: createdAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'notes': notes,
    'dueAt': dueAt?.toIso8601String(),
    'done': done,
    'linkKind': linkKind.name,
    'linkId': linkId,
    'linkTitle': linkTitle,
    'createdAt': createdAt?.toIso8601String(),
  };

  static SchoolTask? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    if (id is! String || id.isEmpty || title is! String || title.isEmpty) {
      return null;
    }
    final dueAt = DateTime.tryParse('${value['dueAt'] ?? ''}');
    final createdAt = DateTime.tryParse('${value['createdAt'] ?? ''}');
    final linkKind = SchoolLinkKind.values.firstWhere(
      (kind) => kind.name == value['linkKind'],
      orElse: () => SchoolLinkKind.none,
    );
    final linkId = value['linkId'];
    final linkTitle = value['linkTitle'];
    return SchoolTask(
      id: id,
      title: title,
      notes: (value['notes'] as String?) ?? '',
      dueAt: dueAt,
      done: value['done'] == true,
      linkKind: linkKind,
      linkId: linkId is String ? linkId : '',
      linkTitle: linkTitle is String ? linkTitle : '',
      createdAt: createdAt,
    );
  }

  static List<SchoolTask> decodeList(String? source) {
    if (source == null || source.isEmpty) return const [];
    final decoded = jsonDecode(source);
    if (decoded is! List) return const [];
    return decoded
        .map(SchoolTask.fromJson)
        .whereType<SchoolTask>()
        .toList(growable: false);
  }

  static String encodeList(Iterable<SchoolTask> tasks) =>
      jsonEncode([for (final task in tasks) task.toJson()]);
}
