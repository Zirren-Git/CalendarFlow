import 'package:flow/pages/calendar/page.dart' show showCalendarCreate;
import 'package:flow/pages/tasks/page.dart' show showTaskEditor;
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Opens the quick-add sheet behind the floating action button.
///
/// The sheet keeps creation one tap away from anywhere in the app: picking an
/// entry opens the matching creator and dismisses the sheet first.
Future<void> showQuickAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => _QuickAddSheet(rootContext: context),
  );
}

class _QuickAddSheet extends StatelessWidget {
  const _QuickAddSheet({required this.rootContext});

  /// The context the sheet was opened from; the actions underneath it outlive
  /// the sheet itself.
  final BuildContext rootContext;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localizations.quickAdd,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _QuickAddTile(
              icon: PhosphorIconsLight.calendarPlus,
              label: localizations.newEvent,
              onTap: () {
                Navigator.of(context).pop();
                showCalendarCreate(context: rootContext);
              },
            ),
            _QuickAddTile(
              icon: PhosphorIconsLight.checkSquare,
              label: localizations.newTask,
              onTap: () {
                Navigator.of(context).pop();
                showTaskEditor(rootContext);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddTile extends StatelessWidget {
  const _QuickAddTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(plannerCardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: PhosphorIcon(
                  icon,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
