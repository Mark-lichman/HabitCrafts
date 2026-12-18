// The starter tree screen (plan 2026-12-09 starter tree, Task 8, End state 2, D2).
//
// Step 1 picks a template. Step 2 shows the proposed tree as the quest tree draws it: each
// skill's can-do, tools, key phrase and dates, with a remove and an edit control. Removing a
// skill also removes it from the gates of later skills, and moves the later skills up to close
// the gap. A near due day says how many skills it left out and offers a later due day, which
// Save saves to the big goal (onboarding plan 2026-12-11, Task 12, #397). Nothing saves until
// Save, and Save writes every kept skill with its gate in one batch. The saved tree then
// shows the gated skills as locked. The quest tree offers "Build a starter tree": a primary button on a goal
// with no skills, a quiet link on a goal with skills.
//
// The course and goals are made up (D4).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart'
    show SmallGoalDraft, dayLabel;
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree_widget.dart';
import 'package:habit_craft/quiet_room/quiet_room_controls.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

final clock = FixedClock(DateTime(2026, 12, 10, 12));
int get today => clock.today();

/// Four word lessons, three kana words each.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    for (final (l, tail) in const [(1, 'あ'), (2, 'い'), (3, 'う'), (4, 'え')])
      {
        'lesson': l,
        'items': [
          for (final k in const ['か', 'き', 'く'])
            {'id': '$k$tail', 'kana': '$k$tail', 'gloss': 'thing $l $k'},
        ],
      },
  ],
});

BigGoal goal(
        {String id = 'five',
        GoalStatus status = GoalStatus.active,
        int? dueDay}) =>
    BigGoal(
      id: id,
      why: 'Because I want to.',
      endState: 'Speak like a 5-year-old.',
      startDay: today,
      dueDay: dueDay ?? today + 400,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      status: status,
      practiceDaysPerWeek: 5,
      sizeEstimate: 100,
    );

/// The Everyday talk tree of the made-up course: words-1, then words-2 gated on it, and so on.
List<StarterSkill> everyday() => starterTree(
      big: goal(),
      template: StarterTemplate.everydayTalk,
      catalog: catalog,
      today: today,
      practiceDaysPerWeek: 5,
      leftLearning: (_) => false,
    );

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await settle(tester);
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await settle(tester);
}

/// The screen over a goal store on a made-up account holding [big] and [smallGoals].
Future<(GoalStore, JpStoreMemory)> account(WidgetTester tester,
    {BigGoal? big, List<SmallGoal> smallGoals = const []}) async {
  final store = GoalStore(firestore: FakeFirebaseFirestore(), uid: 'learner-1');
  await tester.runAsync(() async {
    await store.saveBigGoal(big ?? goal());
    for (final s in smallGoals) {
      await store.saveSmallGoal(s);
    }
  });
  return (store, JpStoreMemory());
}

Finder card(String key) => find.byKey(ValueKey('starter-card-$key'));

Finder inCard(String key, Finder f) =>
    find.descendant(of: card(key), matching: f);

int _ids = 0;
String nextId() => 'st-${++_ids}';

void main() {
  setUpAll(holdHttpRequests);
  setUp(() => _ids = 0);

  group('the pure review edits', () {
    test('removing a skill drops it from the gates of later skills', () {
      final tree = everyday();
      expect([for (final s in tree) s.key],
          ['words-1', 'words-2', 'words-3', 'words-4']);
      final kept = removeStarterSkill(tree, 'words-2', today: today);
      expect([for (final s in kept) s.key], ['words-1', 'words-3', 'words-4']);
      expect(kept[1].gate, isEmpty);
      expect(kept[2].gate, ['words-3']);
    });

    test('removing the first skill moves the later skills up to today (#397)',
        () {
      final tree = everyday();
      final kept = removeStarterSkill(tree, 'words-1', today: today);
      expect([for (final s in kept) s.key], ['words-2', 'words-3', 'words-4']);
      expect(kept.first.startDay, today);
      for (var i = 1; i < kept.length; i++) {
        expect(kept[i].startDay, kept[i - 1].draft.endDay, reason: kept[i].key);
      }
      for (final s in kept) {
        final before = tree.singleWhere((b) => b.key == s.key);
        expect(
            s.draft.endDay - s.startDay, before.draft.endDay - before.startDay,
            reason: '${s.key} keeps its span');
        expect(s.draft.milestoneDay, s.draft.endDay, reason: s.key);
        expect(s.startDay, lessThan(before.startDay), reason: s.key);
      }
    });

    test('removing a middle skill closes the gap after it (#397)', () {
      final tree = everyday();
      final kept = removeStarterSkill(tree, 'words-2', today: today);
      expect(kept.first.startDay, tree.first.startDay);
      expect(kept.first.draft.endDay, tree.first.draft.endDay);
      expect(kept[1].startDay, tree.first.draft.endDay);
      expect(kept[2].startDay, kept[1].draft.endDay);
    });

    test('a skill gated on an open skill stays after it ends (#397)', () {
      final tree = [
        for (final s in everyday())
          s.key == 'words-3'
              ? StarterSkill(
                  key: s.key,
                  draft: s.draft
                      .copyWith(endDay: today + 74, milestoneDay: today + 74),
                  startDay: today + 60,
                  roots: s.roots,
                  gate: const ['words-2', 'old'])
              : s,
      ];
      final kept = removeStarterSkill(tree, 'words-2',
          today: today, openEnds: {'old': today + 50});
      final w3 = kept.singleWhere((s) => s.key == 'words-3');
      expect(w3.gate, ['old']);
      expect(w3.startDay, today + 51);
      expect(w3.draft.endDay, today + 65);
      // An unknown gate holds a skill where it was.
      final stray = removeStarterSkill(tree, 'words-2', today: today);
      expect(stray.singleWhere((s) => s.key == 'words-3').startDay, today + 60);
    });

    test(
        'a proposal leaves out each removed key, drops it from gates, and '
        'ignores a key the tree lacks (Task 25)', () {
      StarterProposal propose(int dueDay, Set<String> removed) =>
          proposeStarterTree(
            big: goal(dueDay: dueDay),
            template: StarterTemplate.everydayTalk,
            catalog: catalog,
            today: today,
            practiceDaysPerWeek: 5,
            leftLearning: (_) => false,
            removed: removed,
          );
      final full = everyday();
      final kept = removeStarterSkill(full, 'words-2', today: today);
      final p = propose(today + 30, const {'words-2'});
      expect([for (final s in p.skills) s.key], ['words-1', 'words-3']);
      expect(p.skills[1].gate, isEmpty);
      expect(p.leftOut, 1);
      expect(p.dueDayForAll, kept.last.draft.endDay);
      final far = propose(today + 400, const {'words-2'});
      expect(
          [for (final s in far.skills) s.key], [for (final s in kept) s.key]);
      expect([for (final s in far.skills) s.draft.endDay],
          [for (final s in kept) s.draft.endDay]);
      final stray = propose(today + 30, const {'nope'});
      final plain = propose(today + 30, const {});
      expect([for (final s in stray.skills) s.key],
          [for (final s in plain.skills) s.key]);
      expect(stray.dueDayForAll, plain.dueDayForAll);
    });

    test(
        'an edit applies to the skill of its key only, and an edit whose key '
        'no skill has is dropped (Task 25)', () {
      final tree = everyday();
      const edit = (canDo: 'I can greet Takako-san.', keyPhrase: 'こんにちは');
      List<Object?> shape(StarterSkill s) => [
            s.key,
            s.draft.canDo,
            s.draft.keyPhrase,
            s.draft.toolIds,
            s.startDay,
            s.draft.endDay,
            s.gate,
          ];
      final edited = applyStarterEdits(tree, {'words-1': edit, 'nope': edit});
      expect([for (final s in edited) s.key], [for (final s in tree) s.key]);
      expect(edited.first.draft.canDo, 'I can greet Takako-san.');
      expect(edited.first.draft.keyPhrase, 'こんにちは');
      expect(edited.first.draft.toolIds, tree.first.draft.toolIds);
      for (var i = 1; i < tree.length; i++) {
        expect(shape(edited[i]), shape(tree[i]), reason: tree[i].key);
      }
      final none = applyStarterEdits(tree, {'nope': edit});
      expect(
          [for (final s in none) shape(s)], [for (final s in tree) shape(s)]);
      expect([for (final s in applyStarterEdits(tree, const {})) shape(s)],
          [for (final s in tree) shape(s)]);
    });

    test('the small goals carry each kept skill, its roots and its gate as ids',
        () {
      final tree = everyday();
      final goals = starterSmallGoals(tree,
          big: goal(), idOf: (s) => 'id-${s.key}', catalog: catalog);
      expect([for (final g in goals) g.id],
          ['id-words-1', 'id-words-2', 'id-words-3', 'id-words-4']);
      expect([
        for (final g in goals) g.gate
      ], [
        isEmpty,
        ['id-words-1'],
        ['id-words-2'],
        ['id-words-3'],
      ]);
      for (final (i, g) in goals.indexed) {
        expect(g.bigGoalId, 'five');
        expect(g.itemIds, tree[i].draft.toolIds);
        expect(g.startDay, tree[i].startDay);
        expect(g.endDay, tree[i].draft.endDay);
        expect(g.keyPhrase, tree[i].draft.keyPhrase);
        expect(g.roots, tree[i].roots);
        expect(g.successQuestions, hasLength(3));
      }
    });

    test(
        'a gate id that names an existing small goal saves unchanged, and an '
        'unknown key does not (#376)', () {
      final tree = removeStarterSkill(everyday(), 'words-1', today: today);
      final gated = [
        for (final s in tree)
          s.key == 'words-2'
              ? StarterSkill(
                  key: s.key,
                  draft: s.draft,
                  startDay: s.startDay,
                  roots: s.roots,
                  gate: const ['old', 'stray'])
              : s,
      ];
      final goals = starterSmallGoals(gated,
          big: goal(),
          idOf: (s) => 'id-${s.key}',
          catalog: catalog,
          openIds: const {'old'});
      expect(goals.first.id, 'id-words-2');
      expect(goals.first.gate, ['old']);
      expect(goals[1].gate, ['id-words-2']);
    });

    test(
        'a skill gated on a left-out skill saves the open skill id unchanged '
        "and the left-out skill's own gate as the kept skill's id (#382)", () {
      // words-2 is left out because the open skill old holds its tools. words-1 is kept.
      final draft = SmallGoalDraft.blank(today);
      final old = SmallGoal(
        id: 'old',
        bigGoalId: 'five',
        canDo: 'I can say the words of lesson 2.',
        itemIds: const ['かい', 'きい', 'くい'],
        startDay: today,
        endDay: draft.endDay,
        milestoneDay: draft.endDay,
        keyPhrase: 'かい',
        successQuestions: draft.successQuestions,
      );
      final tree = starterTree(
        big: goal(),
        template: StarterTemplate.everydayTalk,
        catalog: catalog,
        today: today,
        practiceDaysPerWeek: 5,
        leftLearning: (_) => false,
        openSkills: openSkillsOfGoal(goal(), [old]),
      );
      expect([for (final s in tree) s.key], ['words-1', 'words-3', 'words-4']);
      final goals = starterSmallGoals(tree,
          big: goal(),
          idOf: (s) => 'id-${s.key}',
          catalog: catalog,
          openIds: const {'old'});
      expect([
        for (final g in goals) g.gate
      ], [
        isEmpty,
        ['old', 'id-words-1'],
        ['id-words-3'],
      ]);
    });

    test('a waiting kanji skill saves with a gate no skill can open', () {
      final tree = starterTree(
        big: goal(),
        template: StarterTemplate.readABook,
        catalog: catalog,
        today: today,
        practiceDaysPerWeek: 5,
        leftLearning: (_) => false,
      );
      final goals = starterSmallGoals(tree,
          big: goal(), idOf: (s) => 'id-${s.key}', catalog: catalog);
      final kanji = goals.singleWhere((g) => g.id == 'id-kanji');
      expect(kanji.gate, ['id-kana', kKanjiItemsGate]);
      final kana = goals.singleWhere((g) => g.id == 'id-kana');
      final all = [...goals];
      expect(
          skillStatus(
              kanji,
              [
                for (final g in all)
                  g.id == kana.id ? kana.copyWith(doneDay: today) : g
              ],
              leftLearning: (_) => true),
          SkillStatus.locked);
    });
  });

  group('the starter tree screen', () {
    testWidgets('step 1 offers the four templates and saves nothing',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      expect(find.text('Speak like a 5-year-old.'), findsOneWidget);
      for (final t in StarterTemplate.values) {
        final pick = find.byKey(ValueKey('starter-template-${t.id}'));
        expect(tester.widget(pick), isA<QrSecondaryButton>());
        expect(find.descendant(of: pick, matching: find.text(t.label)),
            findsOneWidget);
      }
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      expect(card('words-1'), findsOneWidget);
      final saved = await tester.runAsync(goals.load);
      expect(saved!.smallGoals, isEmpty, reason: 'nothing saves before Save');
    });

    testWidgets(
        'step 2 shows each skill\'s can-do, tools, key phrase, dates and '
        'controls, drawn as the quest tree', (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      final tree = everyday();
      expect(find.byKey(const ValueKey('starter-trunk')), findsOneWidget);
      expect(find.byKey(const ValueKey('starter-roots')), findsOneWidget);
      for (final s in tree) {
        expect(inCard(s.key, find.text(s.draft.canDo)), findsOneWidget);
        expect(
            inCard(
                s.key,
                find.text('Tools: ${[
                  for (final id in s.draft.toolIds) catalog.byId(id)!.title
                ].join(', ')}')),
            findsOneWidget);
        expect(inCard(s.key, find.text('Key phrase: ${s.draft.keyPhrase}')),
            findsOneWidget);
        expect(
            inCard(
                s.key,
                find.text(
                    '${dayLabel(s.startDay)} to ${dayLabel(s.draft.endDay)}')),
            findsOneWidget);
        expect(tester.widget(find.byKey(ValueKey('starter-remove-${s.key}'))),
            isA<QrQuietLink>());
        expect(tester.widget(find.byKey(ValueKey('starter-edit-${s.key}'))),
            isA<QrQuietLink>());
      }
      // The first skill opens at once, and each later one is dashed and names its gate.
      expect(
          inCard('words-1', find.textContaining('Opens after')), findsNothing);
      expect(
          find.descendant(
              of: card('words-2'),
              matching: find.text('Opens after: ${tree[0].draft.canDo}')),
          findsOneWidget);
      expect(
          find.byWidgetPredicate((w) =>
              w is CustomPaint &&
              w.painter is DashedBorderPainter &&
              w.key == const ValueKey('starter-card-words-2')),
          findsOneWidget);
    });

    testWidgets('removing a skill drops it from the next skill\'s gate',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      await tap(tester, find.byKey(const ValueKey('starter-remove-words-2')));
      expect(card('words-2'), findsNothing);
      expect(
          inCard('words-3', find.textContaining('Opens after')), findsNothing);
      expect(inCard('words-4', find.textContaining('Opens after')),
          findsOneWidget);
    });

    testWidgets(
        'removing the first skill moves the next one up to today (#397)',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      final tree = everyday();
      final span = tree[1].draft.endDay - tree[1].startDay;
      await tap(tester, find.byKey(const ValueKey('starter-remove-words-1')));
      expect(
          inCard('words-2',
              find.text('${dayLabel(today)} to ${dayLabel(today + span)}')),
          findsOneWidget);
    });

    testWidgets(
        'a near due day says how many skills it left out, and the later due '
        'day it offers keeps them all and saves with the tree (#397)',
        (tester) async {
      final near = goal(dueDay: today + 30);
      final (goals, store) = await account(tester, big: near);
      final bigSaves = <BigGoal>[];
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g),
              saveBig: (b) async => bigSaves.add(b)));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      final full = everyday();
      // words-1 and words-2 fit by the due day; words-3 and words-4 do not.
      expect(card('words-2'), findsOneWidget);
      expect(card('words-3'), findsNothing);
      expect(find.text(starterLeftOutLine(2, near.dueDay)), findsOneWidget);
      expect(
          find.text(
              'The due day, ${dayLabel(near.dueDay)}, leaves out 2 skills.'),
          findsOneWidget);
      final later = find.byKey(const ValueKey('starter-later-due'));
      expect(tester.widget(later), isA<QrQuietLink>());
      expect(
          find.descendant(
              of: later,
              matching: find.text(starterLaterDueLine(full.last.draft.endDay))),
          findsOneWidget);
      expect(bigSaves, isEmpty, reason: 'nothing saves before Save');

      await tap(tester, later);
      for (final s in full) {
        expect(card(s.key), findsOneWidget, reason: s.key);
      }
      expect(find.byKey(const ValueKey('starter-left-out')), findsNothing);
      expect(find.text(starterMovedDueLine(full.last.draft.endDay)),
          findsOneWidget);
      expect(bigSaves, isEmpty, reason: 'nothing saves before Save');

      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(bigSaves.single.id, 'five');
      expect(bigSaves.single.dueDay, full.last.draft.endDay);
      expect(bigSaves.single.endState, near.endState);
      expect(calls.single, hasLength(full.length));
      for (final g in calls.single) {
        expect(g.endDay, lessThanOrEqualTo(bigSaves.single.dueDay));
      }
    });

    testWidgets(
        'Pick another shape drops the later due day taken for the first shape',
        (tester) async {
      final near = goal(dueDay: today + 30);
      final (goals, store) = await account(tester, big: near);
      final bigSaves = <BigGoal>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (_) async {},
              saveBig: (b) async => bigSaves.add(b)));
      final everydayTalk =
          find.byKey(const ValueKey('starter-template-everydayTalk'));
      await tap(tester, everydayTalk);
      await tap(tester, find.byKey(const ValueKey('starter-later-due')));
      expect(find.byKey(const ValueKey('starter-moved-due')), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('starter-repick')));
      await tap(tester, everydayTalk);
      expect(find.byKey(const ValueKey('starter-moved-due')), findsNothing);
      expect(find.byKey(const ValueKey('starter-left-out')), findsOneWidget);
      expect(find.text(starterLeftOutLine(2, near.dueDay)), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(bigSaves, isEmpty, reason: 'the big goal keeps its due day');
    });

    testWidgets(
        'Pick another shape drops each Remove and Edit made for the first '
        'shape (Task 25)', (tester) async {
      final (goals, store) = await account(tester);
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g),
              saveBig: (_) async {}));
      final everydayTalk =
          find.byKey(const ValueKey('starter-template-everydayTalk'));
      await tap(tester, everydayTalk);
      final full = everyday();
      await tap(tester, find.byKey(const ValueKey('starter-remove-words-2')));
      await tap(tester, find.byKey(const ValueKey('starter-edit-words-1')));
      await tester.enterText(find.byKey(const ValueKey('starter-edit-cando')),
          'I can greet Takako-san.');
      await tester.enterText(
          find.byKey(const ValueKey('starter-edit-phrase')), 'こんにちは');
      await tap(tester, find.byKey(const ValueKey('starter-edit-done')));
      expect(card('words-2'), findsNothing);
      expect(inCard('words-1', find.text('I can greet Takako-san.')),
          findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('starter-repick')));
      await tap(tester, everydayTalk);
      for (final s in full) {
        expect(card(s.key), findsOneWidget, reason: s.key);
      }
      expect(
          inCard('words-1', find.text(full.first.draft.canDo)), findsOneWidget);
      expect(
          inCard('words-1',
              find.text('Key phrase: ${full.first.draft.keyPhrase}')),
          findsOneWidget);
      expect(find.text('I can greet Takako-san.'), findsNothing);

      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(calls.single, hasLength(full.length));
      expect(calls.single.first.canDo, full.first.draft.canDo);
      expect(calls.single.first.keyPhrase, full.first.draft.keyPhrase);
    });

    testWidgets(
        'taking the later due day keeps each Remove and Edit, and the offered '
        'day counts only the skills on screen (Task 25, ruling 3A)',
        (tester) async {
      final near = goal(dueDay: today + 30);
      final (goals, store) = await account(tester, big: near);
      final bigSaves = <BigGoal>[];
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g),
              saveBig: (b) async => bigSaves.add(b)));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      final full = everyday();
      final later = find.byKey(const ValueKey('starter-later-due'));
      expect(
          find.descendant(
              of: later,
              matching: find.text(starterLaterDueLine(full.last.draft.endDay))),
          findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('starter-remove-words-2')));
      await tap(tester, find.byKey(const ValueKey('starter-edit-words-1')));
      await tester.enterText(find.byKey(const ValueKey('starter-edit-cando')),
          'I can greet Takako-san.');
      await tester.enterText(
          find.byKey(const ValueKey('starter-edit-phrase')), 'こんにちは');
      await tap(tester, find.byKey(const ValueKey('starter-edit-done')));

      // Without words-2 the whole tree ends sooner, so the offer moves the due day less.
      final kept = removeStarterSkill(full, 'words-2', today: today);
      final keptEnd = kept.last.draft.endDay;
      expect(keptEnd, lessThan(full.last.draft.endDay));
      expect(find.text(starterLeftOutLine(1, near.dueDay)), findsOneWidget);
      expect(
          find.descendant(
              of: later, matching: find.text(starterLaterDueLine(keptEnd))),
          findsOneWidget);

      await tap(tester, later);
      expect(card('words-2'), findsNothing, reason: 'the removed skill');
      for (final k in const ['words-1', 'words-3', 'words-4']) {
        expect(card(k), findsOneWidget, reason: k);
      }
      expect(inCard('words-1', find.text('I can greet Takako-san.')),
          findsOneWidget);
      expect(inCard('words-1', find.text('Key phrase: こんにちは')), findsOneWidget);
      expect(find.byKey(const ValueKey('starter-left-out')), findsNothing);
      expect(find.text(starterMovedDueLine(keptEnd)), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(bigSaves.single.dueDay, keptEnd);
      expect(calls.single, hasLength(3));
      expect(calls.single.first.canDo, 'I can greet Takako-san.');
      expect(calls.single.first.keyPhrase, 'こんにちは');
      for (final g in calls.single) {
        expect(g.endDay, lessThanOrEqualTo(keptEnd));
      }
    });

    testWidgets(
        'a Remove made after an Edit keeps the Edit, since the Remove '
        'proposes the tree again (Task 25, ruling 3A)', (tester) async {
      final (goals, store) = await account(tester);
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g),
              saveBig: (_) async {}));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      await tap(tester, find.byKey(const ValueKey('starter-edit-words-1')));
      await tester.enterText(find.byKey(const ValueKey('starter-edit-cando')),
          'I can greet Takako-san.');
      await tester.enterText(
          find.byKey(const ValueKey('starter-edit-phrase')), 'こんにちは');
      await tap(tester, find.byKey(const ValueKey('starter-edit-done')));

      await tap(tester, find.byKey(const ValueKey('starter-remove-words-3')));
      expect(card('words-3'), findsNothing, reason: 'the removed skill');
      expect(inCard('words-1', find.text('I can greet Takako-san.')),
          findsOneWidget);
      expect(inCard('words-1', find.text('Key phrase: こんにちは')), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(calls.single, hasLength(3));
      expect(calls.single.first.canDo, 'I can greet Takako-san.');
      expect(calls.single.first.keyPhrase, 'こんにちは');
    });

    testWidgets(
        'Save writes the later due day before the skills, and a failed due-day '
        'save writes no skill', (tester) async {
      Future<List<String>> saveWith(
          Future<void> Function(BigGoal) saveBig, List<String> order) async {
        final (goals, store) =
            await account(tester, big: goal(dueDay: today + 30));
        await pumpScreen(
            tester,
            StarterTreeWidget(
                key: UniqueKey(),
                bigGoalId: 'five',
                goals: goals,
                store: store,
                catalog: catalog,
                clock: clock,
                newId: nextId,
                save: (_) async => order.add('small'),
                saveBig: saveBig));
        await tap(tester,
            find.byKey(const ValueKey('starter-template-everydayTalk')));
        await tap(tester, find.byKey(const ValueKey('starter-later-due')));
        await tap(tester, find.byKey(const ValueKey('starter-save')));
        return order;
      }

      final order = <String>[];
      await saveWith((_) async => order.add('big'), order);
      expect(order, ['big', 'small']);

      final failed = <String>[];
      await saveWith((_) async => throw StateError('offline'), failed);
      expect(failed, isEmpty, reason: 'no skill saves past the old due day');
      expect(find.textContaining('Could not save the tree'), findsOneWidget);
    });

    testWidgets('a due day that leaves nothing out offers no later due day',
        (tester) async {
      final calls = <BigGoal>[];
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (_) async {},
              saveBig: (b) async => calls.add(b)));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      expect(find.byKey(const ValueKey('starter-left-out')), findsNothing);
      expect(find.byKey(const ValueKey('starter-later-due')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(calls, isEmpty, reason: 'the big goal keeps its due day');
    });

    testWidgets(
        'Save writes every kept skill with its gate in one batch, edits '
        'included, and the tree shows the gated skills as locked',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));

      await tap(tester, find.byKey(const ValueKey('starter-remove-words-4')));
      await tap(tester, find.byKey(const ValueKey('starter-edit-words-1')));
      await tester.enterText(find.byKey(const ValueKey('starter-edit-cando')),
          'I can greet Takako-san.');
      await tester.enterText(
          find.byKey(const ValueKey('starter-edit-phrase')), 'こんにちは');
      await tap(tester, find.byKey(const ValueKey('starter-edit-done')));
      expect(inCard('words-1', find.text('I can greet Takako-san.')),
          findsOneWidget);
      expect(
          inCard('words-2', find.text('Opens after: I can greet Takako-san.')),
          findsOneWidget);
      expect((await tester.runAsync(goals.load))!.smallGoals, isEmpty);

      final save = find.byKey(const ValueKey('starter-save'));
      expect(tester.widget(save), isA<QrPrimaryButton>());
      await tap(tester, save);
      await settle(tester);

      final saved = (await tester.runAsync(goals.load))!.smallGoals.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      expect([for (final s in saved) s.id], ['st-1', 'st-2', 'st-3']);
      expect([
        for (final s in saved) s.gate
      ], [
        isEmpty,
        ['st-1'],
        ['st-2'],
      ]);
      expect(saved[0].canDo, 'I can greet Takako-san.');
      expect(saved[0].keyPhrase, 'こんにちは');
      expect(saved[0].successQuestions.first,
          'Did I greet Takako-san, outside the app?');
      for (final s in saved) {
        expect(s.bigGoalId, 'five');
        expect(s.itemIds, hasLength(3));
      }

      await pumpScreen(
          tester,
          GoalTreeWidget(
              key: const ValueKey('after-save'),
              goalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog));
      for (final (id, status) in [
        ('st-1', 'Growing'),
        ('st-2', 'Locked'),
        ('st-3', 'Locked'),
      ]) {
        expect(
            find.descendant(
                of: find.byKey(ValueKey('tree-branch-$id')),
                matching: find.byWidgetPredicate(
                    (w) => w is Semantics && w.properties.label == status)),
            findsOneWidget,
            reason: id);
      }
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-branch-st-3')),
              matching: find.byWidgetPredicate(
                  (w) => w is CustomPaint && w.painter is DashedBorderPainter)),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-branch-st-2')),
              matching: find.text('Opens after: I can greet Takako-san.')),
          findsOneWidget);
    });

    testWidgets('Save hands the whole tree to the saver once', (tester) async {
      final (goals, store) = await account(tester);
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g)));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      await tap(tester, find.byKey(const ValueKey('starter-save')));
      expect(calls, hasLength(1));
      expect([for (final g in calls.single) g.id],
          ['st-1', 'st-2', 'st-3', 'st-4']);
    });

    testWidgets(
        'a second tree on a goal with skills shows no repeat, and keeps a '
        'skill an open skill covers only in part (#373)', (tester) async {
      final first = starterSmallGoals(everyday().take(2).toList(),
          big: goal(), idOf: (s) => 'first-${s.key}', catalog: catalog);
      final draft = SmallGoalDraft.blank(today);
      final part = SmallGoal(
        id: 'part',
        bigGoalId: 'five',
        canDo: 'I can say one word.',
        itemIds: const ['かう'],
        startDay: today,
        endDay: draft.endDay,
        milestoneDay: draft.endDay,
        keyPhrase: 'かう',
        successQuestions: draft.successQuestions,
      );
      final (goals, store) =
          await account(tester, smallGoals: [...first, part]);
      final calls = <List<SmallGoal>>[];
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId,
              save: (g) async => calls.add(g)));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      expect(card('words-1'), findsNothing);
      expect(card('words-2'), findsNothing);
      expect(card('words-3'), findsOneWidget);
      expect(card('words-4'), findsOneWidget);
      // words-3 waited on words-2, which the goal already has, so it waits on that skill
      // and starts the day after it ends (#376). It also waits on words-2's own gate,
      // words-1, which the goal has too (#382).
      final old = first.singleWhere((g) => g.id == 'first-words-2');
      final older = first.singleWhere((g) => g.id == 'first-words-1');
      expect(
          inCard('words-3',
              find.text('Opens after: ${old.canDo}, ${older.canDo}')),
          findsOneWidget);
      expect(
          inCard('words-3',
              find.textContaining('${dayLabel(old.endDay + 1)} to ')),
          findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('starter-save')));
      final saved = calls.single;
      expect(saved, hasLength(2));
      expect(saved[0].gate, ['first-words-2', 'first-words-1']);
      expect(saved[0].startDay, old.endDay + 1);
      expect(saved[1].gate, [saved[0].id]);
    });

    testWidgets('a second Read a book tree shows no kanji waiting skill (#377)',
        (tester) async {
      final read = starterTree(
        big: goal(),
        template: StarterTemplate.readABook,
        catalog: catalog,
        today: today,
        practiceDaysPerWeek: 5,
        leftLearning: (_) => false,
      );
      final kanji = starterSmallGoals(
              read.where((s) => s.key == 'kana' || s.key == 'kanji').toList(),
              big: goal(),
              idOf: (s) => 'first-${s.key}',
              catalog: catalog)
          .singleWhere((g) => g.id == 'first-kanji');
      expect(kanji.gate, contains(kKanjiItemsGate));
      final (goals, store) = await account(tester, smallGoals: [kanji]);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-readABook')));
      expect(card('kana'), findsOneWidget);
      expect(card('kanji'), findsNothing);
      expect(find.text(kKanjiWaitLine), findsNothing);
    });

    testWidgets(
        'a second tree with the same template after Save shows the empty line',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      expect(find.text(kStarterEmptyLine), findsNothing);
      await tap(tester, find.byKey(const ValueKey('starter-save')));
      await settle(tester);
      expect((await tester.runAsync(goals.load))!.smallGoals, hasLength(4));

      await pumpScreen(
          tester,
          StarterTreeWidget(
              key: const ValueKey('second-tree'),
              bigGoalId: 'five',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock,
              newId: nextId));
      await tap(
          tester, find.byKey(const ValueKey('starter-template-everydayTalk')));
      for (final key in ['words-1', 'words-2', 'words-3', 'words-4']) {
        expect(card(key), findsNothing, reason: key);
      }
      expect(find.text(kStarterEmptyLine), findsOneWidget);
    });

    test('the covered tools are the open skills of this goal only', () {
      final draft = SmallGoalDraft.blank(today);
      SmallGoal skill(String id, String big, String item,
              {GoalStatus status = GoalStatus.active, int? doneDay}) =>
          SmallGoal(
            id: id,
            bigGoalId: big,
            canDo: 'I can.',
            itemIds: [item],
            startDay: today,
            endDay: draft.endDay,
            milestoneDay: draft.endDay,
            keyPhrase: 'か',
            successQuestions: draft.successQuestions,
            status: status,
            doneDay: doneDay,
          );
      expect(
          coveredToolsOf(goal(), [
            skill('open', 'five', 'かあ'),
            skill('other', 'coffee', 'きあ'),
            skill('done', 'five', 'くあ', doneDay: today),
            skill('dropped', 'five', 'かい', status: GoalStatus.dropped),
          ]),
          {'かあ'});
    });

    testWidgets('a goal not on the account says so', (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'gone',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: clock));
      expect(find.text(kStarterNoGoalLine), findsOneWidget);
    });
  });

  group('the quest tree offers a starter tree', () {
    testWidgets(
        'a goal with no skills shows "Build a starter tree" as a button',
        (tester) async {
      final (goals, store) = await account(tester);
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'five', goals: goals, store: store, catalog: catalog));
      final build = find.byKey(const ValueKey('tree-starter'));
      expect(tester.widget(build), isA<QrPrimaryButton>());
      expect(
          find.descendant(
              of: build, matching: find.text(kBuildStarterTreeLine)),
          findsOneWidget);

      await tap(tester, build);
      await tester.pumpAndSettle();
      expect(find.byType(StarterTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('starter-template-talkWithAPerson')),
          findsOneWidget);
    });

    testWidgets('a goal with skills shows it as a quiet link', (tester) async {
      final draft = SmallGoalDraft.blank(today);
      final (goals, store) = await account(tester, smallGoals: [
        SmallGoal(
          id: 'greet',
          bigGoalId: 'five',
          canDo: 'I can greet.',
          itemIds: const ['かあ'],
          startDay: today,
          endDay: draft.endDay,
          milestoneDay: draft.endDay,
          keyPhrase: 'こんにちは',
          successQuestions: draft.successQuestions,
        ),
      ]);
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'five', goals: goals, store: store, catalog: catalog));
      final build = find.byKey(const ValueKey('tree-starter'));
      expect(tester.widget(build), isA<QrQuietLink>());
      expect(
          find.descendant(
              of: build, matching: find.text(kBuildStarterTreeLine)),
          findsOneWidget);
    });

    testWidgets('a paused goal offers no starter tree', (tester) async {
      final (goals, store) =
          await account(tester, big: goal(status: GoalStatus.paused));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'five', goals: goals, store: store, catalog: catalog));
      expect(find.byKey(const ValueKey('tree-starter')), findsNothing);
    });
  });
}
