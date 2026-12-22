import 'package:dart_mappable/dart_mappable.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/helpers/event.dart';
import 'package:flow/pages/resources/select.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/resource/model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:typed_data';

import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow_api/models/model.dart';

import '../events/select.dart';

part 'filter.mapper.dart';

@MappableClass()
class CalendarFilter with CalendarFilterMappable {
  final List<EventStatus> hiddenStatuses;
  final List<CalendarItemCategory> hiddenCategories;
  final String? source;
  final Uint8List? group;
  final Uint8List? event;
  final Uint8List? resource;
  final bool past;

  const CalendarFilter({
    this.hiddenStatuses = const [EventStatus.draft, EventStatus.cancelled],
    this.hiddenCategories = const [],
    this.source,
    this.group,
    this.event,
    this.past = false,
    this.resource,
  });

  List<Uint8List>? get resources => resource != null ? [resource!] : null;
  List<Uint8List>? get groups => group != null ? [group!] : null;

  /// The categories that are shown, or null when every category is shown.
  ///
  /// The filter hides categories instead of selecting them, so that a new
  /// category is visible by default rather than silently filtered away. An
  /// event without a category is always shown: it is something the user added
  /// themselves, and there is no filter to hide it, so hiding one of the two
  /// categories must not make those events disappear.
  List<CalendarItemCategory>? get visibleCategories {
    if (hiddenCategories.isEmpty) return null;
    return CalendarItemCategory.values
        .where((category) => !hiddenCategories.contains(category))
        .toList(growable: false);
  }

  SourcedModel<Uint8List>? get sourceEvent => event != null && source != null
      ? SourcedModel<Uint8List>(source!, event!)
      : null;

  CalendarFilter removeGroup() => copyWith(
    group: null,
    source: event != null || resource != null ? source : null,
  );
  CalendarFilter removeEvent() => copyWith(
    event: null,
    source: group != null || resource != null ? source : null,
  );
  CalendarFilter removeResource() => copyWith(
    resource: null,
    source: group != null || event != null ? source : null,
  );
}

class CalendarFilterView extends StatefulWidget {
  final CalendarFilter? initialFilter;
  final ValueChanged<CalendarFilter> onChanged;
  final bool past;

  const CalendarFilterView({
    super.key,
    this.initialFilter,
    required this.onChanged,
    this.past = false,
  });

  @override
  State<CalendarFilterView> createState() => _CalendarFilterViewState();
}

class _CalendarFilterViewState extends State<CalendarFilterView> {
  final ScrollController _scrollController = ScrollController();
  late CalendarFilter _filter;

  /// Whether the tests are read on a tab of their own.
  ///
  /// When they are, the categories that tab owns are not offered here: the
  /// imported lessons and the imported tests are both read on their tabs, so
  /// filtering the calendar on them is a choice the user no longer has to
  /// make. Read through a watcher so turning the setting on rebuilds this row.
  bool get _hiddenByTab => context.watch<SettingsCubit>().state.gtcTestsTab;

  @override
  void initState() {
    _filter = widget.initialFilter ?? const CalendarFilter();
    super.initState();
  }

  @override
  void didUpdateWidget(covariant CalendarFilterView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.initialFilter != widget.initialFilter) {
      setState(() {
        _filter = widget.initialFilter ?? const CalendarFilter();
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _scrollController,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children:
              <Widget>[
                    // The status and exam chips are gone on request: the
                    // calendar shows the items, the chips only hid them.
                    ...EventStatus.values
                        .where(
                          (status) =>
                              status != EventStatus.confirmed &&
                              status != EventStatus.cancelled,
                        )
                        .map((status) {
                      final selected = !_filter.hiddenStatuses.contains(status);
                      return InputChip(
                        label: Text(status.getLocalizedName(context)),
                        avatar: PhosphorIcon(status.icon.light),
                        selected: selected,
                        selectedColor: status.getColor(),
                        showCheckmark: false,
                        onSelected: (value) {
                          setState(() {
                            if (value == true) {
                              _filter = _filter.copyWith(
                                hiddenStatuses: _filter.hiddenStatuses
                                    .where((element) => element != status)
                                    .toList(),
                              );
                            } else {
                              _filter = _filter.copyWith(
                                hiddenStatuses: [
                                  ..._filter.hiddenStatuses,
                                  status,
                                ],
                              );
                            }
                          });
                          widget.onChanged(_filter);
                        },
                      );
                    }),
                    // With the tests on a tab of their own, the calendar stops offering the
                    // categories that tab now owns: there is nothing left to
                    // filter on, because they are read somewhere else. Both the
                    // imported lessons and the imported tests go.
                    for (final category in CalendarItemCategory.values)
                      if (category != CalendarItemCategory.none &&
                          category != CalendarItemCategory.exam &&
                          !_hiddenByTab)
                        InputChip(
                          label: Text(
                            category.getLocalizedName(context),
                            style: TextStyle(
                              color: category == CalendarItemCategory.none
                                  ? null
                                  : category.getColor(),
                            ),
                          ),
                          avatar: PhosphorIcon(
                            category.icon.light,
                            color: category.getColor(),
                          ),
                          selected: !_filter.hiddenCategories.contains(
                            category,
                          ),
                          selectedColor: category.getColor().withValues(
                            alpha: 0.16,
                          ),
                          showCheckmark: false,
                          onSelected: (value) {
                            setState(() {
                              if (value == true) {
                                _filter = _filter.copyWith(
                                  hiddenCategories: _filter.hiddenCategories
                                      .where((element) => element != category)
                                      .toList(),
                                );
                              } else {
                                _filter = _filter.copyWith(
                                  hiddenCategories: [
                                    ..._filter.hiddenCategories,
                                    category,
                                  ],
                                );
                              }
                            });
                            widget.onChanged(_filter);
                          },
                        ),
                    InputChip(
                      label: Text(AppLocalizations.of(context).event),
                      avatar: const PhosphorIcon(PhosphorIconsLight.calendar),
                      selected: _filter.event != null,
                      showCheckmark: false,
                      onDeleted: _filter.event == null
                          ? null
                          : () {
                              setState(() {
                                _filter = _filter.removeEvent();
                              });
                              widget.onChanged(_filter);
                            },
                      onSelected: (value) async {
                        final sourceGroup =
                            await showDialog<SourcedModel<Event>>(
                              context: context,
                              builder: (context) => EventSelectDialog(
                                selected:
                                    _filter.source != null &&
                                        _filter.event != null
                                    ? SourcedModel(
                                        _filter.source!,
                                        _filter.event!,
                                      )
                                    : null,
                                source: _filter.source,
                              ),
                            );
                        if (sourceGroup != null && mounted) {
                          setState(() {
                            _filter = _filter.copyWith(
                              event: sourceGroup.model.id,
                              source: sourceGroup.source,
                            );
                          });
                          widget.onChanged(_filter);
                        }
                      },
                    ),
                    InputChip(
                      label: Text(AppLocalizations.of(context).resource),
                      avatar: const PhosphorIcon(PhosphorIconsLight.cube),
                      selected: _filter.resource != null,
                      showCheckmark: false,
                      onDeleted: _filter.resource == null
                          ? null
                          : () {
                              setState(() {
                                _filter = _filter.removeResource();
                              });
                              widget.onChanged(_filter);
                            },
                      onSelected: (value) async {
                        final sourceResource =
                            await showDialog<SourcedModel<Resource>>(
                              context: context,
                              builder: (context) => ResourceSelectDialog(
                                selected:
                                    _filter.source != null &&
                                        _filter.resource != null
                                    ? SourcedModel(
                                        _filter.source!,
                                        _filter.resource!,
                                      )
                                    : null,
                                source: _filter.source,
                              ),
                            );
                        if (sourceResource != null && mounted) {
                          setState(() {
                            _filter = _filter.copyWith(
                              resource: sourceResource.model.id,
                              source: sourceResource.source,
                            );
                          });
                          widget.onChanged(_filter);
                        }
                      },
                    ),
                    if (widget.past)
                      InputChip(
                        label: Text(AppLocalizations.of(context).past),
                        avatar: const PhosphorIcon(
                          PhosphorIconsLight.clockCounterClockwise,
                        ),
                        selected: _filter.past,
                        showCheckmark: false,
                        onSelected: (value) {
                          setState(() {
                            _filter = _filter.copyWith(past: value);
                          });
                          widget.onChanged(_filter);
                        },
                      ),
                  ]
                  .map(
                    (e) =>
                        Padding(padding: const EdgeInsets.all(8.0), child: e),
                  )
                  .toList(),
        ),
      ),
    );
  }
}
