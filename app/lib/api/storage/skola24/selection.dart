/// The selection a Skola24 import runs against.
library;

/// What kind of schedule a Skola24 import reads.
enum Skola24SelectionKind {
  /// A class offered by the school.
  class_,

  /// One person's schedule, looked up by the person's own ID.
  person,
}

/// A validated selection for a Skola24 import.
///
/// The scope is the stable identity of the selection and is used to key the
/// imported calendar items. It is the class name for a class selection and
/// the personal ID for a person selection.
final class Skola24Selection {
  const Skola24Selection({
    required this.kind,
    required this.scope,
    this.classGuid,
    this.className,
  });

  /// A class selection.
  ///
  /// The scope of a class selection is the class name, which is also the last
  /// part of the class link on the school website.
  Skola24Selection.class_({
    required String this.classGuid,
    required String this.className,
  }) : kind = Skola24SelectionKind.class_,
       scope = className;

  /// A personal schedule selection.
  const Skola24Selection.person({required this.scope})
    : kind = Skola24SelectionKind.person,
      classGuid = null,
      className = null;

  /// What kind of schedule this selection reads.
  final Skola24SelectionKind kind;

  /// Stable identity of the selection.
  ///
  /// For a class this is the class name, for a person the personal ID.
  final String scope;

  /// The upstream guid of the selected class.
  ///
  /// `null` for a personal selection.
  final String? classGuid;

  /// The display name of the selected class.
  ///
  /// `null` for a personal selection.
  final String? className;

  /// A human-readable label of the selection.
  String get label =>
      kind == Skola24SelectionKind.class_ ? (className ?? scope) : scope;
}
