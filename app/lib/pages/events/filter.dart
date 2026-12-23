import 'package:dart_mappable/dart_mappable.dart';
import 'package:flow/pages/resources/select.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_property_pill.dart';
import 'package:flow_api/models/resource/model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';

import 'dart:typed_data';

import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow_api/models/model.dart';

part 'filter.mapper.dart';

@MappableClass()
class EventFilter with EventFilterMappable {
  final String? source;
  final Uint8List? group;
  final Uint8List? resource;

  const EventFilter({this.source, this.group, this.resource});

  EventFilter removeGroup() =>
      copyWith(group: null, source: resource == null ? null : source);
  EventFilter removeResource() =>
      copyWith(resource: null, source: group == null ? null : source);
}

class EventFilterView extends StatefulWidget {
  final EventFilter? initialFilter;
  final ValueChanged<EventFilter> onChanged;
  const EventFilterView({
    super.key,
    this.initialFilter,
    required this.onChanged,
  });

  @override
  State<EventFilterView> createState() => _EventFilterViewState();
}

class _EventFilterViewState extends State<EventFilterView> {
  final ScrollController _scrollController = ScrollController();
  late EventFilter _filter;

  @override
  void initState() {
    _filter = widget.initialFilter ?? const EventFilter();
    super.initState();
  }

  @override
  void didUpdateWidget(covariant EventFilterView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.initialFilter != widget.initialFilter) {
      setState(() {
        _filter = widget.initialFilter ?? const EventFilter();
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
          children: [
            // A Planner pill instead of a Material chip: the same choice,
            // drawn with the shared chip vocabulary and its wash accents.
            Padding(
              padding: const EdgeInsets.all(plannerSpaceS),
              child: PlannerPropertyPill(
                label: AppLocalizations.of(context).resource,
                icon: PhosphorIconsLight.cube,
                color: plannerColorsOf(context).lavender,
                selected: _filter.resource != null,
                onTap: () async {
                  final sourceResource =
                      await showDialog<SourcedModel<Resource>>(
                        context: context,
                        builder: (context) => ResourceSelectDialog(
                          selected:
                              _filter.source != null &&
                                  _filter.resource != null
                              ? SourcedModel(_filter.source!, _filter.resource!)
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
            ),
            // A chosen resource reads as a removable pill, so the pill alone
            // would say "filtered" but not "by what" nor how to undo it.
            if (_filter.resource != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  0,
                  plannerSpaceS,
                  plannerSpaceS,
                  plannerSpaceS,
                ),
                child: PlannerPropertyPill(
                  label:
                      '${AppLocalizations.of(context).resource}: ${_filter.source ?? ''}',
                  icon: PhosphorIconsLight.x,
                  color: plannerColorsOf(context).rose,
                  selected: true,
                  onTap: () {
                    setState(() {
                      _filter = _filter.removeResource();
                    });
                    widget.onChanged(_filter);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
