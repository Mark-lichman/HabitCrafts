// Tests for the item page (plan 2026-11-02, Task 24, End state 9).
//
// The page reads one item's own attempts from a memory store over the test course, with an
// injected clock. The cases: the pure `itemDetailOf` (the state from the item's own attempts,
// PIN-1; the probes seen clear; what remains: the right answers still needed per format, then
// the surprise checks, with no date (plan 2026-11-30, Task 10); the Say-it counts; the
// history newest first with whether each answer counted), the page's status band (the stage
// chip and its count), its tick dots per format in the tree's pills while Learning, then its
// check rows while it waits (plan 2026-12-06, Task 5; the path
// itself is in item_path_marks_test.dart), never a review date and never "Seen clear",
// history rows, a word's practice listens under their own heading and a grammar
// point's Say-it counts with the never-counts line (plan 2026-11-06, ASK-4), the two notes
// from `itemNotesOf` on synthetic items, neither the "no production probe yet" line (A8) nor
// the "one question kind only" line (PIN-15) on a course item since every kind has a say card
// (plan 2026-11-06, Task 6), and Practice now, a one-item
// session written as early practice when the item is not due (PIN-14: a clear changes nothing,
// a wrong counts) and as a review when it is, with Look at the sheet on a practice card (Back
// returns to the same card marked reviewed and a clear after it is hinted and marked
// `lookedAtLesson`, plan 2026-11-30 Task 8; an opener that
// fails leaves the card unreviewed, so a clear after it stays clear, and a failure after an
// earlier open of the same card keeps that mark). A fake probe builder stands in for the
// probe widgets, as in session_widget_test.dart. The page is reached from a list: a row of
// the study record page opens it.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart'
    show
        formatTicks,
        kFormatNames,
        kLessonReviewed,
        kReviewTheLesson,
        reviewLessonDetail;
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart' show FormatTickDots;
import 'package:habit_craft/quiet_room/tree/item_tree_widget.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;

import 'flutter_test_config.dart' show SilentAnswerChime;
import 'jp_screen_harness.dart'
    show ReportCapture, holdHttpRequests, kReportCaughtLibrary;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

ItemDef firstOf(ItemKind kind) => catalog.ofKind(kind).first;

/// A grammar point with Say-it examples and at least three scored probes.
ItemDef grammarWithSayIt() => catalog.ofKind(ItemKind.grammar).firstWhere((i) =>
    i.probes.any((p) => p.template == kSayItTemplate) && i.probeCount >= 3);

const int today = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// An answer on [item] on [day].
Attempt answer(ItemDef item, int day, Grade grade,
    {ProbeDef? probe,
    Source source = Source.review,
    bool wasDue = true,
    int? hintLevel,
    bool spokenClose = false}) {
  final p = probe ?? item.scoredProbes.first;
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: at(day).toUtc(),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: hintLevel ?? (grade == Grade.hinted ? 1 : 0),
    wasDue: wasDue,
    source: source,
    sessionId: 'test',
    spokenClose: spokenClose,
  );
}

/// The first scored probe of [item] in [format].
ProbeDef probeIn(ItemDef item, AttemptFormat format) =>
    item.scoredProbes.firstWhere((p) => formatOfTemplate(p.template) == format);

/// The right due answers that finish Learning for [item]: each needed credit of each format it
/// has, on days [from], [from]+1 and [from]+2.
List<Attempt> learnAllOf(ItemDef item, int from) => [
      for (final f in AttemptFormat.values)
        if (item.formats.contains(f))
          for (var k = 0; k < kFormatCreditsNeeded[f]!; k++)
            answer(item, from + k, Grade.clear, probe: probeIn(item, f)),
    ];

Future<void> record(JpStore store, Attempt a) => store.recordAnswer(a,
    item: catalog.byId(a.itemId), scheduler: const FsrsScheduler());

/// The fake probe: the item id, four answers and a wrong with the answer already shown.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  DrillAnswer draft(Grade g, {bool shown = false}) => DrillAnswer(
      itemId: r.item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: probe.selfGraded,
      grade: g,
      hintLevel: g == Grade.hinted ? 1 : 0,
      answerShown: shown);
  return Column(children: [
    Text('probe ${r.item.id}'),
    for (final g in [Grade.clear, Grade.hinted, Grade.wrong, Grade.unscored])
      TextButton(
          onPressed: () => r.onAnswer(draft(g)),
          child: Text('answer ${g.name}')),
    // A wrong whose answer was already on screen (a self-graded Missed it).
    TextButton(
        onPressed: () => r.onAnswer(draft(Grade.wrong, shown: true)),
        child: const Text('answer shown wrong')),
  ]);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tapText(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

Future<void> pumpItem(WidgetTester tester, JpStore store, ItemDef item) async {
  tester.view.physicalSize = const Size(1000, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: ItemDetailWidget(
      itemId: item.id,
      store: store,
      catalog: catalog,
      clock: FixedClock(at(today)),
      probeBuilder: fakeProbe,
    ),
  ));
  await settle(tester);
}

bool shows(String text) => find.text(text).evaluate().isNotEmpty;

/// Whether the item page shows the tick dots of a word, which has every format, with [ticks]
/// per format (a format left out has none). The dots replaced the text pill on the item page
/// (design update plan 2026-12-06, Task 5).
bool showsTicks([Map<AttemptFormat, int> ticks = const {}]) =>
    AttemptFormat.values.every((f) => find
        .byWidgetPredicate((w) =>
            w is FormatTickDots &&
            w.format == f &&
            !w.lacks &&
            w.ticks == (ticks[f] ?? 0))
        .evaluate()
        .isNotEmpty);

/// The word with no tick yet, and with the one pick tick of its first scored probe, the card.
bool showsNoTicks() => showsTicks();
bool showsOnePickTick() => showsTicks({AttemptFormat.pick: 1});
bool showsPart(String text) => find.textContaining(text).evaluate().isNotEmpty;

void main() {
  setUpAll(holdHttpRequests);

  group('itemDetailOf', () {
    test('the state is a replay of the item\'s own attempts (PIN-1)', () {
      final word = firstOf(ItemKind.word);
      final attempts = [
        answer(word, today - 10, Grade.clear),
        answer(word, today - 5, Grade.clear,
            probe: word.scoredProbes.elementAt(2)),
      ];
      final d = itemDetailOf(word, attempts, dueDay: today + 3);
      expect(d.state, masteryFromAttempts(word, attempts));
      expect(d.state.status, MasteryStatus.learning);
      expect(d.state.credits, hasLength(2));
      expect(d.dueDay, today + 3);
    });

    test('lists the probes seen clear, Say-it and hinted answers left out', () {
      final g = grammarWithSayIt();
      final scored = g.scoredProbes.toList();
      final sayIt = g.probes.firstWhere((p) => p.template == kSayItTemplate);
      final d = itemDetailOf(g, [
        answer(g, today - 9, Grade.clear, probe: scored[0]),
        answer(g, today - 8, Grade.hinted, probe: scored[1]),
        answer(g, today - 7, Grade.clear, probe: scored[0]),
        answer(g, today - 6, Grade.clear, probe: sayIt, source: Source.sayIt),
      ]);
      expect(d.seenClear, {scored[0].id});
    });

    test('counts the Say-it tries and clears apart from the credits', () {
      final g = grammarWithSayIt();
      final sayIt = g.probes.firstWhere((p) => p.template == kSayItTemplate);
      final d = itemDetailOf(g, [
        answer(g, today - 3, Grade.clear, probe: sayIt, source: Source.sayIt),
        answer(g, today - 2, Grade.hinted, probe: sayIt, source: Source.sayIt),
        answer(g, today - 1, Grade.clear, probe: sayIt, source: Source.sayIt),
      ]);
      expect(d.sayItTries, 3);
      expect(d.sayItClear, 2);
      expect(d.state.status, MasteryStatus.neu,
          reason: 'the Say-it track never counts (D4)');
    });

    test(
        'an attempt with a later build\'s grade, source or template adds to no count '
        '(D3, #259)', () {
      final g = grammarWithSayIt();
      final scored = g.scoredProbes.toList();
      final sayIt = g.probes.firstWhere((p) => p.template == kSayItTemplate);
      Attempt unknown(Attempt a, String key, String value) {
        final u = Attempt.fromJson({...a.toJson(), key: value});
        expect(u.hasUnknownValue, isTrue);
        return u;
      }

      final rows = [
        // Say-it answers: an unknown grade and an unknown template.
        unknown(
            answer(g, today - 6, Grade.clear,
                probe: sayIt, source: Source.sayIt),
            'grade',
            'futureGrade'),
        unknown(
            answer(g, today - 5, Grade.clear,
                probe: sayIt, source: Source.sayIt),
            'template',
            'futureTemplate'),
        // Scored-probe clears: an unknown source and an unknown template.
        unknown(answer(g, today - 4, Grade.clear, probe: scored[0]), 'source',
            'futureSource'),
        unknown(answer(g, today - 3, Grade.clear, probe: scored[1]), 'template',
            'futureTemplate'),
      ];
      final d = itemDetailOf(g, rows);
      expect(d.sayItTries, 0);
      expect(d.sayItClear, 0);
      expect(d.seenClear, isEmpty);
      expect(d.state.status, MasteryStatus.neu);
      expect(d.history, hasLength(4),
          reason: 'each still shows in the history');
      expect(
          [for (final r in d.history) r.counted], [false, false, false, false]);
    });

    test(
        'marks each answer counted or not, newest first: a hinted, an early clear and a '
        'second clear on one day never count (PIN-3, PIN-14)', () {
      final word = firstOf(ItemKind.word);
      final d = itemDetailOf(word, [
        answer(word, today - 9, Grade.clear),
        answer(word, today - 9, Grade.clear),
        answer(word, today - 8, Grade.hinted),
        answer(word, today - 7, Grade.clear,
            source: Source.early, wasDue: false),
        answer(word, today - 6, Grade.clear),
      ]);
      expect([for (final r in d.history) r.attempt.localDay],
          [today - 6, today - 7, today - 8, today - 9, today - 9]);
      // The first clear fills pick, which needs one, so the later pick clear adds no tick
      // and reads not counted (#486).
      expect(kFormatCreditsNeeded[AttemptFormat.pick], 1);
      expect([for (final r in d.history) r.counted],
          [false, false, false, false, true]);
    });

    test(
        'attempts in reverse time order give the state and history of the time-ordered '
        'fold: a synced store returns row order, not time order', () {
      final word = firstOf(ItemKind.word);
      final inTimeOrder = [
        answer(word, today - 9, Grade.clear),
        answer(word, today - 8, Grade.hinted),
        answer(word, today - 7, Grade.clear,
            source: Source.early, wasDue: false),
        answer(word, today - 6, Grade.clear),
        answer(word, today - 5, Grade.wrong),
      ];
      // The oracle is the mastery rule's own fold over the list as written above, plus the
      // literal rows: neither reads the sort in itemDetailOf.
      final want = masteryFromAttempts(word, inTimeOrder);
      expect(want, isNot(masteryFromAttempts(word, inTimeOrder.reversed)),
          reason: 'the fixture must tell the two orders apart');
      for (final rows in [
        inTimeOrder.reversed.toList(),
        [
          inTimeOrder[3],
          inTimeOrder[0],
          inTimeOrder[4],
          inTimeOrder[1],
          inTimeOrder[2]
        ],
        inTimeOrder,
      ]) {
        final d = itemDetailOf(word, rows);
        expect(d.state, want);
        expect([for (final r in d.history) r.attempt.localDay],
            [today - 5, today - 6, today - 7, today - 8, today - 9]);
        // The day -6 pick clear finds pick full, so it adds no tick (#486).
        expect([for (final r in d.history) r.counted],
            [false, false, false, false, true]);
        expect(d.remaining, remainingFor(word, want));
      }
    });

    test(
        'attempts at one instant fold in event id order, whatever the row order',
        () {
      final word = firstOf(ItemKind.word);
      // Two right say answers at one instant: one say tick a day, so the first in fold
      // order keeps its card (plan 2026-11-30, Task 3).
      ProbeDef of(String template) =>
          word.scoredProbes.firstWhere((p) => p.template == template);
      final spoken = answer(word, today - 4, Grade.clear, probe: of('spoken'))
          .withEvent(eventId: 'a', deviceId: 'phone');
      final sayCard =
          answer(word, today - 4, Grade.clear, probe: of(kSayCardTemplate))
              .withEvent(eventId: 'b', deviceId: 'web');
      final want = masteryFromAttempts(word, [spoken, sayCard]);
      expect(want, isNot(masteryFromAttempts(word, [sayCard, spoken])),
          reason: 'the fixture must tell the two orders apart');
      for (final rows in [
        [spoken, sayCard],
        [sayCard, spoken],
      ]) {
        final d = itemDetailOf(word, rows);
        expect(d.state, want);
        expect([for (final r in d.history) r.attempt.eventId], ['b', 'a']);
      }
    });

    test('an empty log and another item\'s attempts read as a new item', () {
      final word = firstOf(ItemKind.word);
      final other = catalog.ofKind(ItemKind.word).elementAt(1);
      for (final rows in [
        const <Attempt>[],
        [
          answer(other, today - 2, Grade.clear),
          answer(other, today - 3, Grade.clear)
        ],
      ]) {
        final d = itemDetailOf(word, rows);
        expect(d.state, MasteryState.initial(word.id));
        expect(d.history, isEmpty);
      }
    });

    test(
        'a right surprise check on a Waiting item reads counted; a due answer before '
        'its window does not', () {
      final word = firstOf(ItemKind.word);
      const from = today - 30;
      final learned = learnAllOf(word, from);
      const left = from + 2;
      final write = probeIn(word, AttemptFormat.write);
      expect(masteryFromAttempts(word, learned).status, MasteryStatus.waiting,
          reason: 'the fixture must leave Learning');
      // Day left+1 is before window 1 opens (2 days); left+2 is check 1; left+7 is check 2.
      final before = answer(word, left + 1, Grade.clear, probe: write);
      final check1 = answer(word, left + 2, Grade.clear, probe: write);
      final check2 = answer(word, left + 7, Grade.clear, probe: write);
      final d = itemDetailOf(word, [...learned, before, check1, check2]);
      expect([d.state.status, d.state.checks], [MasteryStatus.waiting, 2]);
      // Newest first: check 2, check 1, then the answer before the window.
      expect([for (final r in d.history.take(3)) r.attempt.localDay],
          [left + 7, left + 2, left + 1]);
      expect(
          [for (final r in d.history.take(3)) r.counted], [true, true, false]);
    });

    test('a Waiting item names the checks left and no date', () {
      final word = firstOf(ItemKind.word);
      final waiting = MasteryState.initial(word.id).copyWith(
          status: MasteryStatus.waiting,
          checks: 1,
          leftLearningOn: () => today - 9,
          checkFrom: () => today - 4);
      expect(remainingFor(word, waiting),
          ['2 more right surprise checks, on days the app picks']);
      expect(remainingFor(word, waiting.copyWith(checks: 2)),
          ['1 more right surprise check, on days the app picks']);
    });

    test(
        'names the right answers still needed in each format the item has, then the '
        'checks, with no date (plan 2026-11-30, Task 10)', () {
      final word = firstOf(ItemKind.word);
      ProbeDef of(String template) =>
          word.scoredProbes.firstWhere((p) => p.template == template);
      // Nothing yet: every format, in the one board order (kBoardFormatOrder, #489).
      expect(itemDetailOf(word, const []).remaining, [
        '3 more right answers in write, each on its own day',
        '3 more right answers in say, each on its own day',
        '3 more right answers in hear, each on its own day',
        '1 more right answer in pick',
        'then 3 right surprise checks, on days the app picks',
      ]);
      expect(kThenChecksLine,
          'then 3 right surprise checks, on days the app picks');
      // The card (pick) and two typed readings on two days (write): pick is done.
      final d = itemDetailOf(word, [
        answer(word, today - 9, Grade.clear, probe: of('card')),
        answer(word, today - 6, Grade.clear, probe: of('typed')),
        answer(word, today - 5, Grade.clear, probe: of('typed')),
      ]);
      expect(d.remaining, [
        '1 more right answer in write',
        '3 more right answers in say, each on its own day',
        '3 more right answers in hear, each on its own day',
        kThenChecksLine,
      ]);
      // A conjugation idea has no pick card, so the page never asks for one.
      final conj = firstOf(ItemKind.conjugation);
      final c = itemDetailOf(conj, const []).remaining;
      expect(c.any((l) => l.contains('in pick')), isFalse);
      expect(c.length, conj.formats.length + 1);
      // The old rule's lines are gone.
      for (final l in [...d.remaining, ...c]) {
        for (final stale in [
          'clear',
          'days after',
          'question kind',
          'sentence'
        ]) {
          expect(l, isNot(contains(stale)), reason: l);
        }
      }
    });

    test(
        'a Mastered item needs nothing; after a miss reset its checks, it names the '
        'checks left; a cached Shaky item reads as Mastered', () {
      final word = firstOf(ItemKind.word);
      final mastered = MasteryState.initial(word.id).copyWith(
          status: MasteryStatus.mastered,
          checks: 3,
          masteredOn: today - 4,
          leftLearningOn: () => today - 40,
          checkFrom: () => today - 4);
      expect(remainingFor(word, mastered), [kMasteredRemains]);
      expect(remainingFor(word, mastered.copyWith(checks: 0)),
          ['3 more right surprise checks, on days the app picks']);
      final shaky = MasteryState.initial(word.id)
          .copyWith(status: MasteryStatus.shaky, credits: const [
        ClearRef(day: 1, template: 'card', production: false, probeId: 'card')
      ]);
      expect(remainingFor(word, shaky),
          ['3 more right surprise checks, on days the app picks']);
    });
  });

  group('probeLabel (Task 6)', () {
    test('a word say card is said from the picture', () {
      final word = firstOf(ItemKind.word);
      expect(probeLabel(word, kWordSayCardId), 'Say it from the picture');
    });

    test('a grammar say card names its sentence', () {
      final g = firstOf(ItemKind.grammar);
      final p0 = g.probes.firstWhere((p) => p.id == 'p0');
      expect(probeLabel(g, sayCardId('p0')), 'Say: ${p0.text}');
    });

    test("a particle's choose card reads apart from its cloze", () {
      final particle = firstOf(ItemKind.particle);
      final cloze = probeLabel(particle, 'cloze');
      final choose = probeLabel(particle, kParticleChooseId);
      expect(choose, isNot(cloze));
      expect(choose, 'Choose: $cloze');
    });
  });

  // A lesson answer logs its try key as the probe id, which no probe of the item has (late
  // fix 8:2). The expected texts are literals, so a reworded constant cannot pass by
  // matching itself.
  group('historyProbeLabel (lesson answers)', () {
    const tryKey = 'pickMeaning:w1:0';

    Attempt lessonAnswer(ItemDef item, int day, Source source) {
      final a = answer(item, day, Grade.clear, source: source);
      return Attempt(
        itemId: a.itemId,
        probeId: tryKey,
        template: a.template,
        production: a.production,
        selfGraded: a.selfGraded,
        atUtc: a.atUtc,
        localDay: a.localDay,
        grade: a.grade,
        rating: a.rating,
        hintLevel: a.hintLevel,
        wasDue: a.wasDue,
        source: a.source,
        sessionId: a.sessionId,
      );
    }

    test('a first-run lesson answer reads in a lesson, never its try key', () {
      final word = firstOf(ItemKind.word);
      expect(historyProbeLabel(word, lessonAnswer(word, today, Source.lesson)),
          'in a lesson');
    });

    test('a repeated lesson answer reads lesson repeat, never its try key', () {
      final word = firstOf(ItemKind.word);
      expect(
          historyProbeLabel(
              word, lessonAnswer(word, today, Source.lessonRepeat)),
          'lesson repeat');
    });

    test('the answer of every other source keeps the name of its probe', () {
      final word = firstOf(ItemKind.word);
      final typed = word.scoredProbes.firstWhere((p) => p.template == 'typed');
      final others = {
        Source.review,
        Source.keepSharp,
        Source.early,
        Source.sayIt,
        Source.unknown,
      };
      expect(others, {
        for (final s in Source.values)
          if (s != Source.lesson && s != Source.lessonRepeat) s
      });
      for (final s in others) {
        expect(
            historyProbeLabel(word,
                answer(word, today, Grade.clear, probe: typed, source: s)),
            'Type the reading',
            reason: s.name);
      }
    });

    testWidgets(
        'the item page shows a lesson answer and a repeat with no raw try key',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await record(store, lessonAnswer(word, today - 3, Source.lesson));
      await record(store, lessonAnswer(word, today - 2, Source.lessonRepeat));
      await pumpItem(tester, store, word);

      expect(showsPart('Right · in a lesson'), isTrue);
      expect(showsPart('Right · lesson repeat'), isTrue);
      expect(find.textContaining(tryKey), findsNothing);
      expect(find.textContaining('pickMeaning'), findsNothing);
      // The first run earns its tick and the repeat changes nothing (PIN-3).
      expect(find.textContaining('not counted'), findsOneWidget);
    });
  });

  // The two notes stay live code for an item with no production probe or one template, which
  // no course kind is (plan 2026-11-06, Task 6), so a synthetic item shows each one.
  group('itemNotesOf (A8, PIN-15)', () {
    ItemDef synthetic(List<ProbeDef> probes) => ItemDef(
        id: 'test.notes',
        kind: ItemKind.pair,
        title: 'test',
        prereqLevel: 0,
        probes: probes);

    test('one recognition template gives both notes', () {
      final item = synthetic(const [
        ProbeDef(id: 'a', template: 'choose', text: 'a', answer: 'a'),
        ProbeDef(id: 'b', template: 'choose', text: 'b', answer: 'b'),
      ]);
      expect(itemNotesOf(item), [kNoProductionProbeLine, kOneTemplateLine]);
    });

    test('one production template gives only the one-template note', () {
      final item = synthetic(const [
        ProbeDef(
            id: 'a',
            template: 'typed',
            text: 'a',
            answer: 'a',
            production: true),
      ]);
      expect(itemNotesOf(item), [kOneTemplateLine]);
    });

    test('two templates with a production probe give no note', () {
      final item = synthetic(const [
        ProbeDef(id: 'a', template: 'choose', text: 'a', answer: 'a'),
        ProbeDef(
            id: 'b',
            template: 'typed',
            text: 'b',
            answer: 'b',
            production: true),
      ]);
      expect(itemNotesOf(item), isEmpty);
    });

    test('no course kind gets a note', () {
      for (final kind in ItemKind.values) {
        for (final item in catalog.ofKind(kind)) {
          expect(itemNotesOf(item), isEmpty, reason: item.id);
        }
      }
    });
  });

  group('the item page', () {
    testWidgets(
        'a word say card clear is in the history and fills a Say tick (Task 6)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      final say = word.probes.firstWhere((p) => p.id == kWordSayCardId);
      await record(store, answer(word, today - 1, Grade.clear, probe: say));
      await pumpItem(tester, store, word);

      expect(showsPart('Right · Say it from the picture'), isTrue);
      expect(showsTicks({AttemptFormat.say: 1}), isTrue);
      // The page lists no probes seen clear (the FFItemPath board has no "Seen clear").
      expect(find.textContaining('Seen clear'), findsNothing);
      expect(shows('✓ Say it from the picture'), isFalse);
    });

    testWidgets(
        'Still to do names the formats still short (plan 2026-11-30, Task 10)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      ProbeDef of(String template) =>
          word.scoredProbes.firstWhere((p) => p.template == template);
      await record(
          store, answer(word, today - 9, Grade.clear, probe: of('card')));
      await record(
          store, answer(word, today - 6, Grade.clear, probe: of('typed')));
      await pumpItem(tester, store, word);

      expect(shows('Still to do'), isTrue);
      expect(
          shows('2 more right answers in write, each on its own day'), isTrue);
      expect(shows('3 more right answers in say, each on its own day'), isTrue);
      expect(find.textContaining('in pick'), findsNothing,
          reason: 'pick needs 1 and has it');
      expect(shows(kThenChecksLine), isTrue);
    });

    testWidgets(
        'shows the status band, the tick dots per format, no review date, no probes '
        'seen clear, and the history (plan 2026-11-30, Task 10; plan 2026-12-06, Task 5)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      final typed = word.scoredProbes.firstWhere((p) => p.template == 'typed');
      await record(store, answer(word, today - 12, Grade.clear));
      await record(store, answer(word, today - 6, Grade.hinted, probe: typed));
      await record(store, answer(word, today - 5, Grade.clear, probe: typed));
      await pumpItem(tester, store, word);

      expect(shows(word.title), isTrue);
      // The status band names the stage's state and its ticks (board LTItem, #487).
      final need =
          word.formats.fold<int>(0, (n, f) => n + kFormatCreditsNeeded[f]!);
      expect(shows('Learning, 2 of $need ticks'), isTrue);
      expect(
          showsTicks({AttemptFormat.pick: 1, AttemptFormat.write: 1}), isTrue);
      expect(find.textContaining(' of 4'), findsNothing);
      expect(await store.srs(word.id), isNotNull,
          reason: 'a due day exists, and the page still names none');
      expect(find.textContaining('Next review'), findsNothing);
      expect(find.textContaining('Seen clear'), findsNothing);
      // Each history row: date, grade, hint level, probe, and whether it counted.
      expect(
          shows(DateFormat('EEE d MMM').format(dateOfDay(today - 5))), isTrue);
      expect(
          shows(DateFormat('EEE d MMM').format(dateOfDay(today - 12))), isTrue);
      expect(showsPart('With a hint · hint 1 · Type the reading'), isTrue);
      expect(showsPart('Right · Type the reading'), isTrue);
      expect(showsPart('Right · Recall card'), isTrue);
      expect(find.textContaining('counted'), findsNWidgets(3));
      expect(find.textContaining('not counted'), findsOneWidget);
      expect(shows(kPracticeNow), isTrue);
      expect(shows(kNoProductionProbeLine), isFalse);
      expect(shows(kOneTemplateLine), isFalse);
    });

    testWidgets(
        'the history labels a spoken close Close, not With a hint (PIN-10)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      final spoken = word.probes.firstWhere((p) => p.template == 'spoken');
      await record(
          store,
          answer(word, today - 2, Grade.hinted,
              probe: spoken, hintLevel: 0, spokenClose: true));
      await pumpItem(tester, store, word);

      expect(showsPart('Close · Say the word'), isTrue);
      expect(find.textContaining('With a hint'), findsNothing);
    });

    testWidgets(
        'a New item with no schedule says what brings it into the daily practice',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await pumpItem(tester, store, word);
      // A never-answered item is a seed in its band and its tree alike (#487).
      expect(shows(kSeedNotMetLine), isTrue);
      expect(shows('New'), isFalse);
      expect(showsNoTicks(), isTrue);
      // The literal, not the constant: the screen must name the two ways in (starting the
      // item's lesson, marking it studied), so a reworded constant cannot pass by matching
      // itself. A goal alone is no way in: daily practice takes new items only from the
      // unfinished lessons of the recent window (plan 2026-12-16, D10).
      expect(
          shows('Not in your daily practice yet. It joins once you start its '
              'lesson or mark it studied.'),
          isTrue);
      expect(find.textContaining('a goal uses it'), findsNothing);
      expect(shows(kNotQueuedLine), isTrue);
      // The old rule: an item arriving on its own with the daily new items.
      for (final stale in ['It arrives', 'daily new items', 'daily intake']) {
        expect(find.textContaining(stale), findsNothing, reason: stale);
      }
      expect(shows(kNoAnswersLine), isTrue);
    });

    testWidgets(
        "the item page shows the item's tree from Seed to Full tree, its own stage marked "
        '(plan 2026-12-16-lessons-and-learning-tree, Task 11; '
        'plan 2026-12-16-sheet-upload-and-extraction, Task 11)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await pumpItem(tester, store, word);
      expect(shows(kItemTreeHeading), isTrue);
      final tree = find.byType(ItemTreeWidget);
      expect(tree, findsOneWidget);
      expect(tester.widget<ItemTreeWidget>(tree).growth.stage, ItemStage.seed);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('item-tree-stage seed')),
              matching: find.byKey(const ValueKey('item-tree-now'))),
          findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-stage blossom')),
          findsOneWidget);
      // The tree draws the tick dots in its format pills (board LTItem, plan
      // 2026-12-16-sheet-upload-and-extraction, Task 11), one row per format.
      for (final f in word.formats) {
        expect(
            find.descendant(
                of: tree,
                matching: find.byWidgetPredicate(
                    (w) => w is FormatTickDots && w.format == f)),
            findsOneWidget,
            reason: f.name);
      }
      // One leaf per format the item has.
      expect(
          tester
              .widget<ItemTreeWidget>(tree)
              .growth
              .leaves
              .map((l) => l.format)
              .toSet(),
          word.formats);
    });

    testWidgets(
        'a seeded item shows no day: it is queued, so it never says not queued',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await store.appendSeed(word.id, today + 2, atUtc: at(today).toUtc());
      await pumpItem(tester, store, word);
      expect(find.textContaining('Next review'), findsNothing);
      expect(shows(dueLabel(today + 2, today)), isFalse);
      expect(shows(kNotQueuedLine), isFalse);
      expect(showsNoTicks(), isTrue);
    });

    testWidgets('a Waiting item shows no next-review date (surprise checks)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      for (final a in learnAllOf(word, today - 30)) {
        await record(store, a);
      }
      expect((await store.mastery(word.id))!.status, MasteryStatus.waiting,
          reason: 'the fixture must leave Learning');
      expect(await store.srs(word.id), isNotNull,
          reason: 'a due day exists, so only the Waiting guard hides it');
      await pumpItem(tester, store, word);

      expect(shows('Left Learning, 0 of 3 checks'), isTrue,
          reason: 'the status band names the state and its checks');
      expect(find.byType(StageChip), findsOneWidget);
      expect(tester.widget<StageChip>(find.byType(StageChip)).stage,
          ItemStage.bud);
      for (var n = 1; n <= kChecksToMaster; n++) {
        expect(find.byKey(ValueKey('item-tree-check-ahead $n')), findsOneWidget,
            reason: 'check $n is still to come');
      }
      expect(find.textContaining('Next review'), findsNothing);
      expect(shows(kNotQueuedLine), isFalse);
      expect(
          shows('3 more right surprise checks, on days the app picks'), isTrue);
    });

    /// The log of [word] up to Mastered: Learning ends on [from] + 2, then 3 due right write
    /// answers, 2, 5 and 12 days after the step before.
    Future<void> masterFrom(JpStore store, ItemDef word, int from) async {
      for (final a in learnAllOf(word, from)) {
        await record(store, a);
      }
      final write = probeIn(word, AttemptFormat.write);
      for (final day in [from + 4, from + 9, from + 21]) {
        await record(store, answer(word, day, Grade.clear, probe: write));
      }
      final m = (await store.mastery(word.id))!;
      expect([m.status, m.checks], [MasteryStatus.mastered, 3],
          reason: 'the fixture must reach Mastered');
    }

    String stateWord(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const ValueKey('item-state'))).data!;

    testWidgets(
        'a Mastered item says Mastered and nothing left (plan 2026-11-30, Task 10)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await masterFrom(store, word, today - 60);
      await pumpItem(tester, store, word);

      expect(stateWord(tester), 'Mastered');
      expect(shows(kMasteredRemains), isTrue);
      expect(find.textContaining('checks'), findsNothing,
          reason: 'all its checks: no count to show');
    });

    testWidgets(
        'a Mastered item whose checks a miss reset keeps Mastered, shows its checks and '
        'no next-review date (plan 2026-11-30, Task 10)', (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await masterFrom(store, word, today - 60);
      await record(
          store,
          answer(word, today - 2, Grade.wrong,
              probe: probeIn(word, AttemptFormat.write)));
      final m = (await store.mastery(word.id))!;
      expect([m.status, m.checks], [MasteryStatus.mastered, 0],
          reason: 'a miss after Mastered resets the checks');
      expect(await store.srs(word.id), isNotNull,
          reason: 'a due day exists, so only the check guard hides it');
      await pumpItem(tester, store, word);

      expect(stateWord(tester), 'Mastered, 0 of 3 checks',
          reason: 'the status band shows the checks it waits for');
      expect(tester.widget<StageChip>(find.byType(StageChip)).stage,
          ItemStage.blossom);
      expect(find.textContaining('Next review'), findsNothing);
      expect(
          shows('3 more right surprise checks, on days the app picks'), isTrue);
    });

    // Since every kind has a say card (plan 2026-11-06, Task 6), a pair and a table row have
    // a production probe and no item has one template, so neither line shows on the course
    // catalog.
    testWidgets('a pair has a production probe, its say card (A8, Task 6)',
        (tester) async {
      final pair = firstOf(ItemKind.pair);
      expect(pair.hasProductionProbe, isTrue);
      expect(pair.templateCount, 3);
      await pumpItem(tester, JpStoreMemory(), pair);
      expect(shows(kNoProductionProbeLine), isFalse);
      expect(shows(kOneTemplateLine), isFalse);
    });

    testWidgets(
        'a particle and a table row have a second question kind and a production probe '
        '(PIN-15, Task 6)', (tester) async {
      final particle = firstOf(ItemKind.particle);
      expect(particle.templateCount, greaterThan(1));
      await pumpItem(tester, JpStoreMemory(), particle);
      expect(shows(kOneTemplateLine), isFalse);
      expect(shows(kNoProductionProbeLine), isFalse);

      final row = firstOf(ItemKind.tableRow);
      expect(row.templateCount, greaterThan(1));
      expect(row.hasProductionProbe, isTrue);
      await pumpItem(tester, JpStoreMemory(), row);
      expect(shows(kOneTemplateLine), isFalse);
      expect(shows(kNoProductionProbeLine), isFalse);
    });

    testWidgets(
        'a conjugation idea has its say card as a second kind and lists what each of its '
        'formats still needs (plan 2026-11-30, Task 10)', (tester) async {
      final conj = catalog
          .ofKind(ItemKind.conjugation)
          .firstWhere((i) => i.probeCount >= 2);
      expect(conj.templateCount, 2);
      await pumpItem(tester, JpStoreMemory(), conj);
      expect(shows(kOneTemplateLine), isFalse);
      for (final f in conj.formats) {
        expect(shows(formatLeftLine(f, kFormatCreditsNeeded[f]!)), isTrue,
            reason: f.name);
      }
      expect(showsPart('more different verb'), isFalse,
          reason: 'the old rule\'s transfer clause is gone');
    });

    testWidgets('a grammar point shows its Say-it counts', (tester) async {
      final store = JpStoreMemory();
      final g = grammarWithSayIt();
      final sayIt = g.probes.firstWhere((p) => p.template == kSayItTemplate);
      await record(
          store,
          answer(g, today - 2, Grade.clear,
              probe: sayIt, source: Source.sayIt));
      await record(
          store,
          answer(g, today - 1, Grade.hinted,
              probe: sayIt, source: Source.sayIt));
      await pumpItem(tester, store, g);
      expect(shows('Say it: 2 tries · 1 clear'), isTrue);
      expect(shows(kSayItNeverCounts), isTrue);
      expect(shows(kPracticeListensHeading), isFalse,
          reason:
              'the practice heading is for a word only (plan 2026-11-06, ASK-4)');
    });

    testWidgets(
        'a grammar point is headed by its plain English name, and a word by '
        'its own title (plan 2026-11-30, Task 13)', (tester) async {
      await pumpItem(tester, JpStoreMemory(), catalog.byId('mari.L26.1')!);
      expect(shows('plain form (ふつう)＋んです（explanation）'), isTrue);
      expect(showsPart('ふつうForm'), isFalse,
          reason: 'the raw term is never the heading');

      final word = catalog.byId('L02_00')!;
      expect(word.kind, ItemKind.word);
      await pumpItem(tester, JpStoreMemory(), word);
      expect(shows(word.title), isTrue, reason: 'a word keeps its own title');
    });

    testWidgets(
        "a word's practice listens show under their own heading, never Say it "
        '(plan 2026-11-06, ASK-4)', (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      final spoken = word.probes.firstWhere((p) => p.template == 'spoken');
      await record(
          store,
          answer(word, today - 2, Grade.clear,
              probe: spoken, source: Source.sayIt));
      await pumpItem(tester, store, word);
      expect(shows(kPracticeListensHeading), isTrue);
      expect(shows('1 try · 1 clear'), isTrue);
      expect(shows(kSayItNeverCounts), isFalse,
          reason: 'the word has a counting Say the word card');
      expect(find.textContaining('Say it: '), findsNothing);
    });
  });

  group('Practice now (PIN-14)', () {
    testWidgets(
        'on an item not due, a clear is early practice: written early, nothing changes',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await record(store, answer(word, today - 1, Grade.clear));
      final srsBefore = await store.srs(word.id);
      final masteryBefore = await store.mastery(word.id);
      expect(srsBefore!.dueDay, greaterThan(today));
      await pumpItem(tester, store, word);

      await tapText(tester, kPracticeNow);
      expect(shows('probe ${word.id}'), isTrue);
      await tapText(tester, 'answer clear');
      // Early practice keeps the cheer, says it counts later with no day, and shows no +1
      // (#319, #324).
      expect(shows(kRightTitle), isTrue);
      expect(shows(earlyCountsLine(srsBefore.dueDay)), isTrue);
      expect(
          shows(
              'Right again. It counts when it comes up in your daily practice.'),
          isTrue);
      expect(
          find.textContaining(
              DateFormat('EEE d MMM').format(dateOfDay(srsBefore.dueDay))),
          findsNothing,
          reason: 'a learning item shows no dates');
      expect(find.textContaining(kTowardLearning), findsNothing);
      expect(find.textContaining(kTowardMastered), findsNothing);
      expect(find.textContaining('changes nothing'), findsNothing);

      final written = (await store.attempts(itemId: word.id)).last;
      expect(written.source, Source.early);
      expect(written.wasDue, isFalse);
      expect(written.grade, Grade.clear);
      expect(await store.srs(word.id), srsBefore);
      expect(await store.mastery(word.id), masteryBefore);
      expect(await store.day(today), isNull,
          reason: 'practice never touches the day\'s session record');

      await tapText(tester, 'Done');
      expect(shows(kPracticeNow), isTrue, reason: 'back on the item page');
      expect(showsOnePickTick(), isTrue);
      expect(find.textContaining('not counted'), findsOneWidget);
    });

    testWidgets(
        'on an item not due, a wrong counts: due tomorrow, and the tick stays',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await record(store, answer(word, today - 1, Grade.clear));
      await pumpItem(tester, store, word);

      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer wrong');
      // A wrong shows no result card (ASK-9): the probe stays, showing its answer, under one
      // Next. No verdict title, and never the retired 'Not this time'.
      expect(shows('probe ${word.id}'), isTrue, reason: 'the probe stays');
      expect(find.text('Next'), findsOneWidget);
      expect(shows('Wrong'), isFalse);
      expect(shows('It comes back tomorrow.'), isFalse);
      expect(find.textContaining('Not this time'), findsNothing);

      final written = (await store.attempts(itemId: word.id)).last;
      expect(written.source, Source.early);
      expect((await store.srs(word.id))!.dueDay, today + 1);
      // A miss in Learning keeps the ticks (plan 2026-11-30, Task 3).
      expect((await store.mastery(word.id))!.credits.length, 1);

      // A held probe takes no second answer.
      await tester.tap(find.text('answer clear'));
      await settle(tester);
      expect((await store.attempts(itemId: word.id)).length, 2);

      await tapText(tester, 'Next');
      await tapText(tester, 'Done');
      expect(showsOnePickTick(), isTrue);
      // The history labels a wrong answer Missed (ASK-9).
      expect(showsPart('Missed · early · Recall card'), isTrue);
      expect(find.textContaining('Wrong'), findsNothing);
      expect(find.textContaining('Not this time'), findsNothing);
    });

    testWidgets(
        'a wrong with the answer already on screen moves straight on, no card (ASK-9)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer shown wrong');
      expect(shows('probe ${word.id}'), isFalse);
      expect(find.text('Next'), findsNothing);
      expect(shows('Practice done'), isTrue);
      expect((await store.attempts(itemId: word.id)).single.grade, Grade.wrong);
      await tapText(tester, 'Done');
      expect(showsPart('Missed · Recall card'), isTrue);
    });

    testWidgets(
        'a held wrong on item 1 of 2 keeps its own position in the header',
        (tester) async {
      // The topic page (Task 23) runs the session over many items. The index moves before
      // the held phase starts, so the header must count the held item, not the next one.
      final store = JpStoreMemory();
      final words = catalog.ofKind(ItemKind.word).take(2).toList();
      tester.view.physicalSize = const Size(1000, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: PracticeSessionWidget(
          items: words,
          store: store,
          catalog: catalog,
          clock: FixedClock(at(today)),
          probeBuilder: fakeProbe,
        ),
      ));
      await settle(tester);
      expect(shows('Practice · 1 of 2'), isTrue);
      expect(shows('probe ${words[0].id}'), isTrue);

      await tapText(tester, 'answer wrong');
      expect(shows('Practice · 1 of 2'), isTrue,
          reason: 'the held probe is still item 1');
      expect(shows('Practice · 2 of 2'), isFalse);
      expect(shows('probe ${words[0].id}'), isTrue);
      expect(find.text('Next'), findsOneWidget);

      await tapText(tester, 'Next');
      expect(shows('Practice · 2 of 2'), isTrue);
      expect(shows('probe ${words[1].id}'), isTrue);

      await tapText(tester, 'answer wrong');
      expect(shows('Practice · 2 of 2'), isTrue,
          reason: 'a held wrong on the last item never reads 3 of 2');
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('a New item stays New after an early clear', (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer clear');
      expect(
          (await store.attempts(itemId: word.id)).single.source, Source.early);
      expect(await store.srs(word.id), isNull);
      await tapText(tester, 'Done');
      expect(showsNoTicks(), isTrue);
      expect(shows(kNotQueuedLine), isTrue);
    });

    testWidgets('on a due item, the answer is a review and its clear counts',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer clear');
      expect(shows(kRightTitle), isTrue);
      // The tick it earned shows as a +1 with the format's dot filled in (#319).
      final written = (await store.attempts(itemId: word.id)).single;
      final format = written.format!;
      expect(shows('$kTowardLearning · ${kFormatNames[format]}'), isTrue);
      expect(
          find.byKey(ValueKey(
              'progress-marks ${formatTicks(1, kFormatCreditsNeeded[format]!)}')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('right-answer-check')), findsOneWidget);
      expect(find.text('Clear'), findsNothing);

      expect(written.source, Source.review);
      expect(written.wasDue, isTrue);
      await tapText(tester, 'Done');
      expect(showsOnePickTick(), isTrue);
      // The history reads Right, never the old rule's Clear; the wire grade stays clear.
      expect(showsPart('Right · Recall card'), isTrue);
      expect(find.textContaining('Clear'), findsNothing);
      expect(written.grade, Grade.clear);
    });

    testWidgets('a chime that fails never breaks the right answer card (#319)',
        (tester) async {
      debugAnswerChimeOverride = _FailingChime();
      addTearDown(() => debugAnswerChimeOverride = SilentAnswerChime());
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer clear');
      expect(shows(kRightTitle), isTrue);
      expect(find.textContaining(kTowardLearning), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('the chime is a bundled asset the app registers (#319)', () {
      expect(File(kRightChimeAsset).existsSync(), isTrue);
      expect(File('pubspec.yaml').readAsStringSync(),
          contains('- assets/sounds/'));
    });

    test('no result card or history row says Clear to the learner (#319)', () {
      expect(gradeLabel(Grade.clear), 'Right');
      expect(Grade.clear.name, 'clear', reason: 'the wire value stays');
      // The source of every card that shows a verdict holds no Clear string literal.
      for (final path in [
        'lib/components/pages/quiet_room_mastery/item_detail_widget.dart',
        'lib/components/pages/quiet_room_mastery/session_widget.dart',
        'lib/components/pages/quiet_room_mastery/probe_widgets.dart',
        'lib/components/pages/quiet_room_mastery/right_answer.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(RegExp(r"'Clear").hasMatch(src), isFalse, reason: path);
        expect(RegExp(r"\$clear clear").hasMatch(src), isFalse, reason: path);
      }
    });

    test(
        'the practice header keeps the ASK-9 no-card rule and names why it skips '
        "the session's #390 Not quite card", () {
      // The comment block is whitespace-joined so a reflow does not break the check.
      final header = File(
              'lib/components/pages/quiet_room_mastery/item_detail_widget.dart')
          .readAsStringSync()
          .split('\n')
          .takeWhile((l) => l.startsWith('//'))
          .map((l) => l.replaceFirst(RegExp(r'^//\s?'), '').trim())
          .join(' ');
      expect(header, isNot(contains("follows the session's wrong-answer rule")),
          reason:
              'since #390 the session shows a Not quite card practice skips');
      expect(header, contains('keeps the ASK-9 no-card rule'));
      expect(header, contains('#390'));
      expect(header, contains('Not quite'));
    });

    testWidgets(
        'a due clear names no next review, on a Learning item or a Waiting one '
        '(#324, surprise checks)', (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      final waiting = catalog.ofKind(ItemKind.word).elementAt(1);
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      for (final a in learnAllOf(waiting, today - 30)) {
        await record(store, a);
      }
      expect((await store.mastery(waiting.id))!.status, MasteryStatus.waiting);
      expect((await store.srs(waiting.id))!.dueDay, lessThanOrEqualTo(today),
          reason: 'due, so the clear is not early practice');

      // A Learning item's due clear names no next review either: a learning item shows no
      // dates (#324).
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer clear');
      expect(shows(kRightTitle), isTrue);
      expect(find.textContaining(kTowardLearning), findsOneWidget);
      expect(find.textContaining('Next review'), findsNothing);
      await tapText(tester, 'Done');

      await pumpItem(tester, store, waiting);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer clear');
      expect(shows(kRightTitle), isTrue);
      final written = (await store.attempts(itemId: waiting.id)).last;
      expect(written.source, isNot(Source.early));
      expect((await store.mastery(waiting.id))!.status, MasteryStatus.waiting);
      expect(find.textContaining('Next review'), findsNothing);
    });

    testWidgets(
        'Review the lesson: Back returns to the same card marked reviewed, a clear after '
        'it is hinted, and the next card starts fresh (plan 2026-11-06, Task 2, PIN-5)',
        (tester) async {
      final store = JpStoreMemory();
      final words = catalog.ofKind(ItemKind.word).take(2).toList();
      for (final w in words) {
        await store.appendSeed(w.id, today, atUtc: at(today - 1).toUtc());
      }
      final opened = <String>[];
      tester.view.physicalSize = const Size(1000, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PracticeSessionWidget(
            items: words,
            store: store,
            catalog: catalog,
            clock: FixedClock(at(today)),
            probeBuilder: fakeProbe,
            openLesson: (context, item) {
              opened.add(item.id);
              return Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (c) => Scaffold(
                        body: TextButton(
                            onPressed: () => Navigator.of(c).pop(),
                            child: const Text('Back')),
                      )));
            },
          ),
        ),
      ));
      await settle(tester);
      expect(shows(kReviewTheLesson), isTrue);
      expect(shows(reviewLessonDetail(words[0])), isTrue);

      await tester.tap(find.text(kReviewTheLesson));
      await tester.pumpAndSettle();
      expect(opened, [words[0].id]);
      expect(await store.attempts(), isEmpty,
          reason: 'opening a lesson writes no attempt');
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(shows('probe ${words[0].id}'), isTrue);
      expect(shows(kLessonReviewed), isTrue);

      await tapText(tester, 'answer clear');
      expect(shows('Right with a hint'), isTrue);
      expect(shows(kReviewTheLesson), isFalse);
      final first = (await store.attempts(itemId: words[0].id)).single;
      expect(first.grade, Grade.hinted);
      // The look is its own mark, help that earns nothing (plan 2026-11-30, Task 8).
      expect(first.hintLevel, 0);
      expect(first.lookedAtLesson, isTrue);

      await tapText(tester, 'Next');
      expect(shows('probe ${words[1].id}'), isTrue);
      expect(shows(kLessonReviewed), isFalse);
      await tapText(tester, 'answer clear');
      expect((await store.attempts(itemId: words[1].id)).single.grade,
          Grade.clear);
    });

    /// A one-word practice session with [openLesson] as the link's opener.
    Future<JpStoreMemory> pumpWithOpener(
        WidgetTester tester, ItemDef word, LessonOpener openLesson) async {
      final store = JpStoreMemory();
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      tester.view.physicalSize = const Size(1000, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PracticeSessionWidget(
            items: [word],
            store: store,
            catalog: catalog,
            clock: FixedClock(at(today)),
            probeBuilder: fakeProbe,
            openLesson: openLesson,
          ),
        ),
      ));
      await settle(tester);
      expect(shows(kReviewTheLesson), isTrue);
      return store;
    }

    testWidgets(
        'a failed lesson open leaves the card unreviewed and a clear stays clear',
        (tester) async {
      final word = firstOf(ItemKind.word);
      final store = await pumpWithOpener(
          tester, word, (context, item) async => throw StateError('no route'));

      final capture = ReportCapture();
      await tester.tap(find.text(kReviewTheLesson));
      await settle(tester);
      final reports = capture.stop();
      expect(reports, hasLength(1),
          reason: 'the failure is reported, not swallowed');
      expect(reports.single.exception, isA<StateError>());
      expect(reports.single.library, kReportCaughtLibrary);
      expect(shows(kLessonReviewed), isFalse,
          reason: 'no lesson opened, so no mark');
      expect(shows(kReviewTheLesson), isTrue,
          reason: 'the link stays for another try');

      await tapText(tester, 'answer clear');
      expect(shows(kRightTitle), isTrue);
      final written = (await store.attempts(itemId: word.id)).single;
      expect(written.grade, Grade.clear);
      expect(written.hintLevel, 0);
    });

    testWidgets(
        'a failed open after an earlier open of the same card keeps the mark',
        (tester) async {
      final word = firstOf(ItemKind.word);
      var opens = 0;
      final store = await pumpWithOpener(tester, word, (context, item) async {
        if (++opens > 1) throw StateError('no route');
      });

      await tapText(tester, kReviewTheLesson);
      expect(shows(kLessonReviewed), isTrue);
      final capture = ReportCapture();
      await tester.tap(find.text(kReviewTheLesson));
      await settle(tester);
      final reports = capture.stop();
      expect(reports.single.exception, isA<StateError>());
      expect(reports.single.library, kReportCaughtLibrary);
      expect(shows(kLessonReviewed), isTrue,
          reason: 'the lesson was seen once, so the mark stays');

      await tapText(tester, 'answer clear');
      expect(shows('Right with a hint'), isTrue);
      final written = (await store.attempts(itemId: word.id)).single;
      expect(written.grade, Grade.hinted);
      expect(written.lookedAtLesson, isTrue);
    });

    testWidgets('a hinted answer is right with no credit (PIN-3)',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstOf(ItemKind.word);
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer hinted');
      expect(shows('Right with a hint'), isTrue);
      expect(find.textContaining(kTowardLearning), findsNothing);
      expect(shows(kHintNoTick), isTrue,
          reason:
              'a hint says plainly, and kindly, that it earns no tick (#319)');
      expect(shows(kRightTitle), isFalse);
      await tapText(tester, 'Done');
      expect(showsNoTicks(), isTrue);
    });
  });

  testWidgets('a row of the study record page opens the item page',
      (tester) async {
    final store = JpStoreMemory();
    final word = firstOf(ItemKind.word);
    await record(store, answer(word, today - 3, Grade.clear));
    tester.view.physicalSize = const Size(1200, 20000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MasteryDebugWidget(
          store: store, catalog: catalog, clock: FixedClock(at(today))),
    ));
    await settle(tester);
    await tester.tap(find.byKey(ValueKey('record-item-${word.id}')));
    await settle(tester);
    await settle(tester);
    expect(find.byType(ItemDetailWidget), findsOneWidget);
    expect(showsOnePickTick(), isTrue);
  });
}

/// A chime whose sound fails, as on a device with no audio output.
class _FailingChime implements AnswerChime {
  @override
  Future<void> play() => Future.error(StateError('no audio output'));
}
