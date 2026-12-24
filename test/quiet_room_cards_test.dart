// Tests for the signed-in Today screen's DAILY PRACTICE card (plan 2026-11-02, Task 27, D20,
// End state 14): it opens the Review session, not the word-card screen on a fixed lesson.
//
// The Library's Japanese vocabulary card is gone (plan 2026-12-19-navigation-and-journeys,
// Task 1, PIN-6): the Library lists sheet lessons on its Lessons chip instead
// (test/library_hub_test.dart).
//
// Today reads Firestore, which a widget test cannot open, so the card is pumped on its own.
// The last case checks that Today builds its card, that the Library builds no vocabulary card,
// and that neither names the word-card screen.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';

import 'jp_screen_harness.dart';

const String todayFile =
    'lib/components/pages/quiet_room_today/quiet_room_today_widget.dart';
const String libraryFile =
    'lib/components/pages/quiet_room_library/quiet_room_library_widget.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// Lets the store's futures finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// The Today card on a memory store seeded on [day0], so its Start shows.
Future<Widget> seededCard(WidgetTester tester) async {
  final now = dayStart(day0).add(const Duration(hours: 6));
  final store = JpStoreMemory();
  await tester.runAsync(
      () => seedFromLessons(day0, store, catalog, nowUtc: now.toUtc()));
  return DailyPracticeCard(
      store: store, catalog: catalog, clock: FixedClock(now));
}

/// Pumps [card] under a router that knows the session route and the word-card route, taps
/// it ([tap], else its one InkWell), and returns which route it pushed.
Future<List<String>> tapUnderRouter(WidgetTester tester, Widget card,
    {Finder? tap}) async {
  final pushed = <String>[];
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => Scaffold(body: card)),
    GoRoute(
      name: QuietRoomReviewPage.routeName,
      path: QuietRoomReviewPage.routePath,
      builder: (_, __) {
        pushed.add(QuietRoomReviewPage.routeName);
        return const Text('the session');
      },
    ),
    GoRoute(
      name: QuietRoomLessonWidget.routeName,
      path: QuietRoomLessonWidget.routePath,
      builder: (_, __) {
        pushed.add(QuietRoomLessonWidget.routeName);
        return const Text('the word cards');
      },
    ),
  ]);
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  await tester.tap(tap ??
      find.descendant(of: find.byWidget(card), matching: find.byType(InkWell)));
  await tester.pumpAndSettle();
  return pushed;
}

void main() {
  setUpAll(holdHttpRequests);

  // The card is the shared Tonight card (Task 25), so its Start opens the session. Each test
  // hands it a seeded memory store and the test course catalog, so Start shows.
  group('the signed-in Today card', () {
    testWidgets('reads DAILY PRACTICE and names no fixed lesson',
        (tester) async {
      await pumpStudyScreen(tester, Scaffold(body: await seededCard(tester)));
      await settle(tester);
      // A literal, not the constant alone: the card must say daily practice (PIN-15).
      expect(DailyPracticeCard.label, 'DAILY PRACTICE');
      expect(find.text('DAILY PRACTICE'), findsOneWidget);
      expect(find.text(DailyPracticeCard.label), findsOneWidget);
      expect(find.text(DailyPracticeCard.title), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      // The practice card names no fixed lesson. The one lesson home suggests sits on its
      // own card under it (plan 2026-12-16-lessons-and-learning-tree, Task 13).
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('today-card')),
              matching: find.textContaining('課')),
          findsNothing);
    });

    testWidgets('pushes the session route, not the word-card screen',
        (tester) async {
      final pushed = await tapUnderRouter(tester, await seededCard(tester),
          tap: find.text('Start'));
      expect(pushed, [QuietRoomReviewPage.routeName]);
      expect(find.text('the session'), findsOneWidget);
      expect(find.text('the word cards'), findsNothing);
    });

    testWidgets('with no router opens the session page itself', (tester) async {
      await pumpStudyScreen(tester, Scaffold(body: await seededCard(tester)));
      await settle(tester);
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(QuietRoomReviewPage), findsOneWidget);
      expect(find.byType(QuietRoomLessonWidget), findsNothing);
    });
  });

  testWidgets('the Library shows no Japanese vocabulary card', (tester) async {
    await pumpStudyScreen(
        tester,
        QuietRoomLibraryWidget(
          articles: Stream<List<ArticlesRecord>>.value(const []),
          loadSheets: () async => const [],
        ));
    await settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);
    expect(find.text('Japanese vocabulary'), findsNothing);
    expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
  });

  test(
      'Today builds its card, the Library no vocabulary card, and neither '
      'opens the word-card screen', () {
    final today = File(todayFile).readAsStringSync();
    final library = File(libraryFile).readAsStringSync();
    expect(today, contains('DailyPracticeCard('));
    expect(library, isNot(contains('JapaneseLibraryCard')));
    for (final source in [today, library]) {
      expect(source, isNot(contains('QuietRoomLessonWidget')));
    }
  });
}
