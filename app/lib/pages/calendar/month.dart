import 'package:collection/collection.dart';
import 'package:flow/helpers/color.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/helpers/event.dart';
import 'package:flow/pages/calendar/page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'dart:typed_data';

import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow_api/models/model.dart';

import '../../cubits/settings.dart';
import '../../widgets/paging/error.dart';
import 'filter.dart';
import 'tile.dart';

class CalendarMonthView extends StatefulWidget {
  final CalendarFilter filter;
  final String search;
  final ValueChanged<CalendarFilter> onFilterChanged;

  const CalendarMonthView({
    super.key,
    required this.filter,
    this.search = '',
    required this.onFilterChanged,
  });

  @override
  State<CalendarMonthView> createState() => _CalendarMonthViewState();
}

class _CalendarMonthViewState extends State<CalendarMonthView>
    with SingleTickerProviderStateMixin {
  late final FlowCubit _cubit;
  int _month = 0, _year = 0, _startOfWeek = 0;
  late final DateTime _now;
  late Future<List<List<SourcedConnectedModel<CalendarItem, Event?>>>>
  _appointments;

  /// Drives the month-change animation.
  late final AnimationController _monthAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  /// Direction of the animation in progress. +1 moves to a later month, -1 to
  /// an earlier one.
  int _slideDirection = 1;

  /// Vertical distance a two-finger drag has covered since the last month
  /// change.
  double _gestureTravel = 0;

  /// Whether the gesture in progress uses two fingers.
  bool _isTwoFingerDrag = false;

  /// How far a two-finger drag has to travel before the month changes.
  static const _monthSwipeThreshold = 120;

  @override
  void initState() {
    _now = DateTime.now();
    super.initState();
    _cubit = context.read<FlowCubit>();
    _month = _now.month;
    _year = _now.year;
    _startOfWeek = context.read<SettingsCubit>().state.startOfWeek;

    _appointments = _fetchCalendarItems();
    _monthAnimation.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _monthAnimation.value = 0;
      }
    });
  }

  @override
  void dispose() {
    _monthAnimation.dispose();
    super.dispose();
  }

  DateTime get _date => DateTime(
    _year,
    _month,
    1,
    _now.hour,
    _now.minute,
    _now.second,
  ).getStartOfWeek(_startOfWeek + 1);

  int _getDaysInView() => 6 * 7;

  /// The colour that marks a day: the colour of its most common category.
  ///
  /// A day that holds both an exam and a lesson shows the colour of whichever
  /// category has more entries, so the circle stays a single readable colour.
  Color _resolveDayColor(
    BuildContext context,
    List<SourcedConnectedModel<CalendarItem, Event?>> items,
  ) {
    if (items.isEmpty) {
      return Theme.of(context).colorScheme.primary;
    }
    final settings = context.read<SettingsCubit>().state;
    final counts = <CalendarItemCategory, int>{};
    for (final item in items) {
      final category = item.main.category;
      counts[category] = (counts[category] ?? 0) + 1;
    }
    CalendarItemCategory? best;
    for (final category in CalendarItemCategory.values) {
      if (counts[category] == null) continue;
      if (best == null || counts[category]! > counts[best]!) best = category;
    }
    final category = best ?? CalendarItemCategory.none;
    final representative = items.firstWhereOrNull(
      (item) => item.main.category == category,
    );
    final resolved = representative?.main.resolveColor(
          lessonColor: resolveCategoryColor(
            CalendarItemCategory.lesson,
            lessonColor: settings.lessonColor,
            examColor: settings.examColor,
          ),
          examColor: resolveCategoryColor(
            CalendarItemCategory.exam,
            lessonColor: settings.lessonColor,
            examColor: settings.examColor,
          ),
          useScheduleColors: settings.useScheduleColors,
        ) ??
        Theme.of(context).colorScheme.primary;
    // The badge carries a subject's colour, so it is fitted the same way the
    // timetable block is: a school's saturated colour would otherwise glow on
    // the dark surface as a small fluorescent dot.
    return fitSurfaceColor(resolved, Theme.of(context).brightness);
  }

  /// A foreground colour that stays readable on [background].
  ///
  /// The day badges are coloured by category, and several of the imported
  /// colours are dark enough that white-on-colour is hard to read.
  Color? _readableOn(Color background) => onColorFor(background);

  Future<List<List<SourcedConnectedModel<CalendarItem, Event?>>>>
  _fetchCalendarItems() async {
    if (!mounted) {
      return [];
    }

    var sources = _cubit.getCurrentServicesMap();
    if (widget.filter.source != null) {
      sources = {
        widget.filter.source!: _cubit.getService(widget.filter.source!),
      };
    }
    final days = _getDaysInView();
    final appointments = <List<SourcedConnectedModel<CalendarItem, Event?>>>[
      for (int i = 0; i < days; i++) [],
    ];
    final date = _date;
    for (final source in sources.entries) {
      for (int i = 0; i < days; i++) {
        final fetchedDay = await source.value.calendarItem?.getCalendarItems(
          date: date.addDays(i),
          status: EventStatus.values
              .where(
                (element) => !widget.filter.hiddenStatuses.contains(element),
              )
              .toList(),
          categories: widget.filter.visibleCategories,
          search: widget.search,
          eventId: widget.filter.event,
          groupIds: widget.filter.groups,
          resourceIds: widget.filter.resources,
        );
        if (fetchedDay == null) continue;
        appointments[i].addAll(
          fetchedDay.map((e) => SourcedModel(source.key, e)),
        );
      }
    }
    return appointments;
  }

  void _addMonth(int add) {
    setState(() {
      final dateTime = DateTime(_year, _month + add, 1);
      _month = dateTime.month;
      _year = dateTime.year;
      _appointments = _fetchCalendarItems();
    });
    _animateMonthChange(add >= 0 ? 1 : -1);
  }

  /// Slides the grid out of the way and back so the new month is understood as
  /// a movement through time rather than a jump.
  void _animateMonthChange(int direction) {
    _slideDirection = direction;
    _monthAnimation.forward(from: 0);
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _isTwoFingerDrag = details.pointerCount >= 2;
    _gestureTravel = 0;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (!_isTwoFingerDrag) return;
    _gestureTravel += details.focalPointDelta.dy;
    if (_gestureTravel.abs() < _monthSwipeThreshold) return;
    // Dragging up moves forward in time, dragging down moves back.
    final direction = _gestureTravel < 0 ? 1 : -1;
    _gestureTravel = 0;
    _addMonth(direction);
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    _gestureTravel = 0;
    _isTwoFingerDrag = false;
  }

  void _refresh() => setState(() {
    _appointments = _fetchCalendarItems();
  });

  @override
  void didUpdateWidget(covariant CalendarMonthView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter != widget.filter) {
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return LayoutBuilder(
      builder: (context, constraints) => CreateEventScaffold(
        onCreated: _refresh,
        event: widget.filter.sourceEvent,
        child: Column(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CalendarFilterView(
                  initialFilter: widget.filter,
                  onChanged: (value) {
                    _refresh();
                    widget.onFilterChanged(value);
                  },
                  past: false,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ElevatedButton(
                      onPressed: () => _addMonth(-1),
                      child: const PhosphorIcon(PhosphorIconsLight.caretLeft),
                    ),
                    // The month name shrinks instead of pushing the buttons
                    // off the edge: on a narrow screen a long month name and
                    // two buttons do not fit side by side at their natural
                    // widths.
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const PhosphorIcon(
                              PhosphorIconsLight.calendarBlank,
                            ),
                            isSelected:
                                _year == DateTime.now().year &&
                                _month == DateTime.now().month,
                            onPressed: () {
                              setState(() {
                                final now = DateTime.now();
                                _month = now.month;
                                _year = now.year;
                                _appointments = _fetchCalendarItems();
                              });
                            },
                          ),
                          Flexible(
                            child: GestureDetector(
                              child: Text(
                                DateFormat.yMMMM(locale)
                                    .formatCapitalized(_date.addDays(7)),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate:
                                      DateTime.fromMicrosecondsSinceEpoch(0),
                                  lastDate: _date.addYears(200),
                                );
                                if (date != null) {
                                  setState(() {
                                    _month = date.month;
                                    _year = date.year;
                                    _appointments = _fetchCalendarItems();
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => _addMonth(1),
                      child: const PhosphorIcon(PhosphorIconsLight.caretRight),
                    ),
                  ],
                ),
                const Divider(),
              ],
            ),
            Expanded(
              child:
                  FutureBuilder<
                    List<List<SourcedConnectedModel<CalendarItem, Event?>>>
                  >(
                    future: _appointments,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        // A failed fetch shows the shared error indicator
                        // with a retry, instead of the raw error text.
                        return ErrorIndicatorDisplay(
                          onTryAgain: () => setState(() {
                            _appointments = _fetchCalendarItems();
                          }),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final appointments = snapshot.data!;
                      // The month is laid out to fill the available height so
                      // the whole month is visible without scrolling, on
                      // phones as well as on desktop.
                      return LayoutBuilder(
                        builder: (context, gridConstraints) {
                          // The grid holds one row of weekday names above the
                          // days, so the row count includes that header row.
                          // Dividing only by the days leaves the grid taller
                          // than the space it is given, and the last row is
                          // clipped away because the grid does not scroll.
                          final rows = (appointments.length + 7) / 7;
                          final cellHeight = (gridConstraints.maxHeight / rows)
                              .clamp(28.0, 4000.0);
                          final grid = GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: appointments.length + 7,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 7,
                                  childAspectRatio:
                                      gridConstraints.maxWidth / 7 / cellHeight,
                                ),
                            itemBuilder: (context, index) {
                              if (index < 7) {
                                return LayoutBuilder(
                                  builder: (context, constraints) {
                                    final current = _date.addDays(index);
                                    var text = DateFormat.EEEE(locale)
                                        .formatCapitalized(current);
                                    if (constraints.maxWidth < 150) {
                                      text = DateFormat.E(locale)
                                          .formatCapitalized(current);
                                    }
                                    return Center(
                                      child: Text(
                                        text,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              color:
                                                  current.weekday ==
                                                      _now.weekday
                                                  ? Theme.of(context)
                                                        .primaryColor
                                                  : null,
                                            ),
                                      ),
                                    );
                                  },
                                );
                              }
                              final current = index - 7;
                              final day = _date.addDays(current);
                              return InkWell(
                                onTap: () async {
                                  await showDialog(
                                    context: context,
                                    builder: (context) => CalendarDayDialog(
                                      date: day,
                                      appointments: appointments[current],
                                      event: widget.filter.sourceEvent,
                                    ),
                                  );
                                  _refresh();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                    horizontal: 4,
                                  ),
                                  // The number and its count sit together and are
                                  // centred in the cell. Centring the pair keeps
                                  // them adjacent, which is what makes the count
                                  // read as belonging to this day, while filling
                                  // the cell instead of leaving the content
                                  // hugging the top edge.
                                  child: Column(
                                    mainAxisSize: MainAxisSize.max,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        day.day.toString(),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              color:
                                                  day.isSameDay(DateTime.now())
                                                  ? Theme.of(context)
                                                        .primaryColor
                                                  : day.month != _month
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .onSurface
                                                        .withValues(alpha: 0.5)
                                                  : null,
                                            ),
                                      ),
                                      if (appointments[current].isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Builder(
                                          builder: (context) {
                                            final count =
                                                appointments[current].length;
                                            // The circle carries the colour of
                                            // the day's items, so the category
                                            // is visible in the grid without
                                            // opening the day.
                                            final badgeColor = _resolveDayColor(
                                              context,
                                              appointments[current],
                                            );
                                            return Container(
                                              height: 18,
                                              constraints: const BoxConstraints(
                                                minWidth: 18,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: badgeColor,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Text(
                                                count > 99 ? '99+' : '$count',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color:
                                                          _readableOn(
                                                            badgeColor,
                                                          ) ??
                                                          Theme.of(context)
                                                              .colorScheme
                                                              .onSurface,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      height: 1,
                                                    ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                          return _MonthSwipeArea(
                            animation: _monthAnimation,
                            direction: _slideDirection,
                            onScaleStart: _handleScaleStart,
                            onScaleUpdate: _handleScaleUpdate,
                            onScaleEnd: _handleScaleEnd,
                            child: grid,
                          );
                        },
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class CalendarDayDialog extends StatelessWidget {
  final DateTime date;
  final List<SourcedConnectedModel<CalendarItem, Event?>> appointments;
  final SourcedModel<Uint8List>? event;

  const CalendarDayDialog({
    super.key,
    required this.date,
    required this.appointments,
    this.event,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titleTextStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: date.isSameDay(DateTime.now())
            ? Theme.of(context).colorScheme.primary
            : null,
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            DateFormat.yMMMMEEEEd(Localizations.localeOf(context).languageCode)
                .formatCapitalized(date),
          ),
          const SizedBox(width: 16),
          IconButton(
            icon: const PhosphorIcon(PhosphorIconsLight.plusCircle),
            tooltip: AppLocalizations.of(context).createEvent,
            onPressed:
                !context.read<FlowCubit>().canWrite(
                  (service) => service.calendarItem,
                  source: event?.source,
                )
                ? null
                : () async {
                    await showCalendarCreate(
                      context: context,
                      event: event,
                      time: date,
                    );
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
          ),
        ],
      ),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (appointments.isEmpty)
            Center(child: Text(AppLocalizations.of(context).noEvents))
          else
            ...appointments.map((e) {
              final occurrenceKey =
                  '${e.source}|${e.main.id}|${e.main.start?.millisecondsSinceEpoch}|${e.main.end?.millisecondsSinceEpoch}';
              return CalendarListTile(
                key: ValueKey<String>(occurrenceKey),
                eventItem: e,
                date: date,
                onRefresh: () => Navigator.of(context).pop(),
              );
            }),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).close),
        ),
      ],
    );
  }
}

/// Wraps the month grid so that a two-finger drag changes the month.
///
/// A two-finger drag is used instead of a single-finger one because a single
/// finger already scrolls a tapped day and selects days; two fingers leave the
/// everyday gesture untouched. The grid slides out in the direction of travel
/// and back with the new month, so the change reads as movement through time.
class _MonthSwipeArea extends StatelessWidget {
  const _MonthSwipeArea({
    required this.animation,
    required this.direction,
    required this.onScaleStart,
    required this.onScaleUpdate,
    required this.onScaleEnd,
    required this.child,
  });

  final Animation<double> animation;
  final int direction;
  final ValueChanged<ScaleStartDetails> onScaleStart;
  final ValueChanged<ScaleUpdateDetails> onScaleUpdate;
  final ValueChanged<ScaleEndDetails> onScaleEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // Only the scale gesture is observed, so taps are left for the day
      // cells.
      behavior: HitTestBehavior.translucent,
      onScaleStart: onScaleStart,
      onScaleUpdate: onScaleUpdate,
      onScaleEnd: onScaleEnd,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          // The grid fades while it slides, so the month header stays the
          // anchor of the change.
          final opacity = animation.isAnimating
              ? (0.4 + 0.6 * curve.value)
              : 1.0;
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, direction * 0.25 * curve.value * 400),
              child: child,
            ),
          );
        },
        child: child,
      ),
    );
  }
}
