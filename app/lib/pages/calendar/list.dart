import 'package:flow/helpers/date.dart';
import 'package:flow/blocs/sourced_paging.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/widgets/paging/list.dart';
import 'package:flow_api/services/source.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow_api/models/model.dart';

import 'filter.dart';
import 'page.dart';
import 'tile.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';

class CalendarListView extends StatefulWidget {
  final CalendarFilter filter;
  final String search;
  final ValueChanged<CalendarFilter> onFilterChanged;

  const CalendarListView({
    super.key,
    required this.onFilterChanged,
    required this.filter,
    required this.search,
  });

  @override
  State<CalendarListView> createState() => _CalendarListViewState();
}

class _CalendarListViewState extends State<CalendarListView> {
  late FlowCubit _cubit;
  late final SourcedPagingBloc<ConnectedModel<CalendarItem, Event?>> _bloc;
  static const _pageSize = 50;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<FlowCubit>();
    _bloc = SourcedPagingBloc.dated(
      cubit: _cubit,
      fetch: _fetchCalendarItems,
      pageSize: _pageSize,
    );
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<List<ConnectedModel<CalendarItem, Event?>>> _fetchCalendarItems(
    String source,
    SourceService service,
    int offset,
    int limit,
    int date,
  ) async {
    var dateTime = DateTime.now().onlyDate();
    if (widget.filter.past) {
      dateTime = dateTime.subtract(Duration(days: date));
    } else {
      dateTime = dateTime.add(Duration(days: date));
    }

    return await service.calendarItem?.getCalendarItems(
          date: dateTime,
          status: EventStatus.values
              .where(
                (element) => !widget.filter.hiddenStatuses.contains(element),
              )
              .toList(),
          categories: widget.filter.visibleCategories,
          search: widget.search,
          groupIds: widget.filter.groups,
          eventId: widget.filter.event,
          offset: offset * _pageSize,
          limit: _pageSize,
          resourceIds: widget.filter.resources,
        ) ??
        const [];
  }

  @override
  void didUpdateWidget(covariant CalendarListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter != widget.filter) {
      _bloc.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final planner = plannerColorsOf(context);
    final locale = Localizations.localeOf(context).languageCode;
    final dateFormatter = DateFormat.yMMMMd(locale);
    return CreateEventScaffold(
      onCreated: _bloc.refresh,
      event: widget.filter.sourceEvent,
      child: Column(
        children: [

          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => PagedListView.dated(
                bloc: _bloc,
                dateBuilder: (context, items, index) {
                  var date = DateTime.now();
                  if (widget.filter.past) {
                    date = date.subtract(Duration(days: index));
                  } else {
                    date = date.add(Duration(days: index));
                  }
                  final header = Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 64,
                      horizontal: plannerSpaceL,
                    ),
                    child: Column(
                      children: [
                        if (index == 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: plannerSpaceL),
                            child: PhosphorIcon(
                              PhosphorIconsLight.calendarBlank,
                              color: planner.accent,
                              size: 64,
                            ),
                          ),
                        Text(
                          dateFormatter.formatCapitalized(date),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: planner.text),
                        ),
                        Text(
                          DateFormat.EEEE(locale).formatCapitalized(date),
                          style: TextStyle(color: planner.textMuted),
                        ),
                      ],
                    ),
                  );
                  final list = Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: plannerSpaceXs,
                      horizontal: plannerSpaceS,
                    ),
                    // The day group sits on a card: the same framing every
                    // Planner list uses, card surface, hairline edge, rounded
                    // corner.
                    decoration: BoxDecoration(
                      color: planner.card,
                      borderRadius: BorderRadius.circular(plannerCardRadius),
                      border: Border.all(color: planner.hairline),
                    ),
                    child: Column(
                      children: [
                        if (items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: plannerSpaceL,
                            ),
                            child: Text(
                              AppLocalizations.of(context).noEvents,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: planner.textMuted),
                            ),
                          ),
                        ...items.map((event) {
                          return CalendarListTile(
                            key: ValueKey([
                              event.main.id,
                              event.source,
                              event.main.runtimeType,
                            ]),
                            eventItem: event,
                            date: date,
                            onRefresh: _bloc.refresh,
                          );
                        }),
                      ],
                    ),
                  );
                  final isMobile = constraints.maxWidth < 800;
                  return Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: GestureDetector(
                        onTap:
                            !context.read<FlowCubit>().canWrite(
                              (service) => service.calendarItem,
                              source: widget.filter.sourceEvent?.source,
                            )
                            ? null
                            : () => showCalendarCreate(
                                context: context,
                                time: date,
                                event: widget.filter.sourceEvent,
                              ).then((value) => _bloc.refresh()),
                        child: isMobile
                            ? Column(children: [header, list])
                            : Row(
                                children: [
                                  header,
                                  const SizedBox(width: plannerSpaceL),
                                  Expanded(child: list),
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
