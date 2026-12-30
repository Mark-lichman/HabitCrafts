// See your Little tree after a lesson, the lesson session page and the item's tree (plan
// 2026-12-16-lessons-and-learning-tree, Task 11, End state 7; plan 2026-12-26, Task 3.1, #638).
//
// The Library's old tree page and its route are retired (Task 3.1): the goal's Little tree
// draws the lessons now, and test/goal_tree_test.dart covers it. The lesson session page runs
// the lesson, then shows What grew, whose See your Little tree opens the main goal's Little tree
// (the goal tree route with the main goal's id, `mainGoalOf`), or the Goals tab's Big tree when the
// account has no active goal. It pops back to the tree beneath a session marked from a tree,
// and pushes the tree over the screen beneath any other session, so Back returns to that
// screen (a go to the goal tree route only when nothing is beneath). The item's tree shows the
// five stages from Seed to Full tree, its own stage marked.
//
// Tick counts come from kFormatCreditsNeeded and check counts from kChecksToMaster, never
// from literals: code owns every rule number.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show GoalTreeWidget;
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart'
    show LessonSessionWidget;
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:habit_craft/quiet_room/tree/item_tree_widget.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

const _pick = AttemptFormat.pick;
const _hear = AttemptFormat.hear;

class _Item implements ItemDefLike {
  const _Item(this.id);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 2;
  @override
  bool get hasProductionProbe => true;
  @override
  int get probeCount => 2;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  Set<AttemptFormat> get formats => const {_pick};
}

/// Every item is a word with one format, pick.
ItemDefLike? _lookup(String id) => _Item(id);

LessonItem _word(String id, String label) =>
    LessonItem(id: id, kind: LessonItemKind.word, label: label, kana: label);

/// A lesson of [items], each with a new card only, so one tap of Next runs it.
Lesson _lesson(String sheetId, int number, List<LessonItem> items) => Lesson(
      sheetId: sheetId,
      number: number,
      items: items,
      tries: [
        for (final i in items)
          LessonTry(
              kind: TryKind.newCard,
              itemId: i.id,
              format: null,
              prompt: i.label,
              answer: i.label),
      ],
      minutes: 1,
    );

final List<LessonSheet> _sheets = [
  LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
    _lesson('L01', 1, [_word('w1', 'おはよう')]),
    _lesson('L01', 2, [_word('w2', 'こんばんは')]),
  ]),
];

const _big = BigGoal(
  id: 'big',
  why: 'to meet friends',
  endState: 'Order coffee in Japanese',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

class _Goals extends GoalSource {
  const _Goals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// An account whose main goal is [_big].
const _withGoal = _Goals(GoalSnapshot(bigGoals: [_big]));

/// An account with no goal.
const _noGoal = _Goals(GoalSnapshot());

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Sets the goals every screen reads through `sharedGoalSource` for this test.
void _useGoals(GoalSource goals) {
  debugSetSharedGoalSource(goals);
  addTearDown(() => debugSetSharedGoalSource(null));
}

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

/// [n] Learning credits in pick, each on its own day.
List<ClearRef> _pickCredits(int n) => [
      for (var d = 0; d < n; d++)
        ClearRef(
            day: 100 + d,
            template: 'choose',
            production: false,
            probeId: 'p$d'),
    ];

/// The graded lesson's id: the one lesson of [_gradedSheets].
const _gradedId = 'L03.1';

/// A sheet whose one lesson asks one graded pick of `g1`, so a right answer earns a Learning
/// tick.
final List<LessonSheet> _gradedSheets = [
  LessonSheet(id: 'L03', number: 3, title: 'Animals', lessons: [
    Lesson(
      sheetId: 'L03',
      number: 1,
      items: [_word('g1', 'ねこ')],
      tries: const [
        LessonTry(
          kind: TryKind.pickMeaning,
          itemId: 'g1',
          format: _pick,
          prompt: 'ねこ',
          answer: 'cat',
          choices: ['cat', 'dog'],
          choiceMode: ChoiceMode.english,
        ),
      ],
      minutes: 1,
    ),
  ]),
];

/// Answers the graded lesson's pick right and ends the run, so What grew shows.
Future<void> _runGradedLesson(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('choice cat')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('lesson-next')));
  await tester.pumpAndSettle();
  expect(find.text(kWhatGrew), findsOneWidget);
}

/// Taps See your Little tree. The tap reads the main goal first, so it lets that read finish.
Future<void> _tapSeeTree(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('lesson-see-tree')));
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

/// Lets a goal tree screen the session opened with no router finish its page transition. Its
/// own load is covered by test/goal_tree_test.dart, so this test only checks which screen it
/// is, and does not wait for a settle its loading spinner may never reach.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

const _homePath = '/';
const _homeText = 'home screen';

/// The text the goal tree route's stand-in shows: the goal its query names, or none.
String _treeText(String? goal) => 'goal tree ${goal ?? 'none'}';

/// The goal tree route's stand-in. Its own state lets a test tell the same tree from a new one.
class _TreeStub extends StatefulWidget {
  const _TreeStub(this.goal);
  final String? goal;
  @override
  State<_TreeStub> createState() => _TreeStubState();
}

class _TreeStubState extends State<_TreeStub> {
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Text(_treeText(widget.goal)));
}

/// A router with a home screen, the goal tree route (a stand-in that shows its `goal` query)
/// and the lesson session route over [store] and [_gradedSheets]. The session route reads its
/// query as nav.dart does: [kLessonParam] and [lessonFromTree] of [kLessonFromParam].
GoRouter _gradedRouter(JpStore store, String initialLocation) {
  final router = GoRouter(initialLocation: initialLocation, routes: [
    // A screen that is not a tree, such as Today with its lesson card.
    GoRoute(
      path: _homePath,
      builder: (context, state) => const Scaffold(body: Text(_homeText)),
    ),
    GoRoute(
      name: GoalTreeWidget.routeName,
      path: GoalTreeWidget.routePath,
      builder: (context, state) => _TreeStub(state.uri.queryParameters['goal']),
    ),
    GoRoute(
      name: LessonSessionPage.routeName,
      path: LessonSessionPage.routePath,
      builder: (context, state) => LessonSessionPage(
        lessonId: state.uri.queryParameters[kLessonParam] ?? '',
        fromTree: lessonFromTree(state.uri.queryParameters[kLessonFromParam]),
        store: store,
        sheets: _gradedSheets,
        lookup: _lookup,
        clock: FixedClock(_now),
        speak: (_) async => null,
        picture: (context, file) => Text('[$file]'),
      ),
    ),
  ]);
  addTearDown(router.dispose);
  return router;
}

/// The router's base location: what `go` sets. A pushed route does not change it.
String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

/// The goal tree route's location for the main goal [_big].
final String _bigTreePath = '${GoalTreeWidget.routePath}?goal=${_big.id}';

/// The nav.dart row of the adopted-files register.
String _navRow() => File('docs/architecture/adopted-files.md')
    .readAsLinesSync()
    .firstWhere((l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'));

void main() {
  setUpAll(holdHttpRequests);

  group('See your Little tree after a lesson', () {
    testWidgets(
        'under the router, a session marked from the tree pops back to the tree beneath '
        'it', (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      final store = JpStoreMemory(clock: () => _now);
      final router = _gradedRouter(store, _bigTreePath);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      final treeState = tester.state(find.byType(_TreeStub));

      unawaited(openLessonSession(
          tester.element(find.byType(_TreeStub)), _gradedId,
          fromTree: true));
      await tester.pumpAndSettle();
      final page =
          tester.widget<LessonSessionPage>(find.byType(LessonSessionPage));
      expect(page.lessonId, _gradedId);
      expect(page.fromTree, isTrue);
      // The pushed route's own address: the base location stays the tree's.
      expect(
          GoRouterState.of(tester.element(find.byType(LessonSessionPage)))
              .uri
              .toString(),
          '${LessonSessionPage.routePath}'
          '?$kLessonParam=$_gradedId&$kLessonFromParam=$kLessonFromTree');

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(_location(router), _bigTreePath);
      // The same tree as before the lesson: the session popped back to it.
      expect(tester.state(find.byType(_TreeStub)), same(treeState));
      expect(await store.lessonsDone(), contains(_gradedId));
      expect(router.canPop(), isFalse);
    });

    testWidgets(
        'under the router, a session marked from the tree with no tree beneath opens the '
        "main goal's Little tree (a web reload)", (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      final store = JpStoreMemory(clock: () => _now);
      final router = _gradedRouter(
          store,
          '${LessonSessionPage.routePath}'
          '?$kLessonParam=$_gradedId&$kLessonFromParam=$kLessonFromTree');
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<LessonSessionPage>(find.byType(LessonSessionPage))
              .fromTree,
          isTrue);

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(_location(router), _bigTreePath);
      expect(find.text(_treeText(_big.id)), findsOneWidget);
      expect(await store.lessonsDone(), contains(_gradedId));
    });

    testWidgets(
        "under the router, a session with no tree marker pushes the main goal's Little "
        'tree over the screen beneath, and Back returns to that screen',
        (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      final store = JpStoreMemory(clock: () => _now);
      final router = _gradedRouter(store, _homePath);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      // Another caller, such as Today's lesson card: openLessonSession with no marker.
      // The card awaits the session, then reads itself again.
      var openerDone = false;
      unawaited(
          openLessonSession(tester.element(find.text(_homeText)), _gradedId)
              .then((_) => openerDone = true));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<LessonSessionPage>(find.byType(LessonSessionPage))
              .fromTree,
          isFalse);
      expect(router.canPop(), isTrue);

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await tester.pumpAndSettle();

      // The tree shows over the screen beneath, which stays on the stack. The session left
      // the stack, so the opener's await completed and the opener reads itself again.
      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.text(_treeText(_big.id)), findsOneWidget);
      expect(openerDone, isTrue);
      expect(_location(router), _homePath);
      expect(router.canPop(), isTrue);

      // Back returns to the screen beneath, not to the finished session.
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(_TreeStub), findsNothing);
      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.text(_homeText), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets(
        'under the router, an account with no goal lands on the Goals tab: the goal tree '
        'route with no goal named', (tester) async {
      _tall(tester);
      _useGoals(_noGoal);
      final router = _gradedRouter(JpStoreMemory(clock: () => _now), _homePath);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      unawaited(
          openLessonSession(tester.element(find.text(_homeText)), _gradedId));
      await tester.pumpAndSettle();
      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LessonSessionPage), findsNothing);
      // nav.dart builds the Big tree for the goal tree route with no goal.
      expect(find.text(_treeText(null)), findsOneWidget);
    });

    testWidgets(
        'with no router, a session marked from the tree pops back to the same screen',
        (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      final store = JpStoreMemory(clock: () => _now);
      await tester.pumpWidget(const MaterialApp(home: _TreeStub('big')));
      final treeState = tester.state(find.byType(_TreeStub));

      unawaited(openLessonSession(
          tester.element(find.byType(_TreeStub)), _gradedId,
          fromTree: true,
          store: store,
          sheets: _gradedSheets,
          lookup: _lookup,
          clock: FixedClock(_now)));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<LessonSessionPage>(find.byType(LessonSessionPage))
              .fromTree,
          isTrue);

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LessonSessionPage), findsNothing);
      // A pop to the host's tree: no tree screen is pushed over it.
      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(tester.state(find.byType(_TreeStub)), same(treeState));
      expect(await store.lessonsDone(), contains(_gradedId));
    });

    testWidgets(
        'with no router, a session marked from the tree with nothing beneath opens the '
        "main goal's Little tree in its place", (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: _gradedId,
          fromTree: true,
          store: JpStoreMemory(clock: () => _now),
          sheets: _gradedSheets,
          lookup: _lookup,
          clock: FixedClock(_now),
          speak: (_) async => null,
        ),
      ));
      await tester.pumpAndSettle();

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await _pumpFrames(tester);

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          _big.id);
    });

    testWidgets(
        "with no router, a session with no tree marker opens the main goal's Little tree "
        'in its place and does not pop to the screen beneath', (tester) async {
      _tall(tester);
      _useGoals(_withGoal);
      final store = JpStoreMemory(clock: () => _now);
      await tester
          .pumpWidget(const MaterialApp(home: Scaffold(body: Text(_homeText))));

      unawaited(openLessonSession(
          tester.element(find.text(_homeText)), _gradedId,
          store: store,
          sheets: _gradedSheets,
          lookup: _lookup,
          clock: FixedClock(_now)));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<LessonSessionPage>(find.byType(LessonSessionPage))
              .fromTree,
          isFalse);

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await _pumpFrames(tester);

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.text(_homeText), findsNothing);
      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          _big.id);
    });

    testWidgets(
        'with no router, an account with no goal opens the Goals tab, the Big tree',
        (tester) async {
      _tall(tester);
      _useGoals(_noGoal);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: _gradedId,
          store: JpStoreMemory(clock: () => _now),
          sheets: _gradedSheets,
          lookup: _lookup,
          clock: FixedClock(_now),
          speak: (_) async => null,
        ),
      ));
      await tester.pumpAndSettle();

      await _runGradedLesson(tester);
      await _tapSeeTree(tester);
      await _pumpFrames(tester);

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byType(GoalTreeWidget), findsNothing);
    });

    test('only the tree value of the from parameter marks a session', () {
      expect(lessonFromTree(kLessonFromTree), isTrue);
      expect(lessonFromTree(null), isFalse);
      expect(lessonFromTree(''), isFalse);
      expect(lessonFromTree('home'), isFalse);
      expect(kLessonFromParam, 'from');
      expect(kLessonFromTree, 'tree');
    });
  });

  group('The lesson session page', () {
    Future<JpStore> pumpPage(WidgetTester tester, String lessonId,
        {JpStore? store}) async {
      _tall(tester);
      final s = store ?? JpStoreMemory(clock: () => _now);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: lessonId,
          store: s,
          sheets: _sheets,
          lookup: _lookup,
          clock: FixedClock(_now),
          speak: (_) async => null,
          picture: (context, file) => Text('[$file]'),
        ),
      ));
      await tester.pumpAndSettle();
      return s;
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('lesson-next')));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'runs the lesson, shows What grew, and See your Little tree opens the main '
        "goal's Little tree", (tester) async {
      _useGoals(_withGoal);
      final store = await pumpPage(tester, 'L01.1');
      expect(
          tester
              .widget<LessonSessionWidget>(find.byType(LessonSessionWidget))
              .lesson
              .id,
          'L01.1');

      await finish(tester);
      expect(find.text(kWhatGrew), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-repeat-line')), findsNothing);
      expect(await store.lessonsDone(), contains('L01.1'));

      await _tapSeeTree(tester);
      await _pumpFrames(tester);
      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          _big.id);
      expect(find.byType(LessonSessionPage), findsNothing);
    });

    testWidgets('Do it again runs the lesson as a repeat', (tester) async {
      await pumpPage(tester, 'L01.1');
      await finish(tester);
      await tester.tap(find.byKey(const ValueKey('lesson-again')));
      await tester.pumpAndSettle();
      expect(find.byType(LessonSessionWidget), findsOneWidget);
      expect(find.text(kWhatGrew), findsNothing);

      await finish(tester);
      expect(find.text(kWhatGrew), findsOneWidget);
      expect(find.text(kRepeatEndLine), findsOneWidget);
    });

    testWidgets('a lesson the course does not hold says so, and is reported',
        (tester) async {
      final reasons = <String>[];
      debugCrashRecorderOverride = (error, stack,
              {required reason, required fatal}) async =>
          reasons.add(reason);
      addTearDown(() => debugCrashRecorderOverride = null);

      await pumpPage(tester, 'L09.1');
      expect(find.textContaining(kLessonNotOpened), findsOneWidget);
      expect(find.textContaining('L09.1'), findsWidgets);
      expect(find.byType(LessonSessionWidget), findsNothing);
      expect(reasons, ['while opening the lesson session of L09.1']);
    });

    testWidgets(
        'hosts the session at full width, so the tree panel sits beside it at the wide '
        'breakpoint', (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: 'L01.1',
          store: JpStoreMemory(clock: () => _now),
          sheets: _sheets,
          lookup: _lookup,
          clock: FixedClock(_now),
          speak: (_) async => null,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('session-layout-wide')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-button')), findsNothing);
    });
  });

  group('The routes', () {
    test(
        'nav.dart registers the lesson session route and no route for the retired tree '
        'page', () {
      final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
      expect(nav, contains('name: LessonSessionPage.routeName'));
      expect(nav, contains('path: LessonSessionPage.routePath'));
      expect(nav, contains('params.getParam(kLessonParam, ParamType.String)'));
      expect(
          nav.replaceAll(RegExp(r'\s+'), ''),
          contains('fromTree:lessonFromTree('
              'params.getParam(kLessonFromParam,ParamType.String))'));
      expect(nav, isNot(contains('your_tree_widget.dart')));
      expect(nav, isNot(contains('Your' 'TreeWidget')));
      expect(LessonSessionPage.routePath, '/quietRoomLessonSession');
      expect(kLessonParam, 'lesson');
    });

    test(
        'the nav.dart row of the adopted-files register names the lesson session route '
        'and the retired tree route', () {
      final row = _navRow();
      expect(row, contains('`/quietRoomLessonSession`'));
      expect(row, contains('`$kLessonFromParam=$kLessonFromTree`'));
      expect(row, isNot(contains('/quietRoom' 'YourTree')));
      expect(
          row,
          contains('the old Library tree route is removed with its screen and '
              'with no redirect'));
      expect(
          row, contains("any other session opens the main goal's Little tree"));
    });

    // With the `from` read dropped, `_seeTree` pops the session and pushes the goal tree over
    // the tree that opened it. The pop completes that tree's await, so its fill is fresh.
    test(
        'the nav.dart row names a second tree, not a stale fill, as the cost of a dropped '
        'from read', () {
      final row = _navRow();
      expect(
          row,
          contains('dropped its `from` read would make $kSeeYourTree push a '
              'second tree over the first'));
      expect(row, isNot(contains('fill from before the lesson')));
    });
  });

  group("The item's tree, Seed to Full tree", () {
    Future<void> pumpItemTree(WidgetTester tester, MasteryState? state,
        {Set<AttemptFormat> formats = const {_pick, _hear}}) async {
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ItemTreeWidget(growth: itemGrowthOf('w1', state, formats)),
        ),
      ));
    }

    Finder stage(ItemStage s) =>
        find.byKey(ValueKey('item-tree-stage ${s.name}'));

    Finder nowOn(ItemStage s) => find.descendant(
        of: stage(s), matching: find.byKey(const ValueKey('item-tree-now')));

    testWidgets(
        'shows all five stages, Full tree at the top and Seed at the bottom',
        (tester) async {
      await pumpItemTree(tester, null);
      const stages = ItemStage.values;
      for (final s in stages) {
        expect(stage(s), findsOneWidget, reason: s.name);
      }
      for (var i = 1; i < stages.length; i++) {
        expect(_top(tester, stage(stages[i])),
            lessThan(_top(tester, stage(stages[i - 1]))),
            reason: '${stages[i].name} above ${stages[i - 1].name}');
      }
      // A Not met item is a seed: only the seed is reached and marked now.
      expect(nowOn(ItemStage.seed), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-now')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('item-tree-reached seed')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('item-tree-ahead leaves')), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-ahead blossom')),
          findsOneWidget);
    });

    testWidgets('an item in Learning marks its leaves, one leaf per format',
        (tester) async {
      await pumpItemTree(
          tester,
          MasteryState(
              itemId: 'w1',
              status: MasteryStatus.learning,
              credits: _pickCredits(1)));
      expect(nowOn(ItemStage.leaves), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-leaf pick')), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-leaf hear')), findsOneWidget);
      final need = kFormatCreditsNeeded[_pick]! + kFormatCreditsNeeded[_hear]!;
      expect(find.text('1 of $need ticks'), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-reached leaves')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-ahead bud')), findsOneWidget);
    });

    testWidgets('a Mastered item reaches every stage and reaches the Full tree',
        (tester) async {
      await pumpItemTree(
          tester,
          MasteryState(
              itemId: 'w1',
              status: MasteryStatus.mastered,
              credits: _pickCredits(kFormatCreditsNeeded[_pick]!),
              checks: kChecksToMaster),
          formats: const {_pick});
      expect(nowOn(ItemStage.blossom), findsOneWidget);
      for (final s in ItemStage.values) {
        expect(
            find.byKey(ValueKey('item-tree-reached ${s.name}')), findsOneWidget,
            reason: s.name);
      }
      // A Mastered item has no check count to show, as on the item page's band.
      expect(find.text(kPassedEveryCheckLine), findsOneWidget);
      expect(find.textContaining('checks'), findsNothing);
    });

    testWidgets('an item between checks counts its checks', (tester) async {
      await pumpItemTree(
          tester,
          MasteryState(
              itemId: 'w1',
              status: MasteryStatus.waiting,
              credits: _pickCredits(kFormatCreditsNeeded[_pick]!),
              leftLearningOn: 110,
              checks: 1,
              checkFrom: 110),
          formats: const {_pick});
      expect(nowOn(ItemStage.petals), findsOneWidget);
      expect(
          find.text('1 of $kChecksToMaster surprise checks'), findsOneWidget);
      expect(
          find.byKey(const ValueKey('item-tree-reached bud')), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-ahead blossom')),
          findsOneWidget);
    });
  });
}
