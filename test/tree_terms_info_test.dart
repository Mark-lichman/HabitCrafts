// Tree words and their "i" notes on Today and Your tree (plan
// 2026-12-19-navigation-and-journeys, Task 14, D8, PIN-8, D16, PIN-16, End state 10).
//
// Today's practice card reads "N to water" and "M to plant", each with its plain word beside
// it. Each tree term on Today and Your tree, water, plant and the stage names, has an "i"
// that opens a short note with a link to How your tree grows. Today asks the study habit once
// and shows one first-run tip once. The stage names stay as `stageName()` shows them, and
// `ItemStage` keeps its stored names.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show stageName;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/study_habit.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/tree_guide_page.dart';
import 'package:habit_craft/quiet_room/tree/tree_term_info.dart';
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

Future<JpStoreMemory> seededStore([JpStoreMemory? into]) async {
  final store = into ?? JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  return store;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> pumpToday(WidgetTester tester, JpStoreMemory store) async {
  await pumpStudyScreen(
      tester,
      QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: FixedClock(at(day0)),
        goals: const EmptyGoalSource(),
      ));
  await settle(tester);
}

/// A store whose tip and habit were already met, so a test sees only what it checks.
Future<JpStoreMemory> quietStore() async {
  final store = await seededStore();
  await store.putMeta(kTreeTipSeenMetaKey, '1');
  await store.putMeta(kStudyHabitAskedMetaKey, '1');
  return store;
}

/// A store that refuses every meta write under a key in [refused].
class _MetaRefusedStore extends JpStoreMemory {
  _MetaRefusedStore(this.refused);

  final Set<String> refused;

  @override
  Future<void> putMeta(String key, String value) async {
    if (refused.contains(key)) throw StateError('jp store: disk full');
    return super.putMeta(key, value);
  }
}

final Finder practiceCard = find.byKey(const ValueKey('today-card'));
final Finder treeCard = find.byKey(const ValueKey('home-tree-card'));

/// Taps [term]'s "i" under [scope], checks its note shows each of [lines], then follows the
/// note's link and checks How your tree grows opens.
Future<void> openNoteThenGuide(WidgetTester tester, Finder scope, TreeTerm term,
    List<String> lines) async {
  final info =
      find.descendant(of: scope, matching: find.byKey(treeTermInfoKey(term)));
  expect(info, findsOneWidget, reason: '${term.name} has an "i"');
  await tester.tap(info);
  await tester.pumpAndSettle();
  final note = find.byKey(treeTermNoteKey(term));
  expect(note, findsOneWidget);
  expect(find.descendant(of: note, matching: find.text(treeTermTitle(term))),
      findsOneWidget);
  for (final line in lines) {
    expect(find.descendant(of: note, matching: find.text(line)), findsOneWidget,
        reason: line);
  }
  await tester.tap(find.byKey(kTreeNoteGuideKey));
  await tester.pumpAndSettle();
  expect(find.byKey(treeTermNoteKey(term)), findsNothing);
  expect(find.byType(TreeGuidePage), findsOneWidget);
  expect(find.text(kTreeGuideTitle), findsOneWidget);
}

void main() {
  setUpAll(holdHttpRequests);

  group('the stage names stay (plan 2 D21)', () {
    test('stageName shows Seed, Sapling, Young tree, Fruit, Full tree', () {
      expect([for (final s in ItemStage.values) stageName(s)],
          ['Seed', 'Sapling', 'Young tree', 'Fruit', 'Full tree']);
    });

    test('ItemStage keeps bud, petals and blossom as stored names', () {
      expect([for (final s in ItemStage.values) s.name],
          ['seed', 'leaves', 'bud', 'petals', 'blossom']);
    });

    test('the stages note names every stage as stageName shows it', () {
      final note = treeTermNote(TreeTerm.stages).join('\n');
      for (final s in ItemStage.values) {
        expect(note, contains('${stageName(s)}:'), reason: s.name);
      }
    });
  });

  group('Today reads water and plant (PIN-8)', () {
    testWidgets(
        '"N to water" and "M to plant", each with its plain word, from the day\'s plan',
        (tester) async {
      final store = await quietStore();
      await pumpToday(tester, store);

      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final water = plan.section(PlanSection.practice).length +
          plan.section(PlanSection.keep).length;
      final plant =
          {for (final e in plan.section(PlanSection.newItems)) e.itemId}.length;
      expect(waterCountOf(plan), water);
      expect(plantCountOf(plan), plant);

      final waterRow = find.byKey(const ValueKey('today-water'));
      final plantRow = find.byKey(const ValueKey('today-plant'));
      expect(find.descendant(of: practiceCard, matching: waterRow),
          findsOneWidget);
      expect(
          find.descendant(of: waterRow, matching: find.text('$water to water')),
          findsOneWidget);
      expect(
          find.descendant(
              of: waterRow, matching: find.text(waterPlainWord(water))),
          findsOneWidget);
      expect(
          find.descendant(of: plantRow, matching: find.text('$plant to plant')),
          findsOneWidget);
      expect(
          find.descendant(
              of: plantRow, matching: find.text(plantPlainWord(plant))),
          findsOneWidget);
    });

    test('the plain words', () {
      expect(waterLine(5), '5 to water');
      expect(waterPlainWord(1), 'review');
      expect(waterPlainWord(5), 'reviews');
      expect(plantLine(3), '3 to plant');
      expect(plantPlainWord(1), 'new item');
      expect(plantPlainWord(3), 'new items');
    });
  });

  group('each tree term on Today has an "i" (End state 10)', () {
    testWidgets('water opens its note, then How your tree grows',
        (tester) async {
      final store = await quietStore();
      await pumpToday(tester, store);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final n = waterCountOf(plan);
      await openNoteThenGuide(tester, practiceCard, TreeTerm.water,
          treeTermNote(TreeTerm.water, count: n));
      expect(treeTermNote(TreeTerm.water, count: n).join(' '),
          contains('"$n to water"'));
    });

    testWidgets('plant opens its note, then How your tree grows',
        (tester) async {
      final store = await quietStore();
      await pumpToday(tester, store);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final n = plantCountOf(plan);
      await openNoteThenGuide(tester, practiceCard, TreeTerm.plant,
          treeTermNote(TreeTerm.plant, count: n));
      expect(treeTermNote(TreeTerm.plant, count: n).join(' '),
          contains('"$n to plant"'));
    });

    testWidgets(
        "the Your tree card's stage names open their note, then How your tree grows",
        (tester) async {
      final store = await quietStore();
      await pumpToday(tester, store);
      expect(treeCard, findsOneWidget);
      await openNoteThenGuide(
          tester, treeCard, TreeTerm.stages, treeTermNote(TreeTerm.stages));
    });

    testWidgets('Close shuts the note and opens nothing', (tester) async {
      final store = await quietStore();
      await pumpToday(tester, store);
      await tester.tap(find.descendant(
          of: practiceCard,
          matching: find.byKey(treeTermInfoKey(TreeTerm.water))));
      await tester.pumpAndSettle();
      expect(find.byKey(treeTermNoteKey(TreeTerm.water)), findsOneWidget);
      await tester.tap(find.byKey(kTreeNoteCloseKey));
      await tester.pumpAndSettle();
      expect(find.byKey(treeTermNoteKey(TreeTerm.water)), findsNothing);
      expect(find.byType(TreeGuidePage), findsNothing);
    });
  });

  group('each tree term on Your tree has an "i" (End state 10)', () {
    testWidgets('the stage names open their note, then How your tree grows',
        (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      const sheets = [
        LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
          Lesson(
            sheetId: 'L01',
            number: 1,
            items: [
              LessonItem(
                  id: 'w1',
                  kind: LessonItemKind.word,
                  label: 'おはよう',
                  kana: 'おはよう'),
            ],
            tries: [],
            minutes: 1,
          ),
        ]),
      ];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: YourTreeView(
            tree: learningTreeOf(
                sheets: sheets, mastery: const {}, formatsOf: (_) => null),
            onOpenLesson: (_) {},
            onAddSheet: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await openNoteThenGuide(tester, find.byKey(const ValueKey('tree-crown')),
          TreeTerm.stages, treeTermNote(TreeTerm.stages));
    });
  });

  group('the first-run tip shows once on Today', () {
    testWidgets('it shows on the first Today and never on the next',
        (tester) async {
      final store = await seededStore();
      await store.putMeta(kStudyHabitAskedMetaKey, '1');
      expect(await store.meta(kTreeTipSeenMetaKey), isNull);

      await pumpToday(tester, store);
      expect(find.byKey(kTreeTipKey), findsOneWidget);
      expect(find.text(kTreeTipLine), findsOneWidget);
      expect(await store.meta(kTreeTipSeenMetaKey), isNotNull);

      // Got it hides it.
      await tester.tap(find.text(kTreeTipGotIt));
      await tester.pump();
      expect(find.byKey(kTreeTipKey), findsNothing);

      // A fresh Today on the same record shows no tip.
      await tester.pumpWidget(const SizedBox());
      await pumpToday(tester, store);
      expect(find.byKey(kTreeTipKey), findsNothing);
    });

    testWidgets('a Today closed without Got it still shows no tip next time',
        (tester) async {
      final store = await seededStore();
      await store.putMeta(kStudyHabitAskedMetaKey, '1');
      await pumpToday(tester, store);
      expect(find.byKey(kTreeTipKey), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pumpToday(tester, store);
      expect(find.byKey(kTreeTipKey), findsNothing);
    });

    testWidgets(
        'a failed tip-seen write is reported, and the tip and the saved habit still show',
        (tester) async {
      final store = await seededStore(_MetaRefusedStore({kTreeTipSeenMetaKey}));
      const habit = StudyHabit(
          cue: 'On the bus home', time: '21:00', place: 'Wherever I am');
      await saveStudyHabit(store, habit);

      final capture = ReportCapture();
      await pumpToday(tester, store);
      final reports = capture.stop();

      expect(reports, hasLength(1));
      expect(reports.single.library, kReportCaughtLibrary);
      expect(reports.single.exception, isA<StateError>());
      expect(find.byKey(kTreeTipKey), findsOneWidget);
      expect(
          find.descendant(
              of: practiceCard, matching: find.text(habit.timeLine)),
          findsOneWidget);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(await store.meta(kTreeTipSeenMetaKey), isNull);
    });
  });

  group('Today asks the study habit once', () {
    testWidgets(
        'after a failed save, a later read keeps the ask hidden and the answer on the card',
        (tester) async {
      final store = await seededStore(
          _MetaRefusedStore({kStudyHabitMetaKey, kStudyHabitAskedMetaKey}));
      await store.putMeta(kTreeTipSeenMetaKey, '1');
      await pumpToday(tester, store);
      expect(find.byKey(kStudyHabitCardKey), findsOneWidget);

      final capture = ReportCapture();
      await tester
          .tap(find.byKey(const ValueKey('habit-When On the bus home')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('habit-Around 21:00')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('habit-Where Wherever I am')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('habit-save')));
      await settle(tester);
      // A later read, as when Start returns.
      final refreshed =
          tester.state<TonightPanelState>(find.byType(TonightPanel)).refresh();
      await settle(tester);
      await tester.runAsync(() => refreshed);
      await tester.pump();
      final reports = capture.stop();

      const habit = StudyHabit(
          cue: 'On the bus home', time: '21:00', place: 'Wherever I am');
      expect(reports, hasLength(1));
      expect(reports.single.library, kReportCaughtLibrary);
      expect(await store.meta(kStudyHabitAskedMetaKey), isNull);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(
          find.descendant(
              of: practiceCard, matching: find.text(habit.timeLine)),
          findsOneWidget);
    });

    testWidgets(
        'the ask shows, its save shows the time on the practice card, and it never asks again',
        (tester) async {
      final store = await seededStore();
      await store.putMeta(kTreeTipSeenMetaKey, '1');
      await pumpToday(tester, store);

      expect(find.byKey(kStudyHabitCardKey), findsOneWidget);
      expect(find.text(kStudyHabitQuestion), findsOneWidget);
      expect(find.byKey(kStudyHabitLineKey), findsNothing);

      await tester
          .tap(find.byKey(const ValueKey('habit-When On the bus home')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('habit-Around 21:00')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('habit-Where Wherever I am')));
      await tester.pump();
      const habit = StudyHabit(
          cue: 'On the bus home', time: '21:00', place: 'Wherever I am');
      expect(find.text(habit.sentence), findsOneWidget);
      expect(habit.sentence,
          'On the bus home, around 21:00, I will do one short practice.');

      await tester.tap(find.byKey(const ValueKey('habit-save')));
      await settle(tester);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(
          find.descendant(
              of: practiceCard, matching: find.text(habit.timeLine)),
          findsOneWidget);
      expect(StudyHabit.decode(await store.meta(kStudyHabitMetaKey)), habit);
      expect(await store.meta(kStudyHabitAskedMetaKey), isNotNull);

      await tester.pumpWidget(const SizedBox());
      await pumpToday(tester, store);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(
          find.descendant(
              of: practiceCard, matching: find.text(habit.timeLine)),
          findsOneWidget);
    });

    testWidgets('Skip saves no habit and Today never asks again',
        (tester) async {
      final store = await seededStore();
      await store.putMeta(kTreeTipSeenMetaKey, '1');
      await pumpToday(tester, store);

      expect(find.byKey(kStudyHabitCardKey), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('habit-skip')));
      await settle(tester);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(await store.meta(kStudyHabitMetaKey), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpToday(tester, store);
      expect(find.byKey(kStudyHabitCardKey), findsNothing);
      expect(find.byKey(kStudyHabitLineKey), findsNothing);
    });

    test('an unreadable saved habit reads as none', () {
      expect(StudyHabit.decode(null), isNull);
      expect(StudyHabit.decode('not json'), isNull);
      expect(StudyHabit.decode('{"cue": 1}'), isNull);
    });
  });
}
