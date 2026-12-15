import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flow/api/backup.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:lw_sysapi/lw_sysapi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';

import 'home.dart';

/// Encrypted backup and restore for settings, alarms and school tasks.
///
/// The local calendar database is deliberately not here: it has its own
/// export under Sources. The description above the button has to say so,
/// because a reader who is told their database is included and then loses
/// it has been misled by this page rather than by anything else.
///
/// The local calendar database already has its own export/import dialog, so
/// this page covers the personal data that would otherwise leave a student
/// without alarms or their plan after moving to a new device.
/// Extension a new backup is written with.
///
/// It carries the application name now, but the picker on restore still accepts
/// the old one (see [legacyBackupFileExtension]): a backup a user already
/// holds must not become unreadable when they update.
const backupFileExtension = 'calendarflowback';

/// Extension the fork inherited, still readable.
const legacyBackupFileExtension = 'fluxback';

/// Base name a new backup is written with.
const backupFileName = 'calendarflow-backup';

final backupSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).encryptedBackup,
  icon: PhosphorIconsLight.lock,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    'backup': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).encryptedBackup,
      descriptionBuilder: (context) =>
          AppLocalizations.of(context).encryptedBackupDescription,
      settings: [
        SettingsLeapActionSetting(
          id: 'export',
          displayName: (context) =>
              AppLocalizations.of(context).exportEncryptedBackup,
          icon: PhosphorIconsLight.arrowSquareOut,
          onTap: (context) => _exportBackup(context),
        ),
        SettingsLeapActionSetting(
          id: 'import',
          displayName: (context) =>
              AppLocalizations.of(context).importEncryptedBackup,
          icon: PhosphorIconsLight.arrowSquareIn,
          onTap: (context) => _importBackup(context),
        ),
      ],
    ),
  },
);

Future<String?> _askPassword(
  BuildContext context, {
  required bool confirm,
}) async {
  final localizations = AppLocalizations.of(context);
  final controller = TextEditingController();
  final confirmController = TextEditingController();
  String? error;
  final password = await showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => ResponsiveAlertDialog(
        title: Text(localizations.backupPassword),
        content: ListView(
          shrinkWrap: true,
          children: [
            Text(localizations.backupPasswordHint),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(
                labelText: localizations.backupPassword,
              ),
              onChanged: (_) => setState(() => error = null),
            ),
            if (confirm) ...[
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: localizations.backupPassword,
                ),
                onChanged: (_) => setState(() => error = null),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: TextStyle(
                  color: Theme.of(dialogContext).colorScheme.error,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(localizations.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isEmpty) {
                setState(() => error = localizations.backupPasswordRequired);
                return;
              }
              if (confirm && confirmController.text != controller.text) {
                setState(() => error = localizations.backupFailed);
                return;
              }
              Navigator.of(dialogContext).pop(controller.text);
            },
            child: Text(
              confirm
                  ? localizations.createBackup
                  : localizations.restoreBackup,
            ),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  confirmController.dispose();
  return password;
}

Future<void> _exportBackup(BuildContext context) async {
  final localizations = AppLocalizations.of(context);
  final password = await _askPassword(context, confirm: true);
  if (password == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final settingsCubit = context.read<SettingsCubit>();
  final alarmCubit = context.read<AlarmCubit>();
  final taskCubit = context.read<TaskCubit>();
  try {
    final settingsJson = await settingsCubit.exportSettings();
    final alarmsJson = jsonEncode(
      alarmCubit.state.alarms.map((alarm) => alarm.toJson()).toList(),
    );
    final tasksJson = SchoolTask.encodeList(taskCubit.state);
    final bytes = await createEncryptedBackup(
      settingsJson: settingsJson,
      alarmsJson: alarmsJson,
      tasksJson: tasksJson,
      password: password,
    );
    if (!context.mounted) return;
    await exportFile(
      context: context,
      bytes: bytes,
      fileExtension: backupFileExtension,
      fileName: backupFileName,
      label: localizations.exportEncryptedBackup,
      mimeType: 'application/octet-stream',
      uniformTypeIdentifier: 'public.data',
    );
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(localizations.backupFailed)));
  }
}

Future<void> _importBackup(BuildContext context) async {
  final localizations = AppLocalizations.of(context);
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    // The old extension is still accepted, or a backup a user already
    // holds becomes unreadable the moment they update.
    allowedExtensions: const [backupFileExtension, legacyBackupFileExtension],
  ).then((result) => result.firstOrNull);
  if (picked == null) return;
  if (!context.mounted) return;
  final password = await _askPassword(context, confirm: false);
  if (password == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await picked.readAsBytes();
    final contents = await readEncryptedBackup(bytes, password);
    if (!context.mounted) return;
    final alarmCubit = context.read<AlarmCubit>();
    final taskCubit = context.read<TaskCubit>();
    await context.read<SettingsCubit>().importSettings(contents.settingsJson);
    final alarms = (jsonDecode(contents.alarmsJson) as List)
        .whereType<String>()
        .map(AlarmMapper.fromJson)
        .toList(growable: false);
    await alarmCubit.restoreAlarms(alarms);
    await taskCubit.restoreTasks(SchoolTask.decodeList(contents.tasksJson));
    messenger.showSnackBar(
      SnackBar(content: Text(localizations.backupRestored)),
    );
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(localizations.backupFailed)));
  }
}
