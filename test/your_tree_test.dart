// Your tree and the item's tree (plan 2026-12-16-lessons-and-learning-tree, Task 11,
// End state 7).
//
// Your tree draws the goal as the crown at the top, one limb per sheet with its lessons as
// leaf clusters on twigs (oldest at the bottom), a dashed gap for a goal with no sheet, and
// Add a sheet when the tree is empty (drawn from board LTSheets under D21: plan
// 2026-12-16-sheet-upload-and-extraction, Task 13; tree_board_test.dart covers the board's
// cluster states, legend, halo, bands and labels). Add a sheet opens the sheet upload while
// `kSheetUploadReady` is true, and the next-update sheet while it is false (plan
// 2026-12-16-sheet-upload-and-extraction, Task 4, PIN-7, D20). A lesson pill opens that
// lesson's sheet lesson page (plan 2026-12-19-navigation-and-journeys, Task 5, PIN-1): the
// sheet lesson route under the app's router, else the page itself, and a return from it
// rereads the record. The lesson session page runs the lesson, then shows What grew, whose
// See your tree shows Your tree with the run's growth: it pops back to the tree beneath a
// session marked from the tree, and pushes Your tree over the screen beneath any other
// session, so Back returns to that screen (a go to the Your tree route only when nothing is
// beneath). The item's tree
// shows the five stages from Seed to Full tree, its own stage marked.
//
// Tick counts come from kFormatCreditsNeeded and check counts from kChecksToMaster, never
// from literals: code owns every rule number.

import 'dart:async';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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
    show DashedBorderPainter;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart'
    show LessonSessionWidget;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart'
    show SheetLessonPage;
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show kSheetFailedLine, kSheetUploadTitle;
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';
import 'package:habit_craft/quiet_room/tree/item_tree_widget.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/tree_term_info.dart'
    show TreeTerm, treeTermInfoKey;
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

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
  LessonSheet(id: 'L02', number: 2, title: 'Food', lessons: [
    _lesson('L02', 1, [_word('w3', 'すし')]),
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

SmallGoal _skill(String id, String canDo, List<String> itemIds,
        {GoalStatus status = GoalStatus.active}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'big',
      canDo: canDo,
      itemIds: itemIds,
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '',
      successQuestions: const [],
      status: status,
    );

class _Goals extends GoalSource {
  const _Goals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

final _goals = _Goals(GoalSnapshot(bigGoals: const [
  _big
], smallGoals: [
  _skill('k1', 'Greet the staff', ['w1']),
  _skill('k2', 'Ask for the bill', ['x9']),
  _skill('k3', 'Talk about the weather', ['x8'], status: GoalStatus.paused),
]));

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<JpStoreMemory> _pumpTree(WidgetTester tester,
    {List<LessonSheet>? sheets,
    GoalSource? goals,
    JpStoreMemory? store,
    bool uploadReady = kSheetUploadReady,
    SheetUploader? uploader}) async {
  _tall(tester);
  final s = store ?? JpStoreMemory(clock: () => _now);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: YourTree(
        store: s,
        sheets: sheets ?? _sheets,
        lookup: _lookup,
        goals: goals ?? _goals,
        clock: FixedClock(_now),
        uploadReady: uploadReady,
        uploader: uploader,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return s;
}

Finder _pill(String lessonId) =>
    find.byKey(ValueKey('tree-lesson-pill $lessonId'));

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
/// tick and the lesson's pill fills.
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

/// The tick fill the [_gradedId] pill on screen draws.
double _gradedFill(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('tree-pill-fill $_gradedId')))
    .value!;

/// The fill of the [_gradedId] pill after one right pick: one tick of the ticks pick needs.
final double _oneTickFill = 1 / kFormatCreditsNeeded[_pick]!;

/// Answers the graded lesson's pick right and ends the run, so What grew shows.
Future<void> _runGradedLesson(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('choice cat')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('lesson-next')));
  await tester.pumpAndSettle();
  expect(find.text(kWhatGrew), findsOneWidget);
}

Future<void> _tapSeeTree(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('lesson-see-tree')));
  await tester.pumpAndSettle();
}

const _homePath = '/';
const _homeText = 'home screen';

/// A router with a home screen and the Your tree and lesson session routes over [store] and [_gradedSheets].
/// The session route reads its query as nav.dart does: [kLessonParam] and
/// [lessonFromTree] of [kLessonFromParam].
GoRouter _gradedRouter(JpStore store, String initialLocation) {
  final router = GoRouter(initialLocation: initialLocation, routes: [
    // A screen that is not Your tree, such as Today with its lesson card.
    GoRoute(
      path: _homePath,
      builder: (context, state) => const Scaffold(body: Text(_homeText)),
    ),
    GoRoute(
      name: YourTreeWidget.routeName,
      path: YourTreeWidget.routePath,
      builder: (context, state) => YourTreeWidget(
          store: store,
          sheets: _gradedSheets,
          lookup: _lookup,
          goals: _goals,
          clock: FixedClock(_now)),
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

void main() {
  group('Your tree (End state 7)', () {
    testWidgets(
        'shows one limb per sheet under the goal crown, its lessons as leaf clusters, '
        'oldest at the bottom', (tester) async {
      await _pumpTree(tester);

      expect(find.byKey(const ValueKey('tree-branch L01')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch L02')), findsOneWidget);
      expect(find.byKey(const ValueKey('your-tree-empty')), findsNothing);
      // Add a sheet shows only on the goal gap, not as the empty tree's button.
      expect(find.text(kAddASheet), findsNothing);
      expect(find.text(kGapAddSheet), findsOneWidget);
      for (final id in ['L01.1', 'L01.2', 'L02.1']) {
        expect(_pill(id), findsOneWidget, reason: id);
      }
      // Each pill sits on its own sheet's branch.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-branch L01')),
              matching: _pill('L01.2')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-branch L02')),
              matching: _pill('L01.1')),
          findsNothing);

      // The crown names the main goal and sits at the top.
      final crown = find.byKey(const ValueKey('tree-crown'));
      expect(find.descendant(of: crown, matching: find.text(_big.endState)),
          findsOneWidget);
      expect(_top(tester, crown), lessThan(_top(tester, _pill('L02.1'))));

      // Oldest at the bottom: a sheet's first lesson below its second, and the first sheet
      // below the second.
      expect(
          _top(tester, _pill('L01.2')), lessThan(_top(tester, _pill('L01.1'))));
      expect(
          _top(tester, _pill('L02.1')), lessThan(_top(tester, _pill('L01.2'))));
      expect(find.text('Greetings'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
    });

    testWidgets(
        "a failed sheet's row shows above the limbs, which still draw (#565)",
        (tester) async {
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: YourTreeView(
            tree: learningTreeOf(
                sheets: _sheets, mastery: const {}, formatsOf: (_) => null),
            onOpenLesson: (_) {},
            onAddSheet: () {},
            failed: const ['tutor01'],
            onRetry: (_) {},
          ),
        ),
      ));

      final row = find.byKey(const ValueKey('tree-sheet-failed tutor01'));
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.text(kSheetFailedLine)),
          findsOneWidget);
      expect(find.byKey(const ValueKey('tree-sheet-retry tutor01')),
          findsOneWidget);
      final limb = find.byKey(const ValueKey('tree-branch L01'));
      expect(limb, findsOneWidget);
      expect(_top(tester, row), lessThan(_top(tester, limb)));
    });

    testWidgets('with no goal the crown reads Your tree', (tester) async {
      await _pumpTree(tester, goals: const EmptyGoalSource());
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-crown')),
              matching: find.text(kYourTreeTitle)),
          findsOneWidget);
      expect(find.text(_big.endState), findsNothing);
    });

    testWidgets(
        'the crown carries the "i" on the stage names, with or without a goal (PIN-16)',
        (tester) async {
      for (final goals in [_goals, const EmptyGoalSource()]) {
        await _pumpTree(tester, goals: goals);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('tree-crown')),
                matching: find.byKey(treeTermInfoKey(TreeTerm.stages))),
            findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets("a lesson's twig fills by its items' Learning ticks (D5)",
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      await store.putMastery(MasteryState(
          itemId: 'w1',
          status: MasteryStatus.learning,
          credits: _pickCredits(1)));
      await _pumpTree(tester, store: store);

      double fill(String id) => tester
          .widget<LinearProgressIndicator>(
              find.byKey(ValueKey('tree-pill-fill $id')))
          .value!;
      expect(fill('L01.1'), closeTo(1 / kFormatCreditsNeeded[_pick]!, 1e-9));
      expect(fill('L01.2'), 0);
      expect(fill('L02.1'), 0);
    });

    testWidgets(
        'a goal with no sheet shows as a dashed gap, and a paused goal or one on a sheet '
        'shows none', (tester) async {
      await _pumpTree(tester);

      final gap = find.byKey(const ValueKey('tree-gap k2'));
      expect(gap, findsOneWidget);
      expect(
          tester.widget<CustomPaint>(gap).painter, isA<DashedBorderPainter>());
      expect(find.descendant(of: gap, matching: find.text('Ask for the bill')),
          findsOneWidget);
      expect(find.descendant(of: gap, matching: find.text(kGapLine)),
          findsOneWidget);
      expect(find.byKey(const ValueKey('tree-gap k1')), findsNothing);
      expect(find.byKey(const ValueKey('tree-gap k3')), findsNothing);
    });

    testWidgets(
        'an empty tree offers Add a sheet, which opens the sheet upload while upload is on '
        '(PIN-7)', (tester) async {
      final firestore = FakeFirebaseFirestore();
      final uploader = SheetUploader(
        uid: 'u1',
        firestore: firestore,
        putPage: (_, __, ___) async {},
        pick: () async => null,
        now: () => _now,
      );
      await _pumpTree(tester,
          sheets: const [], uploadReady: true, uploader: uploader);

      expect(find.byKey(const ValueKey('your-tree-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch L01')), findsNothing);
      // The goal with an item still waits for a sheet, so it is a gap too.
      expect(find.byKey(const ValueKey('tree-gap k1')), findsOneWidget);

      await tester.tap(find.text(kAddASheet));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-upload')), findsOneWidget);
      expect(find.text(kSheetUploadTitle), findsOneWidget);
      expect(find.text(kNextUpdateOnlyLine), findsNothing);

      // Back from the upload, the tree shows again.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-upload')), findsNothing);
      expect(find.byKey(const ValueKey('your-tree-empty')), findsOneWidget);
    });

    testWidgets(
        'with upload off (an eval miss, D20), Add a sheet opens the next-update sheet with '
        'no button that leads nowhere', (tester) async {
      await _pumpTree(tester, sheets: const [], uploadReady: false);

      expect(find.byKey(const ValueKey('your-tree-empty')), findsOneWidget);

      await tester.tap(find.text(kAddASheet));
      await tester.pumpAndSettle();
      expect(find.text(kNextUpdateOnlyLine), findsOneWidget);
      expect(find.text(kNextUpdateTrySample), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text(kNextUpdateOnlyLine), findsNothing);
      expect(find.byKey(const ValueKey('sheet-upload')), findsNothing);
    });

    testWidgets('the committed switch decides which one Add a sheet opens',
        (tester) async {
      final uploader = SheetUploader(
        uid: 'u1',
        firestore: FakeFirebaseFirestore(),
        putPage: (_, __, ___) async {},
        pick: () async => null,
        now: () => _now,
      );
      await _pumpTree(tester, sheets: const [], uploader: uploader);

      await tester.tap(find.text(kAddASheet));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-upload')),
          kSheetUploadReady ? findsOneWidget : findsNothing);
      expect(find.text(kNextUpdateOnlyLine),
          kSheetUploadReady ? findsNothing : findsOneWidget);
    });

    testWidgets("a lesson pill opens that lesson's sheet lesson page",
        (tester) async {
      await _pumpTree(tester);

      await tester.tap(_pill('L01.2'));
      await tester.pumpAndSettle();

      expect(
          tester.widget<SheetLessonPage>(find.byType(SheetLessonPage)).lessonId,
          'L01.2');
      expect(find.byType(LessonSessionPage), findsNothing,
          reason: "the page's Start lesson opens the session (PIN-1)");
    });

    testWidgets(
        'a return from the sheet lesson page rereads the record, so the halo moves to '
        'the lesson just done', (tester) async {
      final store = await _pumpTree(tester);
      final treeState = tester.state(find.byType(YourTree));
      expect(find.byKey(const ValueKey('tree-just-done L01.2')), findsNothing);

      await tester.tap(_pill('L01.2'));
      await tester.pumpAndSettle();
      expect(find.byType(SheetLessonPage), findsOneWidget);
      // A part of the page ends the lesson while the page is open.
      await store.markLessonDone('L01.2', atUtc: _now);

      Navigator.of(tester.element(find.byType(SheetLessonPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(SheetLessonPage), findsNothing);
      expect(tester.state(find.byType(YourTree)), same(treeState));
      expect(
          find.byKey(const ValueKey('tree-just-done L01.2')), findsOneWidget);
    });

    testWidgets(
        'under the router a lesson pill pushes the sheet lesson route with its id',
        (tester) async {
      _tall(tester);
      final store = JpStoreMemory(clock: () => _now);
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: YourTree(
                store: store,
                sheets: _sheets,
                lookup: _lookup,
                goals: _goals,
                clock: FixedClock(_now)),
          ),
        ),
        GoRoute(
          name: SheetLessonPage.routeName,
          path: SheetLessonPage.routePath,
          builder: (context, state) => Scaffold(
              body: Text(
                  'sheet lesson page ${state.uri.queryParameters[kLessonParam]}')),
        ),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await tester.tap(_pill('L02.1'));
      await tester.pumpAndSettle();
      expect(find.text('sheet lesson page L02.1'), findsOneWidget);
    });
  });

  // See your tree must show the tree with the run's growth. The router completes a pushed
  // route only on a pop, so a session marked as opened from Your tree pops back to it. A pill
  // opens the sheet lesson page, not the session (plan 2026-12-19-navigation-and-journeys,
  // Task 5), so these tests open a marked session from the tree's own context, and the tree's
  // reread on a return is the page's (see 'a return from the sheet lesson page rereads the
  // record'). Each test names one arm of `_seeTree` (lesson_session_page.dart).
  group('See your tree after a lesson', () {
    testWidgets(
        'under the router, a session marked from the tree pops back to the Your tree '
        'beneath it', (tester) async {
      _tall(tester);
      final store = JpStoreMemory(clock: () => _now);
      final router = _gradedRouter(store, YourTreeWidget.routePath);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(_gradedFill(tester), 0);
      final treeState = tester.state(find.byType(YourTree));

      unawaited(openLessonSession(
          tester.element(find.byType(YourTree)), _gradedId,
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

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(_location(router), YourTreeWidget.routePath);
      // The same tree as before the lesson: the session popped back to it.
      expect(tester.state(find.byType(YourTree)), same(treeState));
      expect(await store.lessonsDone(), contains(_gradedId));
      expect(router.canPop(), isFalse);
    });

    testWidgets(
        'under the router, a session marked from the tree with no tree beneath opens the '
        'Your tree route (a web reload)', (tester) async {
      _tall(tester);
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

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(_location(router), YourTreeWidget.routePath);
      expect(_gradedFill(tester), closeTo(_oneTickFill, 1e-9));
    });

    testWidgets(
        'under the router, a session with no tree marker pushes Your tree over the screen '
        'beneath, and Back returns to that screen', (tester) async {
      _tall(tester);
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

      // Your tree shows over the screen beneath, which stays on the stack. The session
      // left the stack, so the opener's await completed and the opener reads itself again.
      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.byType(YourTreeWidget), findsOneWidget);
      expect(_gradedFill(tester), closeTo(_oneTickFill, 1e-9));
      expect(openerDone, isTrue);
      expect(_location(router), _homePath);
      expect(router.canPop(), isTrue);

      // Back returns to the screen beneath, not to the finished session.
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(YourTreeWidget), findsNothing);
      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.text(_homeText), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets(
        'with no router, a session marked from the tree pops back to the same tree',
        (tester) async {
      final store = await _pumpTree(tester, sheets: _gradedSheets);
      final treeState = tester.state(find.byType(YourTree));

      unawaited(openLessonSession(
          tester.element(find.byType(YourTree)), _gradedId,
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

      expect(find.byType(LessonSessionPage), findsNothing);
      // A pop to the host's tree: no Your tree route is pushed over it.
      expect(find.byType(YourTreeWidget), findsNothing);
      expect(tester.state(find.byType(YourTree)), same(treeState));
      expect(await store.lessonsDone(), contains(_gradedId));
    });

    testWidgets(
        'with no router, a session marked from the tree with nothing beneath opens Your '
        'tree in its place', (tester) async {
      _tall(tester);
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

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.byType(YourTreeWidget), findsOneWidget);
      expect(_gradedFill(tester), closeTo(_oneTickFill, 1e-9));
    });

    testWidgets(
        'with no router, a session with no tree marker opens Your tree in its place and '
        'does not pop to the screen beneath', (tester) async {
      _tall(tester);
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

      expect(find.byType(LessonSessionPage), findsNothing);
      expect(find.text(_homeText), findsNothing);
      expect(find.byType(YourTreeWidget), findsOneWidget);
      expect(_gradedFill(tester), closeTo(_oneTickFill, 1e-9));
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
        'runs the lesson, shows What grew, and See your tree opens Your tree',
        (tester) async {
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

      await tester.tap(find.byKey(const ValueKey('lesson-see-tree')));
      await tester.pumpAndSettle();
      expect(find.byType(YourTreeWidget), findsOneWidget);
      expect(find.byType(LessonSessionPage), findsNothing);
      expect(_pill('L01.1'), findsOneWidget);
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
    test('nav.dart registers the Your tree and lesson session routes', () {
      final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
      expect(nav, contains('name: YourTreeWidget.routeName'));
      expect(nav, contains('path: YourTreeWidget.routePath'));
      expect(nav, contains('name: LessonSessionPage.routeName'));
      expect(nav, contains('path: LessonSessionPage.routePath'));
      expect(nav, contains('params.getParam(kLessonParam, ParamType.String)'));
      expect(
          nav.replaceAll(RegExp(r'\s+'), ''),
          contains('fromTree:lessonFromTree('
              'params.getParam(kLessonFromParam,ParamType.String))'));
      expect(YourTreeWidget.routePath, '/quietRoomYourTree');
      expect(LessonSessionPage.routePath, '/quietRoomLessonSession');
      expect(kLessonParam, 'lesson');
    });

    test('the nav.dart row of the adopted-files register names both routes',
        () {
      final row = File('docs/architecture/adopted-files.md')
          .readAsLinesSync()
          .firstWhere(
              (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'));
      expect(row, contains('`/quietRoomYourTree`'));
      expect(row, contains('`/quietRoomLessonSession`'));
      expect(row, contains('`$kLessonFromParam=$kLessonFromTree`'));
    });

    // With the `from` read dropped, `_seeTree` pops the session and pushes Your tree over the
    // tree that opened it. The pop completes that tree's await, so its fill is fresh.
    test(
        'the nav.dart row names a second Your tree, not a stale fill, as the '
        'cost of a dropped from read', () {
      final row = File('docs/architecture/adopted-files.md')
          .readAsLinesSync()
          .firstWhere(
              (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'));
      expect(
          row,
          contains('dropped its `from` read would make See your tree push a '
              'second Your tree over the first'));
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
