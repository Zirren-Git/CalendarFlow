import 'package:flow/api/storage/sources.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/pages/calendar/tile.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/model.dart';
import 'package:flow_api/services/source.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A sources service whose local service is a stub.
///
/// A widget test cannot have a sqflite database open: `pumpWidget` never
/// returns once `DatabaseService.setup` has run, whatever else is in the tree.
/// The tile reads its service through the cubit, so the service is stubbed here
/// and no database is opened at all.
class _SourcesWithoutDatabase extends SourcesService {
  _SourcesWithoutDatabase(super.settingsCubit);

  @override
  SourceService getSource(String source) => _StubSourceService();
}

final class _StubSourceService extends SourceService {
  _StubSourceService();
}

/// Draws a calendar list tile and reads the colour of its leading icon.
///
/// The earlier test for per-event colour covered the resolver, not the call
/// site: reverting CalendarListTile to resolveCategoryColor, which ignores the
/// colour on the item, left it passing. This test goes through the widget so
/// the fix is actually caught.
void main() {
  testWidgets('the list tile shows the colour picked for the event', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(settings.close);
    final sources = _SourcesWithoutDatabase(settings);
    addTearDown(sources.syncState.close);
    final flowCubit = FlowCubit(sources);
    addTearDown(flowCubit.close);

    final item = FixedCalendarItem(
      name: 'Maths',
      category: CalendarItemCategory.lesson,
      color: '#2196F3',
      start: DateTime(2026, 9, 3, 9),
      end: DateTime(2026, 9, 3, 10),
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: flowCubit),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CalendarListTile(
              // SourcedConnectedModel carries the source name and then the pair,
              // so the item belongs inside the inner model.
              eventItem: SourcedConnectedModel(
                '',
                ConnectedModel(item, null),
              ),
              onRefresh: () {},
            ),
          ),
        ),
      ),
    );

    final icon = tester.widget<PhosphorIcon>(
      find
          .descendant(
            of: find.byType(CalendarListTile),
            matching: find.byType(PhosphorIcon),
          )
          .first,
    );

    // The colour picked for this event, not the colour of its category.
    expect(icon.color, const Color(0xFF2196F3));
  });
}
