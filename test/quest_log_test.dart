// Tests for the quest log (design update plan 2026-12-06, Task 7, End state 5; board
// MTQuestLog): the core skills panel on All goals shows a bar per skill in its real units, adds
// Kanji, and gives each skill a "Next: …" line. Words and Grammar read as Mastered and studied
// (spec docs/learning-and-mastery-pathways.md, "Points"). Listening and Conversation read as
// N of 10. The quest list keeps the main goal first, and the core skills sit above it (plan
// 2026-12-26 two trees and design gaps, Task 2.2, #641, PIN-4).
//
// The page is titled Progress (plan 2026-12-16-sheet-upload-and-extraction, Task 14, #491,
// D14), and keeps its goal list, Core skills and Study record. Studied counts the items past
// Seed (#488, D15), as Home's Little tree card counts them (garden_counts_test.dart). These
// tests read what the panel shows. The goals and items are made up (D4).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/quiet_room_controls.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

BigGoal big(String id,
        {int due = 100,
        GoalStatus status = GoalStatus.active,
        required String endState}) =>
    BigGoal(
      id: id,
      why: 'Why $id.',
      endState: endState,
      startDay: 1,
      dueDay: due,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      status: status,
    );

/// A made-up course: three words on lesson 1.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    {
      'lesson': 1,
      'items': [
        {'id': 'mizu', 'kana': 'みず', 'gloss': 'water'},
        {'id': 'ocha', 'kana': 'おちゃ', 'gloss': 'tea'},
        {'id': 'pan', 'kana': 'ぱん', 'gloss': 'bread'},
      ],
    },
  ],
});

/// The main goal is due last, so a sort by due day alone would put it at the bottom.
GoalSnapshot goals() => GoalSnapshot(bigGoals: [
      big('exam', due: 20, status: GoalStatus.paused, endState: 'An exam.'),
      big('trip', due: 30, status: GoalStatus.dropped, endState: 'A trip.'),
      big('coffee', due: 90, endState: 'Coffee with Takako-san.'),
    ], smallGoals: const []);

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump();
}

const skills = CoreSkills(
  words: SheetCount(mastered: 4, studied: 547, total: 632),
  grammar: SheetCount(mastered: 1, studied: 30, total: 80),
  listening: SkillLevel(units: 210, level: 6, name: 'slow, clear talk'),
  conversation: SkillLevel(units: 0, level: 0, name: kNotStarted),
);

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  setUpAll(holdHttpRequests);

  group('the rows the panel reads, pure', () {
    test('five skills in the board order, Kanji included', () {
      expect([
        for (final r in coreSkillRows(skills)) r.skill
      ], [
        CoreSkill.words,
        CoreSkill.kanji,
        CoreSkill.grammar,
        CoreSkill.listening,
        CoreSkill.conversation,
      ]);
    });

    test('the course has no kanji items, so Kanji counts nothing', () {
      final s = coreSkillsOf(
        items: catalog.items,
        mastery: {
          for (final i in catalog.items)
            i.id: MasteryState(itemId: i.id, status: MasteryStatus.learning)
        },
      );
      expect(catalog.items.where((i) => i.kind == ItemKind.word), hasLength(3));
      expect((s.kanji.mastered, s.kanji.studied, s.kanji.total), (0, 0, 0));
      // The Words count is untouched by the panel.
      expect((s.words.mastered, s.words.studied, s.words.total), (0, 3, 3));
    });

    test('Words and Grammar read as Mastered and studied, with two fills', () {
      final rows = {for (final r in coreSkillRows(skills)) r.skill: r};
      final w = rows[CoreSkill.words]!;
      expect(w.value, '4 Mastered · 547 of 632 studied');
      expect(w.mastered, closeTo(4 / 632, 1e-9));
      expect(w.studied, closeTo(547 / 632, 1e-9));
      final g = rows[CoreSkill.grammar]!;
      expect(g.value, '1 Mastered · 30 of 80 studied');
    });

    test('Listening and Conversation read as N of 10', () {
      final rows = {for (final r in coreSkillRows(skills)) r.skill: r};
      final l = rows[CoreSkill.listening]!;
      expect(l.value, '6 of 10 · slow, clear talk');
      expect(l.mastered, closeTo(0.6, 1e-9));
      expect(rows[CoreSkill.conversation]!.value, '0 of 10 · $kNotStarted');
      expect(rows[CoreSkill.conversation]!.mastered, 0);
    });

    test('an empty sheet count draws an empty bar and says so', () {
      final k =
          coreSkillRows(skills).firstWhere((r) => r.skill == CoreSkill.kanji);
      expect(k.value, 'None on your sheets yet');
      expect((k.mastered, k.studied), (0.0, 0.0));
      expect(k.next, 'Next: load a sheet with kanji');
    });
  });

  group('the Next line', () {
    test('Words: the studied items on the way to Mastered come first', () {
      expect(
          sheetNext(const SheetCount(mastered: 4, studied: 547, total: 632),
              'word', 'words'),
          'Next: 543 studied words on the way to Mastered');
      expect(
          sheetNext(const SheetCount(mastered: 0, studied: 1, total: 3),
              'pattern', 'patterns'),
          'Next: 1 studied pattern on the way to Mastered');
    });

    test('with every studied item Mastered, it points at the unstudied ones',
        () {
      expect(
          sheetNext(const SheetCount(mastered: 2, studied: 2, total: 5), 'word',
              'words'),
          'Next: study a lesson for 3 more words');
      expect(
          sheetNext(const SheetCount(mastered: 4, studied: 4, total: 4), 'word',
              'words'),
          'Next: every word on your sheets is Mastered');
    });

    test('a Mastered item does not hide a studied one', () {
      // Studied counts the items past Seed (#488). mizu on lesson 1 is in Learning, not yet
      // Mastered. ocha on lesson 2 reached Mastered as a goal item.
      final twoLessons = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': [
          {
            'lesson': 1,
            'items': [
              {'id': 'mizu', 'kana': 'みず', 'gloss': 'water'},
            ],
          },
          {
            'lesson': 2,
            'items': [
              {'id': 'ocha', 'kana': 'おちゃ', 'gloss': 'tea'},
            ],
          },
        ],
      });
      MasteryState mastered(String id) => MasteryState(
          itemId: id,
          status: MasteryStatus.mastered,
          masteredOn: 40,
          leftLearningOn: 20,
          checks: 3);
      const learning =
          MasteryState(itemId: 'mizu', status: MasteryStatus.learning);
      final s = coreSkillsOf(
        items: twoLessons.items,
        mastery: {'mizu': learning, 'ocha': mastered('ocha')},
      );
      expect((s.words.mastered, s.words.studied, s.words.total), (1, 2, 2));
      expect(s.words.waiting, 1);
      expect(sheetNext(s.words, 'word', 'words'),
          'Next: 1 studied word on the way to Mastered');

      // Both are Mastered. Nothing is left to learn, so the line must not ask for a lesson.
      final all = coreSkillsOf(
        items: twoLessons.items,
        mastery: {'mizu': mastered('mizu'), 'ocha': mastered('ocha')},
      );
      expect(
          (all.words.mastered, all.words.studied, all.words.total), (2, 2, 2));
      expect(all.words.waiting, 0);
      expect(sheetNext(all.words, 'word', 'words'),
          'Next: every word on your sheets is Mastered');

      // mizu is still at Seed and ocha is Mastered: mizu alone is left to study.
      final none = coreSkillsOf(
        items: twoLessons.items,
        mastery: {'ocha': mastered('ocha')},
      );
      expect((none.words.mastered, none.words.studied, none.words.total),
          (1, 1, 2));
      expect(none.words.waiting, 0);
      expect(sheetNext(none.words, 'word', 'words'),
          'Next: study a lesson for 1 more word');
    });

    test('a hand-made count with no waiting reads studied less Mastered', () {
      expect(
          const SheetCount(mastered: 4, studied: 547, total: 632).waiting, 543);
      expect(const SheetCount(mastered: 5, studied: 2, total: 9).waiting, 0);
    });

    test('a hand-made count with more Mastered than studied leaves them out',
        () {
      // 9 on the sheets, 5 Mastered, none waiting: 4 are left to study, not 9 less 2.
      expect(
          sheetNext(const SheetCount(mastered: 5, studied: 2, total: 9), 'word',
              'words'),
          'Next: study a lesson for 4 more words');
      expect(
          sheetNext(const SheetCount(mastered: 9, studied: 2, total: 9), 'word',
              'words'),
          'Next: every word on your sheets is Mastered');
    });

    test('a level skill names the units to the next level', () {
      expect(
          levelNext(levelOf(0, kConversationLevels), kConversationLevels,
              'can-do', 'can-dos'),
          'Next: 1 more can-do for a first exchange');
      expect(
          levelNext(
              levelOf(210, kListeningLevels),
              kListeningLevels,
              'Mastered item with a hear card',
              'Mastered items with a hear card'),
          'Next: 90 more Mastered items with a hear card for everyday talk, slowly');
      expect(
          levelNext(
              levelOf(9999, kListeningLevels), kListeningLevels, 'x', 'xs'),
          'Next: you are at the top level');
    });

    test('every row has a Next line', () {
      for (final r in coreSkillRows(skills)) {
        expect(r.next, startsWith('Next: '), reason: r.skill.name);
      }
    });
  });

  group('the quest log', () {
    testWidgets('shows a bar and a Next line per core skill, Kanji included',
        (tester) async {
      final store = JpStoreMemory();
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(goals()), store: store, catalog: catalog));

      expect(find.byKey(const ValueKey('core-skills')), findsOneWidget);
      final rows = [
        for (final s in CoreSkill.values) find.byKey(ValueKey('core-${s.name}'))
      ];
      for (final r in rows) {
        expect(r, findsOneWidget);
      }
      // Words, Kanji, Grammar, Listening, Conversation, top to bottom.
      final ys = [for (final r in rows) tester.getTopLeft(r).dy];
      expect(ys, [...ys]..sort());

      for (final s in CoreSkill.values) {
        expect(find.byKey(ValueKey('core-bar-${s.name}')), findsOneWidget,
            reason: s.name);
        expect(textOf(tester, 'core-next-${s.name}'), startsWith('Next: '),
            reason: s.name);
      }
      expect(find.text('Kanji'), findsOneWidget);
      expect(textOf(tester, 'core-value-words'), '0 Mastered · 0 of 3 studied');
      expect(textOf(tester, 'core-value-listening'), '0 of 10 · $kNotStarted');
      expect(
          textOf(tester, 'core-value-conversation'), '0 of 10 · $kNotStarted');
      expect(textOf(tester, 'core-value-kanji'), 'None on your sheets yet');
    });

    testWidgets('a Mastered word fills the Words bar', (tester) async {
      final store = JpStoreMemory();
      final id = catalog.items.first.id;
      await tester.runAsync(() => store.putMastery(MasteryState(
          itemId: id,
          status: MasteryStatus.mastered,
          leftLearningOn: 10,
          masteredOn: 30,
          checks: 3)));
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(goals()), store: store, catalog: catalog));

      // A Mastered word is past Seed, so it is studied too (#488).
      expect(textOf(tester, 'core-value-words'), '1 Mastered · 1 of 3 studied');
      final bar =
          tester.getSemantics(find.byKey(const ValueKey('core-bar-words')));
      expect(bar.label, contains('1 Mastered'));
      // The Mastered word is not left to study.
      expect(textOf(tester, 'core-next-words'),
          'Next: study a lesson for 2 more words');

      // The fills are a share of the full track: Mastered is 1 of 3, studied is 1 of 3.
      final track = find.byKey(const ValueKey('core-bar-words'));
      final fills = find.descendant(
          of: track, matching: find.byType(FractionallySizedBox));
      final trackWidth = tester.getSize(track).width;
      expect(trackWidth,
          tester.getSize(find.byKey(const ValueKey('core-words'))).width);
      expect([for (final e in fills.evaluate()) e.size!.width],
          [closeTo(trackWidth / 3, 1e-6), closeTo(trackWidth / 3, 1e-6)]);
    });

    testWidgets('every bar draws a full-width track, the empty ones included',
        (tester) async {
      // Kanji has no items and Conversation is at level 0, so both fills are empty. Words is
      // partly filled and Listening is the widest fill. The track must not follow the fill.
      await pumpScreen(
          tester,
          const Scaffold(
              body: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 40),
                  child: CoreSkillBars(skills: skills))));

      // The oracle is the row the bar sits in, which the stretched panel column lays out.
      const rowWidth = 1000.0 - 2 * 40;
      for (final s in CoreSkill.values) {
        final row = tester.getSize(find.byKey(ValueKey('core-${s.name}')));
        final bar = tester.getSize(find.byKey(ValueKey('core-bar-${s.name}')));
        expect(row.width, rowWidth, reason: s.name);
        expect(bar.width, rowWidth, reason: s.name);
        expect(bar.height, 6, reason: s.name);
      }
      final rows = {for (final r in coreSkillRows(skills)) r.skill: r};
      expect(rows[CoreSkill.kanji]!.studied, 0);
      expect(rows[CoreSkill.conversation]!.studied, 0);
      expect(rows[CoreSkill.words]!.studied, inExclusiveRange(0, 1));
    });

    testWidgets('keeps the main goal first, above the other goals',
        (tester) async {
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(goals()),
              store: JpStoreMemory(),
              catalog: catalog));

      final main = find.byKey(const ValueKey('goal-main'));
      expect(
          find.descendant(
              of: main, matching: find.text('Coffee with Takako-san.')),
          findsOneWidget);
      final mainY = tester.getTopLeft(main).dy;
      for (final id in ['exam', 'trip']) {
        expect(tester.getTopLeft(find.byKey(ValueKey('goal-row-$id'))).dy,
            greaterThan(mainY),
            reason: id);
      }
      // The core skills sit above Main goal and the other goals (#641, PIN-4), and the
      // headings stay.
      final coreY =
          tester.getTopLeft(find.byKey(const ValueKey('core-skills'))).dy;
      expect(coreY, lessThan(mainY));
      expect(
          coreY,
          lessThan(
              tester.getTopLeft(find.byKey(const ValueKey('goal-others'))).dy));
      for (final heading in ['Core skills', 'Main goal', 'Other goals']) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      expect(tester.getTopLeft(find.text('Core skills')).dy,
          lessThan(tester.getTopLeft(find.text('Main goal')).dy));
    });
  });

  // Plan 2026-12-09 starter tree, Task 5, End state 6: the quest log wears the shared Quiet
  // Room controls, its title reads as a Quiet Room heading, and as the Progress tab page it
  // shows no back arrow.
  group('the quest log, in Quiet Room controls', () {
    final blue = ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2962FF)));

    Future<void> pumpLog(WidgetTester tester, GoalSource source,
        {ThemeData? theme}) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          theme: theme ?? blue,
          home: AllGoalsWidget(
              goals: source, store: JpStoreMemory(), catalog: catalog)));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();
    }

    Color? colorOf(WidgetTester tester, String label) => tester
        .widget<RichText>(find.descendant(
            of: find.text(label), matching: find.byType(RichText)))
        .text
        .style
        ?.color;

    testWidgets(
        'the page is titled Progress and keeps its goal list, Core skills and '
        'Study record (#491, D14)', (tester) async {
      await pumpLog(tester, FakeGoals(goals()));
      expect(kQuestLogTitle, 'Progress');
      final title = find.byKey(const ValueKey('goals-title'));
      expect(find.descendant(of: title, matching: find.text('Progress')),
          findsOneWidget);
      expect(find.descendant(of: title, matching: find.text('Goals')),
          findsNothing);
      expect(find.byKey(const ValueKey('goal-main')), findsOneWidget,
          reason: 'the goal list stays');
      expect(find.text('Other goals'), findsOneWidget);
      expect(find.text('Core skills'), findsOneWidget);
      expect(find.byKey(const ValueKey('core-skills')), findsOneWidget);
      expect(find.byKey(const ValueKey('goals-study-record')), findsOneWidget);
    });

    testWidgets('the title is a Quiet Room heading', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpLog(tester, FakeGoals(goals()));
      final title = find.byKey(const ValueKey('goals-title'));
      expect(tester.widget(title), isA<QrHeading>());
      expect(find.descendant(of: title, matching: find.text(kQuestLogTitle)),
          findsOneWidget);
      // The nav bar names its Progress tab too, so the title is read inside its heading.
      final words =
          find.descendant(of: title, matching: find.text(kQuestLogTitle));
      final text = tester.widget<Text>(words);
      expect(text.style?.fontFamily, contains('Fraunces'));
      expect(tester.getSemantics(words), containsSemantics(isHeader: true));
      handle.dispose();
    });

    for (final (name, theme, QuietRoomTokens t) in [
      ('Daylight', null, const DaylightTokens()),
      (
        'Nightfall',
        ThemeData(
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2962FF),
                brightness: Brightness.dark)),
        const NightfallTokens()
      ),
    ]) {
      testWidgets(
          '"Set a big goal" and "Study record" draw no theme blue in $name',
          (tester) async {
        await pumpLog(tester, FakeGoals(goals()), theme: theme);
        final primary = (theme ?? blue).colorScheme.primary;
        final setBig = find.byKey(const ValueKey('goal-set-big'));
        expect(tester.widget(setBig), isA<QrSecondaryButton>());
        expect(colorOf(tester, 'Set a big goal'), t.ink);
        expect(colorOf(tester, 'Set a big goal'), isNot(primary));

        final record = find.byKey(const ValueKey('goals-study-record'));
        expect(tester.widget(record), isA<QrQuietLink>());
        expect(colorOf(tester, 'Study record'), t.inkMuted);
        expect(colorOf(tester, 'Study record'), isNot(primary));
      });
    }

    testWidgets('shows no back arrow, loaded or loading', (tester) async {
      await pumpLog(tester, FakeGoals(goals()));
      expect(find.byKey(const ValueKey('goal-main')), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);

      // A source that never answers holds the screen on its loading state.
      await pumpLog(tester, const _NeverGoals());
      expect(find.byKey(const ValueKey('goal-main')), findsNothing);
      expect(find.byTooltip('Back'), findsNothing);
    });

    testWidgets('with no goals it still shows no back arrow', (tester) async {
      await pumpLog(tester, const FakeGoals(GoalSnapshot.empty));
      expect(find.byTooltip('Back'), findsNothing);
      expect(tester.widget(find.byKey(const ValueKey('goal-set-big'))),
          isA<QrSecondaryButton>());
    });
  });
}

/// A goal source whose load never ends.
class _NeverGoals extends GoalSource {
  const _NeverGoals();

  @override
  Future<GoalSnapshot> load() => Completer<GoalSnapshot>().future;
}
