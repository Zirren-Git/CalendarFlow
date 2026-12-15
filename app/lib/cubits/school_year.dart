import 'package:flow/api/school_year.dart';
import 'package:flow/api/storage/sources.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Writes the school year a timetable describes into the calendar.
///
/// The cubit reads the timetable the Skola24 cubit already holds, so no second
/// request is made and the answer follows the class the user selected.
final class SchoolYearState {
  final SchoolYear year;

  /// Whether a derivation is running.
  final bool loading;

  /// Why the derivation or the write failed, if it did.
  final String? error;

  /// Whether the year's items were written to the calendar.
  final bool written;

  const SchoolYearState({
    required this.year,
    this.loading = false,
    this.error,
    this.written = false,
  });

  SchoolYearState copyWith({
    SchoolYear? year,
    bool? loading,
    Object? error = _unset,
    bool? written,
  }) {
    return SchoolYearState(
      year: year ?? this.year,
      loading: loading ?? this.loading,
      error: identical(error, _unset) ? this.error : error as String?,
      written: written ?? this.written,
    );
  }

  static const Object _unset = Object();
}

final class SchoolYearCubit extends Cubit<SchoolYearState> {
  final Skola24Cubit skola24;
  final SourcesService sources;

  SchoolYearCubit(this.sources, this.skola24)
    : super(SchoolYearState(year: SchoolYear.empty()));

  /// The lessons of the timetable, in the shape [deriveSchoolYear] takes.
  ///
  /// The timetable is fetched once for the schedule tab and then kept on the
  /// service, so this reads it back instead of fetching it a second time.
  List<({DateTime start, DateTime end})> get _lessons => [
    for (final lesson in skola24.service.lastSchedule)
      (start: lesson.start, end: lesson.end),
  ];

  /// Derives the school year from the loaded timetable.
  ///
  /// An empty year means the timetable holds no lessons, which the caller
  /// reports as a reason nothing can be added.
  Future<void> load() async {
    if (state.loading) return;
    emit(state.copyWith(loading: true, error: null, written: false));
    try {
      final year = deriveSchoolYear(_lessons);
      emit(state.copyWith(year: year, loading: false));
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  /// Writes the start and the end of the school year into the calendar.
  ///
  /// [startName] and [endName] are the titles the calendar shows, so the
  /// caller passes them from the current interface language. The write is
  /// idempotent: the same entries are updated rather than added again.
  Future<void> addEvents({
    required String startName,
    required String endName,
  }) async {
    if (state.loading) return;
    emit(state.copyWith(loading: true, error: null));
    try {
      final year = deriveSchoolYear(_lessons);
      await _write(
        year,
        startName: startName,
        endName: endName,
      );
      emit(state.copyWith(year: year, loading: false, written: true));
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  Future<void> _write(
    SchoolYear year, {
    required String startName,
    required String endName,
  }) async {
    for (final item in schoolYearEvents(
      year,
      startName: startName,
      endName: endName,
    )) {
      // `createCalendarItem` inserts a new row and returns the item with its
      // identifier, so an entry that already exists is found by that
      // identifier below and updated instead of duplicated.
      final existing = await sources.local.calendarItem.getCalendarItem(
        item.id!,
      );
      if (existing == null) {
        await sources.local.calendarItem.createCalendarItem(item);
      } else {
        await sources.local.calendarItem.updateCalendarItem(item);
      }
    }
  }
}
