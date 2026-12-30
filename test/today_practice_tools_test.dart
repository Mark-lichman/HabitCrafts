// Today's tools row (plan 2026-12-26-two-trees-and-design-gaps, Task 3.2, #640, End state 8).
//
// Today shows Conjugation, Verb pairs, Numbers and counters and Discuss with Mari in one tools
// row under the Daily practice card, so each drill and the Discuss list open one tap from
// Today. The practice card keeps its own Discuss rule: "Discuss with Mari (N)" while the list
// holds N marks, and nothing at 0. A tool's return reads the practice card and the MAIN QUEST
// card again, as a drill or the list may write marks and answers.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show discussCountLabel, kTonightDiscussKey;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

import 'jp_screen_harness.dart';
import 'quiet_room_today_tonight_test.dart'
    show at, catalog, day0, doneStore, seededStore, settle;

/// A source with no goals that counts each read, so a test sees which cards read again.
class CountingGoalSource extends GoalSource {
  int loads = 0;

  @override
  Future<GoalSnapshot> load() async {
    loads++;
    return GoalSnapshot.empty;
  }
}

/// The tool button labeled [label] inside Today's tools row.
Finder tool(String label) => find.descendant(
    of: find.byKey(kTodayPracticeToolsKey),
    matching: find.widgetWithText(InkWell, label));

/// Pumps Today on [store] at [day0] under a router that knows the tools' routes, and returns
/// the router and the list each route appends its name (and drill mode) to.
Future<(GoRouter, List<String>)> pumpToday(WidgetTester tester, JpStore store,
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
      builder: (_, __) => QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: FixedClock(at(day0)),
        goals: goals,
      ),
    ),
    stub(DiscussListWidget.routeName, DiscussListWidget.routePath),
    stub(QuietRoomDrillsWidget.routeName, QuietRoomDrillsWidget.routePath),
  ]);
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  return (router, pushed);
}

void main() {
  setUpAll(holdHttpRequests);

  test('the tools are the three drills, then the Discuss with Mari list', () {
    expect([
      for (final t in kTodayPracticeTools) t.label
    ], [
      'Conjugation',
      'Verb pairs',
      'Numbers and counters',
      kDiscussWithMari,
    ]);
  });

  for (final (name, build) in [
    ('a day under way', seededStore),
    ('a finished day', doneStore),
  ]) {
    testWidgets('$name: Today shows the four tools in one row, in order',
        (tester) async {
      await pumpToday(tester, await build());
      expect(find.byKey(kTodayPracticeToolsKey), findsOneWidget);
      final labels = [
        'Conjugation',
        'Verb pairs',
        'Numbers and counters',
        kDiscussWithMari,
      ];
      for (final label in labels) {
        expect(tool(label), findsOneWidget, reason: '$label is a tool');
      }
      // Left to right, then top to bottom: the reading order of the row.
      final rects = [for (final l in labels) tester.getRect(tool(l))];
      for (var i = 1; i < rects.length; i++) {
        final before = rects[i - 1];
        final now = rects[i];
        expect(
            now.top > before.top ||
                (now.top == before.top && now.left > before.left),
            isTrue,
            reason: '${labels[i]} follows ${labels[i - 1]}');
      }
    });
  }

  testWidgets('the tools row sits under the Daily practice card',
      (tester) async {
    await pumpToday(tester, await seededStore());
    final card = tester.getRect(find.byType(DailyPracticeCard));
    final row = tester.getRect(find.byKey(kTodayPracticeToolsKey));
    expect(row.top, greaterThanOrEqualTo(card.bottom));
  });

  testWidgets('each tool opens its drill mode or the Discuss list',
      (tester) async {
    final (router, pushed) = await pumpToday(tester, await seededStore());
    for (final label in [
      'Conjugation',
      'Verb pairs',
      'Numbers and counters',
      kDiscussWithMari,
    ]) {
      await tester.ensureVisible(tool(label));
      await tester.tap(tool(label));
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);
    }
    expect(pushed, [
      '${QuietRoomDrillsWidget.routeName}:conjugation',
      '${QuietRoomDrillsWidget.routeName}:pairs',
      '${QuietRoomDrillsWidget.routeName}:reference',
      DiscussListWidget.routeName,
    ]);
  });

  // The practice card keeps its own Discuss rule (PIN-13): the tools row's link carries no
  // count, and the card's counted link shows only while the list holds marks.
  testWidgets('at 0 marks only the tools row offers the Discuss list',
      (tester) async {
    await pumpToday(tester, await seededStore());
    expect(find.byKey(kTonightDiscussKey), findsNothing);
    expect(find.textContaining(kDiscussWithMari), findsOneWidget,
        reason: 'the one Discuss link is the tools row\'s');
    expect(tool(kDiscussWithMari), findsOneWidget);
  });

  testWidgets('with 2 marks the practice card and the tools row both link',
      (tester) async {
    final store = await seededStore();
    final words = catalog.ofKind(ItemKind.word).toList();
    await store.setDiscuss(words[0].id, atUtc: at(day0 - 1).toUtc());
    await store.setDiscuss(words[1].id, atUtc: at(day0).toUtc());
    await pumpToday(tester, store);
    expect(find.byKey(kTonightDiscussKey), findsOneWidget);
    expect(find.text(discussCountLabel(2)), findsOneWidget);
    expect(tool(kDiscussWithMari), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(kTodayPracticeToolsKey),
            matching: find.textContaining('(2)')),
        findsNothing,
        reason: 'the tools row carries no count');
  });

  testWidgets('a tool\'s return reads the Daily practice card again',
      (tester) async {
    final store = await seededStore();
    final (router, _) = await pumpToday(tester, store);
    expect(find.byKey(kTonightDiscussKey), findsNothing);

    await tester.ensureVisible(tool('Verb pairs'));
    await tester.tap(tool('Verb pairs'));
    await tester.pumpAndSettle();
    // While the drill is up, a mark lands on the Discuss list.
    final word = catalog.ofKind(ItemKind.word).first;
    await store.setDiscuss(word.id, atUtc: at(day0).toUtc());
    router.pop();
    await tester.pumpAndSettle();
    await settle(tester);

    expect(find.text(discussCountLabel(1)), findsOneWidget,
        reason: 'the practice card read the record again');
  });

  testWidgets('a tool\'s return reads the MAIN QUEST card\'s goals again',
      (tester) async {
    final goals = CountingGoalSource();
    final (router, _) =
        await pumpToday(tester, await seededStore(), goals: goals);
    final before = goals.loads;

    await tester.ensureVisible(tool('Verb pairs'));
    await tester.tap(tool('Verb pairs'));
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    await settle(tester);

    // One read is the practice card's, the other the MAIN QUEST card's.
    expect(goals.loads - before, greaterThanOrEqualTo(2),
        reason:
            'the practice card and the MAIN QUEST card both read the goals');
  });

  testWidgets('Today shows no Study record link', (tester) async {
    await pumpToday(tester, await seededStore());
    expect(find.text('Study record'), findsNothing,
        reason: 'the Study record opens from Progress only');
  });
}
