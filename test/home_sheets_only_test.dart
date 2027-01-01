// Home on an account whose only material is its own ready sheets (#564, plan
// 2026-12-19-navigation-and-journeys, Task 17).
//
// Such an account has no course, so ItemCatalog.load throws CourseNoMaterial. Today's panel and
// the review page load the course through ItemCatalog.loadOrNoCourse, which gives the empty
// ItemCatalog.noCourse, and the ready sheets stand alone. kPickMaterialLine shows only when the
// account has no ready sheet either. Neither screen keeps noCourse as its course catalog, so a
// course added later loads on the next resolution.
//
// The seed step's Confirm, the daily session and practice outside it read the course grammar
// through JpGrammarData.loadOrNoCourse, which gives null for this account. The seed then skips
// the v2 import, and the session and the practice build their cards over an empty grammar map.
//
// The Today and review tests pass no catalog: each screen loads its own, as the app's routes
// do. The seed, session and practice tests pass the sheet catalog, because this account's
// course catalog is empty.
//
// Only CourseNoMaterial means no course. Its parent CourseUnavailable is a failed read, so each
// loadOrNoCourse rethrows it, and a test throws each of the two.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show JpGrammarData;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart'
    show launchLessons, noCourseError;
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart'
    show DayPlan, NewSkip, PlanSection, QueueEntry;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart'
    show kV2MigrationFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed_confirm_widget.dart'
    show SeedConfirmWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightPanel, TonightPanelState, kTonightCourseEmpty;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show debugReadySheetLeanOverride;
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show withOwnSheetItems, withReadySheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart'
    show ReadySheet;

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

const _sheetId = 'sheetA';

/// A ready-sheet read that fails for a network reason.
final StateError _offline = StateError('the ready sheets read is offline');
final DateTime _now = DateTime.utc(2026, 12, 20, 9);

/// A learner's ready sheet as the extraction writes it: three words and one pattern.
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

/// The id of the word 水 on the sheet: minted from the sheet id.
const _water = '$_sheetId.水';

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

/// An account whose course read fails for a network reason with [error].
class _OfflineSource implements CourseSource {
  const _OfflineSource(this.error);

  final Object error;

  @override
  Object? get owner => 'offline';

  @override
  Future<String> readFile(String name) async => throw error;

  @override
  ImageProvider picture(String file) =>
      const FixtureCourseSource().picture(file);
}

/// A store whose seed is done, so the launch builds today's plan instead of the first launch.
Future<JpStoreMemory> _seeded(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final s = JpStoreMemory(clock: () => _now);
      await s.putMeta(kSeedFlag, _now.toIso8601String());
      return s;
    }))!;

/// Pumps [screen] on a tall view. `pumpStudyScreen` loads the course grammar first, which
/// this account has none of, so the screen pumps here with no shared load.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  SharedPreferences.setMockInitialValues(const {});
  tester.view.physicalSize = const Size(1200, 12000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
}

/// Lets the screen's loads finish.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Widget _panel(JpStoreMemory store, {Key? key}) => Scaffold(
      body: ListView(children: [
        TonightPanel(
            key: key,
            store: store,
            clock: FixedClock(_now),
            goals: const EmptyGoalSource()),
      ]),
    );

void main() {
  setUpAll(holdHttpRequests);

  tearDown(() {
    debugReadySheetLeanOverride = null;
    LessonCatalog.useSourceForTest(const FixtureCourseSource());
  });

  group('Today on an account with sheets and no course', () {
    testWidgets('shows the sheet lesson card and no pick-material line',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      // The oracle: the course catalog throws for this account.
      await tester.runAsync(() =>
          expectLater(ItemCatalog.load(), throwsA(isA<CourseNoMaterial>())));
      final caught = CaughtCapture();
      final store = await _seeded(tester);

      await _pump(tester, _panel(store));
      await _settle(tester);

      expect(find.byKey(const ValueKey('home-lesson-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-lesson-title')), findsOneWidget);
      expect(find.text(kPickMaterialLine), findsNothing);
      expect(caught.reports.where((r) => r.error is CourseNoMaterial), isEmpty);
      // The launch ran over the sheet's items alone, and stored today's record.
      final record = await tester.runAsync(() => store.day(localDay(_now)));
      expect(record, isNotNull);
    });

    testWidgets('with no ready sheet either, says to pick a material',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => const [];
      final caught = CaughtCapture();
      final store = await _seeded(tester);

      await _pump(tester, _panel(store));
      await _settle(tester);

      expect(find.text(kPickMaterialLine), findsOneWidget);
      // launchLessons reports the CourseNoMaterial once, and the panel adds no second report.
      expect(caught.reports.where((r) => r.error is CourseNoMaterial),
          hasLength(1));
    });

    testWidgets(
        'a failed ready-sheet read shows the failure, not pick-material',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => throw _offline;
      final caught = CaughtCapture();
      final store = await _seeded(tester);

      await _pump(tester, _panel(store));
      await _settle(tester);

      expect(find.text(kPickMaterialLine), findsNothing);
      expect(
          find.text("Could not load today's plan: $_offline"), findsOneWidget);
      // The read's failure is reported once, by the ready-sheet read.
      expect(caught.reports.where((r) => identical(r.error, _offline)),
          hasLength(1));
    });

    testWidgets('a course added later loads on the next resolution',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => const [];
      final store = await _seeded(tester);
      final key = GlobalKey<TonightPanelState>();

      await _pump(tester, _panel(store, key: key));
      await _settle(tester);
      expect(find.text(kPickMaterialLine), findsOneWidget);

      // The learner picks the starter course.
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
      final refreshed = key.currentState!.refresh();
      await _settle(tester);
      await tester.runAsync(() => refreshed);
      await tester.pump();

      expect(find.text(kPickMaterialLine), findsNothing);
      // A kept noCourse would leave the catalog with no item, and the card would say the
      // course is empty.
      expect(find.text(kTonightCourseEmpty), findsNothing);
      final record = await tester.runAsync(() => store.day(localDay(_now)));
      expect(record, isNotNull, reason: 'the launch ran over the course');
    });
  });

  group('The review page on an account with sheets and no course', () {
    // A first launch, so the page shows the seed step over the sheet's items and opens no
    // session.
    testWidgets('opens the seed step over the sheet items', (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => [ReadySheet(_lean())];
      final caught = CaughtCapture();
      final store = JpStoreMemory(clock: () => _now);

      await _pump(
          tester, QuietRoomReviewPage(store: store, clock: FixedClock(_now)));
      await _settle(tester);

      expect(find.textContaining(kPickMaterialLine), findsNothing);
      final seed =
          tester.widget<SeedConfirmWidget>(find.byType(SeedConfirmWidget));
      expect(seed.catalog?.byId(_water), isNotNull);
      expect(caught.reports.where((r) => r.error is CourseNoMaterial), isEmpty);
    });

    testWidgets('with no ready sheet either, says to pick a material',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => const [];
      final store = await _seeded(tester);

      await _pump(
          tester, QuietRoomReviewPage(store: store, clock: FixedClock(_now)));
      await _settle(tester);

      expect(find.textContaining(kPickMaterialLine), findsOneWidget);
    });

    testWidgets(
        'a failed ready-sheet read shows the failure, not pick-material',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      debugReadySheetLeanOverride = () async => throw _offline;
      final caught = CaughtCapture();
      final store = await _seeded(tester);

      await _pump(
          tester, QuietRoomReviewPage(store: store, clock: FixedClock(_now)));
      await _settle(tester);

      expect(find.textContaining(kPickMaterialLine), findsNothing);
      expect(find.textContaining('$_offline'), findsOneWidget);
      expect(caught.reports.where((r) => identical(r.error, _offline)),
          hasLength(1));
    });
  });

  // The seed step, the daily session and practice outside it read the course grammar. This
  // account has none, so each goes on without it (JpGrammarData.loadOrNoCourse). Any other
  // failure still stands.
  group('Seeding and practice on an account with sheets and no course', () {
    /// The course catalog of this account (none) with the sheet's items.
    Future<ItemCatalog> sheetCatalog(WidgetTester tester) async =>
        withOwnSheetItems(
            ItemCatalog.noCourse,
            (await tester.runAsync(() => withReadySheets(() async => const [],
                ready: () async => [ReadySheet(_lean())]))));

    Future<void> tapConfirm(WidgetTester tester) async {
      final confirm = find.text('Confirm');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await _settle(tester);
    }

    testWidgets('the seed step Confirm seeds with no course grammar',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      final caught = CaughtCapture();
      final store = JpStoreMemory(clock: () => _now);
      final catalog = await sheetCatalog(tester);
      var seeded = 0;

      await _pump(
          tester,
          SeedConfirmWidget(
              store: store,
              catalog: catalog,
              clock: FixedClock(_now),
              onSeeded: () => seeded++));
      await _settle(tester);
      await tapConfirm(tester);

      expect(find.textContaining('Could not save the lessons'), findsNothing);
      expect(seeded, 1);
      expect(await tester.runAsync(() => store.meta(kSeedFlag)), isNotNull);
      // The v2 keys name course grammar points, so the import does not run.
      expect(await tester.runAsync(() => store.meta(kV2MigrationFlag)), isNull);
      expect(caught.reports, isEmpty);
    });

    // The parent CourseUnavailable is a failed read too: a catch widened to it would seed
    // with no grammar and, as the seed runs once per store, skip the v2 import for good.
    for (final failure in <Object>[
      _offline,
      const CourseUnavailable('offline')
    ]) {
      testWidgets(
          'a failed grammar read still fails the Confirm '
          '(${failure.runtimeType})', (tester) async {
        LessonCatalog.useSourceForTest(_OfflineSource(failure));
        final caught = CaughtCapture();
        final store = JpStoreMemory(clock: () => _now);
        final catalog = await sheetCatalog(tester);
        var seeded = 0;

        await _pump(
            tester,
            SeedConfirmWidget(
                store: store,
                catalog: catalog,
                clock: FixedClock(_now),
                onSeeded: () => seeded++));
        await _settle(tester);
        await tapConfirm(tester);

        expect(
            find.textContaining('Could not save the lessons'), findsOneWidget);
        expect(seeded, 0);
        expect(await tester.runAsync(() => store.meta(kSeedFlag)), isNull);
        expect(caught.reports.where((r) => identical(r.error, failure)),
            hasLength(1));
      });
    }

    testWidgets('the daily session starts with no course grammar',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      final caught = CaughtCapture();
      final store = await _seeded(tester);
      final catalog = await sheetCatalog(tester);
      final water = catalog.byId(_water)!;
      final day = localDay(_now);
      final plan = DayPlan(
        day: day,
        builtAtUtc: _now,
        entries: [
          QueueEntry(
              itemId: water.id,
              kind: water.kind,
              section: PlanSection.practice,
              costSeconds: 10,
              wasDue: true),
        ],
        daysMissed: 0,
        targetSeconds: 600,
        ceilingSeconds: 900,
        newSkip: NewSkip.none,
      );

      await _pump(
          tester,
          Scaffold(
              body: SessionWidget(
                  plan: plan,
                  store: store,
                  clock: FixedClock(_now),
                  catalog: catalog,
                  goals: const EmptyGoalSource(),
                  speak: (_) async => null)));
      await _settle(tester);

      // The session leaves its loading spinner and asks the sheet word.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('水'), findsWidgets);
      expect(caught.reports.where((r) => r.error is CourseNoMaterial), isEmpty);
    });

    // Practice outside the session, as skill detail, the item page and the sheet lesson page
    // open it: no probe builder is passed, so practice loads the grammar itself.
    testWidgets('practice outside the session starts with no course grammar',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      final caught = CaughtCapture();
      final store = await _seeded(tester);
      final catalog = await sheetCatalog(tester);

      await _pump(
          tester,
          Scaffold(
              body: PracticeSessionWidget(
                  items: [catalog.byId(_water)!],
                  store: store,
                  catalog: catalog,
                  clock: FixedClock(_now))));
      await _settle(tester);

      // Practice leaves its loading spinner and asks the sheet word.
      expect(tester.takeException(), isNull);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('水'), findsWidgets);
      expect(caught.reports.where((r) => r.error is CourseNoMaterial), isEmpty);
    });
  });

  // Both loadOrNoCourse helpers take only CourseNoMaterial as no course. The oracle is the
  // thrown instance, never the helper's own catch.
  group('loadOrNoCourse takes only CourseNoMaterial as no course', () {
    test('no material gives the empty course', () async {
      LessonCatalog.useSourceForTest(const _NoMaterialSource());
      expect(await ItemCatalog.loadOrNoCourse(), same(ItemCatalog.noCourse));
      expect(await JpGrammarData.loadOrNoCourse(), isNull);
    });

    for (final failure in <Object>[
      _offline,
      const CourseUnavailable('offline')
    ]) {
      test('a ${failure.runtimeType} read failure throws', () async {
        LessonCatalog.useSourceForTest(_OfflineSource(failure));
        await expectLater(ItemCatalog.loadOrNoCourse(), throwsA(same(failure)));
        await expectLater(
            JpGrammarData.loadOrNoCourse(), throwsA(same(failure)));
      });
    }
  });

  group('Why a no-course account got no lesson (noCourseError)', () {
    // The oracle is each arm's input, never the panel's line.
    test('another failure stands, and the sheets are not read again', () async {
      var reads = 0;
      final error = await noCourseError(_offline, () async {
        reads++;
        return const <ReadySheet>[];
      });
      expect(error, same(_offline));
      expect(reads, 0);
    });

    for (final failure in const [null, CourseNoMaterial()]) {
      test('$failure with no ready sheet is no material', () async {
        expect(await noCourseError(failure, () async => const <ReadySheet>[]),
            isA<CourseNoMaterial>());
      });

      test('$failure with a failed read is the read failure', () async {
        expect(await noCourseError(failure, () async => throw _offline),
            same(_offline));
      });

      test('$failure with sheets now is a course not loaded', () async {
        final error =
            await noCourseError(failure, () async => [ReadySheet(_lean())]);
        expect(error, isA<CourseUnavailable>());
        expect(error, isNot(isA<CourseNoMaterial>()));
      });
    }

    test('launchLessons hands its caught error to onError', () async {
      final caught = CaughtCapture();
      Object? seen;
      final lessons = await launchLessons(
          () => Future<List<LessonSheet>>.error(_offline), (e) => seen = e);
      expect(lessons, isNull);
      expect(seen, same(_offline));
      expect(caught.reports.where((r) => identical(r.error, _offline)),
          hasLength(1));
    });
  });
}
