// Widget tests for the probe widgets (plan 2026-11-02, Task 19).
//
// Each probe kind is driven to each grade it can report, with a fake pronunciation service,
// and the test reads the `DrillAnswer` draft the widget hands on: the grade, the
// template, the hint level, the revealed flag, the Say-it flag and whether the answer was
// already on screen. Every widget shows the item's state pill: ticks per format while
// Learning, then checks while it waits, never a date (plan 2026-11-30, Task 10, End state 11).
//
// The rules under test: a hinted answer is hinted, never clear (PIN-3); a hint ladder's
// revealing rung grades any answer wrong (D17); on a self-graded probe Got it after the
// reveal is clear and Missed it is wrong (PIN-13); unverified is never wrong before the
// revealing rung (after it, a spoken unverified is wrong, plan 2026-11-06, ASK-3); an empty Check
// is no attempt; a wrong never hides the answer, and a typed one shows the learner's too
// (operator ruling 2026-11-05); every typed answer box reads "Type in hiragana".
//
// Look at the sheet (plan 2026-11-06, Task 2; plan 2026-11-30, Task 8, End state 9): every
// draft after a look is marked `lookedAtLesson`, so a clear or a wrong after it earns nothing
// and is not a miss (`creditOf`); a clear is hinted at its own hint level and every other
// field of the draft is kept, at its default and at its set value; the link names the lesson
// of each kind and never prints a card's answer, over the whole catalog.
//
// Help without penalty (plan 2026-11-30, Task 8, End state 9): the word ladder runs a partial
// hint (the first hiragana), then the full answer; a fill-in offers its grammar hint, then
// Show answer. An answer after the last rung or Show answer says it earns nothing and is not
// a miss ([kAnswerShownVerdict]); a wrong after a partial hint reads as a plain wrong.
//
// Spoken answers through Azure (plan 2026-11-06, Task 5, PIN-2, PIN-10, D10): a word's spoken
// answer is scored by a fake PronunciationService (test/support/fake_pronunciation.dart)
// against its hiragana; correct is clear, close is hinted and marked `spokenClose` (unless a
// hint was taken), wrong is wrong, and unverified writes an unscored draft at once with no Got
// it or Missed it, or a wrong one after the revealing rung (plan 2026-11-06, ASK-3). A lesson
// review drops the close mark. The mark reaches the attempt log.
//
// The say card (plan 2026-11-06, Task 6, PIN-12): it shows the prompt only until a scored
// answer, is scored through the same fake against its hiragana with the same grades, never
// writes on the Say-it track, and names what to say for each kind; a particle's choose card
// grades its one right option clear and the others wrong.
//
// Teach cards and hear cards (plan 2026-11-30, Task 7, End state 8): a word's teach card shows
// the item, its picture and meaning, plays it, and its Speak hands on nothing; a pattern's
// shows its grammar point and one example sentence; every course item has a teach card. A
// hear card plays the word's hiragana and shows no Japanese text before or after the answer;
// the right meaning is clear on the hear template and a wrong one is wrong; every course
// word has a hear card with 3 different English meanings.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/listening_bars.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/pronunciation_service.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart'
    show coursePicture, wordPicture;

import 'jp_screen_harness.dart' show ReportCapture, kReportCaughtLibrary;
import 'support/fake_pronunciation.dart';

// --- items -------------------------------------------------------------------

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// The test course catalog, the oracle for what a link line may show.
final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

final _grammar = ItemDef(
  id: 'mari.L26.1',
  kind: ItemKind.grammar,
  title: '〜んです',
  prereqLevel: 2,
  lesson: 26,
  probes: const [
    ProbeDef(
        id: 'p0', template: 'choose', text: 'あした テストが ＿＿んです。', answer: 'ある'),
    ProbeDef(
        id: 'p1',
        template: 'fill',
        text: 'きょうは しごとが やすみ＿＿。',
        answer: 'なんです',
        production: true),
    ProbeDef(
        id: 'ex0',
        template: kSayItTemplate,
        text: 'あたまが いたいんです。',
        answer: 'あたまが いたいんです。',
        production: true,
        selfGraded: true,
        scored: false),
  ],
);

final _word = ItemDef(
  id: 'L30_02',
  kind: ItemKind.word,
  title: 'かばん',
  prereqLevel: 1,
  lesson: 30,
  probes: const [
    ProbeDef(
        id: 'card',
        template: 'card',
        text: 'bag',
        answer: 'かばん',
        selfGraded: true),
    ProbeDef(
        id: 'spoken',
        template: 'spoken',
        text: 'bag',
        answer: 'かばん',
        production: true),
    ProbeDef(
        id: 'typed',
        template: 'typed',
        text: 'bag',
        answer: 'かばん',
        production: true),
  ],
);

final _conj = ItemDef(
  id: conjugationItemId('te', 1),
  kind: ItemKind.conjugation,
  title: 'te, group 1',
  prereqLevel: 0,
  probes: const [
    ProbeDef(
        id: 'かく',
        template: kConjugateTemplate,
        text: 'かく',
        answer: 'かいて',
        production: true,
        selfGraded: true),
  ],
);

final _pair = ItemDef(
  id: 'pair.aku',
  kind: ItemKind.pair,
  title: 'あく / あける',
  prereqLevel: 0,
  probes: const [
    ProbeDef(
        id: kPairToTransitive,
        template: kPairToTransitive,
        text: 'あく',
        answer: 'あける',
        selfGraded: true),
    ProbeDef(
        id: kPairToIntransitive,
        template: kPairToIntransitive,
        text: 'あける',
        answer: 'あく',
        selfGraded: true),
  ],
);

final _row = ItemDef(
  id: tableRowItemId('counters', 'ほん'),
  kind: ItemKind.tableRow,
  title: 'Counters: ほん',
  prereqLevel: 0,
  probes: const [
    ProbeDef(
        id: '3',
        template: kCellTemplate,
        text: 'ほん 3',
        answer: 'さんぼん',
        selfGraded: true,
        irregular: true),
  ],
);

ProbeDef _probe(ItemDef item, String id) =>
    item.probes.firstWhere((p) => p.id == id);

/// The word's say card, as the catalog builds it (plan 2026-11-06, Task 6).
const _sayWord = ProbeDef(
    id: kWordSayCardId,
    template: kSayCardTemplate,
    text: 'bag',
    answer: 'かばん',
    production: true);

MasteryState _learning(String id, int n) => MasteryState(
      itemId: id,
      status: MasteryStatus.learning,
      credits: [
        for (var i = 0; i < n; i++)
          ClearRef(day: i, template: 't', production: false, probeId: 'p$i'),
      ],
    );

/// A Learning state with [ticks] credits on each template, each on its own day.
MasteryState _ticked(String id, Map<String, int> ticks) => MasteryState(
      itemId: id,
      status: MasteryStatus.learning,
      credits: [
        for (final e in ticks.entries)
          for (var i = 0; i < e.value; i++)
            ClearRef(
                day: i,
                template: e.key,
                production: false,
                probeId: '${e.key}$i'),
      ],
    );

// --- harness -----------------------------------------------------------------

/// The drafts a widget handed on, in order.
class Answers {
  final List<DrillAnswer> list = [];
  void call(DrillAnswer a) => list.add(a);
  DrillAnswer get single {
    expect(list, hasLength(1), reason: 'exactly one answer reported');
    return list.single;
  }
}

Future<void> _pump(WidgetTester tester, Widget probe) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SingleChildScrollView(child: probe))));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pump();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

void _expectDraft(
  DrillAnswer a, {
  required String itemId,
  required String probeId,
  required String template,
  required Grade grade,
  int hintLevel = 0,
  bool revealed = false,
  bool? selfGraded,
  bool sayIt = false,
}) {
  expect(a.itemId, itemId);
  expect(a.probeId, probeId);
  expect(a.template, template);
  expect(a.grade, grade);
  expect(a.hintLevel, hintLevel);
  expect(a.revealed, revealed);
  if (selfGraded != null) expect(a.selfGraded, selfGraded);
  expect(a.sayIt, sayIt);
  // Every draft makes a valid Attempt: a clear never carries a hint (PIN-3).
  if (a.grade == Grade.clear) expect(a.hintLevel, 0);
}

void main() {
  group('state pill', () {
    const all = {
      AttemptFormat.pick,
      AttemptFormat.hear,
      AttemptFormat.say,
      AttemptFormat.write
    };

    test(
        'New and Learning show ticks per format, only the formats the item has, and no '
        'state word (plan 2026-11-30, Task 10; operator ruling 2026-11-05)',
        () {
      expect(probeStateLabel(const MasteryState.initial('x'), formats: all),
          'Pick ○ · Hear ○○○ · Say ○○○ · Write ○○○');
      expect(
          probeStateLabel(_ticked('x', {'card': 1, 'typed': 2, 'spoken': 3}),
              formats: all),
          'Pick ✓ · Hear ○○○ · Say ✓✓✓ · Write ✓✓○');
      // A format the item does not have is not shown.
      expect(
          probeStateLabel(_ticked('x', {'typed': 1}),
              formats: {AttemptFormat.say, AttemptFormat.write}),
          'Say ○○○ · Write ✓○○');
      // A credit on a template this build does not know ticks no format.
      expect(probeStateLabel(_learning('x', 2), formats: {AttemptFormat.pick}),
          'Pick ○');
      expect(probeStateLabel(_ticked('x', {'card': 1}), formats: const {}),
          kLearningLabel,
          reason: 'an item with no format shows its state word');
      expect(
          probeStateLabel(const MasteryState.initial('x'), formats: const {}),
          kNewLabel);
      for (final s in [
        const MasteryState.initial('x'),
        _ticked('x', {'card': 1, 'typed': 2}),
      ]) {
        expect(probeStateLabel(s, formats: all), isNot(contains(' of 4')),
            reason: 'the old rule\'s n of 4 clears is gone');
      }
    });

    test('formatTicks: earned ticks first, then open ones, never past the need',
        () {
      expect(formatTicks(0, 3), '○○○');
      expect(formatTicks(2, 3), '✓✓○');
      expect(formatTicks(5, 3), '✓✓✓');
      expect(formatTicks(1, 1), '✓');
    });

    test(
        'a Waiting item shows its checks and never a date (plan 2026-11-30, Task 10)',
        () {
      const waiting = MasteryState(
          itemId: 'x',
          status: MasteryStatus.waiting,
          checks: 2,
          leftLearningOn: 30,
          checkFrom: 37,
          credits: [
            ClearRef(day: 30, template: 't', production: false, probeId: 'p')
          ]);
      expect(kWaitingLabel, 'Waiting for a surprise check');
      expect(probeStateLabel(waiting, formats: all),
          'Waiting for a surprise check · 2 of 3 checks');
      expect(probeStateLabel(waiting.copyWith(checks: 0), formats: all),
          'Waiting for a surprise check · 0 of 3 checks');
      // The only digits are the check count: no day, no date.
      expect(
          probeStateLabel(waiting, formats: all).replaceAll(checksLabel(2), ''),
          isNot(matches(RegExp(r'\d'))));
    });

    test(
        'a Mastered item says Mastered, with its checks while a miss has reset them; a '
        'cached Shaky item reads as Mastered', () {
      const mastered = MasteryState(
          itemId: 'x',
          status: MasteryStatus.mastered,
          masteredOn: 40,
          checks: 3,
          leftLearningOn: 20,
          checkFrom: 40);
      expect(probeStateLabel(mastered, formats: all), 'Mastered');
      expect(probeStateLabel(mastered.copyWith(checks: 0), formats: all),
          'Mastered · 0 of 3 checks');
      expect(
          probeStateLabel(
              const MasteryState(
                  itemId: 'x',
                  status: MasteryStatus.shaky,
                  credits: [
                    ClearRef(
                        day: 3, template: 't', production: false, probeId: 'p')
                  ]),
              formats: all),
          'Mastered · 0 of 3 checks');
      for (final s in MasteryStatus.values) {
        expect(
            probeStateLabel(const MasteryState.initial('x').copyWith(status: s),
                formats: all),
            isNot(contains('Shaky')),
            reason: '$s: the old rule\'s labels are gone');
      }
    });

    test(
        'itemStateLabel: Mastered, waiting for a surprise check, Learning or New',
        () {
      MasteryState of(MasteryStatus s, {int checks = 0}) =>
          const MasteryState.initial('x').copyWith(status: s, checks: checks);
      expect(itemStateLabel(of(MasteryStatus.mastered, checks: 3)), 'Mastered');
      expect(itemStateLabel(of(MasteryStatus.mastered)), 'Mastered',
          reason: 'a miss after Mastered keeps the label');
      expect(itemStateLabel(of(MasteryStatus.shaky)), 'Mastered');
      expect(itemStateLabel(of(MasteryStatus.waiting, checks: 1)),
          'Waiting for a surprise check');
      expect(itemStateLabel(of(MasteryStatus.learning)), 'Learning');
      expect(itemStateLabel(of(MasteryStatus.neu)), 'New');
    });

    testWidgets('every probe widget shows the pill with the ticks of its item',
        (tester) async {
      // One pick tick and two write ticks.
      final state = _ticked('any', {'card': 1, 'typed': 2});
      final pron = FakePronunciation();
      final widgets = <Widget>[
        ChooseProbe(
            item: _grammar,
            probe: _probe(_grammar, 'p0'),
            state: state,
            options: const ['ある', 'あります', 'あって'],
            onAnswer: (_) {}),
        TypedFillProbe(
            item: _grammar,
            probe: _probe(_grammar, 'p1'),
            state: state,
            checkItem: const {'answer': 'なんです'},
            onAnswer: (_) {}),
        WordRecallProbe(
            item: _word,
            probe: _probe(_word, 'spoken'),
            state: state,
            pronunciation: pron,
            onAnswer: (_) {}),
        ConjugationProbe(
            item: _conj,
            probe: _conj.probes.single,
            state: state,
            onAnswer: (_) {}),
        PairProbe(
            item: _pair,
            probe: _probe(_pair, kPairToTransitive),
            state: state,
            onAnswer: (_) {}),
        TableCellProbe(
            item: _row,
            probe: _row.probes.single,
            state: state,
            onAnswer: (_) {}),
        SayItProbe(
            item: _grammar,
            probe: _probe(_grammar, 'ex0'),
            state: state,
            pronunciation: pron,
            onAnswer: (_) {}),
        SayCardProbe(
            item: _word,
            probe: _sayWord,
            state: state,
            pronunciation: pron,
            onAnswer: (_) {}),
      ];
      final items = [
        _grammar,
        _grammar,
        _word,
        _conj,
        _pair,
        _row,
        _grammar,
        _word
      ];
      expect(items, hasLength(widgets.length));
      for (final (i, w) in widgets.indexed) {
        await _pump(tester, w);
        final label = probeStateLabel(state, formats: items[i].formats);
        expect(label, contains(kTickDone),
            reason: '${w.runtimeType}: the fixture item has a ticked format');
        expect(find.text(label), findsOneWidget,
            reason: '${w.runtimeType} shows the pill');
        expect(find.textContaining('of 4'), findsNothing,
            reason: '${w.runtimeType}: the old n of 4 is gone');
        expect(find.textContaining('Learning'), findsNothing,
            reason: '${w.runtimeType}: no state word beside the section line');
      }
      // The literal oracle on the word fixture, which has no hear card: no Hear ticks.
      expect(_word.formats,
          {AttemptFormat.pick, AttemptFormat.say, AttemptFormat.write});
      await _pump(tester, widgets[2]);
      expect(find.text('Pick ✓ · Say ○○○ · Write ✓✓○'), findsOneWidget);
    });

    testWidgets('a new item reads its open ticks and no state word',
        (tester) async {
      await _pump(
          tester,
          ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState.initial('conj.te.g1'),
              onAnswer: (_) {}));
      expect(
          find.text(probeStateLabel(const MasteryState.initial('conj.te.g1'),
              formats: _conj.formats)),
          findsOneWidget);
      expect(find.textContaining(kTickOpen), findsOneWidget);
      expect(find.textContaining('New'), findsNothing);
    });

    testWidgets('a Waiting item shows its checks and no date', (tester) async {
      await _pump(
          tester,
          ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState(
                  itemId: 'conj.te.g1',
                  status: MasteryStatus.waiting,
                  checks: 1,
                  leftLearningOn: 30,
                  checkFrom: 34),
              onAnswer: (_) {}));
      expect(find.text('Waiting for a surprise check · 1 of 3 checks'),
          findsOneWidget);
    });
  });

  group('typed answer boxes (operator ruling 2026-11-05)', () {
    testWidgets('every typed answer box asks for hiragana in words',
        (tester) async {
      for (final w in [
        TypedFillProbe(
            item: _grammar,
            probe: _probe(_grammar, 'p1'),
            state: const MasteryState.initial('mari.L26.1'),
            checkItem: const {'answer': 'なんです'},
            onAnswer: (_) {}),
        WordRecallProbe(
            item: _word,
            probe: _probe(_word, 'spoken'),
            state: const MasteryState.initial('L30_02'),
            pronunciation: FakePronunciation(),
            onAnswer: (_) {}),
      ]) {
        await _pump(tester, w);
        expect(find.text('Type in hiragana'), findsOneWidget,
            reason: '${w.runtimeType}');
        expect(find.text('ひらがな'), findsNothing, reason: '${w.runtimeType}');
      }
    });
  });

  group('choose', () {
    Future<Answers> pick(WidgetTester tester, String option) async {
      final answers = Answers();
      await _pump(
          tester,
          ChooseProbe(
              item: _grammar,
              probe: _probe(_grammar, 'p0'),
              state: const MasteryState.initial('mari.L26.1'),
              options: const ['ある', 'あります', 'あって'],
              onAnswer: answers.call));
      await _tap(tester, option);
      return answers;
    }

    testWidgets('the right option is clear', (tester) async {
      final a = await pick(tester, 'ある');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p0',
          template: 'choose',
          grade: Grade.clear,
          selfGraded: false);
    });

    testWidgets('a wrong option is wrong, and the options lock',
        (tester) async {
      final a = await pick(tester, 'あります');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p0',
          template: 'choose',
          grade: Grade.wrong);
      await tester.tap(find.text('ある'));
      await tester.pump();
      expect(a.list, hasLength(1), reason: 'one answer per probe');
    });

    testWidgets('the English is free: a right pick after it is still clear',
        (tester) async {
      final answers = Answers();
      await _pump(
          tester,
          ChooseProbe(
              item: _grammar,
              probe: _probe(_grammar, 'p0'),
              state: const MasteryState.initial('mari.L26.1'),
              options: const ['ある', 'あります', 'あって'],
              english: 'I have a test tomorrow, you see.',
              onAnswer: answers.call));
      expect(find.text('I have a test tomorrow, you see.'), findsNothing);
      await _tap(tester, 'Show English');
      expect(find.text('I have a test tomorrow, you see.'), findsOneWidget);
      await _tap(tester, 'ある');
      _expectDraft(answers.single,
          itemId: 'mari.L26.1',
          probeId: 'p0',
          template: 'choose',
          grade: Grade.clear,
          selfGraded: false);
    });
  });

  group('typed fill', () {
    Future<Answers> open(WidgetTester tester,
        {Map<String, dynamic> checkItem = const {'answer': 'なんです'}}) async {
      final answers = Answers();
      await _pump(
          tester,
          TypedFillProbe(
              item: _grammar,
              probe: _probe(_grammar, 'p1'),
              state: const MasteryState.initial('mari.L26.1'),
              hint: 'A noun needs な before んです',
              english: 'Today is my day off, you see.',
              checkItem: checkItem,
              onAnswer: answers.call));
      return answers;
    }

    testWidgets('the hint stays behind a tap', (tester) async {
      await open(tester);
      expect(find.text('A noun needs な before んです'), findsNothing);
      await _tap(tester, 'Show grammar hint');
      expect(find.text('A noun needs な before んです'), findsOneWidget);
    });

    testWidgets('the English stays behind its own tap', (tester) async {
      await open(tester);
      expect(find.text('Today is my day off, you see.'), findsNothing);
      await _tap(tester, 'Show English');
      expect(find.text('Today is my day off, you see.'), findsOneWidget);
      expect(find.text('Show English'), findsNothing);
      expect(find.text('Show grammar hint'), findsOneWidget,
          reason: 'the grammar hint is still on offer');
    });

    testWidgets('a right answer after the English is still clear (ruling)',
        (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Show English');
      await _type(tester, 'なんです');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.clear,
          selfGraded: false);
    });

    testWidgets('the English and the grammar hint together are hinted',
        (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Show English');
      await _tap(tester, 'Show grammar hint');
      await _type(tester, 'なんです');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.hinted,
          hintLevel: 1);
    });

    testWidgets('a right answer with no hint is clear', (tester) async {
      final a = await open(tester);
      await _type(tester, 'なんです');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.clear,
          selfGraded: false);
      expect(a.single.production, isTrue);
    });

    testWidgets('a right answer after the hint is hinted (PIN-3)',
        (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Show grammar hint');
      await _type(tester, 'なんです');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.hinted,
          hintLevel: 1);
    });

    testWidgets('a wrong kana answer is wrong', (tester) async {
      final a = await open(tester);
      await _type(tester, 'です');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.wrong);
      // Both answers show: the learner's, and the sentence with the part filled in.
      expect(find.text('Your answer: です'), findsOneWidget);
      expect(find.text('きょうは しごとが やすみなんです。'), findsOneWidget,
          reason: 'the full answer shows');
      expect(find.text('Not this time.'), findsNothing);
      expect(a.single.answerShown, isFalse,
          reason: 'the answer was not on screen before the check');
    });

    testWidgets('Show answer is wrong and recorded as revealed',
        (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Show answer');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.wrong,
          revealed: true);
      expect(find.text('きょうは しごとが やすみなんです。'), findsOneWidget,
          reason: 'Show answer shows the full answer');
      expect(find.textContaining('Your answer'), findsNothing,
          reason: 'nothing was typed');
      expect(a.single.answerShown, isFalse);
      // A reveal is help: the card says it earns nothing and is not a miss (Task 8).
      expect(find.text(kAnswerShownVerdict), findsOneWidget);
      expect(find.text('Not quite.'), findsNothing);
      expect(a.single.revealed && !a.single.selfGraded, isTrue,
          reason: 'logged as a reveal on a machine-checked card: usedHelp');
    });

    testWidgets(
        'the ladder on a fill-in: the grammar hint (partial) comes before Show answer '
        '(full), and a wrong after the hint still reads as a plain wrong',
        (tester) async {
      final a = await open(tester);
      expect(find.text('Show grammar hint'), findsOneWidget);
      await _tap(tester, 'Show grammar hint');
      expect(find.text('Show answer'), findsOneWidget,
          reason: 'the full answer is the next rung');
      await _type(tester, 'です');
      await _tap(tester, 'Check');
      expect(a.single.grade, Grade.wrong);
      expect(a.single.hintLevel, 1);
      expect(find.text('Not quite.'), findsOneWidget,
          reason:
              'the learner answered; only the answer itself was not asked for');
      expect(find.text(kAnswerShownVerdict), findsNothing);
    });

    test('the blank is filled with the answer, the parts around it kept', () {
      expect(fillBlank('きょうは しごとが やすみ＿＿。', 'なんです'),
          ('きょうは しごとが やすみ', 'なんです', '。'));
      expect(fillBlank('no blank', 'x'), ('', 'x', ''));
    });

    testWidgets('an empty Check is not an attempt', (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Check');
      expect(a.list, isEmpty);
    });

    testWidgets('the empty-Check message clears once an answer is checked',
        (tester) async {
      final a = await open(tester);
      await _tap(tester, 'Check');
      expect(find.text('Type an answer first.'), findsOneWidget);
      await _type(tester, 'なんです');
      await _tap(tester, 'Check');
      expect(a.single.grade, Grade.clear);
      expect(find.text('Type an answer first.'), findsNothing);
    });

    testWidgets('an accepted alternate form is clear', (tester) async {
      final a = await open(tester, checkItem: const {
        'answer': 'いったら',
        'accepted': ['いけば'],
      });
      await _type(tester, 'いけば');
      await _tap(tester, 'Check');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.clear,
          selfGraded: false);
    });

    testWidgets('an answer the matcher cannot judge: Got it is self',
        (tester) async {
      final a = await open(tester);
      await _type(tester, '何です');
      await _tap(tester, 'Check');
      expect(a.list, isEmpty, reason: 'waits for the self-mark');
      await _tap(tester, 'Got it');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.self);
    });

    testWidgets('an answer the matcher cannot judge: Missed it is wrong',
        (tester) async {
      final a = await open(tester);
      await _type(tester, '何です');
      await _tap(tester, 'Check');
      await _tap(tester, 'Missed it');
      _expectDraft(a.single,
          itemId: 'mari.L26.1',
          probeId: 'p1',
          template: 'fill',
          grade: Grade.wrong);
    });
  });

  group('word recall', () {
    late FakePronunciation pron;
    late Answers answers;

    Future<void> open(WidgetTester tester, {String probe = 'spoken'}) async {
      pron = FakePronunciation();
      answers = Answers();
      await _pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _probe(_word, probe),
              state: _learning('L30_02', 1),
              pronunciation: pron,
              hintSteps: const ['Meaning: bag', 'Starts with 「か」', 'かばん'],
              onAnswer: answers.call));
    }

    /// Says the word: the check is scored by sound against the word's hiragana (PIN-2).
    Future<void> say(WidgetTester tester, Judgement j) async {
      await _tap(tester, 'Say it');
      expect(pron.referenceTexts.last, 'かばん',
          reason: 'Azure scores the spoken answer against the hiragana');
      pron.answer(j);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the picture prompt shows the meaning', (tester) async {
      await open(tester);
      expect(find.text('bag'), findsOneWidget);
    });

    testWidgets('the picture shows from the course when a picture is given',
        (tester) async {
      expect(wordPicture('L30_02'), 'L30_02.webp');
      await open(tester);
      expect(find.byType(Image), findsNothing,
          reason: 'no picture file, no picture');
      await _pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _probe(_word, 'spoken'),
              state: _learning('L30_02', 1),
              pronunciation: pron,
              picture: wordPicture('L30_02'),
              onAnswer: answers.call));
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, coursePicture('L30_02.webp'),
          reason: 'the course source gives the picture, not the app bundle');
    });

    testWidgets('a correct Azure score with no hint is clear', (tester) async {
      await open(tester);
      await say(tester, Judgement.correct);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.clear,
          selfGraded: false);
      expect(answers.single.spokenClose, isFalse);
      expect(pron.checks, hasLength(1), reason: 'one check per answer');
    });

    testWidgets(
        'a close Azure score is hinted and marked close, so it earns no credit '
        '(PIN-10)', (tester) async {
      await open(tester);
      await say(tester, Judgement.close);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.hinted,
          selfGraded: false);
      expect(answers.single.spokenClose, isTrue);
      expect(find.text(kSpokenCloseVerdict), findsOneWidget);
      expect(find.text('かばん'), findsOneWidget, reason: 'the answer shows');
    });

    testWidgets('a close after a hint is an ordinary hinted answer, unmarked',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await say(tester, Judgement.close);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.hinted,
          hintLevel: 1);
      expect(answers.single.spokenClose, isFalse,
          reason: 'the hint made it an ordinary hinted answer, so it is not '
              'marked close');
    });

    testWidgets('a wrong Azure score is wrong, and the answer shows',
        (tester) async {
      await open(tester);
      await say(tester, Judgement.wrong);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.wrong);
      expect(answers.single.spokenClose, isFalse);
      expect(answers.single.answerShown, isFalse,
          reason: 'the session holds the card with the answer under one Next');
      expect(find.text('かばん'), findsOneWidget, reason: 'the answer shows');
      expect(find.textContaining('Heard:'), findsNothing,
          reason: 'Azure scores by sound; there is no transcript to show');
    });

    testWidgets('right after one hint is hinted, with the level carried',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      expect(find.text('Meaning: bag'), findsOneWidget);
      await say(tester, Judgement.correct);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.hinted,
          hintLevel: 1);
    });

    testWidgets('the revealing hint level grades a right answer wrong',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'More');
      await _tap(tester, 'More');
      expect(find.text('More'), findsNothing, reason: 'the ladder has ended');
      await say(tester, Judgement.correct);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.wrong,
          hintLevel: 3,
          revealed: true);
      // The last rung showed the answer: help, no credit and no miss (Task 8).
      expect(find.text(kAnswerShownVerdict), findsOneWidget);
      expect(find.text('Not quite.'), findsNothing);
      expect(answers.single.answerShown, isTrue,
          reason: 'the session gives no second try after the answer showed');
    });

    testWidgets(
        'the ladder runs partial hint, then the full answer (Learning rule 4)',
        (tester) async {
      answers = Answers();
      // The app's own ladder: no hintSteps, so the card uses wordHintSteps.
      await _pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _probe(_word, 'spoken'),
              state: _learning('L30_02', 1),
              pronunciation: FakePronunciation(),
              onAnswer: answers.call));
      final steps = wordHintSteps(_probe(_word, 'spoken'));
      expect(steps, hasLength(2));
      expect(steps.last, _probe(_word, 'spoken').answer,
          reason: 'the last rung is the full answer');
      expect(steps.first, startsWith('Starts with'),
          reason: 'the first rung is partial: the first hiragana');
      await _tap(tester, 'Give me a hint');
      expect(find.text(steps.first), findsOneWidget);
      expect(find.text(steps.last), findsNothing,
          reason: 'the partial hint hides the answer');
      for (var i = 1; i < steps.length; i++) {
        await _tap(tester, 'More');
      }
      expect(find.text(steps.last), findsOneWidget);
      expect(find.text('More'), findsNothing);
      expect(answers.list, isEmpty, reason: 'a hint is no answer');
    });

    testWidgets(
        'an unverified check (no connection) writes an unscored draft at once, '
        'with no Got it or Missed it (PIN-2, D10)', (tester) async {
      await open(tester);
      await say(tester, Judgement.unverified);
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.unscored,
          selfGraded: false);
      expect(answers.single.spokenClose, isFalse);
      expect(find.text('Got it'), findsNothing,
          reason: 'no self-mark can clear the spoken mode');
      expect(find.text('Missed it'), findsNothing);
      expect(find.text(kSpokenUnscoredLine), findsOneWidget);
      expect(find.text('Say it'), findsNothing, reason: 'the card is answered');
    });

    testWidgets(
        'an unverified check after the revealing hint is wrong (plan 2026-11-06, ASK-3)',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'More');
      await _tap(tester, 'More');
      await say(tester, Judgement.unverified);
      expect(answers.single.grade, Grade.wrong,
          reason: 'the reveal rule runs before the unverified rule');
      expect(answers.single.hintLevel, 3);
      expect(answers.single.spokenClose, isFalse);
      expect(find.text(kSpokenUnscoredLine), findsNothing,
          reason: 'the answer is graded, not unscored');
    });

    testWidgets('the controls are disabled while the check runs',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      expect(find.text('Say it'), findsNothing);
      await tester.tap(find.text('Listening'), warnIfMissed: false);
      await tester.pump();
      expect(pron.checks, hasLength(1), reason: 'one check at a time');
      await tester.tap(find.text('Skip'), warnIfMissed: false);
      await tester.pump();
      expect(answers.list, isEmpty, reason: 'no answer while checking');
      pron.answer(Judgement.correct);
      await tester.pump();
      expect(answers.list, hasLength(1));
    });

    testWidgets('leaving the probe mid-check cancels it and drops the result',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(pron.cancels, 1);
      await tester.pump();
      expect(answers.list, isEmpty);
    });

    testWidgets(
        'a check that throws frees the controls, reports the error and writes no draft',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      expect(find.text('Listening'), findsOneWidget);
      final capture = ReportCapture();
      pron.fail(StateError('recorder gone'));
      await tester.pump();
      await tester.pump();
      final reports = capture.stop();
      expect(reports, hasLength(1), reason: 'the failure is reported');
      expect(reports.single.exception, isA<StateError>());
      expect(reports.single.library, kReportCaughtLibrary);
      expect(answers.list, isEmpty, reason: 'a failed check is no attempt');
      expect(find.text('Listening'), findsNothing);
      expect(find.text('Say it'), findsOneWidget);
      // The controls work again: the hint ladder, then a Skip that reports.
      await _tap(tester, 'Give me a hint');
      expect(find.text('Meaning: bag'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      await _tap(tester, 'Skip');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.unscored,
          hintLevel: 1);
    });

    testWidgets('a check that throws after the probe has gone touches no state',
        (tester) async {
      await open(tester);
      pron.holdOnCancel = true;
      await _tap(tester, 'Say it');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(pron.cancels, 1);
      final capture = ReportCapture();
      pron.fail(StateError('recorder gone'));
      await tester.pump();
      final reports = capture.stop();
      // One report, the check's own. A setState after dispose would throw, and the test
      // binding would fail the test on it.
      expect(reports.single.exception, isA<StateError>());
      expect(reports.single.library, kReportCaughtLibrary);
      expect(tester.takeException(), isNull);
      expect(answers.list, isEmpty);
    });

    testWidgets('an empty Check says so and writes no draft', (tester) async {
      await open(tester);
      await _tap(tester, 'Check');
      expect(find.text('Type an answer first.'), findsOneWidget);
      expect(answers.list, isEmpty, reason: 'an empty Check is no attempt');
      await _type(tester, 'かばん');
      await _tap(tester, 'Check');
      expect(find.text('Type an answer first.'), findsNothing,
          reason: 'cleared by the answer');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'typed',
          template: 'typed',
          grade: Grade.clear);
      expect(pron.checks, isEmpty, reason: 'a typed answer never calls Azure');
    });

    testWidgets('the empty-Check message clears on an unverified typed answer',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Check');
      expect(find.text('Type an answer first.'), findsOneWidget);
      await _type(tester, '鞄');
      await _tap(tester, 'Check');
      expect(find.text('Type an answer first.'), findsNothing);
      expect(find.textContaining('You typed: 鞄'), findsOneWidget);
      expect(answers.list, isEmpty, reason: 'waits for the self-mark');
    });

    testWidgets('typing the reading right is clear on the typed probe',
        (tester) async {
      await open(tester);
      await _type(tester, 'カバン');
      await _tap(tester, 'Check');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'typed',
          template: 'typed',
          grade: Grade.clear);
    });

    testWidgets('typing the reading wrong is wrong', (tester) async {
      await open(tester);
      await _type(tester, 'かさ');
      await _tap(tester, 'Check');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'typed',
          template: 'typed',
          grade: Grade.wrong);
      expect(answers.single.answerShown, isFalse);
      expect(find.text('Your answer: かさ'), findsOneWidget);
      expect(find.text('かばん'), findsOneWidget, reason: 'the answer shows');
    });

    testWidgets('a typed answer the matcher cannot judge says what was typed',
        (tester) async {
      await open(tester);
      await _type(tester, '鞄');
      await _tap(tester, 'Check');
      expect(answers.list, isEmpty, reason: 'waits for the self-mark');
      expect(find.textContaining('鞄'), findsOneWidget);
      expect(find.textContaining('You typed: 鞄'), findsOneWidget);
      expect(find.textContaining('Heard:'), findsNothing);
      await _tap(tester, 'Got it');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'typed',
          template: 'typed',
          grade: Grade.self);
    });

    testWidgets('Skip is unscored', (tester) async {
      await open(tester);
      await _tap(tester, 'Skip');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.unscored);
      expect(find.text(kSpokenUnscoredLine), findsNothing,
          reason: 'a skip was never sent to Azure');
      expect(pron.checks, isEmpty);
    });

    testWidgets('Skip after the revealing hint is wrong', (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'More');
      await _tap(tester, 'More');
      await _tap(tester, 'Skip');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'spoken',
          template: 'spoken',
          grade: Grade.wrong,
          hintLevel: 3,
          revealed: true);
    });

    testWidgets('the card probe: Knew it after the reveal is clear (PIN-13)',
        (tester) async {
      await open(tester, probe: 'card');
      expect(find.text('Say it'), findsNothing);
      await _tap(tester, 'Show me');
      expect(find.text('かばん'), findsOneWidget);
      await _tap(tester, 'Knew it');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'card',
          template: 'card',
          grade: Grade.clear,
          revealed: true,
          selfGraded: true);
    });

    testWidgets('the card probe: Not yet is wrong', (tester) async {
      await open(tester, probe: 'card');
      await _tap(tester, 'Show me');
      await _tap(tester, 'Not yet');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'card',
          template: 'card',
          grade: Grade.wrong,
          revealed: true,
          selfGraded: true);
      expect(answers.single.answerShown, isTrue,
          reason: 'the card showed the answer before Not yet');
    });

    testWidgets('the card probe: Skip moves on unscored before the reveal (#388)',
        (tester) async {
      await open(tester, probe: 'card');
      expect(find.text('Show me'), findsOneWidget);
      await _tap(tester, 'Skip');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'card',
          template: 'card',
          grade: Grade.unscored,
          selfGraded: true);
      expect(find.text('かばん'), findsNothing,
          reason: 'Skip does not show the answer');
    });

    testWidgets('the card probe: a hint before the reveal is hinted',
        (tester) async {
      await open(tester, probe: 'card');
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'Show me');
      await _tap(tester, 'Knew it');
      _expectDraft(answers.single,
          itemId: 'L30_02',
          probeId: 'card',
          template: 'card',
          grade: Grade.hinted,
          hintLevel: 1,
          revealed: true);
    });
  });

  group('self-graded reveals (PIN-13)', () {
    Future<Answers> open(
        WidgetTester tester, Widget Function(Answers) build) async {
      final answers = Answers();
      await _pump(tester, build(answers));
      return answers;
    }

    testWidgets('conjugation: Got it after the reveal is clear',
        (tester) async {
      final a = await open(
          tester,
          (a) => ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState.initial('conj.te.g1'),
              onAnswer: a.call));
      expect(find.text('かく'), findsOneWidget);
      expect(find.text('かいて'), findsNothing, reason: 'hidden until revealed');
      expect(find.text('Got it'), findsNothing,
          reason: 'no mark before reveal');
      await _tap(tester, 'Show answer');
      expect(find.text('かいて'), findsOneWidget);
      await _tap(tester, 'Got it');
      _expectDraft(a.single,
          itemId: 'conj.te.g1',
          probeId: 'かく',
          template: kConjugateTemplate,
          grade: Grade.clear,
          revealed: true,
          selfGraded: true);
      expect(a.single.production, isTrue);
    });

    test('conjugation form labels are hiragana first, never a raw key', () {
      expect(conjugationFormLabel('te'), 'て form');
      expect(conjugationFormLabel('masu'), 'ます form');
      expect(conjugationFormLabel('nai'), 'ない form');
      expect(
          conjugationFormLabel('causative_passive'), 'causative passive form');
      expect(conjugationFormLabel('prohibitive'), 'do not (な) form');
      expect(conjugationFormLabel('some_new_key'), 'some new key form',
          reason: 'an unlisted key still reads as words');
      for (final form in [
        'masu',
        'te',
        'ta',
        'nai',
        'potential',
        'volitional',
        'conditional',
        'imperative',
        'prohibitive',
        'passive',
        'causative',
        'causative_passive',
      ]) {
        expect(conjugationFormLabel(form), isNot(contains('_')));
        expect(conjugationFormLabel(form), endsWith(' form'));
      }
    });

    testWidgets('conjugation: the instruction names the form in hiragana',
        (tester) async {
      await open(
          tester,
          (a) => ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState.initial('conj.te.g1'),
              onAnswer: a.call));
      expect(find.text('Give the て form'), findsOneWidget);
      expect(find.textContaining('te form'), findsNothing);
    });

    testWidgets('conjugation: no instruction shows an underscore',
        (tester) async {
      final item = ItemDef(
        id: conjugationItemId('causative_passive', 2),
        kind: ItemKind.conjugation,
        title: 'causative_passive, group 2',
        prereqLevel: 0,
        probes: const [
          ProbeDef(
              id: 'たべる',
              template: kConjugateTemplate,
              text: 'たべる',
              answer: 'たべさせられる',
              production: true,
              selfGraded: true),
        ],
      );
      await open(
          tester,
          (a) => ConjugationProbe(
              item: item,
              probe: item.probes.single,
              state: MasteryState.initial(item.id),
              onAnswer: a.call));
      expect(find.text('Give the causative passive form'), findsOneWidget);
      expect(find.textContaining('_'), findsNothing);
    });

    testWidgets('conjugation: Missed it is wrong', (tester) async {
      final a = await open(
          tester,
          (a) => ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState.initial('conj.te.g1'),
              onAnswer: a.call));
      await _tap(tester, 'Show answer');
      await _tap(tester, 'Missed it');
      _expectDraft(a.single,
          itemId: 'conj.te.g1',
          probeId: 'かく',
          template: kConjugateTemplate,
          grade: Grade.wrong,
          revealed: true,
          selfGraded: true);
      expect(a.single.answerShown, isTrue);
    });

    testWidgets('conjugation: a hint before the reveal makes Got it hinted',
        (tester) async {
      final a = await open(
          tester,
          (a) => ConjugationProbe(
              item: _conj,
              probe: _conj.probes.single,
              state: const MasteryState.initial('conj.te.g1'),
              hint: 'く becomes いて',
              onAnswer: a.call));
      await _tap(tester, 'Show hint');
      expect(find.text('く becomes いて'), findsOneWidget);
      await _tap(tester, 'Show answer');
      await _tap(tester, 'Got it');
      _expectDraft(a.single,
          itemId: 'conj.te.g1',
          probeId: 'かく',
          template: kConjugateTemplate,
          grade: Grade.hinted,
          hintLevel: 1,
          revealed: true);
    });

    testWidgets('pair, intransitive to transitive: Got it is clear',
        (tester) async {
      final a = await open(
          tester,
          (a) => PairProbe(
              item: _pair,
              probe: _probe(_pair, kPairToTransitive),
              state: const MasteryState.initial('pair.aku'),
              onAnswer: a.call));
      expect(find.text('あく'), findsOneWidget);
      expect(find.text('Give its transitive partner'), findsOneWidget);
      expect(find.text('Give its intransitive partner'), findsNothing);
      await _tap(tester, 'Show answer');
      expect(find.text('あける'), findsOneWidget);
      await _tap(tester, 'Got it');
      _expectDraft(a.single,
          itemId: 'pair.aku',
          probeId: kPairToTransitive,
          template: kPairToTransitive,
          grade: Grade.clear,
          revealed: true,
          selfGraded: true);
    });

    testWidgets('pair, transitive to intransitive: Missed it is wrong',
        (tester) async {
      final a = await open(
          tester,
          (a) => PairProbe(
              item: _pair,
              probe: _probe(_pair, kPairToIntransitive),
              state: const MasteryState.initial('pair.aku'),
              onAnswer: a.call));
      expect(find.text('あける'), findsOneWidget);
      expect(find.text('Give its intransitive partner'), findsOneWidget);
      expect(find.text('Give its transitive partner'), findsNothing);
      await _tap(tester, 'Show answer');
      expect(find.text('あく'), findsOneWidget);
      await _tap(tester, 'Missed it');
      _expectDraft(a.single,
          itemId: 'pair.aku',
          probeId: kPairToIntransitive,
          template: kPairToIntransitive,
          grade: Grade.wrong,
          revealed: true,
          selfGraded: true);
    });

    testWidgets('table cell: Got it is clear', (tester) async {
      final a = await open(
          tester,
          (a) => TableCellProbe(
              item: _row,
              probe: _row.probes.single,
              state: const MasteryState.initial('ref.counters.ほん'),
              onAnswer: a.call));
      expect(find.text('ほん 3'), findsOneWidget);
      await _tap(tester, 'Show answer');
      expect(find.text('さんぼん'), findsOneWidget);
      await _tap(tester, 'Got it');
      _expectDraft(a.single,
          itemId: 'ref.counters.ほん',
          probeId: '3',
          template: kCellTemplate,
          grade: Grade.clear,
          revealed: true,
          selfGraded: true);
    });

    testWidgets('table cell: Missed it is wrong', (tester) async {
      final a = await open(
          tester,
          (a) => TableCellProbe(
              item: _row,
              probe: _row.probes.single,
              state: const MasteryState.initial('ref.counters.ほん'),
              onAnswer: a.call));
      await _tap(tester, 'Show answer');
      await _tap(tester, 'Missed it');
      _expectDraft(a.single,
          itemId: 'ref.counters.ほん',
          probeId: '3',
          template: kCellTemplate,
          grade: Grade.wrong,
          revealed: true,
          selfGraded: true);
    });
  });

  group('spoken sentence (Say-it)', () {
    late FakePronunciation pron;
    late Answers answers;

    Future<void> open(WidgetTester tester) async {
      pron = FakePronunciation();
      answers = Answers();
      await _pump(
          tester,
          SayItProbe(
              item: _grammar,
              probe: _probe(_grammar, 'ex0'),
              state: _learning('mari.L26.1', 2),
              pronunciation: pron,
              onAnswer: answers.call));
    }

    Future<void> say(WidgetTester tester, Judgement j) async {
      await _tap(tester, 'Say it');
      expect(pron.referenceTexts.last, 'あたまが いたいんです。');
      pron.answer(j);
      await tester.pump();
      await tester.pump();
    }

    void expectSayIt(Grade grade) => _expectDraft(answers.single,
        itemId: 'mari.L26.1',
        probeId: 'ex0',
        template: kSayItTemplate,
        grade: grade,
        selfGraded: false,
        sayIt: true);

    testWidgets('a correct score is clear on the Say-it track', (tester) async {
      await open(tester);
      await say(tester, Judgement.correct);
      expectSayIt(Grade.clear);
    });

    testWidgets('a close score is hinted', (tester) async {
      await open(tester);
      await say(tester, Judgement.close);
      expectSayIt(Grade.hinted);
    });

    testWidgets('a wrong score is wrong', (tester) async {
      await open(tester);
      await say(tester, Judgement.wrong);
      expectSayIt(Grade.wrong);
    });

    testWidgets('unverified then Got it is self', (tester) async {
      await open(tester);
      await say(tester, Judgement.unverified);
      expect(answers.list, isEmpty, reason: 'waits for the self-mark');
      await _tap(tester, 'Got it');
      expectSayIt(Grade.self);
    });

    testWidgets('unverified then Missed it is unscored, never wrong',
        (tester) async {
      await open(tester);
      await say(tester, Judgement.unverified);
      await _tap(tester, 'Missed it');
      expectSayIt(Grade.unscored);
    });

    testWidgets('Skip is unscored', (tester) async {
      await open(tester);
      await _tap(tester, 'Skip');
      expectSayIt(Grade.unscored);
    });

    testWidgets('one form of a ／-joined example is shown and scored',
        (tester) async {
      pron = FakePronunciation();
      answers = Answers();
      const joined = ProbeDef(
          id: 'ex1',
          template: kSayItTemplate,
          text: 'いこう／たべよう',
          answer: 'いこう／たべよう',
          production: true,
          selfGraded: true,
          scored: false);
      await _pump(
          tester,
          SayItProbe(
              item: _grammar,
              probe: joined,
              state: _learning('mari.L26.1', 2),
              pronunciation: pron,
              sentence: 'いこう',
              onAnswer: answers.call));
      expect(find.text('いこう'), findsOneWidget);
      expect(find.text('いこう／たべよう'), findsNothing);
      await _tap(tester, 'Say it');
      expect(pron.referenceTexts.last, 'いこう');
      pron.answer(Judgement.correct);
      await tester.pump();
      await tester.pump();
      _expectDraft(answers.single,
          itemId: 'mari.L26.1',
          probeId: 'ex1',
          template: kSayItTemplate,
          grade: Grade.clear,
          selfGraded: false,
          sayIt: true);
    });

    testWidgets('leaving mid-check cancels it and drops the result',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(pron.cancels, 1);
      await tester.pump();
      expect(answers.list, isEmpty);
    });
  });

  group('say card (plan 2026-11-06, Task 6, PIN-2, PIN-12)', () {
    late FakePronunciation pron;
    late Answers answers;

    // A real grammar point's first say card: its prompt has a blank, its answer is the whole
    // sentence.
    final grammar = _catalog.ofKind(ItemKind.grammar).first;
    final sayGrammar =
        grammar.probes.firstWhere((p) => p.template == kSayCardTemplate);

    Future<void> open(WidgetTester tester,
        {ItemDef? item, ProbeDef? probe, String? english}) async {
      pron = FakePronunciation();
      answers = Answers();
      await _pump(
          tester,
          SayCardProbe(
              item: item ?? grammar,
              probe: probe ?? sayGrammar,
              state: _learning(grammar.id, 1),
              pronunciation: pron,
              english: english,
              onAnswer: answers.call));
    }

    Future<void> say(WidgetTester tester, Judgement j, {String? hears}) async {
      await _tap(tester, 'Say it');
      expect(pron.referenceTexts.last, hears ?? sayGrammar.answer,
          reason: "Azure scores the answer's hiragana");
      pron.answer(j);
      await tester.pump();
      await tester.pump();
    }

    void expectSay(Grade grade, {bool spokenClose = false}) {
      _expectDraft(answers.single,
          itemId: grammar.id,
          probeId: sayGrammar.id,
          template: kSayCardTemplate,
          grade: grade,
          selfGraded: false);
      // 🚨 Never the Say-it track: the host writes the session's source (D18).
      expect(answers.single.sayIt, isFalse);
      expect(answers.single.production, isTrue);
      expect(answers.single.spokenClose, spokenClose);
    }

    testWidgets(
        'the card shows the prompt and the English, never the answer, before it is said',
        (tester) async {
      await open(tester, english: 'I have a test tomorrow, you see.');
      expect(find.text('Say the whole sentence'), findsOneWidget);
      expect(find.text(sayGrammar.text), findsOneWidget);
      expect(find.text('I have a test tomorrow, you see.'), findsOneWidget);
      expect(find.text(sayGrammar.answer), findsNothing);
    });

    testWidgets('a correct score is a counting clear, then the answer shows',
        (tester) async {
      await open(tester);
      await say(tester, Judgement.correct);
      expectSay(Grade.clear);
      expect(find.text(sayGrammar.answer), findsOneWidget);
      expect(find.text('Right.'), findsOneWidget);
    });

    testWidgets('a close score is hinted and marked close (PIN-10)',
        (tester) async {
      await open(tester);
      await say(tester, Judgement.close);
      expectSay(Grade.hinted, spokenClose: true);
      expect(find.text(kSpokenCloseVerdict), findsOneWidget);
    });

    testWidgets('a wrong score is wrong, and the answer shows', (tester) async {
      await open(tester);
      await say(tester, Judgement.wrong);
      expectSay(Grade.wrong);
      expect(answers.single.answerShown, isFalse,
          reason: 'the answer was not on screen, so the host holds the card');
      expect(find.text(sayGrammar.answer), findsOneWidget);
    });

    testWidgets(
        'unverified is unscored at once, with no self-mark and no answer (D10)',
        (tester) async {
      await open(tester);
      await say(tester, Judgement.unverified);
      expectSay(Grade.unscored);
      expect(find.text('Got it'), findsNothing);
      expect(find.text('Missed it'), findsNothing);
      expect(find.text(kSpokenUnscoredLine), findsOneWidget);
      expect(find.text(sayGrammar.answer), findsNothing,
          reason: 'the card comes back later in the section');
    });

    testWidgets('Skip is unscored and shows no answer', (tester) async {
      await open(tester);
      await _tap(tester, 'Skip');
      expectSay(Grade.unscored);
      expect(pron.checks, isEmpty);
      expect(find.text(sayGrammar.answer), findsNothing);
      expect(find.text(kPlayRecordingLabel), findsNothing);
    });

    // Plan 2026-11-30, Task 9, Learning rule 6: the learner hears themselves.
    for (final j in [Judgement.correct, Judgement.unverified]) {
      testWidgets('a kept recording plays back after a ${j.name} check',
          (tester) async {
        await open(tester);
        pron.recording = Uint8List.fromList([1, 2, 3]);
        expect(find.text(kPlayRecordingLabel), findsNothing,
            reason: 'nothing to play before the card is answered');
        await say(tester, j);
        expect(find.text(kPlayRecordingLabel), findsOneWidget);
        await _tap(tester, kPlayRecordingLabel);
        expect(pron.plays, 1);
        expect(answers.list, hasLength(1),
            reason: 'playing back writes no second answer');
      });
    }

    testWidgets('a check that kept no recording offers none', (tester) async {
      await open(tester);
      await say(tester, Judgement.unverified);
      expect(find.text(kPlayRecordingLabel), findsNothing);
    });

    testWidgets('the controls are disabled while the check runs',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      expect(find.text('Listening'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(answers.list, isEmpty, reason: 'Skip waits for the check');
      pron.answer(Judgement.correct);
      await tester.pump();
      await tester.pump();
      expectSay(Grade.clear);
    });

    testWidgets('leaving mid-check cancels it and drops the result',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Say it');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(pron.cancels, 1);
      await tester.pump();
      expect(answers.list, isEmpty);
    });

    testWidgets('a word says its reading from the picture and meaning',
        (tester) async {
      pron = FakePronunciation();
      answers = Answers();
      await _pump(
          tester,
          SayCardProbe(
              item: _word,
              probe: _sayWord,
              state: _learning(_word.id, 0),
              pronunciation: pron,
              picture: wordPicture(_word.id),
              onAnswer: answers.call));
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Say the word'), findsOneWidget);
      expect(find.text('bag'), findsOneWidget);
      expect(find.text('かばん'), findsNothing);
      await _tap(tester, 'Say it');
      expect(pron.referenceTexts.single, 'かばん');
    });

    test('each kind asks for what it hears, never naming the answer (PIN-12)',
        () {
      String line(ItemKind kind) {
        final item = _catalog.ofKind(kind).first;
        final probe =
            item.probes.firstWhere((p) => p.template == kSayCardTemplate);
        final text = sayCardInstruction(item, probe);
        expect(text.contains(probe.answer), isFalse, reason: '$kind: $text');
        return text;
      }

      expect(line(ItemKind.grammar), 'Say the whole sentence');
      expect(line(ItemKind.particle), 'Say the whole sentence');
      expect(line(ItemKind.word), 'Say the word');
      expect(line(ItemKind.tableRow), 'Say the reading');
      final conj = _catalog.byId(conjugationItemId('te', 1))!;
      expect(
          sayCardInstruction(conj,
              conj.probes.firstWhere((p) => p.template == kSayCardTemplate)),
          'Say the て form');
      final pair = _catalog.ofKind(ItemKind.pair).first;
      expect(
          sayCardInstruction(
              pair,
              pair.probes
                  .firstWhere((p) => p.id == sayCardId(kPairToTransitive))),
          'Say its transitive partner');
      expect(
          sayCardInstruction(
              pair,
              pair.probes
                  .firstWhere((p) => p.id == sayCardId(kPairToIntransitive))),
          'Say its intransitive partner');
    });

    // SayCardProbe's type-it label swaps the leading 'Say ' for 'Type ', so every say card in
    // the catalog must open with that verb.
    test('every say card instruction opens with Say, over the whole catalog',
        () {
      for (final item in _catalog.items) {
        for (final probe
            in item.probes.where((p) => p.template == kSayCardTemplate)) {
          expect(sayCardInstruction(item, probe), startsWith('Say '),
              reason: '${item.id} ${probe.id}');
        }
      }
    });

    testWidgets(
        'a particle choose card: one right option is clear, another particle is wrong',
        (tester) async {
      final particle = _catalog.ofKind(ItemKind.particle).first;
      final choose =
          particle.probes.firstWhere((p) => p.id == kParticleChooseId);
      for (final pick in choose.options) {
        answers = Answers();
        await _pump(
            tester,
            ChooseProbe(
                key: ValueKey(pick),
                item: particle,
                probe: choose,
                state: _learning(particle.id, 0),
                options: choose.options,
                onAnswer: answers.call));
        await _tap(tester, pick);
        _expectDraft(answers.single,
            itemId: particle.id,
            probeId: kParticleChooseId,
            template: 'choose',
            grade: pick == choose.answer ? Grade.clear : Grade.wrong,
            selfGraded: false);
      }
    });
  });

  testWidgets('a draft writes through the recorder to the attempt log',
      (tester) async {
    final store = JpStoreMemory();
    final recorder = AttemptRecorder.on(store,
        lookup: (id) => id == _conj.id ? _conj : null);
    await _pump(
        tester,
        ConjugationProbe(
            item: _conj,
            probe: _conj.probes.single,
            state: const MasteryState.initial('conj.te.g1'),
            onAnswer: (d) => recorder.record(d)));
    await _tap(tester, 'Show answer');
    await _tap(tester, 'Got it');
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await recorder.idle;
    final written = await store.attempts();
    expect(written, hasLength(1));
    final a = written.single;
    expect(a.itemId, 'conj.te.g1');
    expect(a.probeId, 'かく');
    expect(a.grade, Grade.clear);
    expect(a.rating, kRatingGood);
    expect(a.selfGraded, isTrue);
    expect(a.revealed, isTrue);
    expect(a.spokenClose, isFalse);
  });

  testWidgets(
      'a spoken close writes through the recorder with its close mark (PIN-10)',
      (tester) async {
    final store = JpStoreMemory();
    final recorder = AttemptRecorder.on(store,
        lookup: (id) => id == _word.id ? _word : null);
    final pron = FakePronunciation();
    await _pump(
        tester,
        WordRecallProbe(
            item: _word,
            probe: _probe(_word, 'spoken'),
            state: const MasteryState.initial('L30_02'),
            pronunciation: pron,
            onAnswer: (d) => recorder.record(d)));
    await _tap(tester, 'Say it');
    pron.answer(Judgement.close);
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await recorder.idle;
    final a = (await store.attempts()).single;
    expect(a.template, 'spoken');
    expect(a.grade, Grade.hinted);
    expect(a.spokenClose, isTrue);
    expect(a.selfGraded, isFalse);
  });

  group('lesson review (plan 2026-11-06, Task 2, PIN-5)', () {
    DrillAnswer drawn(ItemDef item, String probeId, Grade g,
            {int hintLevel = 0,
            bool revealed = false,
            bool sayIt = false,
            bool selfGraded = false,
            bool answerShown = true,
            DateTime? atUtc}) =>
        DrillAnswer(
            itemId: item.id,
            probeId: probeId,
            template: _probe(item, probeId).template,
            production: _probe(item, probeId).production,
            selfGraded: selfGraded,
            grade: g,
            hintLevel: hintLevel,
            revealed: revealed,
            sayIt: sayIt,
            answerShown: answerShown,
            atUtc: atUtc);

    /// The attempt [d] would log, so `creditOf` can read it (plan 2026-11-30, Task 8).
    Attempt logged(DrillAnswer d, {bool wasDue = true}) => Attempt(
          itemId: d.itemId,
          probeId: d.probeId,
          template: d.template,
          production: d.production,
          selfGraded: d.selfGraded,
          atUtc: DateTime.utc(2026, 12, 3, 10),
          localDay: 300,
          grade: d.grade,
          rating: fsrsRatingFor(d.grade),
          hintLevel: d.hintLevel,
          revealed: d.revealed,
          wasDue: wasDue,
          source: Source.review,
          sessionId: 'test',
          lookedAtLesson: d.lookedAtLesson,
        );

    test(
        'a look at the sheet is help: the draft is marked, and a clear or a wrong after it '
        'earns nothing and is not a miss (Task 8, End state 9)', () {
      for (final g in [Grade.clear, Grade.wrong]) {
        final plain = drawn(_grammar, 'p1', g);
        expect(plain.lookedAtLesson, isFalse);
        expect(creditOf(logged(plain)),
            g == Grade.clear ? AnswerCredit.earned : AnswerCredit.miss,
            reason: 'control: ${g.name} with no look');
        final d = afterLessonReview(plain);
        expect(d.lookedAtLesson, isTrue, reason: g.name);
        expect(creditOf(logged(d)), AnswerCredit.none, reason: g.name);
      }
    });

    test('a clear after a look is hinted at its own hint level, the rest kept',
        () {
      final d = afterLessonReview(drawn(_grammar, 'p1', Grade.clear));
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 0,
          reason: 'the look is its own mark (lookedAtLesson), not a hint rung');
      expect(d.lookedAtLesson, isTrue);
      expect(d.itemId, _grammar.id);
      expect(d.probeId, 'p1');
      expect(d.template, 'fill');
      expect(d.production, isTrue);
      expect(d.selfGraded, isFalse);
      expect(d.answerShown, isTrue);
      expect(d.sayIt, isFalse,
          reason: 'a typed clear stays off the spoken track');
      expect(d.revealed, isFalse);
      expect(d.atUtc, isNull);
    });

    test(
        'a say-it clear after a review keeps sayIt, revealed, selfGraded, answerShown and atUtc',
        () {
      final at = DateTime.utc(2026, 11, 6, 10);
      final d = afterLessonReview(drawn(_grammar, 'ex0', Grade.clear,
          revealed: true,
          sayIt: true,
          selfGraded: true,
          answerShown: false,
          atUtc: at));
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 0);
      expect(d.lookedAtLesson, isTrue);
      expect(d.sayIt, isTrue, reason: 'still the spoken track (Source.sayIt)');
      expect(d.revealed, isTrue);
      expect(d.selfGraded, isTrue);
      expect(d.atUtc, at);
      expect(d.answerShown, isFalse,
          reason: 'answerShown is copied, not set to true');
      expect(d.probeId, 'ex0');
      expect(d.template, kSayItTemplate);
    });

    test(
        'a choose clear after a look is hinted and marked (a choose card has no hint)',
        () {
      final d = afterLessonReview(drawn(_grammar, 'p0', Grade.clear));
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 0, reason: 'no hint was taken on a choose card');
      expect(d.lookedAtLesson, isTrue);
      expect(creditOf(logged(d)), AnswerCredit.none);
      expect(d.template, 'choose');
      expect(d.production, isFalse,
          reason: 'production is copied from a non-production probe');
    });

    test('a grammar hint plus a review is not counted twice', () {
      final hinted = drawn(_grammar, 'p1', Grade.hinted, hintLevel: 1);
      final d = afterLessonReview(hinted);
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 1);
      expect(d.lookedAtLesson, isTrue);
    });

    test(
        'a spoken close after a look loses its close mark: the look is help '
        '(PIN-10, Task 8)', () {
      final close = DrillAnswer(
          itemId: _word.id,
          probeId: 'spoken',
          template: 'spoken',
          production: true,
          selfGraded: false,
          grade: Grade.hinted,
          spokenClose: true);
      final d = afterLessonReview(close);
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 0);
      expect(d.lookedAtLesson, isTrue);
      expect(d.spokenClose, isFalse,
          reason: 'a close with the lesson open counts like any hinted answer');
      expect(d.probeId, 'spoken');
      expect(d.selfGraded, isFalse);
      // A clear keeps no close mark either way.
      expect(afterLessonReview(drawn(_word, 'spoken', Grade.clear)).spokenClose,
          isFalse);
    });

    test(
        'wrong, self and unscored keep their grade and every field, and gain the mark',
        () {
      for (final g in [Grade.wrong, Grade.self, Grade.unscored]) {
        final before = drawn(_word, 'typed', g, revealed: g == Grade.wrong);
        final d = afterLessonReview(before);
        expect(d.grade, g);
        expect(d.hintLevel, 0);
        expect(d.revealed, before.revealed, reason: g.name);
        expect(d.answerShown, before.answerShown, reason: g.name);
        expect(d.itemId, before.itemId);
        expect(d.probeId, before.probeId);
        expect(d.lookedAtLesson, isTrue, reason: g.name);
        expect(creditOf(logged(d)), AnswerCredit.none,
            reason: '${g.name} after a look is never a miss');
      }
    });

    test(
        'the link names the lesson of each kind, and the idea only where it is safe',
        () {
      final particle = ItemDef(
          id: 'mari.particle.1',
          kind: ItemKind.particle,
          title: 'は',
          prereqLevel: 0,
          lesson: 21,
          probes: const [
            ProbeDef(
                id: 'cloze',
                template: 'cloze',
                text: 'わたし ＿ がくせいです。',
                answer: 'は',
                production: true)
          ]);
      final untaught = ItemDef(
          id: 'mari.particle.2',
          kind: ItemKind.particle,
          title: 'へ',
          prereqLevel: 0,
          probes: const [
            ProbeDef(
                id: 'cloze',
                template: 'cloze',
                text: 'がっこう ＿ いきます。',
                answer: 'へ',
                production: true)
          ]);
      // A grammar point shows its lesson alone (ASK-1, plan 2026-11-06): a pattern can hold
      // a fill answer.
      expect(reviewLessonDetail(_grammar), '第26課');
      expect(reviewLessonDetail(_conj), 'Conjugation · te, group 1');
      expect(reviewLessonDetail(_row), 'Numbers and counters · Counters: ほん');
      // A word, a particle and a pair are titled by their answer, so the line is the lesson.
      expect(reviewLessonDetail(_word), '第30課');
      expect(reviewLessonDetail(particle), '第21課');
      expect(reviewLessonDetail(untaught), 'Particles');
      expect(reviewLessonDetail(_pair), 'Verb pairs');
    });

    test('a grammar pattern that spells its cloze answer is kept off the line',
        () {
      final kara = ItemDef(
          id: 'mari.L9.1',
          kind: ItemKind.grammar,
          title: '〜から',
          prereqLevel: 2,
          lesson: 9,
          probes: const [
            ProbeDef(
                id: 'p0',
                template: 'choose',
                text: 'さむい＿＿、まどを しめます。',
                answer: 'から')
          ]);
      expect(reviewLessonTitleIsAnAnswer(kara), isTrue);
      expect(reviewLessonTitleIsAnAnswer(_grammar), isFalse);
      expect(reviewLessonDetail(kara), '第9課');
    });

    test('an item no lesson teaches is named by its screen, never its title',
        () {
      final word = ItemDef(
          id: 'X_01',
          kind: ItemKind.word,
          title: 'かばん',
          prereqLevel: 1,
          probes: const [
            ProbeDef(id: 'typed', template: 'typed', text: 'bag', answer: 'かばん')
          ]);
      final point = ItemDef(
          id: 'mari.X.1',
          kind: ItemKind.grammar,
          title: '〜から',
          prereqLevel: 2,
          probes: const [
            ProbeDef(id: 'p0', template: 'choose', text: 'さむい＿＿', answer: 'から')
          ]);
      expect(reviewLessonName(word), 'Words');
      expect(reviewLessonName(point), 'Grammar');
      expect(reviewLessonDetail(word), 'Words');
      expect(reviewLessonDetail(point), 'Grammar');
    });

    test("the link line never prints a card's answer, over the whole catalog",
        () {
      for (final kind in ItemKind.values) {
        expect(_catalog.ofKind(kind), isNotEmpty, reason: kind.name);
      }
      for (final item in _catalog.items) {
        final line = reviewLessonDetail(item);
        expect(line, startsWith(reviewLessonName(item)), reason: item.id);
        // Every grammar point shows its lesson name alone, with no pattern residue (ASK-1,
        // plan 2026-11-06).
        if (item.kind == ItemKind.grammar) {
          expect(line, reviewLessonName(item), reason: item.id);
        }
        for (final probe in item.probes) {
          if (probe.answer.isEmpty) continue;
          expect(line.contains(probe.answer), isFalse,
              reason:
                  '${item.id} ${probe.id}: "$line" shows "${probe.answer}"');
        }
      }
    });

    testWidgets('the link shows its name, runs its tap, and marks a review',
        (tester) async {
      var taps = 0;
      await _pump(
          tester, ReviewLessonLink(item: _grammar, onTap: () => taps++));
      expect(find.text(kReviewTheLesson), findsOneWidget);
      expect(find.text('第26課'), findsOneWidget);
      expect(find.text(kLessonReviewed), findsNothing);
      await _tap(tester, kReviewTheLesson);
      expect(taps, 1);

      await _pump(tester,
          ReviewLessonLink(item: _grammar, reviewed: true, onTap: () {}));
      expect(find.text(kReviewTheLesson), findsOneWidget);
      expect(find.text(kLessonReviewed), findsOneWidget);
    });
  });

  group('listening bars (#180)', () {
    testWidgets(
        'each spoken card shows the bars while it listens, and only then',
        (tester) async {
      for (final make in <Widget Function(FakePronunciation)>[
        (p) => WordRecallProbe(
            item: _word,
            probe: _probe(_word, 'spoken'),
            state: const MasteryState.initial('L02_00'),
            pronunciation: p,
            onAnswer: (_) {}),
        (p) => SayCardProbe(
            item: _word,
            probe: _sayWord,
            state: const MasteryState.initial('L02_00'),
            pronunciation: p,
            onAnswer: (_) {}),
        (p) => SayItProbe(
            item: _grammar,
            probe: _probe(_grammar, 'ex0'),
            state: const MasteryState.initial('mari.L26.1'),
            pronunciation: p,
            onAnswer: (_) {}),
      ]) {
        final p = FakePronunciation();
        final w = make(p);
        await _pump(tester, w);
        expect(find.byType(ListeningBars), findsNothing,
            reason: '${w.runtimeType}: no bars before Say it');
        await _tap(tester, 'Say it');
        expect(find.byType(ListeningBars), findsOneWidget,
            reason: '${w.runtimeType}: bars while listening');
        p.answer(Judgement.correct);
        await tester.pump();
        await tester.pump();
        expect(find.byType(ListeningBars), findsNothing,
            reason: '${w.runtimeType}: bars end with the check');
      }
    });
  });

  group('teach card (plan 2026-11-30, Task 7, End state 8)', () {
    final grammarDoc = _read('test/fixtures/course/jp_grammar.json');
    final word = _catalog.ofKind(ItemKind.word).first;
    final point = _catalog.byId('mari.L26.1')!;

    Future<({_SpeakLog speak, List<int> done})> pumpTeach(
        WidgetTester tester, ItemDef item) async {
      final speak = _SpeakLog();
      final done = <int>[];
      await _pump(
          tester,
          TeachCard(
              item: item,
              content: teachContentOf(item, grammarDoc),
              speak: speak.call,
              onDone: () => done.add(1)));
      return (speak: speak, done: done);
    }

    testWidgets(
        "a word's teach card shows the item, its picture and meaning, plays it, "
        'and Speak never grades', (tester) async {
      final r = await pumpTeach(tester, word);
      final meaning = word.probes.firstWhere((p) => p.template == 'card').text;
      expect(find.text(kTeachLabel), findsOneWidget);
      expect(find.text(word.title), findsOneWidget);
      expect(find.text(meaning), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, coursePicture(wordPicture(word.id)));
      expect(find.text('Check'), findsNothing, reason: 'no question');

      await _tap(tester, kTeachPlay);
      expect(r.speak.said, [word.title]);
      await _tap(tester, kTeachSpeak);
      expect(find.text(kTeachSpeakLine), findsOneWidget);
      expect(r.done, isEmpty, reason: 'Speak hands on nothing');

      await _tap(tester, kTeachContinue);
      await tester.tap(find.text(kTeachContinue));
      await tester.pump();
      expect(r.done, [1], reason: 'Continue hands on once');
    });

    testWidgets(
        "a pattern's teach card shows its grammar point and one example "
        'sentence, and plays the sentence', (tester) async {
      final r = await pumpTeach(tester, point);
      expect(find.text('plain form (ふつう)＋んです（explanation）'), findsOneWidget,
          reason: 'the heading names the form in plain English');
      expect(find.text(point.title), findsNothing,
          reason: 'the raw pattern is never the heading');
      expect(find.text('Explain a reason'), findsOneWidget,
          reason: 'what the pattern is for');
      expect(find.text('ふつうForm + んです'), findsOneWidget,
          reason: 'the grammar point: its form');
      expect(find.textContaining('んです after a plain form'), findsOneWidget,
          reason: 'the grammar point: what it means');
      expect(find.text('あたまが いたいんです。'), findsOneWidget);
      expect(find.text('I have a headache, you see.'), findsOneWidget);
      expect(find.text('ねこが すきなんです。'), findsNothing,
          reason: 'one example sentence');
      await _tap(tester, kTeachPlay);
      expect(r.speak.said, ['あたまが いたいんです。']);
    });

    test('every course item has a teach card with a title and audio', () {
      for (final item in _catalog.items) {
        final c = teachContentOf(item, grammarDoc);
        expect(c.title, isNotEmpty, reason: item.id);
        expect(c.audio, isNotEmpty, reason: item.id);
        if (item.kind == ItemKind.word) {
          expect(c.meaning, isNotNull, reason: item.id);
          if (c.exampleJp != null) {
            expect(c.exampleJp, contains(item.title),
                reason: '${item.id}: the example holds the word');
          }
        }
        if (item.kind == ItemKind.grammar) {
          expect(c.grammarExplain, isNotNull, reason: item.id);
          expect(c.exampleJp, isNotNull, reason: item.id);
        }
      }
    });

    test('with no lesson data, a teach card still has the item and its audio',
        () {
      final c = teachContentOf(word, const {});
      expect(c.title, word.title);
      expect(c.audio, word.title);
      expect(c.exampleJp, isNull);
    });
  });

  group('hear card (plan 2026-11-30, Task 7, End state 8)', () {
    final word =
        _catalog.ofKind(ItemKind.word).firstWhere((w) => w.formats.contains(
              AttemptFormat.hear,
            ));
    final hear = word.probes.firstWhere((p) => p.id == kWordHearId);

    Future<(Answers, _SpeakLog)> pumpHear(WidgetTester tester) async {
      final answers = Answers();
      final speak = _SpeakLog();
      await _pump(
          tester,
          HearProbe(
              item: word,
              probe: hear,
              state: MasteryState.initial(word.id),
              speak: speak.call,
              onAnswer: answers.call));
      return (answers, speak);
    }

    testWidgets('plays the word and shows no Japanese text before the answer',
        (tester) async {
      final (_, speak) = await pumpHear(tester);
      expect(find.text(kHearLabel), findsOneWidget);
      expect(_japanese(find.byType(HearProbe)), isEmpty);
      await _tap(tester, kHearPlay);
      expect(speak.said, [word.title], reason: 'Play says the hiragana');
      expect(_japanese(find.byType(HearProbe)), isEmpty);
    });

    testWidgets('the right meaning is clear, on the hear template',
        (tester) async {
      final (answers, _) = await pumpHear(tester);
      await _tap(tester, hear.answer);
      _expectDraft(answers.single,
          itemId: word.id,
          probeId: kWordHearId,
          template: kHearTemplate,
          grade: Grade.clear,
          selfGraded: false);
      expect(_japanese(find.byType(HearProbe)), isEmpty);
    });

    testWidgets(
        'a wrong meaning is wrong, locks the options and shows the right '
        'meaning in English only', (tester) async {
      final (answers, _) = await pumpHear(tester);
      final wrong = hear.options.firstWhere((o) => o != hear.answer);
      await _tap(tester, wrong);
      _expectDraft(answers.single,
          itemId: word.id,
          probeId: kWordHearId,
          template: kHearTemplate,
          grade: Grade.wrong);
      expect(find.text('Your answer: $wrong'), findsOneWidget);
      expect(find.text('It means: ${hear.answer}'), findsOneWidget);
      expect(_japanese(find.byType(HearProbe)), isEmpty,
          reason: 'not even after the answer');
      await tester.tap(find.text(hear.answer));
      await tester.pump();
      expect(answers.list, hasLength(1), reason: 'one answer per probe');
    });

    testWidgets('the Japanese check sees Japanese where a card shows it',
        (tester) async {
      // A control for `_japanese`: the teach card of the same word shows its hiragana.
      await _pump(
          tester,
          TeachCard(
              item: word,
              content: teachContentOf(word, const {}),
              speak: _SpeakLog().call,
              onDone: () {}));
      expect(_japanese(find.byType(TeachCard)), contains(word.title));
    });

    test(
        "every course word's hear card plays its hiragana and offers its "
        'meaning among 3 different English meanings', () {
      final all = _catalog.ofKind(ItemKind.word);
      final heard = [
        for (final w in all)
          if (w.probes.any((p) => p.id == kWordHearId)) w
      ];
      expect(heard, hasLength(all.length), reason: 'every word has one');
      for (final w in heard) {
        final p = w.probes.firstWhere((p) => p.id == kWordHearId);
        expect(p.template, kHearTemplate);
        expect(p.format, AttemptFormat.hear);
        expect(p.scored, isTrue);
        expect(p.text, w.title, reason: '${w.id}: Play says the hiragana');
        expect(p.answer,
            w.probes.firstWhere((x) => x.template == 'card').text.trim());
        expect(p.options, hasLength(kHearOptions), reason: w.id);
        expect(p.options.toSet(), hasLength(kHearOptions), reason: w.id);
        expect(p.options.where((o) => o == p.answer), hasLength(1));
        for (final o in p.options) {
          expect(kJapaneseText.hasMatch(o), isFalse, reason: '${w.id}: $o');
        }
        expect(w.formats, contains(AttemptFormat.hear));
      }
    });

    test('wordHearOptions skips a repeat and a Japanese meaning', () {
      expect(wordHearOptions(0, ['dog', 'Dog', 'いぬ', 'cat', 'bird']),
          ['dog', 'cat', 'bird']);
      expect(
          wordHearOptions(1, ['dog', 'cat', 'bird']), ['bird', 'cat', 'dog']);
      expect(wordHearOptions(0, ['dog', 'dog', 'cat']), isNull,
          reason: 'too few different meanings');
      expect(wordHearOptions(0, ['いぬ', 'cat', 'bird']), isNull);
    });
  });
}

/// A speak seam that keeps what it was asked to say.
class _SpeakLog {
  final List<String> said = [];
  Future<String?> call(String text) async {
    said.add(text);
    return null;
  }
}

/// Every text under [root] that holds Japanese.
List<String> _japanese(Finder root) => [
      for (final e in find
          .descendant(of: root, matching: find.byType(RichText))
          .evaluate())
        if ((e.widget as RichText).text.toPlainText() case final s
            when kJapaneseText.hasMatch(s))
          s
    ];
