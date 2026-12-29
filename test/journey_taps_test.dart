// The journey walk (plan 2026-12-19-navigation-and-journeys, Task 15, End state 1).
//
// Each test opens signed-in Today under one router and walks one ranked path of the plan's
// Ranked paths table, counting every tap, until the screen or the mark that does the task
// shows. The count must be at most the rank's target.
//
// How a path is counted:
// * every tap counts, the last one too: a tap that opens a session, a part or a list, and a
//   tap on a Discuss toggle. Typing in the search box is not a tap; the targets name it apart
//   ("+ typing");
// * a target that names where its count starts counts from there: rank 9 "in a lesson
//   session", rank 12 "from a lesson page" and rank 13 "from Search". The walk still starts
//   on Today and taps its way to that place first, and asserts that lead-in too;
// * rank 8 also names "from a lesson page", but its walk counts from Today (All parts, then
//   the toggle). That count is stricter than the target's and still meets 2.
//
// The router holds the app's real screens where a path goes on past them: Today, the Library,
// the goal tree (the main goal's Little tree, or the Big tree with no goal), the sheet lesson
// page, the lesson session and the topic page. A screen that ends
// a path is a stub that records its route name and query: the Review session, the Discuss
// list, the drills, and the Grammar, Words and Speak screens. Their own tests cover them.
//
// The fixture is a fresh record on the made-up test course (course_fixture.dart). Its seed
// flag is set, so Today shows a returning learner's plan card, not the first-launch card.
// Every lesson before the first sheet with all five parts is done, so Today suggests that
// sheet's first lesson, and its first item is due today, so Review these is on.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/home_page/home_page_widget.dart'
    show HomePageWidget;
import 'package:habit_craft/components/pages/library_page/library_page_widget.dart'
    show LibraryPageWidget;
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show ItemDetailWidget, PracticeSessionWidget, kPracticeNow;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QrLoudButton, QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeRequest;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/topic_index.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/topic_page_widget.dart'
    show TopicPageWidget, kPracticeThisTopic;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show GoalTreeWidget;
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonParam;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart';
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final Map<String, dynamic> grammar =
    _read('test/fixtures/course/jp_grammar.json');

final catalog = ItemCatalog.fromDocs(
    grammar, _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// 10:00 local on [day0].
final clock = FixedClock(dayStart(day0).add(const Duration(hours: 6)));

/// The practice card of a practice session: the item's id, and no real probe.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) =>
    Text('probe ${r.item.id}');

/// One route a stub screen opened: its name and its query.
typedef Opened = ({String name, Map<String, String> query});

/// The walk's world: the router over Today, the record, and the stub routes opened so far.
class Journey {
  Journey(this.tester, this.store, this.lesson, this.sheet, this.opened);

  final WidgetTester tester;
  final JpStoreMemory store;

  /// The lesson Today suggests, and its sheet.
  final Lesson lesson;
  final LessonSheet sheet;

  final List<Opened> opened;

  /// The taps made so far.
  int taps = 0;

  /// Taps [finder] once, counts it, and lets the screen it opens load.
  Future<void> tap(Finder finder) async {
    expect(finder, findsOneWidget, reason: 'the control to tap is on screen');
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    taps++;
    await transition(tester);
  }

  /// Taps the bar's [tab].
  Future<void> tapTab(QuietRoomTab tab) =>
      tap(find.byKey(ValueKey('nav-${tab.name}')));

  /// Types [text] in the one search box. Typing is not a tap.
  Future<void> type(String text) async {
    await tester.enterText(find.byType(TextField), text);
    await transition(tester);
  }

  /// The stub routes opened, by name.
  List<String> get openedNames => [for (final o in opened) o.name];
}

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Lets a route push or pop run its transition and the screen's loads finish. A real screen
/// may show a spinner, so this never waits for the frames to settle.
Future<void> transition(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 600));
  await settle(tester);
}

/// The first sheet whose lessons show all five parts: Start lesson, Grammar, Words, Speak
/// this lesson and Review these.
LessonSheet fullSheetOf(List<LessonSheet> sheets) => sheets.firstWhere((s) =>
    s.lessons.isNotEmpty &&
    sheetLessonParts(s, catalog).length == SheetLessonPart.values.length);

/// Opens signed-in Today on a fresh record, under a router that holds every route the ranked
/// paths reach. [discussMarks] marks that many items for Discuss with Mari first. [goalsOf]
/// gives the account's goals from the suggested lesson; with none the account has no goal.
Future<Journey> openToday(WidgetTester tester,
    {int discussMarks = 0, GoalSource Function(Lesson lesson)? goalsOf}) async {
  // The course reads run outside the test's fake clock. A read first made inside one test's
  // fake zone never completes in the next test.
  final sheets = (await tester.runAsync(() async {
    await LessonCatalog.lessons();
    await LessonCatalog.grammar();
    await JpGrammarData.load();
    await ItemCatalog.load();
    return courseLessonSheets();
  }))!;
  final sheet = fullSheetOf(sheets);
  final lesson = sheet.lessons.first;

  final store = JpStoreMemory();
  final now = clock.now().toUtc();
  await tester.runAsync(() async {
    // The seed is done, so Today builds the returning learner's plan, not the first launch.
    await store.putMeta(kSeedFlag, now.toIso8601String());
    for (final s in sheets) {
      if (identical(s, sheet)) break;
      for (final l in s.lessons) {
        await store.markLessonDone(l.id, atUtc: now);
      }
    }
    await store.appendSeed(lesson.items.first.id, day0, atUtc: now);
    for (final item in lesson.items.take(discussMarks)) {
      await store.setDiscuss(item.id, atUtc: now);
    }
  });

  final opened = <Opened>[];
  GoRoute stub(String name, String path) => GoRoute(
        name: name,
        path: path,
        builder: (_, state) {
          opened.add((name: name, query: state.uri.queryParameters));
          return Scaffold(body: Text('opened $name'));
        },
      );
  final GoalSource goals = goalsOf?.call(lesson) ?? const EmptyGoalSource();
  final router = GoRouter(
    initialLocation: HomePageWidget.routePath,
    routes: [
      GoRoute(
        name: HomePageWidget.routeName,
        path: HomePageWidget.routePath,
        builder: (_, __) => QuietRoomTodayWidget(
            store: store, catalog: catalog, clock: clock, goals: goals),
      ),
      GoRoute(
        name: LibraryPageWidget.routeName,
        path: LibraryPageWidget.routePath,
        builder: (_, __) => QuietRoomLibraryWidget(
            articles: Stream<List<ArticlesRecord>>.value(const [])),
      ),
      // The goal tree route as nav.dart builds it: a goal's Little tree, or with no goal the
      // Big tree. The course sheets stand in for the account's sheets, and no sheet is linked.
      GoRoute(
        name: GoalTreeWidget.routeName,
        path: GoalTreeWidget.routePath,
        builder: (_, state) {
          final goal = state.uri.queryParameters['goal'];
          return goal == null || goal.isEmpty
              ? NorthStarTreeWidget(goals: goals, store: store)
              : GoalTreeWidget(
                  goalId: goal,
                  goals: goals,
                  store: store,
                  catalog: catalog,
                  loadSheets: () async => sheets,
                  loadSheetGoals: () async => const {},
                  clock: clock);
        },
      ),
      GoRoute(
        name: SheetLessonPage.routeName,
        path: SheetLessonPage.routePath,
        builder: (_, state) => SheetLessonPage(
            lessonId: state.uri.queryParameters[kLessonParam]!,
            store: store,
            catalog: catalog,
            clock: clock,
            probeBuilder: fakeProbe),
      ),
      GoRoute(
        name: LessonSessionPage.routeName,
        path: LessonSessionPage.routePath,
        builder: (_, state) => LessonSessionPage(
            lessonId: state.uri.queryParameters[kLessonParam]!,
            store: store,
            lookup: catalog.byId,
            clock: clock,
            speak: (_) async => null,
            picture: (context, file) => Text('[$file]')),
      ),
      GoRoute(
        name: TopicPageWidget.routeName,
        path: TopicPageWidget.routePath,
        builder: (_, state) => TopicPageWidget(
            topicId: state.uri.queryParameters['topic'] ?? '',
            catalog: catalog,
            grammar: grammar,
            clock: clock,
            probeBuilder: fakeProbe),
      ),
      stub(QuietRoomReviewPage.routeName, QuietRoomReviewPage.routePath),
      stub(DiscussListWidget.routeName, DiscussListWidget.routePath),
      stub(QuietRoomDrillsWidget.routeName, QuietRoomDrillsWidget.routePath),
      stub(QuietRoomGrammarWidget.routeName, QuietRoomGrammarWidget.routePath),
      stub(QuietRoomLessonWidget.routeName, QuietRoomLessonWidget.routePath),
      stub(QuietRoomSpeakWidget.routeName, QuietRoomSpeakWidget.routePath),
    ],
  );
  addTearDown(router.dispose);

  // Every screen that reads the shared store reads this one record.
  SharedPreferences.setMockInitialValues(const {});
  debugSetSharedJpStore(store);
  addTearDown(() => debugSetSharedJpStore(null));
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await transition(tester);
  expect(find.byType(QuietRoomTodayWidget), findsOneWidget,
      reason: 'the walk starts on signed-in Today');
  expect(
      find.descendant(
          of: find.byKey(const ValueKey('today-card')),
          matching: find.byKey(kTodayWaterRowKey)),
      findsOneWidget,
      reason: "Today's practice card is the returning learner's plan card, "
          'not the first-launch card');
  return Journey(tester, store, lesson, sheet, opened);
}

/// The account's main goal on rank 14's walk.
const _mainGoal = BigGoal(
  id: 'big',
  why: 'to travel',
  endState: 'Order in a cafe in Japanese',
  startDay: 0,
  dueDay: day0 + 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// Goals with [_mainGoal] and one active skill that holds [lesson]'s items, so the main goal's
/// Little tree draws [lesson] as a pill on that skill.
GoalSource _goalsHolding(Lesson lesson) => _FixedGoals(GoalSnapshot(
      bigGoals: const [_mainGoal],
      smallGoals: [
        SmallGoal(
          id: 'k1',
          bigGoalId: _mainGoal.id,
          canDo: 'Order a drink',
          itemIds: [for (final i in lesson.items) i.id],
          startDay: 0,
          endDay: day0 + 100,
          milestoneDay: day0 + 90,
          keyPhrase: '',
          successQuestions: const [],
        ),
      ],
    ));

/// The sheet lesson page of [lessonId] on screen.
Finder pageOf(String lessonId) => find
    .byWidgetPredicate((w) => w is SheetLessonPage && w.lessonId == lessonId);

/// The lesson session of [lessonId] on screen.
Finder sessionOf(String lessonId) => find
    .byWidgetPredicate((w) => w is LessonSessionPage && w.lessonId == lessonId);

/// Today's practice card's loud button: Start, or Resume.
Finder get practiceStart => find.descendant(
    of: find.byKey(const ValueKey('today-card')),
    matching: find.byType(QrLoudButton));

/// The button labeled [label] on Today's tools row (plan 2026-12-26, Task 3.2 and Task 4.1,
/// #640): the drills and the Discuss list open from Today, not from the Library.
Finder tool(String label) => find.descendant(
    of: find.byKey(kTodayPracticeToolsKey),
    matching: find.widgetWithText(InkWell, label));

/// A Discuss toggle on screen.
Finder get anyToggle => find.byWidgetPredicate((w) =>
    w is InkWell &&
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('discuss-toggle-'));

/// The item id of a Discuss toggle [finder] names.
String toggledItem(WidgetTester tester, Finder finder) =>
    (tester.widget<InkWell>(finder).key! as ValueKey<String>)
        .value
        .substring('discuss-toggle-'.length);

/// Taps from Today to the suggested lesson's page: All parts on Today's lesson card.
Future<void> toLessonPage(Journey j) async {
  await j.tap(find.byKey(kHomeLessonAllPartsKey));
  expect(pageOf(j.lesson.id), findsOneWidget);
}

/// Taps from Today to the Library's Search chip.
Future<void> toSearch(Journey j) async {
  await j.tapTab(QuietRoomTab.library);
  expect(find.byType(QuietRoomLibraryWidget), findsOneWidget);
  await j.tap(find.byKey(kLibrarySearchTabKey));
  expect(find.byType(TextField), findsOneWidget, reason: 'the search box');
}

/// Asserts rank [rank]'s count against its [target].
void expectAtMost(int rank, int taps, int target, String path) {
  expect(taps, lessThanOrEqualTo(target),
      reason: 'rank $rank takes $taps taps ($path); its target is $target');
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('rank 1: Daily practice, Start or Resume, at most 1 tap',
      (tester) async {
    final j = await openToday(tester);
    await j.tap(practiceStart);
    expect(j.openedNames, [QuietRoomReviewPage.routeName]);
    expectAtMost(1, j.taps, 1, 'Start');
  });

  testWidgets('rank 2: Do the suggested lesson, at most 1 tap', (tester) async {
    final j = await openToday(tester);
    await j.tap(find.byKey(kHomeLessonStartKey));
    expect(sessionOf(j.lesson.id), findsOneWidget);
    expectAtMost(2, j.taps, 1, 'Start lesson');
  });

  testWidgets('rank 3: Choose another lesson, at most 2 taps', (tester) async {
    final j = await openToday(tester);
    await j.tap(find.byKey(const ValueKey('home-lesson-choose')));
    final other = find.byWidgetPredicate((w) =>
        w is ListTile &&
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('home-lesson-other '));
    expect(other, findsWidgets, reason: 'the other unfinished lessons');
    final otherId =
        (tester.widget<ListTile>(other.first).key! as ValueKey<String>)
            .value
            .substring('home-lesson-other '.length);
    expect(otherId, isNot(j.lesson.id));
    await j.tap(other.first);
    expect(sessionOf(otherId), findsOneWidget);
    expectAtMost(3, j.taps, 2, 'Choose another, then a lesson');
  });

  for (final (rank, task, part, route) in [
    (
      4,
      'Speak a lesson',
      SheetLessonPart.speak,
      QuietRoomSpeakWidget.routeName
    ),
    (
      5,
      "Read a lesson's grammar",
      SheetLessonPart.grammar,
      QuietRoomGrammarWidget.routeName
    ),
    (6, 'Word cards', SheetLessonPart.words, QuietRoomLessonWidget.routeName),
  ]) {
    testWidgets('rank $rank: $task, at most 2 taps', (tester) async {
      final j = await openToday(tester);
      await toLessonPage(j);
      await j.tap(find.byKey(sheetLessonPartKey(part)));
      expect(j.openedNames, [route]);
      expect(j.opened.single.query['lesson'], '${j.sheet.number}',
          reason: "the part opens on the lesson's sheet");
      expectAtMost(rank, j.taps, 2, 'All parts, then ${part.label}');
    });
  }

  testWidgets('rank 7: Look up a word or pattern, at most 2 taps + typing',
      (tester) async {
    final j = await openToday(tester);
    await toSearch(j);
    await j.type('book');
    expect(find.byKey(const ValueKey('item-L02_03')), findsOneWidget,
        reason: 'the word shows in the results');
    expectAtMost(7, j.taps, 2, 'Library, then Search, then typing');
  });

  testWidgets(
      'rank 8: Mark for Discuss with Mari outside a session, at most 2 taps',
      (tester) async {
    final j = await openToday(tester);
    await toLessonPage(j);
    final row = find.byKey(sheetLessonItemKey(j.lesson.items.first.id));
    final toggle = find.descendant(of: row, matching: anyToggle);
    final id = toggledItem(tester, toggle);
    await j.tap(toggle);
    expect(await tester.runAsync(() => j.store.discuss(id)), isNotNull,
        reason: 'the item is marked');
    expectAtMost(8, j.taps, 2, 'All parts, then the Discuss toggle');
  });

  testWidgets(
      'rank 9: Mark for Discuss with Mari in a lesson session, at most 1 tap',
      (tester) async {
    final j = await openToday(tester);
    await j.tap(find.byKey(kHomeLessonStartKey));
    expect(sessionOf(j.lesson.id), findsOneWidget);

    // The count starts in the session (the target's own place).
    final before = j.taps;
    final toggle = anyToggle.first;
    final id = toggledItem(tester, toggle);
    await j.tap(toggle);
    expect(find.text(kDiscussMarked), findsOneWidget);
    expect(await tester.runAsync(() => j.store.discuss(id)), isNotNull,
        reason: 'the item is marked');
    expectAtMost(9, j.taps - before, 1, 'the toggle on the session card');
  });

  testWidgets(
      'rank 10: Open the Discuss list, at most 1 tap when it holds marks',
      (tester) async {
    final j = await openToday(tester, discussMarks: 2);
    await j.tap(find.byKey(kTonightDiscussKey));
    expect(j.openedNames, [DiscussListWidget.routeName]);
    expectAtMost(10, j.taps, 1, 'Discuss with Mari (2) on Today');
  });

  testWidgets(
      "rank 10: Open the Discuss list, at most 2 taps through Today's tools row at 0",
      (tester) async {
    final j = await openToday(tester);
    expect(find.byKey(kTonightDiscussKey), findsNothing,
        reason: "Today's practice card shows no Discuss link at 0");
    await j.tap(tool(kDiscussWithMari));
    expect(j.openedNames, [DiscussListWidget.routeName]);
    expectAtMost(10, j.taps, 2, "Discuss with Mari on Today's tools row");
  });

  testWidgets("rank 11: Review a lesson's due items, at most 2 taps",
      (tester) async {
    final j = await openToday(tester);
    await toLessonPage(j);
    await j.tap(find.byKey(sheetLessonPartKey(SheetLessonPart.review)));
    final practice = find.byType(PracticeSessionWidget);
    expect(practice, findsOneWidget);
    expect([
      for (final i in tester.widget<PracticeSessionWidget>(practice).items) i.id
    ], [
      j.lesson.items.first.id
    ], reason: "the session holds the lesson's due item");
    expectAtMost(11, j.taps, 2, 'All parts, then Review these');
  });

  testWidgets(
      'rank 12: Open an item and Practice now, at most 2 taps from a lesson page',
      (tester) async {
    final j = await openToday(tester);
    await toLessonPage(j);
    expect(j.taps, 1, reason: 'Today reaches a lesson page in one tap');

    // The count starts on the lesson page (the target's own place).
    final before = j.taps;
    final id = j.lesson.items.first.id;
    await j.tap(find.byKey(sheetLessonItemKey(id)));
    final page = find.byType(ItemDetailWidget);
    expect(page, findsOneWidget);
    expect(tester.widget<ItemDetailWidget>(page).itemId, id);
    await j.tap(find.widgetWithText(QrLoudButton, kPracticeNow));
    final practice = find.byType(PracticeSessionWidget);
    expect(practice, findsOneWidget);
    expect([
      for (final i in tester.widget<PracticeSessionWidget>(practice).items) i.id
    ], [
      id
    ]);
    expectAtMost(12, j.taps - before, 2, 'the item row, then Practice now');
  });

  testWidgets('rank 13: Practice a topic, at most 3 taps + typing from Search',
      (tester) async {
    final j = await openToday(tester);
    await toSearch(j);
    expect(j.taps, 2, reason: 'Today reaches Search in two taps');

    // The count starts on Search (the target's own place).
    final before = j.taps;
    final topic = TopicIndex(catalog: catalog, grammar: grammar, today: day0)
        .use('condition')!;
    await j.type(topic.title);
    await j.tap(find.byKey(ValueKey('topic-${topic.id}')));
    final page = find.byType(TopicPageWidget);
    expect(page, findsOneWidget);
    expect(tester.widget<TopicPageWidget>(page).topicId, topic.id);
    await j.tap(find.widgetWithText(QrLoudButton, kPracticeThisTopic));
    expect(find.byType(PracticeSessionWidget), findsOneWidget);
    expectAtMost(13, j.taps - before, 3,
        'typing, then the topic, then Practice this topic');
  });

  // Since plan 2026-12-26 Task 3.1, Today's See your Little tree opens the main goal's Little tree,
  // whose skill holds the suggested lesson's items, so the lesson shows as a pill there.
  testWidgets("rank 14: Open the main goal's tree and a lesson, at most 2 taps",
      (tester) async {
    final j = await openToday(tester, goalsOf: _goalsHolding);
    await j.tap(find.byKey(const ValueKey('home-tree-see')));
    final tree = find.byType(GoalTreeWidget);
    expect(tree, findsOneWidget);
    expect(tester.widget<GoalTreeWidget>(tree).goalId, _mainGoal.id);
    await j.tap(find.byKey(ValueKey('tree-lesson ${j.lesson.id}')));
    expect(pageOf(j.lesson.id), findsOneWidget);
    expectAtMost(
        14, j.taps, 2, "Today's See your Little tree, then the lesson");
  });

  testWidgets('rank 15: Run a drill, at most 2 taps', (tester) async {
    final j = await openToday(tester);
    await j.tap(tool('Conjugation'));
    expect(j.openedNames, [QuietRoomDrillsWidget.routeName]);
    expect(j.opened.single.query['mode'], 'conjugation');
    expectAtMost(15, j.taps, 2, "Conjugation on Today's tools row");
  });
}
