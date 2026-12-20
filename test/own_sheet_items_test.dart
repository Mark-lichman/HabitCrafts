// The items of a learner's own ready sheet join the catalog (plan
// 2026-12-16-sheet-upload-and-extraction, carried defect of Task 4: uploaded sheet items were
// outside ItemCatalog, so practice earned nothing).
//
// buildLeanSheets mints an uploaded sheet's item ids from the sheet id, so the course catalog
// holds none of them. ownSheetItems makes one item per lesson item of an own sheet, under the
// same id. With them, an answer on an uploaded lesson records against a known item, folds into
// mastery, fills the lesson pill on Your tree and grows the item's leaves, and the daily plan
// can take the item.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart'
    show FsrsScheduler;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeRequest, standardProbeBuilder;
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart'
    show templateOf;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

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
Future<List<LessonSheet>> _ownSheets() =>
    withReadySheets(() async => const [], ready: () async => [_lean()]);

/// A course catalog that knows no item of the learner's sheet.
ItemDefLike? _courseKnowsNone(String id) => null;

class _NoGoals extends GoalSource {
  const _NoGoals();
  @override
  Future<GoalSnapshot> load() async => GoalSnapshot.empty;
}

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

void main() {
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
        'changes the item\'s mastery and fills its lesson pill on Your tree, with leaves',
        (tester) async {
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

      // Your tree, over a course catalog that knows none of the sheet's items, fills the
      // lesson's pill.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: YourTree(
            store: store,
            sheets: sheets,
            lookup: _courseKnowsNone,
            goals: const _NoGoals(),
            clock: FixedClock(_now),
            uploadReady: false,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final fill = tester
          .widget<LinearProgressIndicator>(
              find.byKey(ValueKey('tree-pill-fill ${lesson.id}')))
          .value!;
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
        }
      }
      expect(asked, containsAll([ChooseProbe, TypedFillProbe]));
    });
  });
}
