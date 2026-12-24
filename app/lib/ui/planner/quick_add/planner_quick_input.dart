import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        plannerSpaceL,
        plannerSpaceS,
        plannerSpaceL,
        0,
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
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(plannerChipRadius),
                borderSide: BorderSide(color: colors.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(plannerChipRadius),
                borderSide: BorderSide(color: colors.hairline),
              ),
            ),
            onChanged: _onChanged,
            onSubmitted: (_) => _submit(),
          ),
          if (_parse != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  if (_parse!.due != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '${_parse!.due!.day}/${_parse!.due!.month}'
                        '${_parse!.due!.hour.toString().padLeft(2, '0')}:'
                        '${_parse!.due!.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  if (_parse!.category != null)
                    Text(
                      _parse!.category == QuickCategory.exam
                          ? '#prov'
                          : '#lektion',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.accent,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
