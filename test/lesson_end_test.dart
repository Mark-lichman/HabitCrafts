// The lesson end, "What grew" (plan 2026-12-16-lessons-and-learning-tree, Task 10, board R3End).
//
// The end shows each item with its stage icon and its gains, the lesson pill's new fill, a
// note that practice continues from tomorrow, Do it again (which grows nothing) and See your
// tree. Tick counts come from kFormatCreditsNeeded, never from literals: code owns every rule
// number.
//
// The skill and goal block (plan 2026-12-30-lesson-end-and-fixes, Task 4.1, #675, End state 6):
// the stage moves, the lesson's skill with its "N of M grown" before and after, and its goal.
// Each ruled case has a test here: RULE-1 to RULE-7, the "Not grown yet" trigger of RULE-11,
// and the ready line's wording of RULE-15.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart'
    show progressGainLabel;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show readyLine;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart';
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart'
    show kGoalLinksReadReason;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

const _pick = AttemptFormat.pick;
const _hear = AttemptFormat.hear;
const _write = AttemptFormat.write;

int _need(AttemptFormat f) => kFormatCreditsNeeded[f]!;

const _w1 = LessonItem(
    id: 'w1', kind: LessonItemKind.word, label: 'ねこ', kana: 'ねこ', en: 'cat');
const _w2 = LessonItem(
    id: 'w2', kind: LessonItemKind.word, label: 'いぬ', kana: 'いぬ', en: 'dog');
const _p1 =
    LessonItem(id: 'p1', kind: LessonItemKind.pattern, label: 'N が います');

const _pickW1 = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w1',
  format: _pick,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
);
const _hearW1 = LessonTry(
  kind: TryKind.hearPick,
  itemId: 'w1',
  format: _hear,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
);
const _pickW2 = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w2',
  format: _pick,
  prompt: 'いぬ',
  answer: 'dog',
  choices: ['dog', 'cat'],
);
const _fillP1 = LessonTry(
  kind: TryKind.fillKey,
  itemId: 'p1',
  format: _write,
  prompt: 'ねこ＿＿います。',
  answer: 'が',
);

const _lesson = Lesson(
  sheetId: 'L01',
  number: 1,
  items: [_w1, _w2, _p1],
  tries: [_pickW1, _hearW1, _pickW2, _fillP1],
  minutes: 1,
);

LessonAnswered _grew(LessonTry t, AnswerProgress p) => LessonAnswered(
    lessonTry: t, right: true, gain: LessonGain.grew(p), attempt: null);

LessonAnswered _none(LessonTry t, String line, {bool right = false}) =>
    LessonAnswered(
        lessonTry: t, right: right, gain: LessonGain.none(line), attempt: null);

TreeLeaf _leaf(AttemptFormat f, int have) =>
    TreeLeaf(format: f, have: have, need: _need(f));

/// w1 in Learning with a pick and a hear tick, w2 a seed (missed), p1 past Learning.
LessonPill _pillAfter() => LessonPill(
      lesson: _lesson,
      firstRunDone: true,
      items: [
        ItemGrowth(
            itemId: 'w1',
            stage: ItemStage.leaves,
            leaves: [_leaf(_pick, 1), _leaf(_hear, 1)],
            petals: 0),
        ItemGrowth(
            itemId: 'w2',
            stage: ItemStage.seed,
            leaves: [_leaf(_pick, 0)],
            petals: 0),
        ItemGrowth(
            itemId: 'p1',
            stage: ItemStage.bud,
            leaves: [_leaf(_write, _need(_write))],
            petals: 0),
      ],
    );

LessonPill _pillBefore() => LessonPill(
      lesson: _lesson,
      firstRunDone: false,
      items: [
        ItemGrowth(
            itemId: 'w1',
            stage: ItemStage.seed,
            leaves: [_leaf(_pick, 0), _leaf(_hear, 0)],
            petals: 0),
        ItemGrowth(
            itemId: 'w2',
            stage: ItemStage.seed,
            leaves: [_leaf(_pick, 0)],
            petals: 0),
        ItemGrowth(
            itemId: 'p1',
            stage: ItemStage.leaves,
            leaves: [_leaf(_write, _need(_write) - 1)],
            petals: 0),
      ],
    );

const _tickPick = AnswerProgress.tick(_pick, 1);
const _tickHear = AnswerProgress.tick(_hear, 1);
final _tickWrite = AnswerProgress.tick(_write, _need(_write));

LessonRun _firstRun({bool doneSaved = true}) => LessonRun(
      lesson: _lesson,
      repeat: false,
      doneSaved: doneSaved,
      answers: [
        _grew(_pickW1, _tickPick),
        _grew(_hearW1, _tickHear),
        _none(_pickW2, kMissComesBack),
        _grew(_fillP1, _tickWrite),
        _none(_pickW2.inMissesRound(), kMissNoTick),
      ],
    );

LessonRun _repeatRun() => LessonRun(
      lesson: _lesson,
      repeat: true,
      doneSaved: false,
      answers: [
        _none(_pickW1, kRepeatGrowsNothing, right: true),
        _none(_hearW1, kRepeatGrowsNothing, right: true),
        _none(_pickW2, kRepeatGrowsNothing, right: true),
        _none(_fillP1, kRepeatGrowsNothing, right: true),
      ],
    );

class _Taps {
  int again = 0;
  int tree = 0;
}

// ---------------------------------------------------------------------------
// The skill and goal block's fixtures

const _goal = BigGoal(
  id: 'big',
  why: 'to meet friends',
  endState: 'Talk with my neighbors',
  startDay: 0,
  dueDay: 200,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

/// A goal due before [_goal], so it is the main goal when both are active.
const _sooner = BigGoal(
  id: 'sooner',
  why: 'to travel',
  endState: 'Travel alone',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Monday', action: 'check in'),
);

SmallGoal _skill(String id, String canDo, List<String> itemIds,
        {String big = 'big', int? doneDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: big,
      canDo: canDo,
      itemIds: itemIds,
      startDay: 0,
      endDay: 90,
      milestoneDay: 80,
      keyPhrase: '',
      successQuestions: const ['a', 'b', 'c'],
      doneDay: doneDay,
    );

/// "Pets" holds the lesson's three items and two more. "Greetings" is done.
final _pets = _skill('pets', 'Pets', ['w1', 'w2', 'p1', 'x1', 'x2']);
final _greetings = _skill('greet', 'Greetings', ['g1'], doneDay: 5);

GoalSnapshot _goalsOf(List<SmallGoal> skills,
        {List<BigGoal> big = const [_goal]}) =>
    GoalSnapshot(bigGoals: big, smallGoals: skills);

MasteryState _in(String id, MasteryStatus status) =>
    MasteryState(itemId: id, status: status);

/// Each of [grown] at Young tree and each of [saplings] at Sapling.
Map<String, MasteryState> _states(
        {List<String> grown = const [], List<String> saplings = const []}) =>
    {
      for (final id in grown) id: _in(id, MasteryStatus.waiting),
      for (final id in saplings) id: _in(id, MasteryStatus.learning),
    };

LessonSheet _courseSheet({Map<String, String> mergedInto = const {}}) =>
    LessonSheet(
        id: 'L01',
        number: 1,
        title: 'Animals',
        lessons: const [_lesson],
        mergedInto: mergedInto);

/// The learner's own sheet, whose one lesson [lesson] sits in [skillId].
LessonSheet _ownSheet(
        {String subject = 'Japanese',
        String skillId = 'sheet:m1',
        Lesson lesson = _lesson}) =>
    LessonSheet(
      id: 'L01',
      number: null,
      title: 'My page',
      own: true,
      sheetSkill: const SheetSkill(id: 'sheet:m1', title: 'Zoo trip'),
      subject: subject,
      lessons: [lesson.withSkill(skillId)],
    );

LessonSkillGrowth? _growth({
  required GoalSnapshot goals,
  LessonSheet? sheet,
  Map<String, MasteryState>? before = const {},
  Map<String, MasteryState> after = const {},
  Map<String, Set<String>> sheetGoals = const {},
}) =>
    lessonSkillGrowthOf(
      lesson: _lesson,
      goals: goals,
      sheets: [sheet ?? _courseSheet()],
      before: before,
      after: after,
      sheetGoals: sheetGoals,
    );

/// The growth of "Pets" from 1 to 2 of 5 grown.
LessonSkillGrowth _petsGrew() => _growth(
      goals: _goalsOf([_pets, _greetings]),
      before: _states(grown: ['x1'], saplings: ['p1']),
      after: _states(grown: ['x1', 'p1'], saplings: ['w1']),
    )!;

/// The growth of "Pets" in a run that grew no item to Young tree.
LessonSkillGrowth _petsSame() => _growth(
      goals: _goalsOf([_pets, _greetings]),
      before: _states(grown: ['x1']),
      after: _states(grown: ['x1'], saplings: ['w1']),
    )!;

/// A pill whose three items sit at [stages], with no leaf.
LessonPill _pillAt(List<ItemStage> stages) => LessonPill(
      lesson: _lesson,
      firstRunDone: true,
      items: [
        for (final (i, s) in stages.indexed)
          ItemGrowth(
              itemId: _lesson.items[i].id,
              stage: s,
              leaves: const [],
              petals: 0),
      ],
    );

const _move = ValueKey('lesson-stage-move 0');
const _skillKey = ValueKey('lesson-skill-line');
const _notGrownKey = ValueKey('lesson-not-grown-yet');
const _readyKey = ValueKey('lesson-skill-ready');
const _goalKey = ValueKey('lesson-goal-line');

String _textAt(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

Future<_Taps> _pump(WidgetTester tester, LessonRun run,
    {LessonPill? before, LessonPill? after, LessonSkillGrowth? growth}) async {
  final taps = _Taps();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonEndWidget(
        run: run,
        pill: after ?? _pillAfter(),
        pillBefore: before,
        growth: growth,
        onAgain: () => taps.again++,
        onSeeTree: () => taps.tree++,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return taps;
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  group('whatGrewOf', () {
    test('gives each item, in lesson order, its stage and the gains it earned',
        () {
      final rows = whatGrewOf(_firstRun(), _pillAfter());
      expect([for (final r in rows) r.item.id], ['w1', 'w2', 'p1']);
      expect([for (final r in rows) r.growth.stage],
          [ItemStage.leaves, ItemStage.seed, ItemStage.bud]);
      expect(rows[0].gains, [_tickPick, _tickHear]);
      expect(rows[1].gains, isEmpty);
      expect(rows[2].gains, [_tickWrite]);
    });

    test('a repeat gives every item no gain', () {
      final rows = whatGrewOf(_repeatRun(), _pillAfter());
      expect(rows, hasLength(3));
      expect(rows.every((r) => r.gains.isEmpty), isTrue);
    });

    test('an item the pill does not hold shows as a seed with no leaf', () {
      final pill = LessonPill(lesson: _lesson, firstRunDone: true, items: [
        ItemGrowth(
            itemId: 'w1',
            stage: ItemStage.leaves,
            leaves: [_leaf(_pick, 1)],
            petals: 0),
      ]);
      final rows = whatGrewOf(_firstRun(), pill);
      expect(rows[1].item.id, 'w2');
      expect(rows[1].growth.stage, ItemStage.seed);
      expect(rows[1].growth.leaves, isEmpty);
    });
  });

  group('lessonPillOf', () {
    test('fills the pill by the lesson items Learning ticks', () {
      final formats = {
        'w1': {_pick, _hear},
        'w2': {_pick},
        'p1': {_write},
      };
      final pill = lessonPillOf(
        lesson: _lesson,
        mastery: {
          'w1': const MasteryState(
            itemId: 'w1',
            status: MasteryStatus.learning,
            credits: [
              ClearRef(
                  day: 100,
                  template: 'choose',
                  production: false,
                  probeId: 'a'),
            ],
          ),
        },
        formatsOf: (id) => formats[id],
        lessonsDone: {_lesson.id},
      );
      expect(pill.firstRunDone, isTrue);
      expect(pill.items.map((i) => i.itemId), ['w1', 'w2', 'p1']);
      expect(pill.items[0].stage, ItemStage.leaves);
      expect(pill.ticks, 1);
      expect(pill.need, 2 * _need(_pick) + _need(_hear) + _need(_write));
      expect(pill.fill, 1 / pill.need);
    });
  });

  group('stage icons', () {
    test('each stage has its own icon and its D21 tree name', () {
      final icons = {for (final s in ItemStage.values) stageIcon(s)};
      final names = {for (final s in ItemStage.values) stageName(s)};
      expect(icons, hasLength(ItemStage.values.length));
      expect(names, hasLength(ItemStage.values.length));
      expect(stageName(ItemStage.seed), 'Seed');
      expect(stageName(ItemStage.leaves), 'Sapling');
      expect(stageName(ItemStage.bud), 'Young tree');
      expect(stageName(ItemStage.petals), 'Fruit');
      expect(stageName(ItemStage.blossom), 'Full tree');
      // The tree icons replace the flower (D21).
      for (final flower in [
        Icons.spa_outlined,
        Icons.local_florist_outlined,
        Icons.local_florist
      ]) {
        expect(icons, isNot(contains(flower)));
      }
    });

    testWidgets('a repeat names each item by its D21 stage, no flower word',
        (tester) async {
      await _pump(tester, _repeatRun());
      expect(find.text(stageName(ItemStage.leaves)), findsOneWidget);
      for (final flower in ['Leaves', 'Bud', 'Petals', 'Blossom']) {
        expect(find.text(flower), findsNothing, reason: flower);
      }
    });
  });

  group('LessonEndWidget', () {
    testWidgets('a first run shows What grew, each item, its stage and gains',
        (tester) async {
      await _pump(tester, _firstRun());
      expect(find.text(kWhatGrew), findsOneWidget);
      for (final item in _lesson.items) {
        expect(find.byKey(ValueKey('grew-item ${item.id}')), findsOneWidget);
        expect(find.text(item.label), findsOneWidget);
      }
      expect(
          find.byKey(const ValueKey('stage-icon w1 leaves')), findsOneWidget);
      expect(find.byKey(const ValueKey('stage-icon w2 seed')), findsOneWidget);
      expect(find.byKey(const ValueKey('stage-icon p1 bud')), findsOneWidget);
      expect(find.text(progressGainLabel(_tickPick)), findsOneWidget);
      expect(find.text(progressGainLabel(_tickHear)), findsOneWidget);
      expect(find.text(progressGainLabel(_tickWrite)), findsOneWidget);
      expect(find.byKey(const ValueKey('item-gain w1 0')), findsOneWidget);
      expect(find.byKey(const ValueKey('item-gain w1 1')), findsOneWidget);
      // A missed item says it grew nothing this time.
      expect(find.byKey(const ValueKey('item-no-gain w2')), findsOneWidget);
      expect(find.byKey(const ValueKey('item-gain w2 0')), findsNothing);
    });

    testWidgets('shows the lesson pill with its new fill', (tester) async {
      await _pump(tester, _firstRun());
      final pill = _pillAfter();
      final bar = tester.widget<LinearProgressIndicator>(
          find.byKey(const ValueKey('lesson-pill-fill')));
      expect(bar.value, pill.fill);
      expect(find.text(pillTicksLine(pill)), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-pill-gain')), findsNothing);
    });

    testWidgets('with the pill before the run, says how many ticks it grew',
        (tester) async {
      await _pump(tester, _firstRun(), before: _pillBefore());
      final grown = _pillAfter().ticks - _pillBefore().ticks;
      expect(find.byKey(const ValueKey('lesson-pill-gain')), findsOneWidget);
      expect(find.text(pillGainLine(grown)), findsOneWidget);
    });

    testWidgets('notes that practice continues from tomorrow', (tester) async {
      await _pump(tester, _firstRun());
      expect(find.text(kPracticeFromTomorrow), findsOneWidget);
      expect(kPracticeFromTomorrow.toLowerCase(), contains('tomorrow'));
      expect(kPracticeFromTomorrow.toLowerCase(), contains('practice'));
    });

    testWidgets('Do it again says it grows nothing, and both buttons work',
        (tester) async {
      final taps = await _pump(tester, _firstRun());
      expect(find.text(kDoItAgain), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-again-note')), findsOneWidget);
      expect(find.text(kRepeatGrowsNothing), findsOneWidget);
      expect(find.text(kSeeYourTree), findsOneWidget);

      await _tap(tester, const ValueKey('lesson-again'));
      expect(taps.again, 1);
      expect(taps.tree, 0);
      await _tap(tester, const ValueKey('lesson-see-tree'));
      expect(taps.tree, 1);
      expect(taps.again, 1);
    });

    testWidgets('a repeat shows no gain and says a repeat grows nothing',
        (tester) async {
      await _pump(tester, _repeatRun());
      expect(find.text(kWhatGrew), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-repeat-line')), findsOneWidget);
      for (final item in _lesson.items) {
        expect(find.byKey(ValueKey('item-gain ${item.id} 0')), findsNothing);
      }
      expect(find.text(progressGainLabel(_tickPick)), findsNothing);
      expect(find.byKey(const ValueKey('lesson-end-not-saved')), findsNothing);
    });

    testWidgets('a first run whose end was not saved says so', (tester) async {
      await _pump(tester, _firstRun(doneSaved: false));
      expect(
          find.byKey(const ValueKey('lesson-end-not-saved')), findsOneWidget);
      expect(find.text(kLessonEndNotSaved), findsOneWidget);
    });

    testWidgets('a saved first run shows no not-saved line', (tester) async {
      await _pump(tester, _firstRun());
      expect(find.byKey(const ValueKey('lesson-end-not-saved')), findsNothing);
      expect(find.byKey(const ValueKey('lesson-repeat-line')), findsNothing);
    });
  });

  group('stageMovesOf (RULE-1)', () {
    test('counts each kind of move that happened, in stage order', () {
      final before =
          _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.seed]);
      final after =
          _pillAt([ItemStage.bud, ItemStage.leaves, ItemStage.leaves]);
      expect([
        for (final m in stageMovesOf(before, after)) stageMoveLine(m)
      ], [
        '2 ${stageName(ItemStage.seed)}s became ${stageName(ItemStage.leaves)}s',
        '1 ${stageName(ItemStage.leaves)} became a ${stageName(ItemStage.bud)}',
      ]);
    });

    test('an item that kept its stage is in no move', () {
      final pill = _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.bud]);
      expect(stageMovesOf(pill, pill), isEmpty);
    });

    test('a move down is in no line', () {
      expect(
          stageMovesOf(
              _pillAt([ItemStage.bud, ItemStage.leaves, ItemStage.seed]),
              _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.seed])),
          isEmpty);
    });
  });

  group('lessonSkillGrowthOf', () {
    test('counts the skill most items share, before and after (RULE-2)', () {
      final other = _skill('other', 'Other', ['w2']);
      final g = _growth(
        // "Other" comes first and takes w2, and "Pets" still holds the most items.
        goals: _goalsOf([other, _pets]),
        before: _states(grown: ['x1']),
        after: _states(grown: ['x1', 'p1', 'w1']),
      )!;
      expect(g.skill, 'Pets');
      expect((g.before, g.after, g.total), (1, 3, 5));
      expect(skillGrowthLine(g), 'Pets: 1 → 3 of 5 grown');
    });

    test('a merged-away id counts through its partner (PIN-2)', () {
      final skill = _skill('pets', 'Pets', ['w1', 'w2', 'p1', 'w1-twin']);
      final states = _states(grown: ['w1']);
      LessonSkillGrowth of(Map<String, String> mergedInto) => _growth(
          goals: _goalsOf([skill]),
          sheet: _courseSheet(mergedInto: mergedInto),
          after: states)!;
      expect(of({'w1-twin': 'w1'}).after, 2);
      // Without the pair the same states count one, so the lookup makes the difference.
      expect(of(const {}).after, 1);
    });

    test('names the goal with its skills done count (RULE-3)', () {
      expect(goalGrowthLine(_petsGrew()),
          'Talk with my neighbors: 1 of 2 skills done');
    });

    test('says when the lesson made the skill ready, and only then (RULE-3)',
        () {
      final skill = _skill('pets', 'I can name pets.', ['w1', 'w2', 'p1']);
      final all = _states(grown: ['w1', 'w2', 'p1']);
      final most = _states(grown: ['w1', 'w2']);
      LessonSkillGrowth of(SmallGoal s, Map<String, MasteryState>? before,
              Map<String, MasteryState> after) =>
          _growth(goals: _goalsOf([s]), before: before, after: after)!;
      final made = of(skill, most, all);
      expect(made.madeReady, isTrue);
      // A can-do is a sentence, so the line keeps one period after it (RULE-15).
      expect(skillReadyLine(made),
          'Ready: I can name pets. Tell the app when you can do it.');
      // The line opens with the Today card's own ready line.
      expect(skillReadyLine(made),
          '${readyLine(skill.canDo)} Tell the app when you can do it.');
      expect(of(skill, all, all).madeReady, isFalse, reason: 'ready before');
      expect(of(skill, const {}, most).madeReady, isFalse, reason: 'growing');
      expect(of(skill.copyWith(doneDay: 3), most, all).madeReady, isFalse,
          reason: 'done');
      expect(of(skill, null, all).madeReady, isFalse,
          reason: 'the states before the run were not read');
    });

    for (final (canDo, line) in const [
      (
        'I can order food!',
        'Ready: I can order food! Tell the app when you can do it.'
      ),
      (
        'Can I order food?',
        'Ready: Can I order food? Tell the app when you can do it.'
      ),
      ('ペットの名前が言える。', 'Ready: ペットの名前が言える。 Tell the app when you can do it.'),
      ('ペットの名前が言える！', 'Ready: ペットの名前が言える！ Tell the app when you can do it.'),
      ('ペットの名前が言える？', 'Ready: ペットの名前が言える？ Tell the app when you can do it.'),
    ]) {
      test('the ready line adds no period after "$canDo" (RULE-15)', () {
        final g = _growth(
            goals: _goalsOf([
              _skill('pets', canDo, ['w1'])
            ]),
            after: _states(grown: ['w1']))!;
        expect(skillReadyLine(g), line);
      });
    }

    test('an own sheet lesson under a small goal names it (RULE-7)', () {
      final g = _growth(
        goals: _goalsOf([_pets]),
        sheet: _ownSheet(skillId: 'pets'),
        after: _states(grown: ['w1']),
      )!;
      expect(skillGrowthLine(g), 'Pets: 0 → 1 of 5 grown');
    });

    test('an own sheet lesson in its sheet skill names it (RULE-7)', () {
      final g = _growth(
        goals: _goalsOf([_greetings]),
        sheet: _ownSheet(),
        after: _states(grown: ['w1', 'w2', 'p1']),
        sheetGoals: {
          'L01': {'greet'}
        },
      )!;
      // Its items are the items of its lessons.
      expect(skillGrowthLine(g), 'Zoo trip: 0 → 3 of 3 grown');
      expect(goalGrowthLine(g), 'Talk with my neighbors: 1 of 1 skills done');
      // A sheet skill takes no "I did it", so it is never ready.
      expect(g.madeReady, isFalse);
    });

    test('a sheet skill on two goals names the main goal', () {
      final trip = _skill('trip', 'Trip', ['t1'], big: 'sooner');
      final g = _growth(
        goals: _goalsOf([_greetings, trip], big: const [_goal, _sooner]),
        sheet: _ownSheet(),
        sheetGoals: {
          'L01': {'greet', 'trip'}
        },
      )!;
      expect(goalGrowthLine(g), startsWith('Travel alone: '));
    });

    test('a lesson in no skill of a Little tree has none (RULE-7)', () {
      final linked = {
        'L01': {'greet'}
      };
      final goals = _goalsOf([_greetings]);
      expect(_growth(goals: GoalSnapshot.empty), isNull, reason: 'no goal');
      expect(_growth(goals: goals), isNull,
          reason: 'a course lesson that matches no small goal');
      expect(_growth(goals: goals, sheet: _ownSheet()), isNull,
          reason: 'a sheet with no linked goal');
      expect(
          _growth(
              goals: goals,
              sheet: _ownSheet(subject: 'Chemistry'),
              sheetGoals: linked),
          isNull,
          reason: 'a subject that is not vetted');
      expect(_growth(goals: goals, sheet: _ownSheet(), sheetGoals: linked),
          isNotNull,
          reason: 'the same sheet, vetted and linked');
    });
  });

  group('The skill and goal block', () {
    testWidgets('a first run shows the moves, the skill growth and the goal',
        (tester) async {
      await _pump(tester, _firstRun(),
          before: _pillBefore(), growth: _petsGrew());
      expect(_textAt(tester, _move),
          '1 ${stageName(ItemStage.seed)} became a ${stageName(ItemStage.leaves)}');
      expect(_textAt(tester, const ValueKey('lesson-stage-move 1')),
          '1 ${stageName(ItemStage.leaves)} became a ${stageName(ItemStage.bud)}');
      expect(find.byKey(const ValueKey('lesson-stage-move 2')), findsNothing);
      expect(_textAt(tester, _skillKey), 'Pets: 1 → 2 of 5 grown');
      expect(_textAt(tester, _goalKey),
          'Talk with my neighbors: 1 of 2 skills done');
      expect(find.byKey(_notGrownKey), findsNothing);
      expect(find.byKey(_readyKey), findsNothing);
    });

    testWidgets(
        'a first run with no grown item shows the count once and the Not grown yet line '
        '(RULE-4, RULE-11)', (tester) async {
      await _pump(tester, _firstRun(),
          before: _pillAt([ItemStage.seed, ItemStage.seed, ItemStage.leaves]),
          after: _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.leaves]),
          growth: _petsSame());
      expect(_textAt(tester, _skillKey), 'Pets: 1 of 5 grown');
      expect(
          _textAt(tester, _notGrownKey),
          'Not grown yet. Right answers on different days grow them, and daily '
          'practice brings them back.');
      expect(find.textContaining('→'), findsNothing);
      expect(find.textContaining('+0'), findsNothing);
    });

    testWidgets(
        'a first run with one item already grown shows only the count (RULE-11)',
        (tester) async {
      for (final grown in [
        ItemStage.bud,
        ItemStage.petals,
        ItemStage.blossom
      ]) {
        await _pump(tester, _firstRun(),
            before: _pillAt([ItemStage.seed, ItemStage.seed, grown]),
            after: _pillAt([ItemStage.leaves, ItemStage.seed, grown]),
            growth: _petsSame());
        expect(_textAt(tester, _skillKey), 'Pets: 1 of 5 grown');
        expect(find.byKey(_notGrownKey), findsNothing, reason: grown.name);
      }
    });

    testWidgets(
        'a repeat shows each count once, with no move, arrow, ready or Not grown yet '
        'line (RULE-5, RULE-11)', (tester) async {
      // No lesson item is grown, and the states moved under the run, so only the repeat
      // keeps each line away.
      final ready = _skill('pets', 'Pets', ['w1']);
      await _pump(tester, _repeatRun(),
          before: _pillAt([ItemStage.seed, ItemStage.seed, ItemStage.seed]),
          after: _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.leaves]),
          growth: _growth(
              goals: _goalsOf([ready]), after: _states(grown: ['w1']))!);
      expect(find.text(kRepeatEndLine), findsOneWidget);
      expect(find.byKey(_move), findsNothing);
      expect(_textAt(tester, _skillKey), 'Pets: 1 of 1 grown');
      expect(_textAt(tester, _goalKey),
          'Talk with my neighbors: 0 of 1 skills done');
      expect(find.byKey(_notGrownKey), findsNothing);
      expect(find.byKey(_readyKey), findsNothing);
    });

    testWidgets('a run that made the skill ready says so', (tester) async {
      final ready = _skill('pets', 'Pets', ['w1']);
      await _pump(tester, _firstRun(),
          growth: _growth(
              goals: _goalsOf([ready]), after: _states(grown: ['w1']))!);
      expect(_textAt(tester, _readyKey),
          'Ready: Pets. Tell the app when you can do it.');
    });

    testWidgets('a lesson in no skill shows the moves only (RULE-7)',
        (tester) async {
      await _pump(tester, _firstRun(),
          before: _pillAt([ItemStage.seed, ItemStage.seed, ItemStage.seed]),
          after: _pillAt([ItemStage.leaves, ItemStage.seed, ItemStage.seed]));
      expect(find.byKey(_move), findsOneWidget);
      for (final key in [_skillKey, _goalKey, _readyKey, _notGrownKey]) {
        expect(find.byKey(key), findsNothing, reason: '$key');
      }
    });

    testWidgets(
        'See your Little tree is the one main button, with no Next lesson and no Close '
        '(RULE-6)', (tester) async {
      await _pump(tester, _firstRun(), growth: _petsGrew());
      expect(
          find.descendant(
              of: find.byType(FilledButton), matching: find.text(kSeeYourTree)),
          findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(OutlinedButton), matching: find.text(kDoItAgain)),
          findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('The lesson session page fills the block', () {
    setUpAll(holdHttpRequests);

    const lesson = Lesson(
        sheetId: 'L01', number: 1, items: [_w1], tries: [_pickW1], minutes: 1);

    /// Opens [lesson], a lesson of one pick-only word, on [sheet]. Null is a course sheet.
    Future<void> pumpPage(WidgetTester tester, GoalSource goals,
        {LessonSheet? sheet,
        Future<Map<String, Set<String>>> Function()? loadSheetGoals}) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: LessonSessionPage(
          lessonId: lesson.id,
          store: JpStoreMemory(clock: () => _now),
          sheets: [
            sheet ??
                const LessonSheet(
                    id: 'L01', number: 1, title: 'Animals', lessons: [lesson])
          ],
          lookup: (id) => _PickItem(id),
          goals: goals,
          loadSheetGoals: loadSheetGoals,
          clock: FixedClock(_now),
          speak: (_) async => null,
        ),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> answer(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('choice cat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lesson-next')));
      await tester.pumpAndSettle();
      expect(find.text(kWhatGrew), findsOneWidget);
    }

    testWidgets('from the goals and the states before and after the run',
        (tester) async {
      await pumpPage(
          tester,
          _Goals(() async => _goalsOf([
                _skill('pets', 'Pets', ['w1', 'x1'])
              ])));
      await answer(tester);
      // A pick-only word is grown after one right answer.
      expect(_textAt(tester, _move),
          '1 ${stageName(ItemStage.seed)} became a ${stageName(ItemStage.bud)}');
      expect(_textAt(tester, _skillKey), 'Pets: 0 → 1 of 2 grown');
      expect(_textAt(tester, _goalKey),
          'Talk with my neighbors: 0 of 1 skills done');

      await _tap(tester, const ValueKey('lesson-again'));
      expect(find.text(kWhatGrew), findsNothing);
      await answer(tester);
      expect(find.text(kRepeatEndLine), findsOneWidget);
      expect(find.byKey(_move), findsNothing);
      expect(_textAt(tester, _skillKey), 'Pets: 1 of 2 grown');
    });

    testWidgets('after What grew shows, when the goals load late',
        (tester) async {
      final late = Completer<GoalSnapshot>();
      await pumpPage(tester, _Goals(() => late.future));
      await answer(tester);
      expect(find.byKey(_move), findsOneWidget);
      expect(find.byKey(_skillKey), findsNothing);
      late.complete(_goalsOf([
        _skill('pets', 'Pets', ['w1'])
      ]));
      await tester.pumpAndSettle();
      expect(_textAt(tester, _skillKey), 'Pets: 0 → 1 of 1 grown');
      expect(find.byKey(_readyKey), findsOneWidget);
    });

    testWidgets('and drops the growth of a run that Do it again left',
        (tester) async {
      final loads = [Completer<GoalSnapshot>(), Completer<GoalSnapshot>()];
      final goals = _goalsOf([
        _skill('pets', 'Pets', ['w1'])
      ]);
      var n = 0;
      await pumpPage(tester, _Goals(() => loads[n++].future));
      await answer(tester);
      await _tap(tester, const ValueKey('lesson-again'));
      loads.first.complete(goals);
      await tester.pumpAndSettle();
      await answer(tester);
      expect(find.byKey(_skillKey), findsNothing);
      // The repeat's own load still fills the block.
      loads.last.complete(goals);
      await tester.pumpAndSettle();
      expect(_textAt(tester, _skillKey), 'Pets: 1 of 1 grown');
    });

    testWidgets('from the goal links of an own sheet lesson (RULE-7)',
        (tester) async {
      await pumpPage(tester, _Goals(() async => _goalsOf([_greetings])),
          sheet: _ownSheet(lesson: lesson),
          loadSheetGoals: () async => {
                'L01': {'greet'}
              });
      await answer(tester);
      expect(_textAt(tester, _skillKey), 'Zoo trip: 0 → 1 of 1 grown');
      expect(_textAt(tester, _goalKey),
          'Talk with my neighbors: 1 of 1 skills done');
    });

    testWidgets('with the moves only when the goal links fail, and reports it',
        (tester) async {
      final caught = CaughtCapture();
      await pumpPage(tester, _Goals(() async => _goalsOf([_greetings])),
          sheet: _ownSheet(lesson: lesson),
          loadSheetGoals: () => Future.error(StateError('no links')));
      await answer(tester);
      expect(find.byKey(_move), findsOneWidget);
      expect(find.byKey(_skillKey), findsNothing);
      expect(caught.stop().single.reason, kGoalLinksReadReason);
    });

    testWidgets('with the moves only when the goals fail, and reports it',
        (tester) async {
      final caught = CaughtCapture();
      await pumpPage(
          tester, _Goals(() => Future.error(StateError('no goals'))));
      await answer(tester);
      expect(find.byKey(_move), findsOneWidget);
      expect(find.byKey(_skillKey), findsNothing);
      expect(caught.stop().single.error, isA<StateError>());
    });
  });
}

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

class _Goals extends GoalSource {
  const _Goals(this._load);
  final Future<GoalSnapshot> Function() _load;
  @override
  Future<GoalSnapshot> load() => _load();
}

/// A word with one format, pick, so one right answer grows it.
class _PickItem implements ItemDefLike {
  const _PickItem(this.id);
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
