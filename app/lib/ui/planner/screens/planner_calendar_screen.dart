import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/material.dart';

/// Width at which the calendar splits into a drawer and a timeline.
const double _plannerSplitBreakpoint = 840;

/// One task the calendar can place on a slot.
class PlannerScheduleTask {
  const PlannerScheduleTask({
    required this.id,
    required this.title,
    this.start,
    this.end,
    this.color,
    this.done = false,
  });

  /// The identifier the caller writes back, so the calendar never invents one.
  final String id;

  final String title;

  /// The moment the task starts, or null when it is unscheduled.
  final DateTime? start;

  /// The moment the task ends, or null for a task with no length of its own.
  final DateTime? end;

  /// The pastel the task is drawn in.
  final Color? color;

  final bool done;

  /// Whether this task still needs a place on the timeline.
  bool get isUnscheduled => start == null;
}

/// One block on the timeline, whether an event or a time-blocked task.
class PlannerScheduleBlock {
  const PlannerScheduleBlock({
    required this.id,
    required this.title,
    required this.start,
    this.end,
    this.subtitle,
    this.color,
    this.isTask = false,
    this.done = false,
  });

  final String id;
  final String title;
  final DateTime start;
  final DateTime? end;
  final String? subtitle;

  /// The pastel the block is drawn in.
  final Color? color;

  /// Whether this block came from a task the user blocked.
  final bool isTask;

  final bool done;
}

/// A task the user dragged onto a slot, and the slot it belongs to.
class PlannerScheduleAssignment {
  const PlannerScheduleAssignment(this.task, this.slot);

  final PlannerScheduleTask task;

  /// The hour the task was dropped on.
  final DateTime slot;
}

/// A block the user dragged onto another hour.
///
/// The hour is the only thing a move changes, so the block's own date is
/// carried by [start] and the caller moves it by the duration between [from]
/// and [to].
class PlannerScheduleMove {
  const PlannerScheduleMove(this.block, this.from, this.to);

  final PlannerScheduleBlock block;

  /// The hour the block was on.
  final DateTime from;

  /// The hour the block was dropped on.
  final DateTime to;
}

/// The calendar: an unscheduled drawer beside an hourly timeline.
///
/// The two halves answer one question, which is when the user's work happens.
/// The drawer holds the tasks with no place, and the timeline holds the events
/// and the tasks that already have one. A task dragged from the drawer onto an
/// hour is reported to the caller, which writes it.
class PlannerCalendarScreen extends StatefulWidget {
  const PlannerCalendarScreen({
    super.key,
    required this.day,
    this.tasks = const <PlannerScheduleTask>[],
    this.blocks = const <PlannerScheduleBlock>[],
    this.onAssignTask,
    this.onMoveBlock,
    this.weekDays,
    this.emptyTasksLabel = 'Nothing to schedule',
    this.emptyDayLabel = 'Nothing scheduled',
  });

  /// The day the timeline shows.
  final DateTime day;

  /// Every task the calendar can place, scheduled or not.
  final List<PlannerScheduleTask> tasks;

  /// The events and the scheduled tasks of [day].
  final List<PlannerScheduleBlock> blocks;

  /// Reports a task dropped onto an hour.
  final ValueChanged<PlannerScheduleAssignment>? onAssignTask;

  /// Reports a block already on the timeline dragged to another hour.
  final ValueChanged<PlannerScheduleMove>? onMoveBlock;

  /// The days the week strip offers, or null for a day-only view.
  final List<DateTime>? weekDays;

  final String emptyTasksLabel;
  final String emptyDayLabel;

  @override
  State<PlannerCalendarScreen> createState() => _PlannerCalendarScreenState();
}

class _PlannerCalendarScreenState extends State<PlannerCalendarScreen> {
  late DateTime _day = widget.day;

  static bool _sameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  bool _isToday(DateTime date) => _sameDay(date, DateTime.now());

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final split = constraints.maxWidth >= _plannerSplitBreakpoint;
        final drawer = _UnscheduledDrawer(
          tasks: widget.tasks.where((task) => task.isUnscheduled).toList(),
          emptyLabel: widget.emptyTasksLabel,
        );
        // The blocks are for the day the caller named, so a day the user
        // picked in the strip shows nothing until the caller supplies it.
        final blocks = _sameDay(_day, widget.day)
            ? widget.blocks
            : const <PlannerScheduleBlock>[];
        final timeline = _Timeline(
          day: _day,
          blocks: blocks,
          onAssignTask: widget.onAssignTask,
          onMoveBlock: widget.onMoveBlock,
          emptyLabel: widget.emptyDayLabel,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WeekStrip(
              days: widget.weekDays,
              selected: _day,
              isToday: _isToday,
              onSelect: (day) => setState(() => _day = day),
            ),
            const SizedBox(height: plannerSpaceM),
            Expanded(
              child: split
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: 260, child: drawer),
                        const SizedBox(width: plannerSpaceM),
                        Expanded(child: timeline),
                      ],
                    )
                  // The timeline takes what is left and the drawer a height of
                  // its own. A scrollable inside a scrollable has no height to
                  // measure against, which is what the phone view used to do.
                  : Column(
                      children: [
                        Expanded(child: timeline),
                        const SizedBox(height: plannerSpaceM),
                        SizedBox(height: 220, child: drawer),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// The strip that picks the day.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.selected,
    required this.isToday,
    required this.onSelect,
  });

  final List<DateTime>? days;
  final DateTime selected;
  final bool Function(DateTime) isToday;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    if (days == null) {
      return Row(
        children: [
          Text(
            _dayLabel(selected),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: colors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Wrap(
              spacing: plannerSpaceS,
              children: [
                for (final day in days!)
                  _DayChip(
                    day: day,
                    selected: _sameDay(day, selected),
                    isToday: isToday(day),
                    onTap: () => onSelect(day),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _dayLabel(DateTime date) =>
      _sameDay(date, DateTime.now()) ? 'Today' : '${date.day}/${date.month}';
}

/// One day in the strip.
class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(plannerChipRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: plannerSpaceM,
          vertical: plannerSpaceS,
        ),
        decoration: BoxDecoration(
          color: selected ? plannerWash(colors.accent, alpha: 0.22) : null,
          borderRadius: BorderRadius.circular(plannerChipRadius),
          border: Border.all(color: isToday ? colors.accent : colors.hairline),
        ),
        child: Text(
          '${_weekday(day)} ${day.day}',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.text,
          ),
        ),
      ),
    );
  }

  static String _weekday(DateTime date) => const <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ][date.weekday - 1];
}

/// The tasks with no place on the timeline, offered as drag sources.
class _UnscheduledDrawer extends StatelessWidget {
  const _UnscheduledDrawer({required this.tasks, required this.emptyLabel});

  final List<PlannerScheduleTask> tasks;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(plannerCardRadius),
        border: Border.all(color: colors.hairline),
      ),
      child: tasks.isEmpty
          ? Center(
              child: Text(
                emptyLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(plannerSpaceS),
              children: [
                for (final task in tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: plannerSpaceS),
                    child: _DraggableTask(task: task),
                  ),
              ],
            ),
    );
  }
}

/// One task the user can drag out of the drawer.
class _DraggableTask extends StatelessWidget {
  const _DraggableTask({required this.task});

  final PlannerScheduleTask task;

  @override
  Widget build(BuildContext context) {
    return Draggable<PlannerScheduleTask>(
      data: task,
      feedback: _TaskChip(task: task, dragging: true),
      // The source stays in place while the user drags, dimmed, so the drawer
      // does not reorder itself under the user's hand.
      childWhenDragging: Opacity(
        opacity: 0.4,
        child: _TaskChip(task: task),
      ),
      child: _TaskChip(task: task),
    );
  }
}

/// The body of a task, drawn in the drawer and in the drag feedback.
class _TaskChip extends StatelessWidget {
  const _TaskChip({required this.task, this.dragging = false});

  final PlannerScheduleTask task;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final accent = task.color ?? colors.accent;

    return Container(
      padding: const EdgeInsets.all(plannerSpaceS),
      decoration: BoxDecoration(
        color: plannerWash(accent, alpha: 0.16),
        borderRadius: BorderRadius.circular(plannerChipRadius),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              task.title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.text,
                decoration: task.done
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
              ),
            ),
          ),
          Icon(Icons.drag_indicator, size: 14, color: colors.textMuted),
        ],
      ),
    );
  }
}

/// The hourly timeline, and the drop targets that give a task its hour.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.day,
    required this.blocks,
    required this.emptyLabel,
    this.onAssignTask,
    this.onMoveBlock,
  });

  final DateTime day;
  final List<PlannerScheduleBlock> blocks;
  final String emptyLabel;
  final ValueChanged<PlannerScheduleAssignment>? onAssignTask;
  final ValueChanged<PlannerScheduleMove>? onMoveBlock;

  /// The hours the timeline shows, from six in the morning to ten at night.
  ///
  /// A school day starts before eight and ends before ten, so the range is
  /// wide enough for every lesson and no wider.
  static const int _firstHour = 6;
  static const int _lastHour = 22;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(plannerCardRadius),
        border: Border.all(color: colors.hairline),
      ),
      child: blocks.isEmpty
          ? Center(
              child: Text(
                emptyLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            )
          : ListView.builder(
              itemCount: _lastHour - _firstHour + 1,
              itemBuilder: (context, index) => _HourRow(
                day: day,
                hour: _firstHour + index,
                blocks: blocks,
                onAssignTask: onAssignTask,
                onMoveBlock: onMoveBlock,
              ),
            ),
    );
  }
}

/// One hour of the timeline, and the slot a task can be dropped onto.
class _HourRow extends StatelessWidget {
  const _HourRow({
    required this.day,
    required this.hour,
    required this.blocks,
    this.onAssignTask,
    this.onMoveBlock,
  });

  final DateTime day;
  final int hour;
  final List<PlannerScheduleBlock> blocks;
  final ValueChanged<PlannerScheduleAssignment>? onAssignTask;
  final ValueChanged<PlannerScheduleMove>? onMoveBlock;

  /// Reports a block already on the timeline dragged to another hour.

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final slot = DateTime(day.year, day.month, day.day, hour);

    return DragTarget<Object>(
      // An hour takes either payload: a task that has no place yet,
      // and a block that already has one and is being moved.
      onAcceptWithDetails: (details) {
        final data = details.data;
        if (data is PlannerScheduleTask) {
          onAssignTask?.call(PlannerScheduleAssignment(data, slot));
        } else if (data is PlannerScheduleBlock) {
          onMoveBlock?.call(PlannerScheduleMove(data, data.start, slot));
        }
      },
      builder: (context, candidateData, rejectedData) => Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.hairline)),
          // A wash marks the hour the user hovers over, so the drop target
          // answers the question before the user commits.
          color: candidateData.isNotEmpty
              ? plannerWash(colors.accent, alpha: 0.14)
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 52,
              child: Text(
                '${hour.toString().padLeft(2, '0')}:00',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final block in blocks)
                    if (block.start.hour == hour)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: plannerSpaceS,
                          vertical: 2,
                        ),
                        child: _DraggableBlock(
                          block: block,
                          onMoveBlock: onMoveBlock,
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One event or scheduled task on the timeline.
class _Block extends StatelessWidget {
  const _Block({required this.block});

  final PlannerScheduleBlock block;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final accent = block.color ?? colors.accent;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: plannerSpaceS,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: plannerWash(accent, alpha: 0.22),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent),
      ),
      child: Text(
        block.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colors.text,
          decoration:
              block.done ? TextDecoration.lineThrough : TextDecoration.none,
        ),
      ),
    );
  }
}

/// One block on the timeline, which the user can drag to another hour.
class _DraggableBlock extends StatelessWidget {
  const _DraggableBlock({required this.block, this.onMoveBlock});
  final PlannerScheduleBlock block;
  /// A block with no handler is not draggable, so a read-only calendar does not
  /// offer a gesture it cannot finish.
  final ValueChanged<PlannerScheduleMove>? onMoveBlock;
  @override
  Widget build(BuildContext context) {
    if (onMoveBlock == null) return _Block(block: block);
    return Draggable<PlannerScheduleBlock>(
      data: block,
      // The source stays in place while the user drags, dimmed, so the timeline
      // does not close the gap under the user's hand.
      feedback: Opacity(opacity: 0.7, child: _Block(block: block)),
      childWhenDragging: Opacity(
        opacity: 0.4,
        child: _Block(block: block),
      ),
      child: _Block(block: block),
    );
  }
}

/// Whether two days are the same day.
bool _sameDay(DateTime left, DateTime right) =>
    left.year == right.year && left.month == right.month && left.day == right.day;
