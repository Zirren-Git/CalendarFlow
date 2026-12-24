import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_vibrancy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../rust/quick_input.dart' as bridge;
import '../../../rust/rust_api.dart' as rust;

/// The result of reading a quick-input line: a title, an optional due moment
/// and an optional category.
class QuickParse {
  const QuickParse({required this.title, this.due, this.category});

  final String title;
  final DateTime? due;
  final QuickCategory? category;
}

/// The categories a quick-input line can carry, written as `#tag`.
enum QuickCategory { exam, lesson }

/// Reads a natural line into a title, a due moment and a category.
///
/// The parsing itself runs in the Rust core (`flow_core`; M2 of the Planner
/// plan). This adapter converts the epoch-milliseconds due moment back into a
/// [DateTime] and maps the Rust category onto the local enum.
Future<QuickParse> parseQuickInput(String input) async {
  final result = await rust.parseQuickInput(
    input: input,
    nowEpochMs: DateTime.now().millisecondsSinceEpoch,
  );
  return QuickParse(
    title: result.title,
    due: result.dueEpochMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(result.dueEpochMs!.toInt()),
    category: switch (result.category) {
      bridge.QuickCategory.exam => QuickCategory.exam,
      bridge.QuickCategory.lesson => QuickCategory.lesson,
      _ => null,
    },
  );
}

/// A pinned input bar: type a line, read the parse live, submit with enter.
class PlannerQuickInput extends StatefulWidget {
  const PlannerQuickInput({super.key, this.hint = 'What do you need to do?'});

  final String hint;

  @override
  State<PlannerQuickInput> createState() => _PlannerQuickInputState();
}

class _PlannerQuickInputState extends State<PlannerQuickInput> {
  final TextEditingController _controller = TextEditingController();
  QuickParse? _parse;

  /// Guards against stale async parses: only the newest line may paint.
  int _parseToken = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    if (value.trim().isEmpty) {
      _parseToken++;
      setState(() => _parse = null);
      return;
    }
    final token = ++_parseToken;
    parseQuickInput(value).then((result) {
      if (token == _parseToken && mounted) {
        setState(() => _parse = result);
      }
    });
  }

  Future<void> _submit() async {
    final parse = _parse ?? await parseQuickInput(_controller.text);
    if (parse.title.isEmpty) return;
    if (!mounted) return;
    final task = SchoolTask(
      id: '',
      title: parse.title,
      dueAt: parse.due,
      linkKind: switch (parse.category) {
        QuickCategory.exam => SchoolLinkKind.test,
        QuickCategory.lesson => SchoolLinkKind.lesson,
        null => SchoolLinkKind.none,
      },
    );
    context.read<TaskCubit>().addTask(task);
    _controller.clear();
    setState(() => _parse = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return PlannerVibrancy(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          plannerSpaceS,
          plannerSpaceL,
          plannerSpaceS,
        ),
        child: Column(
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.hint,
                prefixIcon: const Icon(Icons.bolt_outlined, size: 18),
                filled: true,
                fillColor: colors.card,
                // The field is a pill, the shape the iOS pass gave every
                // control. The card fill on the frosted bar needs no frame.
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(plannerPillRadius),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(plannerPillRadius),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(plannerPillRadius),
                  borderSide: BorderSide(color: colors.accent, width: 1.5),
                ),
              ),
              onChanged: _onChanged,
              onSubmitted: (_) => _submit(),
            ),
            if (_parse != null)
              // The parse marks rise on appear, one spring beat, so a parse
              // arriving while the user types reads as an event and not as
              // text that jumps in.
              TweenAnimationBuilder<double>(
                key: ValueKey(_parseKey(_parse!)),
                tween: Tween<double>(begin: 0, end: 1),
                duration: plannerRevealDuration,
                curve: plannerSpring,
                builder: (context, t, child) => Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, 6 * (1 - t)),
                    child: child,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      if (_parse!.due != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _ParseChip(
                            label:
                                '${_parse!.due!.day}/${_parse!.due!.month}'
                                '${_parse!.due!.hour.toString().padLeft(2, '0')}:'
                                '${_parse!.due!.minute.toString().padLeft(2, '0')}',
                            muted: true,
                          ),
                        ),
                      if (_parse!.category != null)
                        _ParseChip(
                          label: _parse!.category == QuickCategory.exam
                              ? '#prov'
                              : '#lektion',
                          muted: false,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The key a parse's marks animate under: the parse content itself, so a new
/// parse replays the rise and the same parse does not.
String _parseKey(QuickParse parse) =>
    '${parse.due?.toIso8601String() ?? ''}|${parse.category?.name ?? ''}';

/// One read-mark chip under the field: a due moment or a category.
class _ParseChip extends StatelessWidget {
  const _ParseChip({required this.label, required this.muted});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: muted
            ? colors.textMuted.withValues(alpha: 0.16)
            : plannerWash(colors.accent, alpha: 0.18),
        borderRadius: BorderRadius.circular(plannerPillRadius),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: muted ? colors.textMuted : colors.accent,
        ),
      ),
    );
  }
}
