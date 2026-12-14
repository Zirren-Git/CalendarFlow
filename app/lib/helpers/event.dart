import 'package:material_ui/material_ui.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';

extension EventStatusHelper on EventStatus {
  String getLocalizedName(BuildContext context) {
    switch (this) {
      case EventStatus.confirmed:
        return AppLocalizations.of(context).confirmed;
      case EventStatus.draft:
        return AppLocalizations.of(context).draft;
      case EventStatus.cancelled:
        return AppLocalizations.of(context).cancelled;
    }
  }

  IconGetter get icon {
    switch (this) {
      case EventStatus.confirmed:
        return IconGetter(
          PhosphorIconsLight.checkCircle,
          PhosphorIconsFill.checkCircle,
        );
      case EventStatus.draft:
        return IconGetter(
          PhosphorIconsLight.fileDashed,
          PhosphorIconsFill.fileDashed,
        );
      case EventStatus.cancelled:
        return IconGetter(
          PhosphorIconsLight.xCircle,
          PhosphorIconsFill.xCircle,
        );
    }
  }

  Color getColor() {
    switch (this) {
      case EventStatus.confirmed:
        return Colors.green;
      case EventStatus.draft:
        return Colors.orange;
      case EventStatus.cancelled:
        return Colors.red;
    }
  }
}

extension CalendarItemCategoryHelper on CalendarItemCategory {
  /// The name of the category in the current language.
  String getLocalizedName(BuildContext context) {
    switch (this) {
      case CalendarItemCategory.none:
        return AppLocalizations.of(context).categoryNone;
      case CalendarItemCategory.exam:
        return AppLocalizations.of(context).categoryExam;
      case CalendarItemCategory.lesson:
        return AppLocalizations.of(context).categoryLesson;
    }
  }

  IconGetter get icon {
    switch (this) {
      case CalendarItemCategory.none:
        return IconGetter(PhosphorIconsLight.tag, PhosphorIconsFill.tag);
      case CalendarItemCategory.exam:
        return IconGetter(
          PhosphorIconsLight.pencilSimpleLine,
          PhosphorIconsFill.pencilSimpleLine,
        );
      case CalendarItemCategory.lesson:
        return IconGetter(
          PhosphorIconsLight.bookOpen,
          PhosphorIconsFill.bookOpen,
        );
    }
  }

  /// The colour that marks the category in the calendar.
  Color getColor() {
    switch (this) {
      case CalendarItemCategory.none:
        return Colors.blueGrey;
      case CalendarItemCategory.exam:
        return Colors.deepOrange;
      case CalendarItemCategory.lesson:
        return Colors.indigo;
    }
  }
}

extension CalendarItemColorHelper on CalendarItem {
  /// The colour this item is shown in.
  ///
  /// A colour the item or the user picked wins. Without one, the colour of the
  /// category marks the item. When [lessonColor] is given and the item is a
  /// lesson, every lesson is shown in that colour instead of the colour of its
  /// subject, so the calendar can be kept to one colour per category.
  Color resolveColor({
    Color? lessonColor,
    Color? examColor,
    bool useScheduleColors = true,
  }) {
    final categoryColor = switch (category) {
      CalendarItemCategory.none => null,
      CalendarItemCategory.exam => examColor,
      CalendarItemCategory.lesson => lessonColor,
    };

    if (category == CalendarItemCategory.lesson && !useScheduleColors) {
      return lessonColor ?? category.getColor();
    }

    final own = color == null ? null : parseCalendarItemColor(color!);
    if (own != null) return own;
    return categoryColor ?? category.getColor();
  }
}

/// Parses a `#RRGGBB` colour.
///
/// Returns null when the value is absent or not a six-digit hex colour, so the
/// caller falls back to the colour of the item's category.
Color? parseCalendarItemColor(String value) {
  final trimmed = value.trim();
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(trimmed)) return null;
  final red = int.parse(trimmed.substring(1, 3), radix: 16);
  final green = int.parse(trimmed.substring(3, 5), radix: 16);
  final blue = int.parse(trimmed.substring(5, 7), radix: 16);
  return Color.fromARGB(255, red, green, blue);
}

/// Reads the colour a category is shown in.
///
/// A colour the user picked wins. Without one, the built-in colour of the
/// category marks the item. The values are the raw `#RRGGBB` strings from the
/// settings, or empty when the user has not picked one.
Color resolveCategoryColor(
  CalendarItemCategory category, {
  required String lessonColor,
  required String examColor,
}) {
  final custom = switch (category) {
    CalendarItemCategory.none => null,
    CalendarItemCategory.exam => examColor,
    CalendarItemCategory.lesson => lessonColor,
  };
  return parseCalendarItemColor(custom ?? '') ?? category.getColor();
}
