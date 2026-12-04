// Tests for the signed-in Today screen's Japanese quiet links (#265). Signed in, nav.dart
// serves QuietRoomTodayWidget at `/` and `/homePage`, not the Japanese home, so Today itself
// must carry the drills, the Discuss with Mari list and the Study record.
//
// Today reads its habits from Firestore, which a widget test cannot open, so each test hands
// the screen a habits stream of its own.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';

import 'jp_screen_harness.dart';

/// Pumps a signed-in Today under a router that knows the quiet links' routes, and returns
/// the list each route appends its name (and drill mode) to. [habits] defaults to a stream
/// that emits no habits.
Future<List<String>> pumpToday(WidgetTester tester,
    {Stream<List<HabitsRecord>>? habits}) async {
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
          habits: habits ?? Stream<List<HabitsRecord>>.value(const [])),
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
    final card = tester.getRect(find.byType(DailyLessonCard));
    final record =
        tester.getRect(find.widgetWithText(TextButton, 'Study record'));
    expect(record.top, greaterThan(card.bottom));
    // Signed in already: the home's Sign in to sync link has no place here.
    expect(find.text('Sign in to sync'), findsNothing);
  });

  // The links must not wait on the habits: offline the habits stream may never answer,
  // and then the Study record, drills and Discuss would be unreachable again (#265).
  // The loading spinner never settles, so these tests pump frames, not pumpAndSettle.
  testWidgets('a signed-in Today shows the Study record while habits load',
      (tester) async {
    final habits = StreamController<List<HabitsRecord>>();
    addTearDown(habits.close);
    final pushed = await pumpToday(tester, habits: habits.stream);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final link = find.widgetWithText(TextButton, 'Study record');
    expect(link, findsOneWidget);
    expect(find.widgetWithText(TextButton, kDiscussWithMari), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Conjugation'), findsOneWidget);

    await tester.tap(link);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(pushed, ['quietRoomStudyRecord']);
  });

  testWidgets('a signed-in Today shows the Study record when habits fail',
      (tester) async {
    final pushed = await pumpToday(tester,
        habits: Stream<List<HabitsRecord>>.error(StateError('offline')));
    expect(find.text('Your habits did not load.'), findsOneWidget);
    expect(find.widgetWithText(TextButton, kDiscussWithMari), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Conjugation'), findsOneWidget);

    await tapLink(tester, 'Study record');
    expect(pushed, ['quietRoomStudyRecord']);
  });

  // The Daily lesson card must not wait on the habits either: offline the habits stream
  // may never answer, and the review session must still open from Today.
  testWidgets('a signed-in Today shows the Daily lesson card while habits load',
      (tester) async {
    final habits = StreamController<List<HabitsRecord>>();
    addTearDown(habits.close);
    await pumpToday(tester, habits: habits.stream);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(DailyLessonCard.title), findsOneWidget);
    expect(find.byType(DailyLessonCard), findsOneWidget);
  });

  testWidgets('a signed-in Today shows the Daily lesson card when habits fail',
      (tester) async {
    await pumpToday(tester,
        habits: Stream<List<HabitsRecord>>.error(StateError('offline')));
    expect(find.text('Your habits did not load.'), findsOneWidget);
    expect(find.text(DailyLessonCard.title), findsOneWidget);
    expect(find.byType(DailyLessonCard), findsOneWidget);
  });

  // nav.dart's named QuietRoomJapaneseWidget route builds the home with no loggedIn check,
  // so the doc must scope "only signed out" to `/` and `/homePage`.
  test(
      'docs/japanese-lessons.md says nav.dart serves the Japanese home at / and '
      '/homePage only signed out', () {
    // Line breaks are folded, so a rewrap of the prose does not move the assertions.
    final doc = File('docs/japanese-lessons.md')
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), ' ');
    expect(
        doc,
        contains('because `nav.dart` serves the Japanese home at `/` and '
            '`/homePage` only signed out'));
    expect(doc,
        isNot(contains('`nav.dart` serves the Japanese home only signed out')));
  });
}
