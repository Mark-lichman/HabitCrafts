// Tests for the signed-in Today screen's Japanese quiet links (#265). Signed in, nav.dart
// serves QuietRoomTodayWidget at `/` and `/homePage`, and the old Japanese home is deleted
// (plan 2026-12-19-navigation-and-journeys, Task 3), so Today itself must carry the drills,
// the Discuss with Mari list and the Study record.
//
// Today reads no habits (plan 2026-12-06 design update, Task 1, PIN-2). Its MAIN QUEST card
// reads the goals, so each test hands the screen a goal source of its own: no goals by
// default, or one whose load never answers.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

import 'jp_screen_harness.dart';

/// A goal source whose load never answers, as offline Firestore may not.
class PendingGoals extends GoalSource {
  PendingGoals();

  final _never = Completer<GoalSnapshot>();

  @override
  Future<GoalSnapshot> load() => _never.future;
}

/// A goal source whose load fails.
class FailingGoals extends GoalSource {
  const FailingGoals();

  @override
  Future<GoalSnapshot> load() async => throw StateError('offline');
}

/// Pumps a signed-in Today under a router that knows the quiet links' routes, and returns
/// the list each route appends its name (and drill mode) to. [goals] defaults to no goals.
Future<List<String>> pumpToday(WidgetTester tester,
    {GoalSource goals = const EmptyGoalSource()}) async {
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
      builder: (_, __) => QuietRoomTodayWidget(goals: goals),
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
    expect(find.text(DailyPracticeCard.title), findsOneWidget);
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

  testWidgets('the quiet links sit under the Daily practice card',
      (tester) async {
    await pumpToday(tester);
    final card = tester.getRect(find.byType(DailyPracticeCard));
    final record =
        tester.getRect(find.widgetWithText(TextButton, 'Study record'));
    expect(record.top, greaterThan(card.bottom));
    // Signed in already: a Sign in to sync link has no place here.
    expect(find.text('Sign in to sync'), findsNothing);
  });

  // The links must not wait on the goals: offline the goal load may never answer, and then
  // the Study record, drills and Discuss would be unreachable again (#265). These tests pump
  // frames, not pumpAndSettle, as a screen still loading may never settle.
  testWidgets('a signed-in Today shows the Study record while the goals load',
      (tester) async {
    final pushed = await pumpToday(tester, goals: PendingGoals());
    expect(find.byKey(const ValueKey('quest-card')), findsNothing,
        reason: 'the goals have not answered');
    final link = find.widgetWithText(TextButton, 'Study record');
    expect(link, findsOneWidget);
    expect(find.widgetWithText(TextButton, kDiscussWithMari), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Conjugation'), findsOneWidget);

    await tester.tap(link);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(pushed, ['quietRoomStudyRecord']);
  });

  testWidgets('a signed-in Today shows the Study record when the goals fail',
      (tester) async {
    final pushed = await pumpToday(tester, goals: const FailingGoals());
    expect(find.text('Your goals did not load.'), findsOneWidget);
    expect(find.widgetWithText(TextButton, kDiscussWithMari), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Conjugation'), findsOneWidget);

    await tapLink(tester, 'Study record');
    expect(pushed, ['quietRoomStudyRecord']);
  });

  // The Daily practice card must not wait on the goals either: offline the goal load may
  // never answer, and the review session must still open from Today.
  testWidgets(
      'a signed-in Today shows the Daily practice card while the goals load',
      (tester) async {
    await pumpToday(tester, goals: PendingGoals());
    expect(find.byKey(const ValueKey('quest-card')), findsNothing);
    expect(find.text(DailyPracticeCard.title), findsOneWidget);
    expect(find.byType(DailyPracticeCard), findsOneWidget);
  });

  testWidgets(
      'a signed-in Today shows the Daily practice card when the goals fail',
      (tester) async {
    await pumpToday(tester, goals: const FailingGoals());
    expect(find.text('Your goals did not load.'), findsOneWidget);
    expect(find.text(DailyPracticeCard.title), findsOneWidget);
    expect(find.byType(DailyPracticeCard), findsOneWidget);
  });

  // The habit card, "Add a habit" and the 14-day dots are retired (PIN-2): Today reads no
  // habits, so it never says they did not load.
  testWidgets('a signed-in Today shows no habit card and reads no habits',
      (tester) async {
    await pumpToday(tester);
    expect(find.text('Your habits did not load.'), findsNothing);
    expect(find.text('Add a habit'), findsNothing);
    expect(find.text('Add your first habit'), findsNothing);
    expect(find.textContaining('days kept'), findsNothing);
  });

  // The old Japanese home and its routes are deleted (plan 2026-12-19-navigation-and-journeys,
  // Task 3), so the doc must say Today is what nav.dart serves, and no longer that it serves
  // the Japanese home anywhere.
  test(
      'docs/japanese-lessons.md says nav.dart serves Today at / and /homePage '
      'signed in, and no Japanese home', () {
    // Line breaks are folded, so a rewrap of the prose does not move the assertions.
    final doc = File('docs/japanese-lessons.md')
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), ' ');
    expect(
        doc,
        contains('`nav.dart` serves Today at `/` and `/homePage` signed in, '
            'and the login signed out'));
    expect(doc, isNot(contains('serves the Japanese home')));
    expect(doc, isNot(contains('The Japanese home is **Today**')));
  });
}
