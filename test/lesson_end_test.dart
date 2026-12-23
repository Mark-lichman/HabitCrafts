// The lesson end, "What grew" (plan 2026-12-16-lessons-and-learning-tree, Task 10, board R3End).
//
// The end shows each item with its stage icon and its gains, the lesson pill's new fill, a
// note that practice continues from tomorrow, Do it again (which grows nothing) and See your
// tree. Tick counts come from kFormatCreditsNeeded, never from literals: code owns every rule
// number.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart'
    show progressGainLabel;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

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

Future<_Taps> _pump(WidgetTester tester, LessonRun run,
    {LessonPill? before}) async {
  final taps = _Taps();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonEndWidget(
        run: run,
        pill: _pillAfter(),
        pillBefore: before,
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
}
