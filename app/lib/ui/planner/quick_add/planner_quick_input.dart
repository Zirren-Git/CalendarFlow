import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
/// The line may carry a day in either language (`today`, `tomorrow`, weekday
/// names), a time (`at 15:00`, `kl. 15:00`, `15:00`) and a category
/// (`#prov`, `#lektion`). What is left is the title.
QuickParse parseQuickInput(String input, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  var text = input;
  DateTime? due;
  QuickCategory? category;

  // The day words, Swedish and English, longest first so `imorgon` beats a
  // stray shorter word inside it.
  final days = <String, int>{
    'imorgon': 1,
    'i morgon': 1,
    'tomorrow': 1,
    'today': 0,
    'idag': 0,
    'Monday': 1,
    'måndag': 1,
    'mandag': 1,
    'Tuesday': 2,
    'tisdag': 2,
    'onsdag': 3,
    'Wednesday': 3,
    'torsdag': 4,
    'Thursday': 4,
    'fredag': 5,
    'Friday': 5,
    'lördag': 6,
    'saturday': 6,
    'lordag': 6,
    'söndag': 7,
    'sunday': 7,
    'sondag': 7,
  };
  final sortedDays = days.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final word in sortedDays) {
    final pattern = RegExp(
      '(^|\\s)${RegExp.escape(word)}(\\s|\$)',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    final offset = days[word]!;
    final base = DateTime(
      reference.year,
      reference.month,
      reference.day,
    );
    if (offset == 0) {
      due = base;
    } else {
      // Weekday words count as the next day with that weekday.
      final current = reference.weekday;
      var delta = offset - current;
      if (delta <= 0) delta += 7;
      due = base.add(Duration(days: delta));
    }
    text = text.replaceFirst(pattern, ' ').trim();
    break;
  }

  // The time: `at 15:00`, `kl. 15:00` or a bare `15:00`.
  final time = RegExp(
    r'(^|\s)(?:at|kl\.?)?\s?(\d{1,2}):(\d{2})(\s|$)',
    caseSensitive: false,
  ).firstMatch(text);
  if (time != null) {
    final hour = int.parse(time.group(2)!);
    final minute = int.parse(time.group(3)!);
    final base = due ?? DateTime(reference.year, reference.month, reference.day);
    due = DateTime(base.year, base.month, base.day, hour, minute);
    text = text.replaceFirst(time.pattern, ' ').trim();
  }

  // The category tag.
  final tag = RegExp(r'#(\w+)').firstMatch(text);
  if (tag != null) {
    final value = tag.group(1)!.toLowerCase();
    if (value.startsWith('prov') || value == 'exam' || value == 'tent') {
      category = QuickCategory.exam;
    } else if (value.startsWith('lek') || value == 'lesson') {
      category = QuickCategory.lesson;
    }
    text = text.replaceFirst(tag.group(0)!, ' ').trim();
  }

  // Tidy the leftovers into a title.
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return QuickParse(title: text, due: due, category: category);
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parse = _parse ?? parseQuickInput(_controller.text);
    if (parse.title.isEmpty) return;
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
            onChanged: (value) {
              setState(() {
                _parse = value.trim().isEmpty
                    ? null
                    : parseQuickInput(value);
              });
            },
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
