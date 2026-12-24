import 'dart:async';

import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_press.dart';
import 'package:flow/ui/planner/widgets/planner_vibrancy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';

import '../../../models/school_task.dart';

/// The focus view: a stripped-back fullscreen mode.
///
/// It hides the sidebar and every module but two things: a large countdown to
/// the next item on the schedule, and the single list of tasks that are still
/// open today. One tap checks a task off without opening anything.
class PlannerFocusScreen extends StatefulWidget {
  const PlannerFocusScreen({super.key});

  @override
  State<PlannerFocusScreen> createState() => _PlannerFocusScreenState();
}

class _PlannerFocusScreenState extends State<PlannerFocusScreen>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  /// The slow breathe of the countdown: the digits drift between full and a
  /// touch dimmer, one cycle every three seconds, like the mockup.
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    // The focus view is an overlay over the app: the scaffold keeps its
    // background transparent and the frosted surface blurs the page below,
    // so the countdown floats on the hub instead of a flat canvas.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PlannerVibrancy(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: PlannerPress(
                  child: IconButton(
                    tooltip: localizations.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
              Expanded(
                child: BlocBuilder<GtcCubit, GtcState>(
                  builder: (context, gtc) =>
                      BlocBuilder<Skola24Cubit, Skola24State>(
                        builder: (context, skola24) =>
                            BlocBuilder<AlarmCubit, AlarmState>(
                              builder: (context, alarms) =>
                                  BlocBuilder<TaskCubit, List<SchoolTask>>(
                                    builder: (context, tasks) => _body(
                                      context,
                                      gtc: gtc,
                                      skola24: skola24,
                                      alarms: alarms,
                                      tasks: tasks,
                                    ),
                                  ),
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context, {
    required GtcState gtc,
    required Skola24State skola24,
    required AlarmState alarms,
    required List<SchoolTask> tasks,
  }) {
    final localizations = AppLocalizations.of(context);
    final colors = plannerColorsOf(context);
    final next = _nextUpcoming(gtc, skola24, alarms, _now);
    final open = tasks.where((task) => !task.done).toList();
    final now = DateTime.now();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(plannerSpaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thin, large digits that breathe: the opacity drifts between
            // full and a touch dimmer on a slow loop, like the mockup. The
            // loop stops when the user asked for reduced motion.
            AnimatedBuilder(
              animation: _breathe,
              builder: (context, child) => Opacity(
                opacity: MediaQuery.disableAnimationsOf(context)
                    ? 1
                    : 1 - 0.18 * _breathe.value,
                child: child,
              ),
              child: Text(
                next == null
                    ? localizations.nothingScheduled
                    : _countdown(next.$1, now),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -2.4,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  color: colors.text,
                ),
              ),
            ),
            const SizedBox(height: plannerSpaceS),
            Text(
              next == null ? '' : next.$2,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: colors.textMuted),
            ),
            const SizedBox(height: plannerSpaceXl),
            Text(
              localizations.tasks,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: colors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: plannerSpaceS),
            for (final task in open)
              CheckboxListTile(
                value: false,
                title: Text(task.title),
                onChanged: (_) =>
                    context.read<TaskCubit>().toggleTask(task.id),
              ),
            if (open.isEmpty)
              Padding(
                padding: const EdgeInsets.all(plannerSpaceL),
                child: Text(
                  localizations.noTasksToday,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The earliest item after [now], as a moment and its name.
  (DateTime, String)? _nextUpcoming(
    GtcState gtc,
    Skola24State skola24,
    AlarmState alarms,
    DateTime now,
  ) {
    (DateTime, String)? result;
    void consider(DateTime? when, String title) {
      if (when == null || when.isBefore(now)) return;
      if (result == null || when.isBefore(result!.$1)) {
        result = (when, title);
      }
    }

    for (final day in skola24.scheduleDays) {
      for (final lesson in day.lessons) {
        consider(lesson.start, lesson.name);
      }
    }
    for (final day in gtc.testDays) {
      for (final test in day.tests) {
        consider(test.date, test.name);
      }
    }
    for (final alarm in alarms.alarms) {
      consider(alarm.date, alarm.title);
    }
    return result;
  }

  String _countdown(DateTime target, DateTime now) {
    final diff = target.difference(now);
    if (diff.isNegative) return '0m';
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    if (hours >= 24) return '${diff.inDays}d';
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}
