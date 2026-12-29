// The items of a learner's own ready sheet join the catalog (plan
// 2026-12-16-sheet-upload-and-extraction, carried defect of Task 4: uploaded sheet items were
// outside ItemCatalog, so practice earned nothing).
//
// buildLeanSheets mints an uploaded sheet's item ids from the sheet id, so the course catalog
// holds none of them. ownSheetItems makes one item per lesson item of an own sheet, under the
// same id. With them, an answer on an uploaded lesson records against a known item, folds into
// mastery, fills the lesson pill on a linked goal's Little tree and grows the item's leaves, and
// the daily plan can take the item.
//
// A replay of the study record erases the mastery of an id its lookup does not know. So each
// replay reads replayLookup, which holds the same items: the sync's replay (JpSync, the
// JpSyncHost default), the mastery rule rebuild (upgradeMasteryRule) and the study record
// page's Rebuild from log. A ready-sheet read that fails stops the replay and erases nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart'
    show FsrsScheduler;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_remote.dart'
    show JpRemoteMemory;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show MasteryRuleUpgrade, upgradeMasteryRule;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_sync.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_sync_host_service.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show
        LessonOpener,
        SessionProbeRequest,
        SessionWidget,
        lessonOpenerFor,
        openLessonTarget,
        standardProbeBuilder;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightPanel;
import 'package:habit_craft/components/pages/quiet_room_mastery/welcome_back_widget.dart'
    show WelcomeBackWidget;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show debugReadySheetLeanOverride, readySheetLean, readySheetLeanStrict;
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart'
    show AllGoalsWidget;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show GoalTreeWidget;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart'
    show ReadySheet;
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart'
    show choiceOrder, templateOf;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/session_layout.dart'
    show LessonSessionScreen;
import 'package:habit_craft/quiet_room/word_gloss.dart' show WordGlossary;

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;
import 'support/fake_pronunciation.dart';

const _sheetId = 'sheetA';
final DateTime _now = DateTime.utc(2026, 12, 20, 9);

/// A learner's sheet as the extraction writes it: three words and one pattern.
LeanSheet _lean() => LeanDoc.fromJson({
      'sheets': [
        {
          'id': _sheetId,
          'title': 'At the cafe',
          'items': [
            {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
            {'kind': 'vocabulary', 'surface': 'お茶', 'kana': 'おちゃ', 'en': 'tea'},
            {
              'kind': 'vocabulary',
              'surface': 'パン',
              'kana': 'ぱん',
              'en': 'bread'
            },
          ],
          'examples': [
            {'text': '水{みず}を ください。', 'en': 'Water, please.'},
          ],
          'patterns': [
            {
              'pattern': '〜を ください',
              'explain': 'Asks for a thing.',
              'key': 'を',
            },
          ],
          'tables': [],
        },
      ],
    }).sheets.single;

/// The course's sheets with no lesson of their own, then the ready sheet, as the app's
/// lesson seam builds them.
Future<List<LessonSheet>> _ownSheets() => withReadySheets(() async => const [],
    ready: () async => [ReadySheet(_lean())]);

/// A course catalog that knows no item of the learner's sheet.
ItemDefLike? _courseKnowsNone(String id) => null;

/// One active goal, 'big', with one active skill, k1, that holds no item, so the learner's
/// sheet shows on its Little tree only through the sheet's link to k1.
class _OneGoal extends GoalSource {
  const _OneGoal();
  @override
  Future<GoalSnapshot> load() async => const GoalSnapshot(bigGoals: [
        BigGoal(
          id: 'big',
          why: 'to travel',
          endState: 'Order in a cafe in Japanese',
          startDay: 0,
          dueDay: 100000,
          checkInWeekday: DateTime.sunday,
          ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
        ),
      ], smallGoals: [
        SmallGoal(
          id: 'k1',
          bigGoalId: 'big',
          canDo: 'Order a drink',
          itemIds: [],
          startDay: 0,
          endDay: 100000,
          milestoneDay: 99000,
          keyPhrase: '',
          successQuestions: [],
        ),
      ]);
}

/// A course catalog with no item, so the Little tree knows none of the sheet's items.
final _noItems = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': <Map<String, dynamic>>[],
});

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// The id of the word 水 on the sheet: minted from the sheet id.
const _water = '$_sheetId.水';

/// Runs the lesson [lessonId] until the pick of 水's meaning shows, then answers it right.
Future<void> _answerWaterRight(WidgetTester tester) async {
  for (var step = 0; step < 30; step++) {
    final onWaterPick = find.text('水').evaluate().isNotEmpty &&
        find.byKey(const ValueKey('choice water')).evaluate().isNotEmpty;
    if (onWaterPick) {
      await tester.tap(find.byKey(const ValueKey('choice water')));
      await tester.pumpAndSettle();
      return;
    }
    final next = find.byKey(const ValueKey('lesson-next'));
    expect(next, findsOneWidget, reason: 'step $step has no Next');
    await tester.tap(next);
    await tester.pumpAndSettle();
  }
  fail('the pick of the meaning of 水 never showed');
}

const _scheduler = FsrsScheduler();

/// A store that holds one right pick of 水, recorded against the own-sheet item as the lesson
/// session records it. The answer is one unpushed attempt event.
Future<JpStoreMemory> _storeWithWaterPick() async {
  final water =
      ownSheetItems(await _ownSheets()).firstWhere((i) => i.id == _water);
  final pick = water.probes.firstWhere((p) => p.format == AttemptFormat.pick);
  final store = JpStoreMemory(clock: () => _now);
  await store.recordAnswer(
    Attempt(
      itemId: _water,
      probeId: pick.id,
      template: pick.template,
      production: false,
      selfGraded: false,
      atUtc: _now,
      localDay: localDay(_now),
      grade: Grade.clear,
      rating: fsrsRatingFor(Grade.clear),
      wasDue: false,
      source: Source.lesson,
      sessionId: 's1',
    ),
    item: water,
    scheduler: _scheduler,
  );
  return store;
}

/// Fails unless [store] still holds what the one right pick of 水 earned: Learning, with the
/// pick tick, and a lesson pill on the tree that is not empty.
Future<void> _expectWaterKept(JpStore store, {String? reason}) async {
  final state = await store.mastery(_water);
  expect(state, isNotNull, reason: reason);
  expect(state!.status, MasteryStatus.learning, reason: reason);
  expect(state.ticks(AttemptFormat.pick), 1, reason: reason);
  final sheets = await _ownSheets();
  final lookup = lookupWithOwnSheets(_courseKnowsNone, sheets);
  final tree = learningTreeOf(
    sheets: sheets,
    mastery: await store.allMastery(),
    formatsOf: (id) => lookup(id)?.formats,
  );
  final pill = tree.branches.single.pills
      .firstWhere((p) => p.lesson.items.any((i) => i.id == _water));
  expect(pill.fill, greaterThan(0), reason: reason);
}

/// An account whose only material is its own sheets: every course file read finds no
/// material.
class _NoMaterialSource implements CourseSource {
  const _NoMaterialSource();

  @override
  Object? get owner => 'sheet-only';

  @override
  Future<String> readFile(String name) async => throw const CourseNoMaterial();

  @override
  ImageProvider picture(String file) =>
      const FixtureCourseSource().picture(file);
}

/// A course whose files cannot be read, for a reason other than no material.
class _BrokenSource implements CourseSource {
  const _BrokenSource();

  @override
  Object? get owner => 'broken';

  @override
  Future<String> readFile(String name) async => throw StateError('offline');

  @override
  ImageProvider picture(String file) =>
      const FixtureCourseSource().picture(file);
}

/// A course that is offline before its first load: a [CourseUnavailable] that is not
/// [CourseNoMaterial].
class _UnavailableSource implements CourseSource {
  const _UnavailableSource();

  @override
  Object? get owner => 'unavailable';

  @override
  Future<String> readFile(String name) async =>
      throw const CourseUnavailable('offline');

  @override
  ImageProvider picture(String file) =>
      const FixtureCourseSource().picture(file);
}

class _User extends BaseAuthUser {
  _User(this.id);

  final String id;
  @override
  bool get loggedIn => true;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: id);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String newPassword) => null;
  @override
  Future? sendEmailVerification() => null;
}

void main() {
  // The study record page lets real turns run (runAsync), so a font fetch must stay held.
  setUpAll(holdHttpRequests);

  group('ownSheetItems', () {
    test('makes one item per lesson item of an own sheet, under its minted id',
        () async {
      final sheets = await _ownSheets();
      final sheet = sheets.single;
      expect(sheet.own, isTrue);
      final items = ownSheetItems(sheets);
      final lessonItems = [
        for (final l in sheet.lessons) ...l.items.map((i) => i.id)
      ];
      expect(items.map((i) => i.id), lessonItems);
      expect(items.map((i) => i.id), contains(_water));
      for (final i in items) {
        expect(i.sheetId, _sheetId);
        expect(i.lesson, isNull);
        expect(i.isFoundation, isFalse);
      }
    });

    test(
        'gives each item its answerable tries as probes, so it has their formats',
        () async {
      final sheets = await _ownSheets();
      final water = ownSheetItems(sheets).firstWhere((i) => i.id == _water);
      final tries = [
        for (final l in sheets.single.lessons)
          for (final t in l.tries)
            if (t.itemId == _water && t.answerable) t
      ];
      expect(tries, isNotEmpty);
      expect(water.kind, ItemKind.word);
      expect(water.probes.map((p) => p.id), tries.map((t) => t.key));
      expect(water.probes.map((p) => p.template), tries.map(templateOf));
      expect(water.formats, {for (final t in tries) t.format!});
      expect(water.formats, contains(AttemptFormat.pick));
    });

    test(
        'gives a pick or hear probe its choices in the lesson screen order, '
        'not the right one first', () async {
      final sheets = await _ownSheets();
      final probes = {
        for (final i in ownSheetItems(sheets))
          for (final p in i.probes) p.id: p
      };
      final picked = [
        for (final l in sheets.single.lessons)
          for (final t in l.tries)
            if (t.answerable && t.choices.isNotEmpty) t
      ];
      expect(picked.map((t) => t.format),
          containsAll([AttemptFormat.pick, AttemptFormat.hear]));
      final answerAt = <String, int>{};
      for (final t in picked) {
        final probe = probes[t.key]!;
        // The try lists its right choice first, and the probe answers with it.
        expect(t.choices.first, t.answer, reason: t.key);
        expect(probe.answer, t.answer, reason: t.key);
        // The order the lesson screen shows.
        expect(probe.options, [for (final i in choiceOrder(t)) t.choices[i]],
            reason: t.key);
        // The same choices, each once, turned by one step: an oracle with no choiceOrder.
        final at = probe.options.indexOf(t.answer);
        expect(at, isNot(-1), reason: t.key);
        expect(probe.options, [
          for (var i = 0; i < t.choices.length; i++)
            t.choices[(i + t.choices.length - at) % t.choices.length]
        ]);
        answerAt[t.key] = at;
      }
      // Tapping the first option does not earn every tick of the sheet.
      expect(answerAt.values.where((at) => at != 0), isNotEmpty,
          reason: 'the answer is first on every card: $answerAt');
      for (final format in [AttemptFormat.pick, AttemptFormat.hear]) {
        expect([
          for (final t in picked)
            if (t.format == format && answerAt[t.key] != 0) t.key
        ], isNotEmpty,
            reason: 'the answer is first on every $format card: $answerAt');
      }
    });

    test('a course sheet adds no item: the course catalog holds its items', () {
      final course = buildLeanSheets(LeanDoc(sheets: [_lean()]));
      expect(course.single.own, isFalse);
      expect(ownSheetItems(course), isEmpty);
    });

    test('the catalog keeps its own item when an own sheet holds the same id',
        () async {
      final sheets = await _ownSheets();
      final course = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': <Map<String, dynamic>>[],
      });
      final merged = withOwnSheetItems(course, sheets);
      expect(merged.byId(_water)?.sheetId, _sheetId);
      expect(identical(withOwnSheetItems(course, null), course), isTrue);
      final own = merged.byId(_water)!;
      final twice = merged.withItems([
        ItemDef(
            id: _water,
            kind: ItemKind.word,
            title: 'other',
            probes: const [],
            prereqLevel: 1),
      ]);
      expect(identical(twice, merged), isTrue);
      expect(twice.byId(_water), same(own));
    });

    test('the lookup asks the course first, then the own sheet', () async {
      final sheets = await _ownSheets();
      final lookup = lookupWithOwnSheets(_courseKnowsNone, sheets);
      expect(lookup(_water)?.formats, contains(AttemptFormat.pick));
      expect(lookup('nowhere'), isNull);
      expect(
          identical(lookupWithOwnSheets(_courseKnowsNone, const []),
              _courseKnowsNone),
          isTrue);
    });
  });

  group('An answer on a ready-sheet lesson', () {
    testWidgets(
        "changes the item's mastery and fills its lesson pill on a linked goal's Little "
        'tree, with leaves', (tester) async {
      _tall(tester);
      final sheets = await _ownSheets();
      final lesson = sheets.single.lessons
          .firstWhere((l) => l.items.any((i) => i.id == _water));
      final store = JpStoreMemory(clock: () => _now);
      expect(await store.mastery(_water), isNull);

      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: lesson.id,
          store: store,
          sheets: sheets,
          lookup: _courseKnowsNone,
          clock: FixedClock(_now),
          speak: (_) async => null,
          picture: (context, file) => Text('[$file]'),
        ),
      ));
      await tester.pumpAndSettle();
      await _answerWaterRight(tester);

      // The answer folds into the item's mastery: one Learning tick in pick.
      final state = await tester.runAsync(() => store.mastery(_water));
      expect(state, isNotNull);
      expect(state!.status, MasteryStatus.learning);
      expect(state.ticks(AttemptFormat.pick), 1);

      // The tree gives the item one leaf per format, and the pick leaf holds the tick.
      final lookup = lookupWithOwnSheets(_courseKnowsNone, sheets);
      final tree = learningTreeOf(
        sheets: sheets,
        mastery: (await tester.runAsync(store.allMastery))!,
        formatsOf: (id) => lookup(id)?.formats,
      );
      final growth = tree.item(_water)!;
      expect(growth.leaves, isNotEmpty);
      expect(
          growth.leaves.firstWhere((l) => l.format == AttemptFormat.pick).have,
          1);

      // The Little tree of a goal the sheet is linked to, over a course catalog that knows
      // none of the sheet's items, fills the lesson's pill (the retired Library tree page once
      // drew it: plan 2026-12-26, Task 3.1).
      await tester.pumpWidget(MaterialApp(
        home: GoalTreeWidget(
          goalId: 'big',
          goals: const _OneGoal(),
          store: store,
          catalog: _noItems,
          loadSheets: () async => sheets,
          loadSheetGoals: () async => {
            _sheetId: {'k1'}
          },
          clock: FixedClock(_now),
          uploadReady: false,
        ),
      ));
      final pillFill = find.byKey(ValueKey('lesson-pill-fill ${lesson.id}'));
      for (var i = 0; i < 200 && pillFill.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump();
      }
      final fill = tester.widget<LinearProgressIndicator>(pillFill).value!;
      expect(fill, greaterThan(0));
      expect(
          fill,
          closeTo(
              tree.branches.single.pills
                  .firstWhere((p) => p.lesson.id == lesson.id)
                  .fill,
              1e-9));
    });
  });

  // The route opens the session page with the lesson id alone (openLessonSession under a
  // router), so the page reads the sheets and the item lookup itself. These tests pass
  // neither, and drive the course source and the ready-sheet read the page then uses.
  group('The lesson session page with the lesson id alone', () {
    tearDown(() {
      debugReadySheetLeanOverride = null;
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
    });

    Future<String> waterLessonId() async => (await _ownSheets())
        .single
        .lessons
        .firstWhere((l) => l.items.any((i) => i.id == _water))
        .id;

    Future<JpStoreMemory> pumpPage(WidgetTester tester, String lessonId) async {
      _tall(tester);
      final store = JpStoreMemory(clock: () => _now);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: lessonId,
          store: store,
          clock: FixedClock(_now),
          speak: (_) async => null,
          picture: (context, file) => Text('[$file]'),
        ),
      ));
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets(
        'opens a ready-sheet lesson for an account with no course, and the answer folds',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      // The oracle: the course catalog this page would read throws for this account.
      await expectLater(ItemCatalog.load(), throwsA(isA<CourseNoMaterial>()));
      final caught = CaughtCapture();

      final store = await pumpPage(tester, await waterLessonId());

      expect(find.textContaining(kLessonNotOpened), findsNothing);
      expect(find.byType(LessonSessionScreen), findsOneWidget);
      expect(caught.reports, isEmpty);

      await _answerWaterRight(tester);
      final state = await tester.runAsync(() => store.mastery(_water));
      expect(state, isNotNull);
      expect(state!.status, MasteryStatus.learning);
      expect(state.ticks(AttemptFormat.pick), 1);
    });

    testWidgets(
        'with no course and no ready sheet, says the lesson did not open',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => const [];
      final lessonId = await waterLessonId();
      final caught = CaughtCapture();

      await pumpPage(tester, lessonId);

      expect(find.byType(LessonSessionScreen), findsNothing);
      expect(find.textContaining(kLessonNotOpened), findsOneWidget);
      expect(caught.reports.single.error, isA<CourseNoMaterial>());
    });

    testWidgets(
        'a course whose files fail to read says the lesson did not open',
        (tester) async {
      LessonCatalog.useSourceForTest(const _BrokenSource());
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final lessonId = await waterLessonId();
      final caught = CaughtCapture();

      await pumpPage(tester, lessonId);

      expect(find.byType(LessonSessionScreen), findsNothing);
      expect(find.textContaining(kLessonNotOpened), findsOneWidget);
      expect(caught.reports.single.error, isA<StateError>());
    });
  });

  group('The daily plan', () {
    test('takes an own-sheet item in Learning once the catalog holds it',
        () async {
      final sheets = await _ownSheets();
      final store = JpStoreMemory(clock: () => _now);
      final course = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': <Map<String, dynamic>>[],
      });
      final catalog = withOwnSheetItems(course, sheets);
      final water = catalog.byId(_water)!;
      final pick =
          water.probes.firstWhere((p) => p.format == AttemptFormat.pick);
      final day = localDay(_now);
      await store.recordAnswer(
        Attempt(
          itemId: _water,
          probeId: pick.id,
          template: pick.template,
          production: false,
          selfGraded: false,
          atUtc: _now,
          localDay: day,
          grade: Grade.clear,
          rating: fsrsRatingFor(Grade.clear),
          wasDue: false,
          source: Source.lesson,
          sessionId: 's1',
        ),
        item: water,
        scheduler: const FsrsScheduler(),
      );
      expect((await store.mastery(_water))?.status, MasteryStatus.learning);

      Future<DayPlan> plan(ItemCatalog c) => buildPlan(
            day: day + 1,
            store: store,
            catalog: c,
            clock: FixedClock(_now.add(const Duration(days: 1))),
            lessons: sheets,
          );
      expect((await plan(course)).entries.map((e) => e.itemId),
          isNot(contains(_water)));
      expect(
          (await plan(catalog)).entries.map((e) => e.itemId), contains(_water));
    });

    testWidgets(
        'the daily session asks each probe of an own-sheet item from its lesson try',
        (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final items = ownSheetItems(await _ownSheets());
      final build = standardProbeBuilder(
          grammar: const {}, pronunciation: FakePronunciation());
      final asked = <Type>{};
      for (final item in items) {
        for (final (i, probe) in item.scoredProbes.indexed) {
          await tester.pumpWidget(MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: Builder(
                          builder: (context) => build(
                              context,
                              SessionProbeRequest(
                                  item: item,
                                  state: MasteryState.initial(item.id),
                                  answered: i,
                                  rotate: true,
                                  onAnswer: (_) {})))))));
          await tester.pump();
          final why = '${item.id} ${probe.id}';
          final expected = switch (probe.format!) {
            AttemptFormat.hear => HearProbe,
            AttemptFormat.say => SayCardProbe,
            AttemptFormat.pick => ChooseProbe,
            AttemptFormat.write => TypedFillProbe,
          };
          expect(find.byType(expected), findsOneWidget, reason: why);
          asked.add(expected);
          if (expected == ChooseProbe || expected == HearProbe) {
            for (final o in probe.options) {
              expect(find.text(o), findsWidgets, reason: '$why option $o');
            }
          }
          // The choose card shows the probe's options as given, so their order is the
          // order ownSheetItems gave them.
          if (expected == ChooseProbe) {
            expect(tester.widget<ChooseProbe>(find.byType(ChooseProbe)).options,
                probe.options,
                reason: why);
          }
          // An own-sheet try may prompt with a bare word or a whole sentence, so its card
          // names no missing part. The strings are spelled out here: the test shares no
          // constant with the card.
          if (expected == ChooseProbe) {
            expect(find.text('Choose the answer'), findsOneWidget, reason: why);
          }
          if (expected == TypedFillProbe) {
            // The instruction line and the empty field's hint both read it.
            expect(find.text('Type the answer'), findsNWidgets(2), reason: why);
            // A typed try may hold an answer that is not hiragana (a build-tiles try
            // joins its tiles), so the field hint names no script.
            final hint = tester
                .widget<TextField>(find.descendant(
                    of: find.byType(TypedFillProbe),
                    matching: find.byType(TextField)))
                .decoration
                ?.hintText;
            expect(hint, isNot('Type in hiragana'), reason: why);
            expect(hint, 'Type the answer', reason: why);
          }
          if (expected == ChooseProbe || expected == TypedFillProbe) {
            expect(find.text('Choose the missing part'), findsNothing,
                reason: why);
            expect(find.text('Fill in the missing part'), findsNothing,
                reason: why);
          }
        }
      }
      expect(asked, containsAll([ChooseProbe, TypedFillProbe]));
    });

    testWidgets('a course card keeps the missing-part instruction',
        (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final item = ItemDef(
          id: 'p.wa',
          kind: ItemKind.particle,
          title: 'は',
          prereqLevel: 0,
          probes: const [
            ProbeDef(
                id: 'cloze',
                template: 'cloze',
                production: true,
                selfGraded: false,
                text: 'わたし＿がくせいです',
                answer: 'は'),
          ]);
      Future<void> show(Widget card) => tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: card))));
      await show(ChooseProbe(
          item: item,
          probe: item.probes.single,
          state: MasteryState.initial(item.id),
          options: const ['は', 'を', 'に'],
          onAnswer: (_) {}));
      expect(find.text('Choose the missing part'), findsOneWidget);
      expect(find.text('Choose the answer'), findsNothing);
      await show(TypedFillProbe(
          item: item,
          probe: item.probes.single,
          state: MasteryState.initial(item.id),
          checkItem: const {'answer': 'は'},
          onAnswer: (_) {}));
      expect(find.text('Fill in the missing part'), findsOneWidget);
      expect(find.text('Type the answer'), findsNothing);
    });
  });

  // Each launch site merges the ready-sheet items into its catalog (withOwnSheetItems) before
  // onLaunch builds today's plan. The store is the oracle: onLaunch writes today's plan there.
  group('Every launch site plans an own-sheet item', () {
    tearDown(() => debugReadySheetLeanOverride = null);
    final course = ItemCatalog.fromDocs({
      'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
    }, {
      'lessons': <Map<String, dynamic>>[],
    });
    final hosts = <String, Widget Function(JpStore, FixedClock)>{
      'the review page': (store, clock) =>
          QuietRoomReviewPage(store: store, catalog: course, clock: clock),
      // Welcome back is a card on Today (plan 2026-12-19-navigation-and-journeys, Task 3), so
      // it sits in a scrolling column here as it does there.
      'Welcome back with no launch': (store, clock) => Scaffold(
            body: ListView(children: [
              WelcomeBackWidget(store: store, catalog: course, clock: clock),
            ]),
          ),
      'the Tonight panel': (store, clock) => Scaffold(
            body: ListView(children: [
              TonightPanel(
                  store: store,
                  catalog: course,
                  clock: clock,
                  goals: const EmptyGoalSource()),
            ]),
          ),
    };
    for (final MapEntry(key: name, value: build) in hosts.entries) {
      testWidgets(
          "$name stores today's plan with the own-sheet item over a course-only "
          'catalog', (tester) async {
        debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
        final store = (await tester.runAsync(() async {
          final s = await _storeWithWaterPick();
          await s.putMeta(kSeedFlag, _now.toIso8601String());
          return s;
        }))!;
        final next = _now.add(const Duration(days: 1));
        await pumpStudyScreen(tester, build(store, FixedClock(next)));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump();
        }
        final record = await tester.runAsync(() => store.day(localDay(next)));
        expect(record, isNotNull, reason: '$name ran no launch');
        expect(DayPlan.decode(record!.plan).entries.map((e) => e.itemId),
            contains(_water));
      });
    }
  });

  // Listening counts the Mastered items with a hear card (coreSkillsOf, core_skills.dart). All
  // goals loads the core skills over the course catalog with the ready-sheet items
  // (withOwnSheetItems), so a Mastered own-sheet hear item counts on its bars. The old Japanese
  // home's core skills panel is deleted (plan 2026-12-19-navigation-and-journeys, Task 3).
  group('A Mastered own-sheet hear item counts toward Listening', () {
    tearDown(() => debugReadySheetLeanOverride = null);
    final course = ItemCatalog.fromDocs({
      'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
    }, {
      'lessons': <Map<String, dynamic>>[],
    });

    /// A store where 水 of the learner's sheet is Mastered, and seeded.
    Future<JpStoreMemory> masteredWater(WidgetTester tester) async =>
        (await tester.runAsync(() async {
          final water = ownSheetItems(await _ownSheets())
              .firstWhere((i) => i.id == _water);
          expect(water.formats, contains(AttemptFormat.hear));
          final s = JpStoreMemory(clock: () => _now);
          final day = localDay(_now);
          await s.putMastery(MasteryState(
              itemId: _water,
              status: MasteryStatus.mastered,
              masteredOn: day,
              leftLearningOn: day - 20,
              checks: 3));
          await s.putMeta(kSeedFlag, _now.toIso8601String());
          return s;
        }))!;

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
    }

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;

    testWidgets('on the All goals core skills bars', (tester) async {
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final store = await masteredWater(tester);
      await pumpStudyScreen(
          tester,
          AllGoalsWidget(
              goals: const EmptyGoalSource(), store: store, catalog: course));
      await settle(tester);
      expect(text(tester, 'core-value-listening'), '1 of 10 · a first word');
    });
  });

  group('Look at the sheet on an own-sheet card', () {
    /// A course word: an item with no sheet id.
    ItemDef courseWord(ItemDef like) => ItemDef(
        id: 'course.word',
        kind: ItemKind.word,
        title: 'word',
        probes: like.probes,
        prereqLevel: 1);

    testWidgets(
        'lessonOpenerFor gives an own-sheet item no lesson target, a course item one, '
        'and keeps an injected opener', (tester) async {
      final water = ownSheetItems((await tester.runAsync(_ownSheets))!)
          .firstWhere((i) => i.id == _water);
      final word = courseWord(water);
      // The catalog the opener reads a particle's lesson from (plan
      // 2026-12-19-navigation-and-journeys, Task 6). Neither item here is a particle.
      final course = ItemCatalog.noCourse.withItems([word]);
      Future<void> injected(BuildContext context, ItemDef item) async {}

      late BuildContext routed;
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (context, _) {
              routed = context;
              return const SizedBox();
            }),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      expect(lessonOpenerFor(routed, water, null, catalog: course), isNull);
      expect(lessonOpenerFor(routed, word, null, catalog: course),
          same(openLessonTarget(course)));
      final LessonOpener given = injected;
      expect(
          lessonOpenerFor(routed, water, given, catalog: course), same(given));

      late BuildContext plain;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        plain = context;
        return const SizedBox();
      })));
      expect(lessonOpenerFor(plain, word, null, catalog: course), isNull,
          reason: 'no router, no link');
    });

    testWidgets(
        'the daily card of an own-sheet item under the router shows no link',
        (tester) async {
      _tall(tester);
      final sheets = (await tester.runAsync(_ownSheets))!;
      final catalog = withOwnSheetItems(
          ItemCatalog.fromDocs({
            'conjugation': {
              'forms': <String>[],
              'verbs': <Map<String, dynamic>>[]
            },
          }, {
            'lessons': <Map<String, dynamic>>[],
          }),
          sheets);
      final store = (await tester.runAsync(_storeWithWaterPick))!;
      final next = _now.add(const Duration(days: 1));
      final day = localDay(next);
      final plan = (await tester.runAsync(() => buildPlan(
          day: day,
          store: store,
          catalog: catalog,
          clock: FixedClock(next),
          lessons: sheets)))!;
      expect(plan.entries.first.itemId, _water);
      await tester.runAsync(
          () => store.putDay(DayRecord(day: day, plan: plan.encode())));
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: SessionWidget(
              plan: plan,
              store: store,
              clock: FixedClock(next),
              catalog: catalog,
              probeBuilder: (context, r) => Text('probe ${r.item.id}'),
            ),
          ),
        ),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(find.text('probe $_water'), findsOneWidget);
      expect(find.text(kReviewTheLesson), findsNothing);
    });
  });

  // The daily session builds its tap-for-English glossary from the merged catalog
  // (WordGlossary.fromCatalog). An own-sheet word holds no English: its title and its probe
  // prompts are the word itself. So the glossary reads the course words only.
  group('The tap-for-English glossary over the merged catalog', () {
    /// A sheet whose words are written in kana: みず is also a course word, おちゃ and ぱん
    /// are on the sheet only.
    LeanSheet kanaLean() => LeanDoc.fromJson({
          'sheets': [
            {
              'id': _sheetId,
              'title': 'At the cafe',
              'items': [
                {
                  'kind': 'vocabulary',
                  'surface': 'みず',
                  'kana': 'みず',
                  'en': 'water'
                },
                {
                  'kind': 'vocabulary',
                  'surface': 'おちゃ',
                  'kana': 'おちゃ',
                  'en': 'tea'
                },
                {
                  'kind': 'vocabulary',
                  'surface': 'ぱん',
                  'kana': 'ぱん',
                  'en': 'bread'
                },
              ],
              'examples': <Map<String, dynamic>>[],
              'patterns': <Map<String, dynamic>>[],
              'tables': <Map<String, dynamic>>[],
            },
          ],
        }).sheets.single;

    ItemCatalog emptyCourse() => ItemCatalog.fromDocs({
          'conjugation': {
            'forms': <String>[],
            'verbs': <Map<String, dynamic>>[]
          },
        }, {
          'lessons': <Map<String, dynamic>>[],
        });

    /// A course word: no sheet id, and a probe of [template] that asks its English.
    ItemDef courseWord(String id, String kana, String en,
            {String template = 'card'}) =>
        ItemDef(
          id: id,
          kind: ItemKind.word,
          title: kana,
          prereqLevel: 1,
          probes: [
            ProbeDef(id: 'p0', template: template, text: en, answer: kana),
          ],
        );

    Future<List<LessonSheet>> kanaSheets() =>
        withReadySheets(() async => const [],
            ready: () async => [ReadySheet(kanaLean())]);

    test(
        'a course word keeps its English alone when an own sheet holds the same kana, '
        'and an own-only word has no gloss', () async {
      final sheets = await kanaSheets();
      final own = ownSheetItems(sheets);
      // The own words the glossary must leave out: each has probes, and a kana title.
      for (final kana in ['みず', 'おちゃ', 'ぱん']) {
        final word = own.firstWhere((i) => i.title == kana);
        expect(word.kind, ItemKind.word, reason: kana);
        expect(word.probes, isNotEmpty, reason: kana);
        expect(word.probes.where((p) => p.template == 'card'), isEmpty,
            reason: kana);
      }
      final course = emptyCourse().withItems([
        courseWord('course.mizu', 'みず', 'water'),
        // The other arm of the gloss pick: no card probe, so the first probe speaks.
        courseWord('course.neko', 'ねこ', 'cat', template: 'typed'),
        // A course word with no probe has no meaning to show.
        ItemDef(
            id: 'course.inu',
            kind: ItemKind.word,
            title: 'いぬ',
            probes: const [],
            prereqLevel: 1),
      ]);
      final merged = withOwnSheetItems(course, sheets);
      expect(merged.items.where((i) => i.sheetId != null).map((i) => i.title),
          containsAll(['みず', 'おちゃ', 'ぱん']));

      final courseOnly = WordGlossary.fromCatalog(course);
      final glossary = WordGlossary.fromCatalog(merged);
      const water = (kana: 'みず', gloss: 'water');
      expect(courseOnly.lookup('みず'), water);
      expect(glossary.lookup('みず'), water);
      expect(glossary.lookup('みずを'), courseOnly.lookup('みずを'));
      expect(glossary.lookup('ねこ'), (kana: 'ねこ', gloss: 'cat'));
      expect(glossary.lookup('いぬ'), isNull);
      expect(glossary.lookup('おちゃ'), isNull);
      expect(glossary.lookup('ぱん'), isNull);
      expect(courseOnly.lookup('おちゃ'), isNull);
    });

    test('an account with its own sheets alone has no word to tap', () async {
      final sheets = await kanaSheets();
      final merged = withOwnSheetItems(emptyCourse(), sheets);
      expect(merged.ofKind(ItemKind.word), hasLength(3));
      final glossary = WordGlossary.fromCatalog(merged);
      for (final kana in ['みず', 'おちゃ', 'ぱん']) {
        expect(glossary.lookup(kana), isNull, reason: kana);
      }
    });
  });

  group('replayLookup', () {
    test('knows the own-sheet items after the course', () async {
      ItemDefLike? course(String id) => id == 'course.1'
          ? ItemDef(
              id: id,
              kind: ItemKind.word,
              title: 'course word',
              probes: const [],
              prereqLevel: 1)
          : null;
      final lookup = await replayLookup(
          course: () async => course, ready: () async => [ReadySheet(_lean())]);
      expect(lookup(_water)?.formats, contains(AttemptFormat.pick));
      expect((lookup('course.1') as ItemDef?)?.title, 'course word');
      expect(lookup('nowhere'), isNull);
    });

    test('with no ready sheet, it is the course lookup', () async {
      final lookup = await replayLookup(
          course: () async => _courseKnowsNone, ready: () async => const []);
      expect(identical(lookup, _courseKnowsNone), isTrue);
    });

    test('an account with no course reads its own sheets alone', () async {
      final lookup = await replayLookup(
          course: () async => noCourseLookup,
          ready: () async => [ReadySheet(_lean())]);
      expect((lookup(_water) as ItemDef?)?.sheetId, _sheetId);
    });

    test('an account with no course and no ready sheet has no material',
        () async {
      await expectLater(
          replayLookup(
              course: () async => noCourseLookup, ready: () async => const []),
          throwsA(isA<CourseNoMaterial>()));
    });

    test('a ready-sheet read that fails throws, and never reads as no sheet',
        () async {
      await expectLater(
          replayLookup(
              course: () async => _courseKnowsNone,
              ready: () async => throw StateError('offline')),
          throwsA(isA<StateError>()));
    });

    test('a course that does not load throws', () async {
      await expectLater(
          replayLookup(
              course: () async => throw const CourseUnavailable('offline'),
              ready: () async => [ReadySheet(_lean())]),
          throwsA(isA<CourseUnavailable>()));
    });

    group('by default', () {
      tearDown(() {
        debugReadySheetLeanOverride = null;
        LessonCatalog.useSourceForTest(const FixtureCourseSource());
      });

      test('reads the course catalog and the ready sheets', () async {
        debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
        final course = await ItemCatalog.load();
        final lookup = await replayLookup();
        expect((lookup(_water) as ItemDef?)?.sheetId, _sheetId);
        expect(lookup(course.items.first.id), same(course.items.first));
      });

      test(
          'a failed read throws from the strict read the replay uses, where '
          'the lesson load reads none', () async {
        debugReadySheetLeanOverride = () async => throw StateError('offline');
        final caught = CaughtCapture();
        // The lesson load: reported, and none.
        expect(await readySheetLean(), isEmpty);
        expect(caught.reasons, ['ready sheets read']);
        // The replay: a throw, never none.
        await expectLater(readySheetLeanStrict(), throwsA(isA<StateError>()));
        await expectLater(replayLookup(), throwsA(isA<StateError>()));
        expect(caught.reasons, ['ready sheets read']);
      });

      test('courseItemLookup knows no item for an account with no course',
          () async {
        LessonCatalog.useSourceForTest(const _NoMaterialSource());
        expect(identical(await courseItemLookup(), noCourseLookup), isTrue);
        debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
        final lookup = await replayLookup();
        expect((lookup(_water) as ItemDef?)?.sheetId, _sheetId);
      });

      test(
          'courseItemLookup throws for a course that fails to load any other '
          'way', () async {
        LessonCatalog.useSourceForTest(const _BrokenSource());
        await expectLater(courseItemLookup(), throwsA(isA<StateError>()));
      });

      test(
          'courseItemLookup throws for a course that is offline before its '
          'first load, and never reads it as no course', () async {
        LessonCatalog.useSourceForTest(const _UnavailableSource());
        await expectLater(
            courseItemLookup(),
            throwsA(isA<CourseUnavailable>()
                .having((e) => e, 'kind', isNot(isA<CourseNoMaterial>()))));
      });
    });
  });

  group('A replay of the study record keeps the mastery of an own-sheet item',
      () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() {
      debugReadySheetLeanOverride = null;
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
    });

    test(
        'a rebuild with replayLookup keeps it, and the course-only lookup drops it',
        () async {
      final store = await _storeWithWaterPick();
      await _expectWaterKept(store, reason: 'before any replay');

      await store.rebuild(
          await replayLookup(
              course: () async => _courseKnowsNone,
              ready: () async => [ReadySheet(_lean())]),
          _scheduler);
      await _expectWaterKept(store, reason: 'after the replay');

      // The contrast: the course catalog alone erases it.
      await store.rebuild(_courseKnowsNone, _scheduler);
      expect(await store.mastery(_water), isNull);
    });

    test('the sync that pushes the answer replays the log and keeps it',
        () async {
      final store = await _storeWithWaterPick();
      final result = await JpSync(
        store: store,
        remote: JpRemoteMemory(),
        lookup: await replayLookup(
            course: () async => _courseKnowsNone,
            ready: () async => [ReadySheet(_lean())]),
        scheduler: _scheduler,
        deviceName: 'Android phone',
        clock: () => _now,
      ).run();
      expect(result.pushed, hasLength(1));
      expect(result.rebuilt, isTrue, reason: 'a pushed attempt calls a replay');
      await _expectWaterKept(store);
    });

    test('the same sync with the course-only lookup erases it', () async {
      final store = await _storeWithWaterPick();
      final result = await JpSync(
        store: store,
        remote: JpRemoteMemory(),
        lookup: _courseKnowsNone,
        scheduler: _scheduler,
        deviceName: 'Android phone',
        clock: () => _now,
      ).run();
      expect(result.rebuilt, isTrue);
      expect(await store.mastery(_water), isNull);
    });

    /// The app's host but for its store and its remote: no loadLookup, so it reads its
    /// default lookup.
    ({JpSyncHost host, JpRemoteMemory remote, List<Object> errors}) hostOn(
        JpStore store) {
      final remote = JpRemoteMemory();
      final errors = <Object>[];
      final host = JpSyncHost(
        openStore: () async => store,
        remoteFor: (_) => remote,
        isWeb: false,
        deviceName: 'Android phone',
        clock: () => _now,
        onError: (e, _) => errors.add(e),
      );
      return (host: host, remote: remote, errors: errors);
    }

    test(
        'the sync host reads the ready sheets by default, so its sync keeps it',
        () async {
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final store = await _storeWithWaterPick();
      final rig = hostOn(store);

      await rig.host.userChanged(_User('mark'));

      expect(rig.errors, isEmpty);
      expect(rig.remote.events, hasLength(1));
      expect(await store.unpushedEvents(), isEmpty);
      expect(await store.meta(kSyncReplayPendingMetaKey), '0');
      await _expectWaterKept(store);
    });

    test(
        'a ready-sheet read that fails stops the host sync before the replay, '
        'and the next sync replays', () async {
      debugReadySheetLeanOverride = () async => throw StateError('offline');
      final store = await _storeWithWaterPick();
      final rig = hostOn(store);

      await rig.host.userChanged(_User('mark'));

      expect(rig.errors.single, isA<StateError>());
      expect(rig.remote.events, isEmpty);
      expect(await store.unpushedEvents(), hasLength(1),
          reason: 'the answer still waits, so the next sync replays');
      await _expectWaterKept(store, reason: 'after the failed read');

      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      await rig.host.resume();

      expect(rig.errors, hasLength(1));
      expect(rig.remote.events, hasLength(1));
      expect(await store.meta(kSyncReplayPendingMetaKey), '0');
      await _expectWaterKept(store, reason: 'after the next sync');
    });

    test(
        'a failed read with the replay already pending leaves the flag set '
        'and the mastery in place', () async {
      debugReadySheetLeanOverride = () async => throw StateError('offline');
      final store = await _storeWithWaterPick();
      await store.putMeta(kSyncReplayPendingMetaKey, '1');
      final rig = hostOn(store);

      await rig.host.userChanged(_User('mark'));

      expect(rig.errors.single, isA<StateError>());
      expect(await store.meta(kSyncReplayPendingMetaKey), '1');
      await _expectWaterKept(store);
    });

    test('the mastery rule rebuild reads the ready sheets by default',
        () async {
      // A sheet-only account: no course catalog, and one ready sheet.
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final store = await _storeWithWaterPick();
      await store.putMeta(kMasteryRuleMetaKey, '');

      expect(await upgradeMasteryRule(store, reportNoCourse: false),
          MasteryRuleUpgrade.done);
      expect(await store.meta(kMasteryRuleMetaKey), kMasteryRuleVersion);
      await _expectWaterKept(store);
    });

    test(
        'the mastery rule rebuild waits when the ready sheets do not read, '
        'and erases nothing', () async {
      debugReadySheetLeanOverride = () async => throw StateError('offline');
      final store = await _storeWithWaterPick();
      await store.putMeta(kMasteryRuleMetaKey, '');

      expect(await upgradeMasteryRule(store, reportNoCourse: false),
          MasteryRuleUpgrade.noCourse);
      expect(await store.meta(kMasteryRuleMetaKey), '');
      await _expectWaterKept(store);
    });

    testWidgets('Rebuild from log on the study record page keeps it',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 20000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final store = (await tester.runAsync(_storeWithWaterPick))!;
      final course = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': <Map<String, dynamic>>[],
      });
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump();
        }
      }

      await tester.pumpWidget(MaterialApp(
        home: MasteryDebugWidget(
            store: store, catalog: course, clock: FixedClock(_now)),
      ));
      await settle();
      await tester.tap(find.text('Rebuild from log'));
      await settle();

      expect(find.text('Rebuilt from 1 attempt and 0 seeds.'), findsOneWidget);
      await tester.runAsync(() => _expectWaterKept(store));
    });
  });
}
