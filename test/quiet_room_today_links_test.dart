// Tests for the links on the signed-in Today screen. Signed in, nav.dart serves
// QuietRoomTodayWidget at `/` and `/homePage`, and the old Japanese home is deleted (plan
// 2026-12-19-navigation-and-journeys, Task 3). The quiet links are gone (Task 9, PIN-5), and
// under the Daily practice card sits the tools row (plan 2026-12-26-two-trees-and-design-gaps,
// Task 3.2, #640): the three drills and the Discuss with Mari list. The Study record opens from
// Progress only. test/today_practice_tools_test.dart covers each tool's route and return. The
// practice card's "Discuss with Mari (N)" is covered in test/quiet_room_today_tonight_test.dart.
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

/// Pumps a signed-in Today under a router that knows the tools' routes and the Study record's,
/// and returns the list each route appends its name (and drill mode) to, so a push to one
/// shows. [goals] defaults to no goals.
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

/// The labels of the tools row, in its order (#640).
const List<String> toolLabels = [
  'Conjugation',
  'Verb pairs',
  'Numbers and counters',
  kDiscussWithMari,
];

/// Expects Today to show the tools row with each tool once, no retired quiet link as a
/// TextButton, no Study record link, and, with no Discuss mark, no counted Discuss link.
void expectToolsRow() {
  final row = find.byKey(kTodayPracticeToolsKey);
  expect(row, findsOneWidget, reason: 'the tools row is on Today');
  for (final label in toolLabels) {
    expect(
        find.descendant(of: row, matching: find.widgetWithText(InkWell, label)),
        findsOneWidget,
        reason: '$label is a tool on Today');
    expect(find.text(label), findsOneWidget,
        reason: '$label shows once, in the tools row');
    expect(find.widgetWithText(TextButton, label), findsNothing,
        reason: 'the old quiet link for $label is gone');
  }
  expect(find.text('Study record'), findsNothing,
      reason: 'the Study record opens from Progress only');
  expect(find.textContaining(kDiscussWithMari), findsOneWidget,
      reason: 'the Discuss list holds no mark, so only the tools row links it');
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'a signed-in Today shows the tools row and no Study record link, and opens none',
      (tester) async {
    final pushed = await pumpToday(tester);
    expect(find.text(DailyPracticeCard.title), findsOneWidget);
    expectToolsRow();
    // Signed in already: a Sign in to sync link has no place here.
    expect(find.text('Sign in to sync'), findsNothing);
    expect(pushed, isEmpty, reason: 'no tool opens until it is tapped');
  });

  testWidgets('the tools row sits under the Daily practice card on Today',
      (tester) async {
    await pumpToday(tester);
    final card = tester.getRect(find.byType(DailyPracticeCard));
    final row = find.byKey(kTodayPracticeToolsKey);
    expect(tester.getRect(row).top, greaterThanOrEqualTo(card.bottom),
        reason: 'the tools row sits under the card');
    final buttons = find.byType(TextButton);
    final below = [
      for (var i = 0; i < buttons.evaluate().length; i++)
        if (tester.getRect(buttons.at(i)).top >= card.bottom) i,
    ];
    expect(below, isEmpty,
        reason: 'the old quiet links under the card are gone');
    final tools = find.descendant(of: row, matching: find.byType(InkWell));
    expect(tools, findsNWidgets(toolLabels.length),
        reason: 'the four tools are what sits under the card');
  });

  // Offline the goal load may never answer, or may fail. Today still shows the tools row then.
  // These tests pump frames, not pumpAndSettle, as a screen still loading may never settle.
  testWidgets('a signed-in Today shows the tools row while the goals load',
      (tester) async {
    await pumpToday(tester, goals: PendingGoals());
    expect(find.byKey(const ValueKey('quest-card')), findsNothing,
        reason: 'the goals have not answered');
    expectToolsRow();
  });

  testWidgets('a signed-in Today shows the tools row when the goals fail',
      (tester) async {
    await pumpToday(tester, goals: const FailingGoals());
    expect(find.text('Your goals did not load.'), findsOneWidget);
    expectToolsRow();
  });

  test('Today builds no JapaneseQuietLinks: the class is deleted (PIN-5)', () {
    final source = File(
            'lib/components/pages/quiet_room_today/quiet_room_today_widget.dart')
        .readAsStringSync();
    expect(source, isNot(contains('JapaneseQuietLinks')));
    expect(source, isNot(contains('MasteryDebugWidget')),
        reason: 'only Progress opens the Study record (End state 7)');
    expect(source, contains('QuietRoomDrillsWidget'),
        reason: 'the drills open from Today\'s tools row (#640)');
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

  // Task 9 deletes Today's quiet links, so no comment in lib may still name them as a way in.
  // The Discuss list opens from Today's tools row and practice card, and, until Task 4.1, from
  // Library's Practice tools.
  test('no lib comment names Today\'s quiet links as a way in', () {
    final stale = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      // Line breaks and comment markers are folded, so a rewrapped comment still matches.
      final text = entity
          .readAsStringSync()
          .replaceAll(RegExp(r'\s*\n\s*(///?)?\s*'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ');
      if (RegExp(r"Today's quiet links?\b").hasMatch(text)) {
        stale.add(entity.path);
      }
    }
    expect(stale, isEmpty);
  });
}
