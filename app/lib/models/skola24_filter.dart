import 'dart:convert';

/// A saved timetable filter.
///
/// The filter is stored as JSON inside settings, so it can be exported with the
/// rest of the user's setup without a database migration.
class Skola24FilterPreset {
  const Skola24FilterPreset({
    required this.id,
    required this.name,
    this.subject = '',
    this.teacher = '',
    this.room = '',
  });

  final String id;
  final String name;
  final String subject;
  final String teacher;
  final String room;

  bool get isEmpty => name.trim().isEmpty;

  bool matches({
    required String subject,
    required String teacher,
    required String room,
  }) {
    if (this.subject.trim().isNotEmpty &&
        !subject.toLowerCase().contains(this.subject.toLowerCase().trim())) {
      return false;
    }
    if (this.teacher.trim().isNotEmpty &&
        !teacher.toLowerCase().contains(this.teacher.toLowerCase().trim())) {
      return false;
    }
    if (this.room.trim().isNotEmpty &&
        !room.toLowerCase().contains(this.room.toLowerCase().trim())) {
      return false;
    }
    return true;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'subject': subject,
    'teacher': teacher,
    'room': room,
  };

  static Skola24FilterPreset? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final name = value['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    return Skola24FilterPreset(
      id: id,
      name: name,
      subject: (value['subject'] as String?) ?? '',
      teacher: (value['teacher'] as String?) ?? '',
      room: (value['room'] as String?) ?? '',
    );
  }

  static List<Skola24FilterPreset> decodeList(Iterable<String> source) => source
      .map((entry) => fromJson(jsonDecode(entry)))
      .whereType<Skola24FilterPreset>()
      .toList(growable: false);

  static String encode(Skola24FilterPreset preset) =>
      jsonEncode(preset.toJson());
}
