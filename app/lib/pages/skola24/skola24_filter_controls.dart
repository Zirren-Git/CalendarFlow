import 'package:flow/models/skola24_filter.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_property_pill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Subject, teacher and room filters for the timetable, plus saved presets.
///
/// The controls are intentionally separate from the week grid so the same filter
/// state can be reused by the schedule page and tested without a grid.
class Skola24FilterControls extends StatelessWidget {
  const Skola24FilterControls({
    super.key,
    required this.subjectController,
    required this.teacherController,
    required this.roomController,
    required this.presets,
    required this.activePresetId,
    required this.onChanged,
    required this.onSave,
    required this.onApply,
    required this.onDelete,
    required this.onClear,
  });

  final TextEditingController subjectController;
  final TextEditingController teacherController;
  final TextEditingController roomController;

  final List<Skola24FilterPreset> presets;
  final String? activePresetId;

  final VoidCallback onChanged;
  final VoidCallback onSave;
  final ValueChanged<Skola24FilterPreset> onApply;
  final ValueChanged<Skola24FilterPreset> onDelete;
  final VoidCallback onClear;

  bool get _hasFilter =>
      subjectController.text.trim().isNotEmpty ||
      teacherController.text.trim().isNotEmpty ||
      roomController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);
    return Container(
      // Planner card: the card token, one hairline pixel, the card radius,
      // no shadow — the same surface a hub module sits on.
      margin: const EdgeInsets.all(plannerSpaceS),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(plannerCardRadius),
        border: Border.all(color: colors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(plannerSpaceM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localizations.filter,
              style: theme.textTheme.titleSmall?.copyWith(
                color: colors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: plannerSpaceS),
            TextFormField(
              controller: subjectController,
              decoration: InputDecoration(
                labelText: localizations.filterSubject,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.textT),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: plannerSpaceS),
            TextFormField(
              controller: teacherController,
              decoration: InputDecoration(
                labelText: localizations.filterTeacher,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.user),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: plannerSpaceS),
            TextFormField(
              controller: roomController,
              decoration: InputDecoration(
                labelText: localizations.filterRoom,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.mapPin),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: plannerSpaceS),
            Wrap(
              spacing: plannerSpaceS,
              runSpacing: plannerSpaceS,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onSave,
                  icon: const PhosphorIcon(PhosphorIconsLight.floppyDisk),
                  label: Text(localizations.saveFilter),
                ),
                OutlinedButton.icon(
                  onPressed: _hasFilter ? onClear : null,
                  icon: const PhosphorIcon(PhosphorIconsLight.eraser),
                  label: Text(localizations.clearFilters),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textMuted,
                    side: BorderSide(color: colors.hairline),
                  ),
                ),
              ],
            ),
            if (presets.isNotEmpty) ...[
              const SizedBox(height: plannerSpaceM),
              Text(
                localizations.savedFilters,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: plannerSpaceXs),
              Wrap(
                spacing: plannerSpaceS,
                runSpacing: plannerSpaceS,
                children: [
                  for (final preset in presets)
                    // A Planner pill per preset: applying it is the tap,
                    // and deleting it sits beside it with a muted glyph.
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlannerPropertyPill(
                          label: preset.name,
                          selected: preset.id == activePresetId,
                          onTap: () => onApply(preset),
                        ),
                        InkWell(
                          onTap: () => onDelete(preset),
                          borderRadius: BorderRadius.circular(
                            plannerChipRadius,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(plannerSpaceXs),
                            child: PhosphorIcon(
                              PhosphorIconsLight.trash,
                              size: 13,
                              // Muted, so the glyph stays secondary to the
                              // pill it belongs to.
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: plannerSpaceS),
                child: Text(
                  localizations.noSavedFilters,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
