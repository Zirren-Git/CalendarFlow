import 'package:collection/collection.dart';
import 'package:flow/api/storage/gtc/interval.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';

import 'gtc_interval_label.dart';
import 'home.dart';

final gtcSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).gtcSettings,
  descriptionBuilder: (context) =>
      AppLocalizations.of(context).gtcSettingsDescription,
  icon: PhosphorIconsLight.calendarBlank,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    'schedule': SettingsLeapSection(
      settings: [
        SettingsLeapBoolSetting(
          id: 'enabled',
          displayName: (context) => AppLocalizations.of(context).gtcEnabled,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcSettingsDescription,
          icon: PhosphorIconsLight.calendarBlank,
          read: (state) => state.gtcEnabled,
          write: (context, value) async {
            final cubit = context.read<GtcCubit>();
            final changed = await cubit.setEnabled(value);
            if (!changed && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context).gtcClassRequired),
                ),
              );
            }
          },
        ),
        SettingsLeapCustomSetting(
          id: 'class',
          displayName: (context) => AppLocalizations.of(context).gtcClass,
          icon: PhosphorIconsLight.listChecks,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) {
              final selected = gtcState.classes
                  .where((item) => item.code == gtcState.selectedClassCode)
                  .firstOrNull;
              final value = selected?.displayName ?? gtcState.selectedClassCode;
              return ListTile(
                leading: const PhosphorIcon(PhosphorIconsLight.listChecks),
                title: Text(AppLocalizations.of(context).gtcClass),
                subtitle: Text(
                  value.isEmpty
                      ? AppLocalizations.of(context).gtcSelectClass
                      : value,
                ),
                trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
                onTap: () => _showClassPicker(context),
              );
            },
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'interval',
          displayName: (context) => AppLocalizations.of(context).gtcInterval,
          icon: PhosphorIconsLight.clock,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.clock),
              title: Text(AppLocalizations.of(context).gtcInterval),
              subtitle: Text(_intervalLabel(context, gtcState.intervalMinutes)),
              trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
              onTap: () => _showIntervalPicker(context),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'syncNow',
          displayName: (context) => AppLocalizations.of(context).gtcSyncNow,
          icon: PhosphorIconsLight.arrowClockwise,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
              title: Text(AppLocalizations.of(context).gtcSyncNow),
              subtitle: gtcState.syncing
                  ? Text(AppLocalizations.of(context).gtcSyncInProgress)
                  : null,
              trailing: gtcState.syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              enabled:
                  !gtcState.syncing && gtcState.selectedClassCode.isNotEmpty,
              onTap: gtcState.syncing || gtcState.selectedClassCode.isEmpty
                  ? null
                  : () => context.read<GtcCubit>().syncNow(),
            ),
          ),
        ),
      ],
    ),
    'status': SettingsLeapSection(
      settings: [
        SettingsLeapCustomSetting(
          id: 'status',
          displayName: (context) => AppLocalizations.of(context).gtcSettings,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => _GtcStatus(gtcState: gtcState),
          ),
        ),
      ],
    ),
  },
);

Future<void> _showClassPicker(BuildContext context) async {
  final cubit = context.read<GtcCubit>();
  await cubit.loadClasses();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        FractionallySizedBox(heightFactor: 0.8, child: const _GtcClassPicker()),
  );
}

Future<void> _showIntervalPicker(BuildContext context) async {
  final cubit = context.read<GtcCubit>();
  final selected = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _GtcIntervalPicker(initialMinutes: cubit.state.intervalMinutes),
  );
  if (selected != null) await cubit.setInterval(selected);
}

String _intervalLabel(BuildContext context, int minutes) =>
    formatGtcInterval(AppLocalizations.of(context), minutes);

final class _GtcClassPicker extends StatefulWidget {
  const _GtcClassPicker();

  @override
  State<_GtcClassPicker> createState() => _GtcClassPickerState();
}

final class _GtcClassPickerState extends State<_GtcClassPicker> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GtcCubit, GtcState>(
      builder: (context, state) {
        final query = _query.trim().toLowerCase();
        final classes = state.classes
            .where(
              (item) =>
                  query.isEmpty ||
                  item.code.toLowerCase().contains(query) ||
                  item.displayName.toLowerCase().contains(query),
            )
            .toList(growable: false);
        final localization = AppLocalizations.of(context);

        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: localization.gtcClassSearchHint,
                    prefixIcon: const PhosphorIcon(
                      PhosphorIconsLight.magnifyingGlass,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const PhosphorIcon(PhosphorIconsLight.x),
                            tooltip: MaterialLocalizations.of(context)
                                .deleteButtonTooltip,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              if (state.loadingClasses)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.classListError != null)
                Expanded(
                  child: _ClassListError(
                    message: state.classListError!,
                    onRetry: () =>
                        context.read<GtcCubit>().loadClasses(refresh: true),
                  ),
                )
              else if (classes.isEmpty)
                Expanded(child: Center(child: Text(localization.gtcNoClasses)))
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: classes.length,
                    itemBuilder: (context, index) {
                      final item = classes[index];
                      final selected = item.code == state.selectedClassCode;
                      return ListTile(
                        title: Text(item.displayName),
                        subtitle: item.displayName == item.code
                            ? null
                            : Text(item.code),
                        selected: selected,
                        trailing: selected
                            ? const PhosphorIcon(PhosphorIconsLight.check)
                            : null,
                        onTap: () {
                          context.read<GtcCubit>().setClass(item.code);
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _ClassListError extends StatelessWidget {
  const _ClassListError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PhosphorIcon(PhosphorIconsLight.warningCircle, size: 32),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
              label: Text(AppLocalizations.of(context).refresh),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

final class _GtcIntervalPicker extends StatefulWidget {
  const _GtcIntervalPicker({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_GtcIntervalPicker> createState() => _GtcIntervalPickerState();
}

final class _GtcIntervalPickerState extends State<_GtcIntervalPicker> {
  late final TextEditingController _amountController;
  late GtcIntervalUnit _unit;

  @override
  void initState() {
    super.initState();
    final (amount, unit) = GtcInterval.partsFor(widget.initialMinutes);
    _amountController = TextEditingController(text: '$amount');
    _unit = unit;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.gtcInterval,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (final minutes in GtcInterval.presets.keys)
              ListTile(
                title: Text(_intervalLabel(context, minutes)),
                trailing: minutes == widget.initialMinutes
                    ? const PhosphorIcon(PhosphorIconsLight.check)
                    : null,
                onTap: () => Navigator.of(context).pop(minutes),
              ),
            const Divider(),
            Text(
              localization.gtcCustomInterval,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: localization.gtcCustomInterval,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<GtcIntervalUnit>(
                    initialValue: _unit,
                    decoration: InputDecoration(
                      labelText: localization.gtcInterval,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: GtcIntervalUnit.minutes,
                        child: Text(localization.gtcIntervalMinutes(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.hours,
                        child: Text(localization.gtcIntervalHours(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.days,
                        child: Text(localization.gtcIntervalDays(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.weeks,
                        child: Text(localization.gtcIntervalWeeks(2)),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _unit = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saveCustom,
              child: Text(localization.save),
            ),
          ],
        ),
      ),
    );
  }

  void _saveCustom() {
    final amount = int.tryParse(_amountController.text);
    final minutes = amount == null
        ? null
        : GtcInterval.tryFromParts(amount, _unit);
    if (minutes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).gtcInvalidInterval),
        ),
      );
      return;
    }
    Navigator.of(context).pop(minutes);
  }
}

final class _GtcStatus extends StatelessWidget {
  const _GtcStatus({required this.gtcState});

  final GtcState gtcState;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final syncState = gtcState.syncState;
    final activeClass = syncState?.activeScope;
    final selectedClass = gtcState.selectedClassCode;
    final messages = <String>[];

    if (!gtcState.enabled) {
      messages.add(localization.gtcDisabled);
    }
    if (selectedClass.isNotEmpty) {
      messages.add(localization.gtcSelectedClass(selectedClass));
    }
    if (activeClass != null && activeClass.isNotEmpty) {
      messages.add(localization.gtcActiveClass(activeClass));
    }
    if (selectedClass.isNotEmpty &&
        activeClass != null &&
        activeClass.isNotEmpty &&
        selectedClass != activeClass) {
      messages.add(localization.gtcPendingClass(selectedClass, activeClass));
    }

    final lastSuccess = syncState?.lastSuccessDate;
    messages.add(
      lastSuccess == null
          ? localization.gtcNeverSynchronized
          : localization.gtcLastSuccessful(_formatDate(context, lastSuccess)),
    );

    final nextRetry = syncState?.nextRetryDate;
    if (nextRetry != null) {
      messages.add(localization.gtcNextRetry(_formatDate(context, nextRetry)));
    }

    final error = gtcState.syncError ?? syncState?.lastError;
    if (error != null && error.isNotEmpty) {
      messages.add(localization.gtcSyncFailed(error));
      messages.add(localization.gtcPreviousEntriesRetained);
    }

    return ListTile(
      leading: const PhosphorIcon(PhosphorIconsLight.info),
      title: Text(localization.gtcSettings),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final message in messages)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(message),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(BuildContext context, DateTime value) {
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMd(locale).add_Hm().format(value.toLocal());
}
