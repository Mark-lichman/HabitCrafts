// Tests for the signed-in Today screen's Japanese quiet links (#265). Signed in, nav.dart
// serves QuietRoomTodayWidget, not the Japanese home, so Today itself must carry the drills,
// the Discuss with Mari list and the Study record.
//
// Today reads its habits from Firestore, which a widget test cannot open, so each test hands
// the screen a habits stream of its own.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';

import 'jp_screen_harness.dart';

/// Pumps a signed-in Today with no habits under a router that knows the quiet links'
/// routes, and returns the list each route appends its name (and drill mode) to.
Future<List<String>> pumpToday(WidgetTester tester) async {
  final pushed = <String>[];
  GoRoute stub(String name, String path) => GoRoute(
        name: name,
        path: path,
        builder: (_, state) {
          final mode = state.uri.queryParameters['mode'];
          pushed.add(mode == null ? name : '$name:$mode');
          return Text('opened $name');
        },
      );
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => QuietRoomTodayWidget(
          habits: Stream<List<HabitsRecord>>.value(const [])),
    ),
    stub(MasteryDebugWidget.routeName, MasteryDebugWidget.routePath),
    stub(DiscussListWidget.routeName, DiscussListWidget.routePath),
    stub(QuietRoomDrillsWidget.routeName, QuietRoomDrillsWidget.routePath),
  ]);
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  return pushed;
}

Future<void> tapLink(WidgetTester tester, String label) async {
  final link = find.widgetWithText(TextButton, label);
  await tester.ensureVisible(link);
  await tester.tap(link);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('a signed-in Today shows a Study record link that opens it',
      (tester) async {
    final pushed = await pumpToday(tester);
    expect(find.text(DailyLessonCard.title), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Study record'), findsOneWidget);

    await tapLink(tester, 'Study record');
    expect(pushed, ['quietRoomStudyRecord']);
    expect(find.text('opened quietRoomStudyRecord'), findsOneWidget);
  });

  testWidgets('a signed-in Today opens the Discuss with Mari list',
      (tester) async {
    final pushed = await pumpToday(tester);
    await tapLink(tester, kDiscussWithMari);
    expect(pushed, [DiscussListWidget.routeName]);
  });

  for (final (label, mode) in [
    ('Conjugation', 'conjugation'),
    ('Verb pairs', 'pairs'),
    ('Numbers and counters', 'reference'),
  ]) {
    testWidgets('a signed-in Today opens the $label drill', (tester) async {
      final pushed = await pumpToday(tester);
      await tapLink(tester, label);
      expect(pushed, ['${QuietRoomDrillsWidget.routeName}:$mode']);
    });
  }

  testWidgets('the quiet links sit under the Daily lesson card',
      (tester) async {
    await pumpToday(tester);
    // The whole card, not its title: a link inside the card under the title must fail.
    final card = tester.getRect(find.byType(DailyLessonCard));
    final record =
        tester.getRect(find.widgetWithText(TextButton, 'Study record'));
    expect(record.top, greaterThan(card.bottom));
    // Signed in already: the home's Sign in to sync link has no place here.
    expect(find.text('Sign in to sync'), findsNothing);
  });
}
