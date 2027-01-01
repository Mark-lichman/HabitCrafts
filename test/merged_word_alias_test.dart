// Tests for the one alias lookup of a merged-away word (plan 2026-12-30-lesson-end-and-fixes,
// Task 2.1, #673, PIN-2, PIN-7, PIN-10, End state 2).
//
// The lesson builder's same-kana rule folds a word into an earlier word of its sheet with the
// same kana and surface, so no lesson teaches the second word's id. A skill still lists that
// id. `mergedWordsOf` reads the pairs from the lesson sheets, course and uploaded, and
// `goalItemState` reads the partner's state for a merged-away id. Each reader that judges a
// skill or goal item's state is checked over a course sheet and over an uploaded sheet.
//
// The words are made up (D4). No case asserts the words after a count, so the wording can
// change on its own.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart'
    show DrillAnswer;
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show ItemDetailWidget, PracticeSessionWidget, openSkillsOf;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionWidget, sessionMomentsOf;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart'
    show MainQuestCard;
import 'package:habit_craft/quiet_room/course_source.dart'
    show CourseNoMaterial;
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show debugReadySheetLeanOverride;
import 'package:habit_craft/quiet_room/goals/goal_checks.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart';

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;
import 'support/lesson_file.dart';

const int today = 300;
const String canDo = 'I can talk about prices.';

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

// ---------------------------------------------------------------------------
// The two sheets. Each holds たかい twice with one surface: "tall" joins "expensive".

const List<(String, String, String, String)> _words = [
  ('expensive', '高い', 'たかい', 'expensive'),
  ('tall', '高い', 'たかい', 'tall'),
  ('cheap', '安い', 'やすい', 'cheap'),
];

final String _courseWords = json.encode({
  'lessons': [
    {
      'lesson': 8,
      'items': [
        for (final (id, surface, kana, en) in _words)
          {
            'id': id,
            'kana': kana,
            'gloss': en,
            'kanji': [surface],
          },
      ],
    },
  ],
});

final String _grammar =
    File('$kTestCourseDir/jp_grammar.json').readAsStringSync();

Map<String, dynamic> _map(String text) =>
    json.decode(text) as Map<String, dynamic>;

LeanSheet _lean(String id, Iterable<(String, String, String, String)> words,
        {String prefix = 'up-'}) =>
    LeanDoc.fromJson({
      'sheets': [
        {
          'id': id,
          'title': 'Prices',
          'items': [
            for (final (word, surface, kana, en) in words)
              {
                'id': '$prefix$word',
                'kind': 'vocabulary',
                'surface': surface,
                'kana': kana,
                'en': en,
              },
          ],
          'examples': <Object>[],
          'patterns': <Object>[],
          'tables': <Object>[],
        },
      ],
    }).sheets.single;

final ItemCatalog _pairCourse =
    ItemCatalog.fromDocs(_map(_grammar), _map(_courseWords));

/// One sheet with a same-kana pair, and what the readers need about it.
class _Case {
  _Case(this.name, this.prefix, this.sheets, this.catalog, this.arrange);

  final String name;
  final String prefix;
  final List<LessonSheet> sheets;

  /// The account's catalog with the sheet's items.
  final ItemCatalog catalog;

  /// Makes the app's own course and ready-sheet reads give the sheet.
  final void Function() arrange;

  String get partner => '${prefix}expensive';
  String get merged => '${prefix}tall';
  String get plain => '${prefix}cheap';
  List<String> get ids => [partner, merged, plain];

  MergedWords get mergedWords => mergedWordsOf(sheets);

  /// The two words the lessons teach have left Learning on [on]. The merged-away word holds
  /// no state, since no lesson teaches it.
  Map<String, MasteryState> grown({int on = today}) => {
        for (final id in [partner, plain])
          id: MasteryState(
              itemId: id, status: MasteryStatus.waiting, leftLearningOn: on),
      };

  Map<String, MasteryState> mastered({int on = today}) => {
        for (final id in [partner, plain])
          id: MasteryState(
              itemId: id,
              status: MasteryStatus.mastered,
              leftLearningOn: on - 20,
              masteredOn: on,
              checks: kChecksToMaster),
      };

  /// Only the plain word has left Learning: the partner is still in it.
  Map<String, MasteryState> partnerLearning() => {
        ...grown(),
        partner: MasteryState(itemId: partner, status: MasteryStatus.learning),
      };

  SmallGoal skill({List<String>? items}) => SmallGoal(
        id: 'prices',
        bigGoalId: 'shop',
        canDo: canDo,
        itemIds: items ?? ids,
        startDay: today - 30,
        endDay: today + 30,
        milestoneDay: today + 28,
        keyPhrase: 'たかいです',
        successQuestions: const ['One?', 'Two?', 'Three?'],
      );

  GoalSnapshot goals({List<String>? items}) =>
      GoalSnapshot(bigGoals: const [_big], smallGoals: [skill(items: items)]);
}

const BigGoal _big = BigGoal(
  id: 'shop',
  why: 'To shop.',
  endState: 'A day at the shops.',
  startDay: today - 30,
  dueDay: today + 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
);

class _Goals extends GoalSource {
  const _Goals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// An account whose only material is its own sheets.
class _NoCourse extends FixtureCourseSource {
  const _NoCourse();

  @override
  Future<String> readFile(String name) =>
      Future<String>.error(const CourseNoMaterial());
}

late final List<_Case> cases;

Future<void> _makeCases() async {
  final ready = [ReadySheet(_lean('sheetA', _words))];
  final own =
      await withReadySheets(() async => const [], ready: () async => ready);
  final course = buildCourseSheets(JpLessonsDoc.fromJson(_map(_courseWords)),
      JpGrammarDoc.fromJson(_map(_grammar)));
  cases = [
    _Case('a course sheet', '', course, _pairCourse, () {
      LessonCatalog.useSourceForTest(
          FixtureCourseSource(files: {'jp_lessons.json': _courseWords}));
    }),
    _Case(
        'an uploaded sheet',
        'up-',
        own,
        withOwnSheetItems(
            ItemCatalog.fromDocs(
                _map(_grammar),
                _map(File('$kTestCourseDir/jp_lessons.json')
                    .readAsStringSync())),
            own), () {
      debugReadySheetLeanOverride = () async => ready;
    }),
  ];
}

/// The right answers that take [item] out of Learning on [lastDay], one tick a day.
List<Attempt> leaves(ItemDef item, int lastDay) => [
      for (final f in item.formats)
        for (var k = kFormatCreditsNeeded[f]! - 1; k >= 0; k--)
          () {
            final p = item.scoredProbes
                .firstWhere((p) => formatOfTemplate(p.template) == f);
            return Attempt(
              itemId: item.id,
              probeId: p.id,
              template: p.template,
              production: p.production,
              selfGraded: p.selfGraded,
              atUtc: at(lastDay - k).toUtc(),
              localDay: lastDay - k,
              grade: Grade.clear,
              rating: fsrsRatingFor(Grade.clear),
              hintLevel: 0,
              wasDue: true,
              source: Source.review,
              sessionId: 'test',
            );
          }(),
    ];

Future<JpStoreMemory> _storeWith(Map<String, MasteryState> states) async {
  final store = JpStoreMemory();
  for (final s in states.values) {
    await store.putMastery(s);
  }
  return store;
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await _settle(tester);
}

/// Lets the screen's loads finish.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> main() async {
  await _makeCases();

  setUpAll(holdHttpRequests);

  tearDown(() {
    debugReadySheetLeanOverride = null;
    LessonCatalog.useSourceForTest(const FixtureCourseSource());
  });

  group('the pairs', () {
    for (final c in cases) {
      test('${c.name} gives the merged-away id its partner', () {
        expect(c.mergedWords, {c.merged: c.partner});
        // The rule itself is unchanged: the lessons teach the partner, both meanings on it.
        final taught = [
          for (final s in c.sheets)
            for (final l in s.lessons)
              for (final i in l.items)
                if (i.kind == LessonItemKind.word) i
        ];
        expect([for (final i in taught) i.id], [c.partner, c.plain]);
        expect(taught.first.en, 'expensive${kMeaningJoin}tall');
      });
    }

    test('a course from lean records gives its pairs too', () {
      final sheets =
          buildLeanSheets(LeanDoc(sheets: [_lean('L08', _words, prefix: '')]));
      expect(mergedWordsOf(sheets), {'tall': 'expensive'});
    });

    test('two surfaces of one kana stay two words, so there is no pair', () {
      final sheets = buildLeanSheets(LeanDoc(sheets: [
        _lean('L08', const [
          ('bridge', '橋', 'はし', 'bridge'),
          ('chopsticks', '箸', 'はし', 'chopsticks'),
        ])
      ]));
      expect(mergedWordsOf(sheets), isEmpty);
    });

    test('an id another sheet still teaches is not merged away', () {
      final sheets = buildLeanSheets(LeanDoc(sheets: [
        _lean('L08', _words, prefix: ''),
        _lean('L09', [_words[1]], prefix: ''),
      ]));
      expect(sheets.first.mergedInto, {'tall': 'expensive'});
      expect(mergedWordsOf(sheets), isEmpty);
    });

    test('the course skill map keeps the pairs', () {
      final c = cases.first;
      expect(mergedWordsOf(withCourseSkills(c.sheets, [c.skill()])),
          c.mergedWords);
    });

    test('no sheets give no pair, and a failed load is reported once',
        () async {
      expect(mergedWordsOf(null), isEmpty);
      final caught = CaughtCapture();
      expect(
          await loadMergedWords(() async => throw StateError('off')), isEmpty);
      expect(caught.reports, hasLength(1));
    });
  });

  test('a merged-away id reads its partner, and any other id its own state',
      () {
    final c = cases.first;
    final mastery = c.partnerLearning();
    expect(goalItemState(c.merged, mastery, c.mergedWords), mastery[c.partner]);
    expect(goalItemState(c.plain, mastery, c.mergedWords), mastery[c.plain]);
    expect(goalItemState('odd', mastery, c.mergedWords), isNull);
  });

  for (final c in cases) {
    group('over ${c.name}', () {
      GoalTree tree(Map<String, MasteryState> mastery) =>
          goalTreeOf(_big, [c.skill()], mastery, mergedWords: c.mergedWords);

      test('the tree counts N of N and the skill is ready', () {
        final b = tree(c.grown()).branches.single;
        expect((b.past, b.total), (3, 3));
        expect(b.status, SkillStatus.ready);
      });

      test('while the partner is in Learning, neither word counts', () {
        final b = tree(c.partnerLearning()).branches.single;
        expect((b.past, b.total), (1, 3));
        expect(b.status, SkillStatus.growing);
      });

      test('the self-check opens, and its counts reach the end', () {
        final skill = c.skill();
        expect(
            selfAssessmentOpens(skill, [skill], c.grown(),
                mergedWords: c.mergedWords),
            isTrue);
        expect(
            notReadyLines(skill, [skill], c.grown(),
                mergedWords: c.mergedWords),
            isEmpty);
        expect(
            stillLearning(skill, c.partnerLearning(),
                mergedWords: c.mergedWords),
            2);

        // Only the partner has grown: the merged-away id counts with it, so the plain word
        // alone is still in Learning. Without the pairs, the merged-away id holds no state.
        final partnerGrown = {c.partner: c.grown()[c.partner]!};
        expect(
            stillLearning(skill, partnerGrown, mergedWords: c.mergedWords), 1);
        expect(stillLearning(skill, partnerGrown), 2);
        expect(
            notReadyLines(skill, [skill], partnerGrown,
                mergedWords: c.mergedWords),
            [kNotReadyLine, stillLearningLine(1)]);
        expect(notReadyLines(skill, [skill], partnerGrown),
            [kNotReadyLine, stillLearningLine(2)]);

        final units =
            unitsOf(_big, [skill], c.mastered(), mergedWords: c.mergedWords);
        expect(units, (soFar: 3, waiting: 0));
        final row = thenAndNowOf(_big, [skill], c.mastered(), const [],
                mergedWords: c.mergedWords)
            .single;
        expect((row.past, row.mastered, row.total), (3, 3, 3));
        final words = plusOneLines(skill,
                kindOf: (_) => ItemKind.word,
                mastery: c.mastered(),
                mergedWords: c.mergedWords)
            .first;
        expect(words.skill, CoreSkill.words);
        expect(words.label, startsWith('+3 '));
        expect(words.note, isNull);
      });

      test('already yours counts the merged-away id with its partner', () {
        final before = c.mastered(on: today - 40);
        expect(alreadyYours(c.skill(), before, mergedWords: c.mergedWords), 3);
        expect(alreadyYoursOf(c.ids, before, today, mergedWords: c.mergedWords),
            3);
      });

      test('the goal checks see every tool past Learning', () {
        String stretch(Map<String, MasteryState> mastery) =>
            smallGoalRuleChecks(
              canDo: canDo,
              toolIds: c.ids,
              known: (_) => true,
              leftLearning: leftLearningIn(mastery, c.mergedWords),
              today: today,
              endDay: today + 14,
              milestoneDay: today + 14,
              big: _big,
            ).firstWhere((k) => k.id == 'C4').message;
        expect(stretch(c.grown()),
            contains('Every tool is grown already. Add something new?'));
        expect(stretch(c.partnerLearning()),
            isNot(contains('Add something new?')));
      });

      test('the session end reads the skill as ready', () {
        final line = sessionMomentsOf(
                day: today,
                catalog: c.catalog,
                mastery: c.grown(),
                goals: c.goals(),
                mergedWords: c.mergedWords)
            .goalLine;
        expect(line, contains('3 of 3'));
        expect(line, contains('ready'));
      });

      group('the Today done card', () {
        final log = [
          for (final (id, day) in [(c.partner, today), (c.plain, today - 1)])
            ...leaves(c.catalog.byId(id)!, day)
        ];

        test('lists the skill as ready, and counts the word once', () {
          final m = lessonMovedOf(log, c.catalog.byId, today,
              goals: c.goals(), mergedWords: c.mergedWords);
          expect(m.ready, [canDo]);
          expect(m.leftLearning, 1);
          // It was ready yesterday already, so it is no news the day after.
          final next = lessonMovedOf(log, c.catalog.byId, today + 1,
              goals: c.goals(), mergedWords: c.mergedWords);
          expect(next.ready, isEmpty);
        });

        test('counts the partner for a skill that lists the merged id alone',
            () {
          final m = lessonMovedOf(log, c.catalog.byId, today,
              goals: c.goals(items: [c.merged, c.plain]),
              mergedWords: c.mergedWords);
          expect(m.onGoal, isTrue);
          expect(m.leftLearning, 1);
          expect(m.ready, [canDo]);
        });
      });

      testWidgets('the goal tree screen shows N of N and offers "I did it"',
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            GoalTreeWidget(
                goals: _Goals(c.goals()), store: store, catalog: c.catalog));
        expect(find.textContaining('3 of 3'), findsOneWidget);
        expect(
            find.byKey(const ValueKey('tree-did-it-prices')), findsOneWidget);
      });

      testWidgets('the skill detail screen shows N of N, each word in a check',
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            SkillDetailWidget(
                skillId: 'prices',
                goals: _Goals(c.goals()),
                store: store,
                catalog: c.catalog));
        expect(find.textContaining('3 of 3'), findsOneWidget);
        expect(find.byKey(const ValueKey('skill-i-did-it')), findsOneWidget);
        expect(find.text('$kSectionWaiting · 3'), findsOneWidget);
        expect(find.byKey(const ValueKey('skill-practice-now')), findsNothing);
      });

      testWidgets(
          'Practice them now asks the partner once, never the merged id',
          (tester) async {
        c.arrange();
        final store =
            (await tester.runAsync(() => _storeWith(c.partnerLearning())))!;
        await _pump(
            tester,
            SkillDetailWidget(
                skillId: 'prices',
                goals: _Goals(c.goals()),
                store: store,
                catalog: c.catalog,
                probeBuilder: (_, r) => Text('probe ${r.item.id}')));
        await tester.tap(find.byKey(const ValueKey('skill-practice-now')));
        await _settle(tester);
        await tester.pump(const Duration(seconds: 1));
        final session = tester
            .widget<PracticeSessionWidget>(find.byType(PracticeSessionWidget));
        expect([for (final i in session.items) i.id], [c.partner]);
      });

      testWidgets(
          "the partner's page names a skill that lists the merged id alone",
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            ItemDetailWidget(
                itemId: c.partner,
                goals: _Goals(c.goals(items: [c.merged])),
                store: store,
                catalog: c.catalog));
        expect(find.textContaining('Part of: $canDo'), findsOneWidget);
        // The merged-away word's own page still names it, and another word's page does not.
        List<String> skillsOf(String id) => [
              for (final s in openSkillsOf(id, c.goals(items: [c.merged]),
                  mergedWords: c.mergedWords))
                s.id
            ];
        expect(skillsOf(c.merged), ['prices']);
        expect(skillsOf(c.plain), isEmpty);
      });

      testWidgets(
          "the partner's page keeps that skill while a reload reads the lessons",
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        final goals = _Goals(c.goals(items: [c.merged]));
        Widget page(String itemId) => ItemDetailWidget(
            itemId: itemId, goals: goals, store: store, catalog: c.catalog);
        final line = find.textContaining('Part of: $canDo');
        await _pump(tester, page(c.partner));
        expect(line, findsOneWidget);

        // From here each read of the ready sheets waits, so no merged words load.
        final ready = debugReadySheetLeanOverride;
        final held = Completer<void>();
        var reads = 0;
        debugReadySheetLeanOverride = () async {
          reads++;
          await held.future;
          return ready == null ? const [] : await ready();
        };
        await tester.tap(line);
        await _settle(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(SkillDetailWidget), findsOneWidget);
        final before = reads;
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await _settle(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(SkillDetailWidget), findsNothing);
        expect(reads, greaterThan(before), reason: 'the page reloaded');
        expect(line, findsOneWidget);

        // The kept words still match by item: another word's page shows no such line.
        await _pump(tester, page(c.plain));
        expect(line, findsNothing);
        await _pump(tester, page(c.partner));
        expect(line, findsOneWidget);

        held.complete();
        await _settle(tester);
        expect(line, findsOneWidget);
      });

      testWidgets('the "I did it" screen opens its questions', (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            SelfAssessmentWidget(
                skillId: 'prices',
                goals: _Goals(c.goals()),
                store: store,
                catalog: c.catalog));
        expect(find.byKey(const ValueKey('ia-q0-yes')), findsOneWidget);
        expect(find.text(kNotReadyLine), findsNothing);
      });

      testWidgets('then and now counts N of N', (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            ThenAndNowWidget(
                goalId: 'shop', goals: _Goals(c.goals()), store: store));
        expect(find.textContaining('Now: 3 of 3'), findsOneWidget);
      });

      testWidgets("Today's main quest card names the skill as ready",
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        await _pump(
            tester,
            Scaffold(
                body: MainQuestCard(goals: _Goals(c.goals()), store: store)));
        expect(find.text(readyLine(canDo)), findsOneWidget);
      });

      testWidgets('the session end card reads the skill as ready',
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
        // One pattern outside the skill, so the answer moves none of its words.
        final asked = c.catalog.ofKind(ItemKind.grammar).first;
        await _pump(
            tester,
            Scaffold(
                body: SessionWidget(
                    plan: DayPlan(
                      day: today,
                      builtAtUtc: at(today).toUtc(),
                      entries: [
                        QueueEntry(
                            itemId: asked.id,
                            kind: asked.kind,
                            section: PlanSection.practice,
                            costSeconds: 10,
                            wasDue: true,
                            lesson: asked.lesson),
                      ],
                      daysMissed: 0,
                      targetSeconds: kTargetSeconds,
                      ceilingSeconds: kCeilingSeconds,
                      newSkip: NewSkip.none,
                      stretchOffer: false,
                      stretchEntries: const [],
                      catchUpOffer: false,
                      catchUpEntries: const [],
                    ),
                    store: store,
                    clock: FixedClock(at(today)),
                    catalog: c.catalog,
                    goals: _Goals(c.goals()),
                    probeBuilder: (_, r) {
                      final probe = r.item.scoredProbes.first;
                      return TextButton(
                          onPressed: () => r.onAnswer(DrillAnswer(
                              itemId: r.item.id,
                              probeId: probe.id,
                              template: probe.template,
                              production: probe.production,
                              selfGraded: probe.selfGraded,
                              grade: Grade.clear)),
                          child: const Text('answer clear'));
                    })));
        await tester.tap(find.text('answer clear'));
        await _settle(tester);
        await tester.tap(find.text('Next'));
        await _settle(tester);
        expect(find.textContaining('3 of 3'), findsOneWidget);
      });

      testWidgets("Today's done card lists the skill as ready", (tester) async {
        c.arrange();
        // Made in the real zone: a store made in the test's own zone never finishes a write
        // there.
        final store = (await tester.runAsync(() async {
          final store = JpStoreMemory();
          await seedFromLessons(today - 9, store, c.catalog,
              nowUtc: at(today - 9).toUtc());
          for (final id in [c.partner, c.plain]) {
            for (final a in leaves(c.catalog.byId(id)!, today)) {
              await store.recordAnswer(a,
                  item: c.catalog.byId(id), scheduler: const FsrsScheduler());
            }
          }
          final launch = await onLaunch(at(today), store, c.catalog);
          await store.putDay(launch.record!.copyWith(completed: true));
          return store;
        }))!;
        await _pump(
            tester,
            Scaffold(
                body: ListView(children: [
              TonightPanel(
                  store: store,
                  catalog: c.catalog,
                  clock: FixedClock(at(today)),
                  goals: _Goals(c.goals())),
            ])));
        expect(find.text(readyLine(canDo)), findsOneWidget);
      });
    });
  }

  // Daily practice (`buildPlan`) gives a goal place to the word that moves the skill.
  group('daily practice', () {
    MasteryState inLearning(String id) =>
        MasteryState(itemId: id, status: MasteryStatus.learning);

    /// The Practice part of today's plan, in order.
    Future<List<String>> practice(
        _Case c, List<String> skillItems, List<String> learning,
        {required bool withLessons}) async {
      final store =
          await _storeWith({for (final id in learning) id: inLearning(id)});
      final plan = await buildPlan(
          day: today,
          store: store,
          catalog: c.catalog,
          goals: c.goals(items: skillItems),
          clock: FixedClock(at(today)),
          lessons: withLessons ? c.sheets : null);
      return [
        for (final e in plan.entries)
          if (e.section == PlanSection.practice) e.itemId
      ];
    }

    for (final c in cases) {
      test(
          'over ${c.name}, the partner takes the goal place of a skill that '
          'lists the merged id alone', () async {
        final skill = [c.merged, c.plain];
        final learning = [c.partner, c.plain];
        expect(await practice(c, skill, learning, withLessons: true),
            [c.partner, c.plain]);
        // With no lesson cut there is no pair: the partner is no goal item, so it comes
        // after the goal's own word.
        expect(await practice(c, skill, learning, withLessons: false),
            [c.plain, c.partner]);
      });
    }

    // A course sheet only: the catalog holds no merged-away id of an uploaded sheet, so
    // practice can never ask it.
    test(
        'the partner comes before the merged-away word, which keeps no goal '
        'place', () async {
      final c = cases.first;
      final skill = [c.merged, c.partner, c.plain];
      final learning = [c.partner, c.merged];
      expect(await practice(c, skill, learning, withLessons: true),
          [c.partner, c.merged]);
      expect(await practice(c, skill, learning, withLessons: false),
          [c.merged, c.partner]);
    });
  });

  // The route passes no catalog, and the goal tree passes the course catalog, which holds no
  // item of an uploaded sheet. So each case runs over what those callers pass too.
  for (final c in cases) {
    for (final (passed, catalog) in [
      ('the full catalog', () => c.catalog),
      ('the course catalog', () => _pairCourse),
      ('no catalog', () => null),
    ]) {
      testWidgets(
          "over ${c.name} with $passed, a tap on the merged-away word's row "
          "opens the partner's page, and any other row opens its own",
          (tester) async {
        c.arrange();
        final store = (await tester.runAsync(() => _storeWith(c.mastered())))!;
        await _pump(
            tester,
            SkillDetailWidget(
                skillId: 'prices',
                goals: _Goals(c.goals()),
                store: store,
                catalog: catalog()));
        for (final (row, opened) in [
          (c.merged, c.partner),
          (c.partner, c.partner),
          (c.plain, c.plain),
        ]) {
          await tester.tap(find.byKey(ValueKey('skill-item-$row')));
          await _settle(tester);
          await tester.pump(const Duration(seconds: 1));
          final page = find.byType(ItemDetailWidget);
          expect(page, findsOneWidget, reason: 'the row of $row');
          expect(tester.widget<ItemDetailWidget>(page).itemId, opened,
              reason: 'the row of $row');
          expect(
              find.descendant(
                  of: page, matching: find.text(c.catalog.byId(opened)!.title)),
              findsWidgets,
              reason: 'the page of $opened shows its item');
          Navigator.of(tester.element(page)).pop();
          await _settle(tester);
          await tester.pump(const Duration(seconds: 1));
          expect(page, findsNothing);
        }
      });
    }
  }

  for (final (passed, catalog) in [
    ('the full catalog', () => cases.last.catalog),
    ('the course catalog', () => _pairCourse),
    ('no catalog', () => null),
  ]) {
    testWidgets(
        "over an uploaded sheet with $passed, the merged-away row shows the "
        "partner's label, not an id", (tester) async {
      final c = cases.last..arrange();
      final store = (await tester.runAsync(() => _storeWith(c.grown())))!;
      await _pump(
          tester,
          SkillDetailWidget(
              skillId: 'prices',
              goals: _Goals(c.goals()),
              store: store,
              catalog: catalog()));
      Finder inRow(String id, String text) => find.descendant(
          of: find.byKey(ValueKey('skill-item-$id')),
          matching: find.text(text));
      // An own-sheet word is titled by its written form.
      expect(inRow(c.merged, '高い'), findsOneWidget);
      expect(inRow(c.partner, '高い'), findsOneWidget);
      expect(inRow(c.plain, '安い'), findsOneWidget);
      for (final id in c.ids) {
        expect(find.text(id), findsNothing);
      }
      // The counts stay: both words of the pair count.
      expect(find.textContaining('3 of 3'), findsOneWidget);
      expect(find.text('$kSectionWaiting · 3'), findsOneWidget);
    });
  }

  // The route passes no catalog, so skill detail must add the uploaded words itself before
  // practice can ask one.
  for (final (account, source) in [
    ('with a course', const FixtureCourseSource()),
    ('with no course', const _NoCourse()),
  ]) {
    testWidgets(
        'over an uploaded sheet with no catalog, on an account $account, '
        'Practice them now asks the partner once', (tester) async {
      CaughtCapture();
      final c = cases.last..arrange();
      LessonCatalog.useSourceForTest(source);
      final store =
          (await tester.runAsync(() => _storeWith(c.partnerLearning())))!;
      await _pump(
          tester,
          SkillDetailWidget(
              skillId: 'prices',
              goals: _Goals(c.goals()),
              store: store,
              probeBuilder: (_, r) => Text('probe ${r.item.id}')));
      await tester.tap(find.byKey(const ValueKey('skill-practice-now')));
      await _settle(tester);
      await tester.pump(const Duration(seconds: 1));
      final session = tester
          .widget<PracticeSessionWidget>(find.byType(PracticeSessionWidget));
      expect([for (final i in session.items) i.id], [c.partner]);
      expect(find.text('probe ${c.partner}'), findsOneWidget);
    });
  }

  // The goal setup and the starter tree propose over the course catalog's own lesson sheets,
  // which hold no uploaded word.
  group('what the course proposes', () {
    test('a sheet whose taught words left Learning is not proposed again', () {
      final c = cases.first;
      List<String?> recommended(Map<String, MasteryState> mastery) => [
            for (final d in recommendSmallGoals(
                catalog: _pairCourse,
                today: today,
                leftLearning: leftLearningIn(mastery, c.mergedWords),
                max: 100))
              if (d.toolIds.contains(c.merged)) d.source
          ];
      expect(recommended(c.partnerLearning()), hasLength(1));
      expect(recommended(c.grown()), isEmpty);

      bool proposed(Map<String, MasteryState> mastery) => starterTree(
            big: _big,
            template: StarterTemplate.everydayTalk,
            catalog: _pairCourse,
            today: today,
            practiceDaysPerWeek: 7,
            leftLearning: leftLearningIn(mastery, c.mergedWords),
          ).any((s) => s.draft.toolIds.contains(c.merged));
      expect(proposed(c.partnerLearning()), isTrue);
      expect(proposed(c.grown()), isFalse);
    });

    testWidgets('the setup screen drops the sheet from its recommendations',
        (tester) async {
      final c = cases.first..arrange();
      Future<Finder> sheetIn(Map<String, MasteryState> mastery) async {
        final store = (await tester.runAsync(() => _storeWith(mastery)))!;
        await _pump(
            tester,
            GoalSetupWidget(
                key: UniqueKey(),
                goals: const _Goals(
                    GoalSnapshot(bigGoals: [_big], smallGoals: [])),
                store: store,
                catalog: _pairCourse,
                clock: FixedClock(at(today))));
        expect(find.byKey(const ValueKey('goal-own')), findsOneWidget);
        return find.textContaining('${goalLessonName(8, capital: true)} words');
      }

      expect(await sheetIn(c.partnerLearning()), findsOneWidget);
      expect(await sheetIn(c.grown()), findsNothing);
    });

    // No word has any state here, so only the open goal can hide the sheet.
    test('an open goal that lists either word of the pair covers both', () {
      final c = cases.first;
      expect(
          coveredByOpenGoals([c.merged, c.plain], mergedWords: c.mergedWords),
          {'expensive', 'tall', 'cheap'});
      expect(
          coveredByOpenGoals([c.partner, c.plain], mergedWords: c.mergedWords),
          {'expensive', 'tall', 'cheap'});
      expect(
          coveredByOpenGoals([c.plain], mergedWords: c.mergedWords), {'cheap'});
      expect(coveredByOpenGoals(const <String>[], mergedWords: c.mergedWords),
          isEmpty);
      // With no pair known, a goal covers the ids it lists and no other.
      expect(coveredByOpenGoals([c.merged, c.plain]), {'tall', 'cheap'});

      bool recommended(List<String> goalIds) => recommendSmallGoals(
              catalog: _pairCourse,
              today: today,
              leftLearning: leftLearningIn(const {}, c.mergedWords),
              inOpenGoals:
                  coveredByOpenGoals(goalIds, mergedWords: c.mergedWords),
              max: 100)
          .any((d) => d.toolIds.contains(c.partner));
      expect(recommended([c.merged, c.plain]), isFalse);
      expect(recommended([c.partner, c.plain]), isFalse);
      expect(recommended([c.plain]), isTrue);
      expect(recommended([c.merged]), isTrue);
      expect(recommended(const []), isTrue);
    });

    testWidgets(
        'the setup screen drops a sheet that an open goal covers through '
        'either word of the pair', (tester) async {
      final c = cases.first..arrange();
      final store = (await tester.runAsync(() => _storeWith(const {})))!;
      Future<Finder> sheetWith(List<String> items) async {
        await _pump(
            tester,
            GoalSetupWidget(
                key: UniqueKey(),
                goals: _Goals(c.goals(items: items)),
                store: store,
                catalog: _pairCourse,
                clock: FixedClock(at(today))));
        expect(find.byKey(const ValueKey('goal-own')), findsOneWidget);
        return find.textContaining('${goalLessonName(8, capital: true)} words');
      }

      expect(await sheetWith([c.merged, c.plain]), findsNothing);
      expect(await sheetWith([c.partner, c.plain]), findsNothing);
      expect(await sheetWith([c.plain]), findsOneWidget);
    });

    test('an unmet pair needs the same new items a day as one word', () {
      final c = cases.first;
      double perDay(List<String> goalIds, List<String> draftIds,
              {MergedWords? mergedWords}) =>
          newPerDayNeeded([c.skill(items: goalIds)],
              known: (_) => false,
              today: today,
              draft: (toolIds: draftIds, endDay: today + 30),
              mergedWords: mergedWords ?? c.mergedWords);

      // The goal ends in 30 days too, so one word is 1/30 a day.
      final oneWord = perDay([c.partner], const []);
      expect(oneWord, closeTo(1 / 30, 1e-9));
      expect(perDay([c.merged], [c.partner]), oneWord);
      expect(perDay([c.partner], [c.merged]), oneWord);
      expect(perDay([c.partner, c.merged], const []), oneWord);
      // A word outside the pair still counts, and with no pair known each id counts.
      expect(perDay([c.merged], [c.partner, c.plain]), closeTo(2 / 30, 1e-9));
      expect(perDay([c.merged], [c.partner], mergedWords: const {}),
          closeTo(2 / 30, 1e-9));
    });

    testWidgets('the setup screen warns by the pair, not by its two words',
        (tester) async {
      final c = cases.first..arrange();
      final store = (await tester.runAsync(() => _storeWith(const {})))!;
      final span = recommendSmallGoals(
                  catalog: _pairCourse,
                  today: today,
                  leftLearning: (_) => false,
                  max: 100)
              .firstWhere((d) => d.toolIds.contains(c.partner))
              .endDay -
          today;

      /// The warning at the summary of the sheet's goal, beside an open goal of [others] new
      /// words that ends after twice the span.
      Future<Finder> warningWith(int others) async {
        final open = c.skill(items: [
          for (var i = 0; i < others; i++) 'other$i'
        ]).copyWith(endDay: today + 2 * span);
        await _pump(
            tester,
            GoalSetupWidget(
                key: UniqueKey(),
                goals: _Goals(
                    GoalSnapshot(bigGoals: const [_big], smallGoals: [open])),
                store: store,
                catalog: _pairCourse,
                clock: FixedClock(at(today))));
        await tester.tap(
            find.textContaining('${goalLessonName(8, capital: true)} words'));
        await _settle(tester);
        for (var step = 0; step < kGoalSummaryStep - 1; step++) {
          await tester.tap(find.byKey(const ValueKey('goal-next')));
          await _settle(tester);
        }
        expect(find.byKey(const ValueKey('goal-check-C4')), findsOneWidget);
        return find.byKey(const ValueKey('goal-pace-warning'));
      }

      // The sheet adds two words over the span. This open goal leaves room for two words
      // and a half, so a third word would pass the limit.
      final room = 2 * span * kNewPerDay - 5;
      expect(await warningWith(room), findsNothing);
      expect(await warningWith(room + 2), findsOneWidget);
    });

    testWidgets('the setup screen counts the merged-away word as known',
        (tester) async {
      final c = cases.first..arrange();
      final store =
          (await tester.runAsync(() => _storeWith(c.partnerLearning())))!;
      await _pump(
          tester,
          GoalSetupWidget(
              goals:
                  const _Goals(GoalSnapshot(bigGoals: [_big], smallGoals: [])),
              store: store,
              catalog: _pairCourse,
              clock: FixedClock(at(today))));
      await tester.tap(
          find.textContaining('${goalLessonName(8, capital: true)} words'));
      await _settle(tester);
      expect(find.byKey(const ValueKey('goal-tools')), findsOneWidget);
      for (var step = 0; step < kGoalSummaryStep - 1; step++) {
        await tester.tap(find.byKey(const ValueKey('goal-next')));
        await _settle(tester);
      }

      // The pace line of C4 counts the tools the learner has met. The partner is in
      // Learning, so the word that joined it is met too.
      final pace = find.descendant(
          of: find.byKey(const ValueKey('goal-check-C4')),
          matching: find.byType(Text));
      expect(tester.widget<Text>(pace).data,
          contains(' ${c.ids.length} of ${c.ids.length} '));
    });
  });

  group('the lesson on raw id goal reads', () {
    const slug = 'the-merged-word-alias-reaches-state-reads-only-so-raw-id-'
        'goal-membership-reads-still-miss-the-partner';
    // A site bullet reads "- `name` in `path`. ...".
    final bullet = RegExp(r'^- `(\w+)` in `([^`]+)`', multiLine: true);

    test('names no site as still open', () {
      final text = lessonFile(slug).readAsStringSync();
      expect(text, isNot(contains('still compare')));
      expect(text, isNot(contains('omits a "Part of" line')));
      expect(text, isNot(contains('can count a merged-away word')));
      expect(text, isNot(contains('does not hide the partner')));
    });

    test('each site it calls fixed takes the merged words', () {
      final sites =
          bullet.allMatches(lessonFile(slug).readAsStringSync()).toList();
      expect({for (final m in sites) m[1]},
          {'studiedMove', 'coveredByOpenGoals', 'openSkillsOf'});
      for (final m in sites) {
        final code = File(m[2]!).readAsStringSync();
        // The declaration, from the name to the end of its parameter list.
        final declared = RegExp('\\b${m[1]}\\([^)]*\\)[^;{=]*(=>|\\{)')
            .allMatches(code)
            .map((d) => d[0]!);
        expect(declared.where((d) => d.contains('mergedWords')), isNotEmpty,
            reason: '${m[1]} in ${m[2]}');
      }
    });

    test('says the Studied notice gives the goal place to the partner', () {
      final site = lessonFile(slug)
          .readAsLinesSync()
          .singleWhere((l) => l.startsWith('- `studiedMove` in '));
      expect(site, contains('gives its goal place to the partner'));
    });

    // The widget case over an uploaded sheet proves the row. This case holds the lesson to it.
    test('says the uploaded merged-away row is fixed, and names live code', () {
      final text = lessonFile(slug).readAsStringSync();
      expect(text, isNot(contains('shows the raw id')));
      expect(text, isNot(contains('takes no tap')));
      expect(text, isNot(contains('is a separate defect')));
      final line = text.split('\n').singleWhere(
          (l) => l.startsWith('Its row on the skill page '),
          orElse: () => '');
      expect(line, contains("shows the partner's label"));
      expect(line, contains("opens the partner's page"));
      final named = RegExp(r'`([^`]+)`').allMatches(line).map((m) => m[1]!);
      final path = named.singleWhere((n) => n.endsWith('.dart'));
      final code = File(path).readAsStringSync();
      final names = named.where((n) => n != path).toSet();
      expect(names, {'_itemOf', '_addOwnSheets'});
      for (final name in names) {
        expect(RegExp('\\b$name\\(').hasMatch(code), isTrue,
            reason: '$name in $path');
      }
    });
  });

  // The widget case "the partner's page ..." above proves the behavior. This case holds the
  // doc row to it.
  test('the Item page row of the lessons doc names the merged-word case', () {
    final row = File('docs/japanese-lessons.md')
        .readAsLinesSync()
        .singleWhere((l) => l.startsWith('| Item page |'));
    final partOf = RegExp(r'"Part of: [^"]*" links [^.]*\.').firstMatch(row);
    expect(partOf, isNotNull, reason: 'the row has no "Part of" sentence');
    expect(partOf![0], contains('a word a lesson merged into it'));
  });
}
