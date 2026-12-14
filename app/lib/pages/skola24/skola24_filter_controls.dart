import 'package:flow/models/skola24_filter.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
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
    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localizations.filter,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: subjectController,
              decoration: InputDecoration(
                labelText: localizations.filterSubject,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.textT),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: teacherController,
              decoration: InputDecoration(
                labelText: localizations.filterTeacher,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.user),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: roomController,
              decoration: InputDecoration(
                labelText: localizations.filterRoom,
                prefixIcon: const PhosphorIcon(PhosphorIconsLight.mapPin),
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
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
                ),
              ],
            ),
            if (presets.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                localizations.savedFilters,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in presets)
                    InputChip(
                      label: Text(preset.name),
                      selected: preset.id == activePresetId,
                      onPressed: () => onApply(preset),
                      onDeleted: () => onDelete(preset),
                      deleteIcon: const PhosphorIcon(PhosphorIconsLight.trash),
                    ),
                ],
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  localizations.noSavedFilters,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
