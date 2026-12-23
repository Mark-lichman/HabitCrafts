// The lesson session (plan 2026-12-16-lessons-and-learning-tree, Task 8, End state 5, D3, D4,
// D7, D9, D17, PIN-3, PIN-4, PIN-7).
//
// A lesson session runs its tries, voids the tick after the rule card, runs a misses round,
// and shows each gain. The answer sheet shows right or wrong, the right answer and the gain.
// Pictures show their word after an answer, and each voice carries its role label. A first
// run logs `Source.lesson` and writes `lesson_done` at its last answer, even when a rule card
// follows it; a repeat logs
// `Source.lessonRepeat`. Got it on a say try logs `Grade.self`, which earns no tick.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart'
    show SrsState;
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart';
import 'package:habit_craft/quiet_room/lessons/rule_card.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

class _Item implements ItemDefLike {
  const _Item(this.id, this.formats);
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
  final Set<AttemptFormat> formats;
}

// The catalog knows the word and the pattern. The table t1 is on no catalog, so its gain is
// read off its credits.
const _cat = _Item('w1', {
  AttemptFormat.pick,
  AttemptFormat.hear,
  AttemptFormat.say,
});
const _pattern = _Item('p1', {AttemptFormat.write, AttemptFormat.hear});

ItemDefLike? _lookup(String id) => switch (id) {
      'w1' => _cat,
      'p1' => _pattern,
      _ => null,
    };

const _w1 = LessonItem(
    id: 'w1',
    kind: LessonItemKind.word,
    label: 'ねこ',
    kana: 'ねこ',
    en: 'cat',
    picture: 'w1.webp');
const _w2 = LessonItem(
    id: 'w2',
    kind: LessonItemKind.word,
    label: 'いぬ',
    kana: 'いぬ',
    en: 'dog',
    picture: 'w2.webp');
const _p1 =
    LessonItem(id: 'p1', kind: LessonItemKind.pattern, label: 'N が います');
const _t1 = LessonItem(id: 't1', kind: LessonItemKind.table, label: 'Kana');

const _newCard = LessonTry(
  kind: TryKind.newCard,
  itemId: 'w1',
  format: null,
  prompt: 'ねこ',
  answer: 'ねこ',
  en: 'cat',
  picture: 'w1.webp',
  choiceMode: ChoiceMode.picture,
);
const _pickMeaning = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w1',
  format: AttemptFormat.pick,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
  choiceMode: ChoiceMode.english,
  picture: 'w1.webp',
);
const _hearPick = LessonTry(
  kind: TryKind.hearPick,
  itemId: 'w1',
  format: AttemptFormat.hear,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
  choicePictures: ['w1.webp', 'w2.webp'],
  choiceMode: ChoiceMode.picture,
  picture: 'w1.webp',
);
const _rule = LessonTry(
  kind: TryKind.ruleCard,
  itemId: 'p1',
  format: null,
  prompt: 'N が います',
  answer: 'が marks who is there.',
);
const _fillKey = LessonTry(
  kind: TryKind.fillKey,
  itemId: 'p1',
  format: AttemptFormat.write,
  prompt: 'ねこ＿＿います。',
  answer: 'が',
  en: 'There is a cat.',
);
const _build = LessonTry(
  kind: TryKind.buildTiles,
  itemId: 'p1',
  format: AttemptFormat.write,
  prompt: 'There is a cat.',
  answer: 'ねこがいます。',
  en: 'There is a cat.',
  tiles: ['ねこが', 'います。'],
);
const _sayIt = LessonTry(
  kind: TryKind.sayIt,
  itemId: 'w1',
  format: AttemptFormat.say,
  prompt: 'cat',
  answer: 'ねこ',
  en: 'cat',
  picture: 'w1.webp',
);
const _staffLine = LessonTry(
  kind: TryKind.rolePlay,
  itemId: 'p1',
  format: AttemptFormat.hear,
  prompt: 'いらっしゃいませ。',
  answer: 'Welcome.',
  en: 'Welcome.',
  choices: ['Welcome.', 'Thank you.'],
  choiceMode: ChoiceMode.english,
  speaker: 'staff',
);
const _pickCell = LessonTry(
  kind: TryKind.pickCell,
  itemId: 't1',
  format: AttemptFormat.pick,
  prompt: 'a · row',
  answer: 'あ',
  choices: ['あ', 'い'],
);

const _allTries = [
  _newCard,
  _pickMeaning,
  _hearPick,
  _rule,
  _fillKey,
  _build,
  _sayIt,
  _staffLine,
  _pickCell,
];

Lesson _lesson(List<LessonTry> tries, {String sheet = 'L01'}) => Lesson(
      sheetId: sheet,
      number: 1,
      items: const [_w1, _p1, _t1],
      tries: tries,
      minutes: tries.length * kSecondsPerTry / 60,
    );

/// The sheet: the lesson, and a second lesson that teaches いぬ, whose picture is a choice.
LessonSheet _sheet(Lesson lesson) => LessonSheet(
      id: lesson.sheetId,
      number: 1,
      title: 'Test sheet',
      lessons: [
        lesson,
        Lesson(
            sheetId: lesson.sheetId,
            number: 2,
            items: const [_w2],
            tries: const [],
            minutes: 0),
      ],
    );

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

class _Run {
  _Run(this.store);

  final JpStore store;
  final List<String> said = [];
  final List<LessonTry> shown = [];
  final List<LessonAnswered> answered = [];
  LessonRun? finished;
}

/// A second pattern, and its rule card.
const _p2 =
    LessonItem(id: 'p2', kind: LessonItemKind.pattern, label: 'N を ください');
const _rule2 = LessonTry(
    kind: TryKind.ruleCard,
    itemId: 'p2',
    format: null,
    prompt: 'N を ください',
    answer: 'Asks for N.');

/// The lesson that starts the split pattern p1: it holds p1's rule card and the fill try.
const _splitFirst = Lesson(
    sheetId: 'L01',
    number: 1,
    items: [_w1, _p1],
    tries: [_pickMeaning, _rule, _fillKey],
    minutes: 1);

/// A later lesson of the split pattern p1: it holds p1's build try and no rule card of p1.
/// [own] adds the pattern p2 with its rule card, before the build try.
Lesson _splitLater({bool own = false}) => Lesson(
    sheetId: 'L01',
    number: 2,
    items: [_p1, if (own) _p2],
    tries: [if (own) _rule2, _build],
    minutes: 1);

/// A lesson of the same sheet that holds no item of the split pattern.
const _noPattern = Lesson(
    sheetId: 'L01', number: 3, items: [_w1], tries: [_hearPick], minutes: 1);

LessonSheet _splitSheet(Lesson later) => LessonSheet(
    id: 'L01',
    number: 1,
    title: 'Split sheet',
    lessons: [_splitFirst, later, _noPattern]);

Future<_Run> _pump(WidgetTester tester, Lesson lesson,
    {JpStore? store, bool ownEnd = true, LessonSheet? sheet}) async {
  final run = _Run(store ?? JpStoreMemory(clock: () => _now));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonSessionWidget(
        lesson: lesson,
        sheet: sheet ?? _sheet(lesson),
        store: run.store,
        lookup: _lookup,
        clock: FixedClock(_now),
        sessionId: 'test',
        speak: (text) async {
          run.said.add(text);
          return null;
        },
        picture: (context, file) => Center(child: Text('[$file]')),
        onTry: run.shown.add,
        onAnswered: run.answered.add,
        onFinished: ownEnd ? null : (r) => run.finished = r,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return run;
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) =>
    _tap(tester, const ValueKey('lesson-next'));

/// Taps, then builds one frame only. A wait that turns forever never settles.
Future<void> _tapOnce(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pump();
}

const Key _finishing = ValueKey('lesson-finishing');

/// The wait for the lesson_done write is on screen, and no part of a try is.
void _expectWaiting(WidgetTester tester) {
  expect(find.byKey(_finishing), findsOneWidget);
  expect(find.byKey(const ValueKey('lesson-progress')), findsNothing);
  expect(find.byKey(const ValueKey('lesson-next')), findsNothing);
  expect(find.byKey(const ValueKey('lesson-end')), findsNothing);
}

/// A store whose lesson_done write stays open until the test ends it.
class _HeldDoneStore extends JpStoreMemory {
  _HeldDoneStore() : super(clock: () => _now);

  final Completer<void> gate = Completer<void>();
  int writes = 0;

  /// Marks the lesson done at once, as an earlier run did.
  Future<JpEvent> seedDone(String lessonId) =>
      super.markLessonDone(lessonId, atUtc: _now);

  @override
  Future<JpEvent> markLessonDone(String lessonId,
      {required DateTime atUtc}) async {
    writes++;
    await gate.future;
    return super.markLessonDone(lessonId, atUtc: atUtc);
  }
}

/// A store whose srs() read stays open until the test ends it.
class _HeldSrsStore extends JpStoreMemory {
  _HeldSrsStore() : super(clock: () => _now);

  final Completer<void> gate = Completer<void>();
  bool held = false;

  @override
  Future<SrsState?> srs(String itemId) async {
    held = true;
    await gate.future;
    return super.srs(itemId);
  }
}

/// Answers the try on screen, right or wrong.
Future<void> _answer(WidgetTester tester, LessonTry t,
    {bool right = true}) async {
  final said = t.kind == TryKind.rolePlay && t.speaker == 'you';
  switch (said ? TryKind.sayIt : t.kind) {
    case TryKind.newCard || TryKind.ruleCard:
      return;
    case TryKind.pickMeaning ||
          TryKind.pickCell ||
          TryKind.rolePlay ||
          TryKind.pickReading ||
          TryKind.pickCorrection:
      final pick =
          right ? t.answer : t.choices.firstWhere((c) => c != t.answer);
      await _tap(tester, ValueKey('choice $pick'));
    case TryKind.hearPick:
      final i = right ? 0 : 1;
      await _tap(tester, ValueKey('picture-choice ${t.choicePictures[i]}'));
    case TryKind.fillKey:
      await tester.enterText(
          find.byKey(const ValueKey('typed-answer')), right ? t.answer : 'を');
      await _tap(tester, const ValueKey('check-answer'));
    case TryKind.buildTiles:
      final order = right ? t.tiles : t.tiles.reversed.toList();
      for (final tile in order) {
        await _tap(tester, ValueKey('tile $tile'));
      }
      await _tap(tester, const ValueKey('check-answer'));
    case TryKind.sayIt:
      await _tap(tester, const ValueKey('show-answer'));
      await _tap(tester, ValueKey(right ? 'got-it' : 'missed-it'));
  }
}

/// Answers every try on screen right, to the end.
Future<void> _runAll(WidgetTester tester, List<LessonTry> tries) async {
  for (final t in tries) {
    await _answer(tester, t);
    await _next(tester);
  }
}

/// Logs one right answer to [t] on each earlier day in [daysAgo], oldest first, as daily
/// practice did before the lesson. Each one earns a credit in the try's format.
Future<void> _seedRight(JpStore store, LessonTry t,
    {required List<int> daysAgo}) async {
  for (final ago in daysAgo) {
    final at = _now.subtract(Duration(days: ago));
    await store.recordAnswer(
      Attempt(
        itemId: t.itemId,
        probeId: t.key,
        template: templateOf(t)!,
        production: isProduction(t),
        selfGraded: false,
        atUtc: at.toUtc(),
        localDay: localDay(at),
        grade: Grade.clear,
        rating: fsrsRatingFor(Grade.clear),
        wasDue: true,
        source: Source.review,
        sessionId: 'earlier',
      ),
      item: _lookup(t.itemId),
      scheduler: const FsrsScheduler(),
    );
  }
}

Future<List<JpEvent>> _doneEvents(JpStore store) =>
    store.eventsOfKind(JpEventKind.lessonDone);

String _gainLine(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('gain-line'))).data!;

String _progressGain(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('progress-gain'))).data!;

void main() {
  group('a first run (D3, D4, PIN-4)', () {
    testWidgets(
        'runs every try in order and logs each answer as a lesson answer',
        (tester) async {
      final lesson = _lesson(_allTries);
      final run = await _pump(tester, lesson);
      expect(find.byKey(const ValueKey('lesson-progress')), findsOneWidget);
      expect(find.text('Try 1 of ${_allTries.length}'), findsOneWidget);

      await _runAll(tester, _allTries);

      expect(run.shown.map((t) => t.key), [for (final t in _allTries) t.key]);
      final attempts = await run.store.attempts();
      final answerable = _allTries.where((t) => t.answerable).toList();
      expect(
          attempts.map((a) => a.probeId), [for (final t in answerable) t.key]);
      expect(attempts.map((a) => a.source).toSet(), {Source.lesson});
      expect(attempts.map((a) => a.template), [
        'choose',
        'hear',
        'fill',
        'typed',
        'sayCard',
        'hear',
        'cell',
      ]);
      // Got it on the say try is self-graded; every checked try is clear.
      expect(attempts.map((a) => a.grade), [
        Grade.clear,
        Grade.clear,
        Grade.clear,
        Grade.clear,
        Grade.self,
        Grade.clear,
        Grade.clear,
      ]);
      expect(attempts.every((a) => a.sessionId == 'test'), isTrue);
      // The first run's last answer writes lesson_done once, naming the lesson, and the
      // Finish tap writes no second one.
      final done = await _doneEvents(run.store);
      expect(done, hasLength(1));
      expect(done.single.body['lessonId'], lesson.id);
      expect(await run.store.lessonsDone(), {lesson.id});
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(find.text('Lesson done'), findsOneWidget);
      expect(find.text('7 of 7 right'), findsOneWidget);
    });

    testWidgets('hands the finished run to onFinished', (tester) async {
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      final run = await _pump(tester, lesson, ownEnd: false);
      await _runAll(tester, lesson.tries);
      expect(run.finished, isNotNull);
      expect(run.finished!.repeat, isFalse);
      expect(run.finished!.doneSaved, isTrue);
      expect(run.finished!.answers.map((a) => a.lessonTry.key),
          [_pickMeaning.key]);
      expect(run.answered.single.gain.grew, isTrue);
    });

    testWidgets('the last answer finishes the lesson, and Finish adds nothing',
        (tester) async {
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      final run = await _pump(tester, lesson);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      // The answer sheet of the last try is on screen, and Finish is not tapped yet.
      expect(find.text('Finish'), findsOneWidget);
      expect(await run.store.lessonsDone(), {lesson.id});
      expect(await _doneEvents(run.store), hasLength(1));

      await _next(tester);
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(find.text(kLessonEndNotSaved), findsNothing);
      expect(await _doneEvents(run.store), hasLength(1));
    });

    testWidgets(
        'a learner who leaves from the last answer sheet still finishes',
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(find.byKey(const ValueKey('answer-sheet')), findsOneWidget);

      // Leave without Finish: the session goes away.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await store.lessonsDone(), {lesson.id});
      expect(await _doneEvents(store), hasLength(1));
    });

    testWidgets(
        'a learner who leaves while lesson_done is still being written still finishes',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(store.writes, 1);

      // Leave while the write is open: it ends after the session is gone.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(await _doneEvents(store), isEmpty);
      store.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(store.writes, 1);
      expect(await store.lessonsDone(), {lesson.id});
    });

    testWidgets('a write that fails after the learner leaves is reported once',
        (tester) async {
      final reasons = <String>[];
      debugCrashRecorderOverride = (error, stack,
              {required reason, required fatal}) async =>
          reasons.add(reason);
      addTearDown(() => debugCrashRecorderOverride = null);
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      store.gate.completeError(StateError('the disk is full'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(store.writes, 1);
      expect(reasons, ['while marking ${lesson.id} done']);
      expect(await _doneEvents(store), isEmpty);
    });

    testWidgets(
        'a miss on the last try does not finish before the misses round',
        (tester) async {
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      final run = await _pump(tester, lesson);
      await _next(tester);
      await _answer(tester, _pickMeaning, right: false);
      expect(await _doneEvents(run.store), isEmpty);
      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(await run.store.lessonsDone(), {lesson.id});
    });

    // Operator ruling 2026-12-18 (Task 26): when only rule cards follow the last answerable
    // try, that try's answer finishes the lesson.
    testWidgets(
        'a learner who leaves before a closing rule card still finishes',
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      final lesson = _lesson(const [_newCard, _pickMeaning, _rule]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(find.byKey(const ValueKey('answer-sheet')), findsOneWidget);
      // The rule card still follows, so the button reads Next.
      expect(find.text('Next'), findsOneWidget);

      // Leave without Finish: the session goes away.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await store.lessonsDone(), {lesson.id});
      expect(await _doneEvents(store), hasLength(1));
    });

    testWidgets('Finish after a closing rule card writes no second lesson_done',
        (tester) async {
      final lesson = _lesson(const [_newCard, _pickMeaning, _rule]);
      final run = await _pump(tester, lesson);
      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(await _doneEvents(run.store), hasLength(1));

      await _next(tester);
      expect(find.text('Finish'), findsOneWidget);
      await _next(tester);
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(find.text(kLessonEndNotSaved), findsNothing);
      expect(await _doneEvents(run.store), hasLength(1));
    });

    testWidgets('a miss before a closing rule card waits for the misses round',
        (tester) async {
      final lesson = _lesson(const [_newCard, _pickMeaning, _rule]);
      final run = await _pump(tester, lesson);
      await _next(tester);
      await _answer(tester, _pickMeaning, right: false);
      expect(await _doneEvents(run.store), isEmpty);
      await _next(tester);
      expect(await _doneEvents(run.store), isEmpty);
      await _next(tester);
      expect(find.byKey(const ValueKey('misses-round')), findsOneWidget);
      await _answer(tester, _pickMeaning);
      expect(await _doneEvents(run.store), hasLength(1));
    });

    testWidgets('a run with no answerable try writes lesson_done on Finish',
        (tester) async {
      final lesson = _lesson(const [_newCard, _rule]);
      final run = await _pump(tester, lesson);
      await _next(tester);
      expect(await _doneEvents(run.store), isEmpty);
      expect(find.text('Finish'), findsOneWidget);
      await _next(tester);
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(await _doneEvents(run.store), hasLength(1));
    });
  });

  // A real store write spans frames. Each test here holds the lesson_done write open
  // and builds frames before it ends.
  group('the end of a first run while lesson_done is still being written', () {
    testWidgets('waits with no try on screen, then shows the end',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      expect(store.writes, 1);
      _expectWaiting(tester);
      // A later frame of the same wait builds the same way.
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      _expectWaiting(tester);
      expect(await _doneEvents(store), isEmpty);

      store.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsNothing);
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(find.text('Lesson done'), findsOneWidget);
      expect(find.text(kLessonEndNotSaved), findsNothing);
      expect(await store.lessonsDone(), {lesson.id});
    });

    testWidgets('a write that fails after the wait ends the run as not saved',
        (tester) async {
      final reasons = <String>[];
      debugCrashRecorderOverride = (error, stack,
              {required reason, required fatal}) async =>
          reasons.add(reason);
      addTearDown(() => debugCrashRecorderOverride = null);
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      _expectWaiting(tester);

      store.gate.completeError(StateError('the disk is full'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsNothing);
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('lesson-end-not-saved')), findsOneWidget);
      expect(reasons, ['while marking ${lesson.id} done']);
      expect(await _doneEvents(store), isEmpty);
    });

    testWidgets('a host that owns the end gets the run only after the write',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      final run = await _pump(tester, lesson, store: store, ownEnd: false);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      _expectWaiting(tester);
      expect(run.finished, isNull);

      store.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsNothing);
      expect(run.finished!.doneSaved, isTrue);
    });

    testWidgets('the misses round starts on a try, and waits only at its end',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning, right: false);

      // The last first-round try ends with a miss, so a try comes back: no wait yet.
      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsNothing);
      expect(find.byKey(const ValueKey('misses-round')), findsOneWidget);
      expect(store.writes, 0);

      await _answer(tester, _pickMeaning);
      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      expect(store.writes, 1);
      _expectWaiting(tester);

      store.gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
    });

    testWidgets('a lesson with no try builds the wait, not a missing try',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const []);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LessonSessionWidget(
            lesson: lesson,
            sheet: _sheet(lesson),
            store: store,
            lookup: _lookup,
            clock: FixedClock(_now),
            sessionId: 'test',
          ),
        ),
      ));
      // The repeat read ends, and no try is there to show.
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-progress')), findsNothing);
    });

    testWidgets('a repeat writes nothing, so it ends with no wait',
        (tester) async {
      final store = _HeldDoneStore();
      final lesson = _lesson(const [_newCard, _pickMeaning]);
      await store.seedDone(lesson.id);
      await _pump(tester, lesson, store: store);
      await _next(tester);
      await _answer(tester, _pickMeaning);

      await _tapOnce(tester, const ValueKey('lesson-next'));
      expect(tester.takeException(), isNull);
      expect(find.byKey(_finishing), findsNothing);
      expect(find.text('Repeat done'), findsOneWidget);
      expect(store.writes, 0);
    });
  });

  group('the answer sheet', () {
    testWidgets('shows right, the right answer and the tick the fold gave',
        (tester) async {
      await _pump(tester, _lesson(const [_pickMeaning, _hearPick]));
      expect(find.byKey(const ValueKey('answer-sheet')), findsNothing);
      expect(find.byKey(const ValueKey('lesson-next')), findsNothing);

      await _answer(tester, _pickMeaning);
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(find.text(kLessonRight), findsOneWidget);
      expect(find.text('The answer: ねこ · cat'), findsOneWidget);
      expect(_progressGain(tester), '+1 toward Learning · Pick');
      expect(find.byKey(const ValueKey('progress-marks ✓')), findsOneWidget);
    });

    testWidgets('shows wrong, the right answer and that the try comes back',
        (tester) async {
      await _pump(tester, _lesson(const [_pickMeaning, _pickCell]));
      await _answer(tester, _pickMeaning, right: false);
      expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);
      expect(find.text(kLessonWrong), findsOneWidget);
      expect(find.text('The answer: ねこ · cat'), findsOneWidget);
      expect(_gainLine(tester), kMissComesBack);
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
    });

    testWidgets('shows the gain of an item the catalog does not know',
        (tester) async {
      final run = await _pump(tester, _lesson(const [_pickCell]));
      await _answer(tester, _pickCell);
      expect(_progressGain(tester), '+1 toward Learning · Pick');
      expect(run.answered.single.gain.progress,
          const AnswerProgress.tick(AttemptFormat.pick, 1));
    });

    testWidgets('a second right answer in one format on one day grows nothing',
        (tester) async {
      await _pump(tester, _lesson(const [_fillKey, _build]));
      await _answer(tester, _fillKey);
      expect(_progressGain(tester), '+1 toward Learning · Write');
      await _next(tester);
      await _answer(tester, _build);
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(_gainLine(tester), kNoNewTick);
    });

    testWidgets(
        'a right answer on a catalog item in a format already full shows no +1 (#486)',
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      await _seedRight(store, _pickMeaning, daysAgo: const [3]);
      final need = kFormatCreditsNeeded[AttemptFormat.pick]!;
      expect((await store.mastery('w1'))!.ticks(AttemptFormat.pick), need,
          reason: 'the pick format is full before the lesson answer');

      final run =
          await _pump(tester, _lesson(const [_pickMeaning]), store: store);
      await _answer(tester, _pickMeaning);

      final after = (await store.mastery('w1'))!;
      expect(after.status, MasteryStatus.learning);
      expect(after.ticks(AttemptFormat.pick), need + 1,
          reason: 'the fold kept the credit, so the raw fold step is a tick');
      final gain = run.answered.single.gain;
      expect(gain.grew, isFalse);
      expect(gain.progress, isNull);
      expect(gain.line, kNoNewTick);
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(_gainLine(tester), kNoNewTick);
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
      expect(find.textContaining('+1'), findsNothing);
    });

    testWidgets('the right answer that fills a format still shows its +1',
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      final need = kFormatCreditsNeeded[AttemptFormat.hear]!;
      await _seedRight(store, _hearPick,
          daysAgo: [for (var d = need - 1; d >= 1; d--) d]);
      expect((await store.mastery('w1'))!.ticks(AttemptFormat.hear), need - 1);

      final run = await _pump(tester, _lesson(const [_hearPick]), store: store);
      await _answer(tester, _hearPick);

      expect(run.answered.single.gain.progress,
          AnswerProgress.tick(AttemptFormat.hear, need));
      expect(_progressGain(tester), '+1 toward Learning · Hear');
    });
  });

  group('the rule card', () {
    testWidgets('is one tap away and voids the tick of the try it opened on',
        (tester) async {
      final run =
          await _pump(tester, _lesson(const [_pickMeaning, _hearPick, _rule]));
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsOneWidget);

      await _tap(tester, const ValueKey('lesson-rule-button'));
      expect(find.byKey(const ValueKey('rule-card-sheet')), findsOneWidget);
      expect(find.text('N が います'), findsOneWidget);
      expect(find.text('が marks who is there.'), findsOneWidget);
      expect(find.text(kRuleCardVoidsTick), findsOneWidget);
      await _tap(tester, const ValueKey('rule-card-close'));

      await _answer(tester, _pickMeaning);
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(_gainLine(tester), kRuleCardNoTick);
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
      final first = (await run.store.attempts()).single;
      expect(first.lookedAtLesson, isTrue);
      expect(creditOf(first), AnswerCredit.none);
      // A right answer after the look logs hinted, so the schedule rates it Hard.
      expect(first.grade, Grade.hinted);
      expect(first.rating, kRatingHard);
      expect((await run.store.mastery('w1'))!.ticks(AttemptFormat.pick), 0);

      // The next try starts clean: no rule opened, so its right answer ticks.
      await _next(tester);
      await _answer(tester, _hearPick);
      expect(_progressGain(tester), '+1 toward Learning · Hear');
      expect((await run.store.attempts()).last.lookedAtLesson, isFalse);
    });

    testWidgets('opened after the answer leaves the tick alone',
        (tester) async {
      final run = await _pump(tester, _lesson(const [_pickMeaning, _rule]));
      await _answer(tester, _pickMeaning);
      await _tap(tester, const ValueKey('lesson-rule-button'));
      expect(find.text(kRuleCardVoidsTick), findsNothing);
      await _tap(tester, const ValueKey('rule-card-close'));
      expect(_progressGain(tester), '+1 toward Learning · Pick');
      expect((await run.store.attempts()).single.lookedAtLesson, isFalse);
    });

    testWidgets('a wrong answer after the rule card is never a miss',
        (tester) async {
      final run = await _pump(tester, _lesson(const [_pickMeaning, _rule]));
      await _tap(tester, const ValueKey('lesson-rule-button'));
      await _tap(tester, const ValueKey('rule-card-close'));
      await _answer(tester, _pickMeaning, right: false);
      expect(_gainLine(tester), kRuleCardNoTick);
      final a = (await run.store.attempts()).single;
      expect(creditOf(a), AnswerCredit.none);
      // A wrong answer stays wrong after the look, as in afterLessonReview.
      expect(a.grade, Grade.wrong);
    });

    testWidgets('opened while the answer is written leaves the tick alone',
        (tester) async {
      final store = _HeldSrsStore();
      final run = await _pump(tester, _lesson(const [_pickMeaning, _rule]),
          store: store);
      await _tapOnce(tester, const ValueKey('choice cat'));
      expect(store.held, isTrue);

      // The answer is given and its write waits on srs(): the rule card cannot void it.
      await tester.tap(find.byKey(const ValueKey('lesson-rule-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('rule-card-sheet')), findsOneWidget);
      expect(find.text(kRuleCardVoidsTick), findsNothing);
      await tester.tap(find.byKey(const ValueKey('rule-card-close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      store.gate.complete();
      await tester.pumpAndSettle();
      final a = (await run.store.attempts()).single;
      expect(a.lookedAtLesson, isFalse);
      expect(a.grade, Grade.clear);
      expect(creditOf(a), AnswerCredit.earned);
      expect(_progressGain(tester), '+1 toward Learning · Pick');
    });

    testWidgets('shows in its own place among the tries', (tester) async {
      await _pump(tester, _lesson(const [_rule, _pickMeaning]));
      expect(find.byType(RuleCard), findsOneWidget);
      expect(find.text('が marks who is there.'), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsNothing);
      await _next(tester);
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsOneWidget);
    });

    testWidgets(
        'a later lesson of a split pattern shows the rule card of that pattern',
        (tester) async {
      final later = _splitLater();
      final run = await _pump(tester, later, sheet: _splitSheet(later));
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsOneWidget);

      await _tap(tester, const ValueKey('lesson-rule-button'));
      expect(find.byKey(const ValueKey('rule-card p1')), findsOneWidget);
      expect(find.text('が marks who is there.'), findsOneWidget);
      expect(find.text(kRuleCardVoidsTick), findsOneWidget);
      await _tap(tester, const ValueKey('rule-card-close'));

      // The borrowed card voids the tick, as the lesson's own card does.
      await _answer(tester, _build);
      expect(_gainLine(tester), kRuleCardNoTick);
      expect((await run.store.attempts()).single.lookedAtLesson, isTrue);
    });

    testWidgets('a later lesson shows the card of its try first, then its own',
        (tester) async {
      final later = _splitLater(own: true);
      await _pump(tester, later, sheet: _splitSheet(later));
      // The lesson's own rule card of p2 is on screen as a try.
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsNothing);
      await _next(tester);

      await _tap(tester, const ValueKey('lesson-rule-button'));
      final cards = tester
          .widgetList<RuleCard>(find.descendant(
              of: find.byKey(const ValueKey('rule-card-sheet')),
              matching: find.byType(RuleCard)))
          .map((c) => c.rule.itemId);
      expect(cards, ['p1', 'p2']);
    });

    testWidgets('a lesson shows no rule card of a pattern it does not hold',
        (tester) async {
      await _pump(tester, _noPattern, sheet: _splitSheet(_splitLater()));
      // The try is on screen, so the button is absent from a built try row.
      expect(find.byKey(const ValueKey('lesson-progress')), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-rule-button')), findsNothing);
    });
  });

  group('the misses round', () {
    testWidgets('brings each wrong answer back once at the end',
        (tester) async {
      const tries = [_newCard, _pickMeaning, _fillKey, _pickCell];
      final run = await _pump(tester, _lesson(tries));
      await _next(tester); // the new card
      await _answer(tester, _pickMeaning, right: false);
      await _next(tester);
      await _answer(tester, _fillKey);
      await _next(tester);
      await _answer(tester, _pickCell, right: false);
      expect(find.text('Next'), findsOneWidget);
      // No lesson_done before the misses round is answered.
      await _next(tester);
      expect(await _doneEvents(run.store), isEmpty);

      expect(find.byKey(const ValueKey('misses-round')), findsOneWidget);
      expect(find.text(kMissesRoundStarts), findsOneWidget);
      expect(find.text('Try 5 of 6'), findsOneWidget);
      expect(run.shown.last.key, _pickMeaning.key);
      expect(run.shown.last.round, TryRound.misses);

      // A misses-round answer right with no help earns the day's tick.
      await _answer(tester, _pickMeaning);
      expect(_progressGain(tester), '+1 toward Learning · Pick');
      await _next(tester);
      expect(run.shown.last.key, _pickCell.key);
      // A second miss gets no third chance.
      await _answer(tester, _pickCell, right: false);
      expect(_gainLine(tester), kMissNoTick);
      expect(find.text('Finish'), findsOneWidget);
      await _next(tester);

      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
      expect(await run.store.lessonsDone(), {'L01.1'});
      final attempts = await run.store.attempts();
      expect(attempts.map((a) => '${a.probeId} ${a.grade.name}'), [
        '${_pickMeaning.key} wrong',
        '${_fillKey.key} clear',
        '${_pickCell.key} wrong',
        '${_pickMeaning.key} clear',
        '${_pickCell.key} wrong',
      ]);
      expect(attempts.map((a) => a.source).toSet(), {Source.lesson});
    });

    testWidgets('does not run when nothing was missed', (tester) async {
      final run = await _pump(tester, _lesson(const [_pickMeaning]));
      await _answer(tester, _pickMeaning);
      expect(find.text('Finish'), findsOneWidget);
      await _next(tester);
      expect(run.shown, hasLength(1));
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
    });
  });

  group('a repeat (PIN-3, PIN-4)', () {
    testWidgets(
        'logs Source.lessonRepeat, grows nothing, writes no second lesson_done',
        (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      final lesson = _lesson(const [_newCard, _pickMeaning, _pickCell]);
      await store.markLessonDone(lesson.id, atUtc: _now);
      final run = await _pump(tester, lesson, store: store);

      await _next(tester);
      await _answer(tester, _pickMeaning);
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(_gainLine(tester), kRepeatGrowsNothing);
      await _next(tester);
      await _answer(tester, _pickCell);
      expect(_gainLine(tester), kRepeatGrowsNothing);
      await _next(tester);

      final attempts = await store.attempts();
      expect(attempts.map((a) => a.source).toSet(), {Source.lessonRepeat});
      expect(attempts.map(creditOf).toSet(), {AnswerCredit.none});
      final mastery = await store.mastery('w1');
      expect(mastery?.ticks(AttemptFormat.pick) ?? 0, 0);
      expect(await _doneEvents(store), hasLength(1));
      expect(find.text('Repeat done'), findsOneWidget);
      expect(run.answered.every((a) => !a.gain.grew), isTrue);
    });
  });

  group('pictures (D8, D9)', () {
    testWidgets('show their word and meaning after an answer', (tester) async {
      await _pump(tester, _lesson(const [_hearPick]));
      expect(find.text('[w1.webp]'), findsOneWidget);
      expect(find.text('[w2.webp]'), findsOneWidget);
      expect(find.byKey(const ValueKey('picture-label w1.webp')), findsNothing);
      expect(find.byKey(const ValueKey('picture-label w2.webp')), findsNothing);

      // A wrong pick on a look-alike: both pictures now say what they are.
      await _answer(tester, _hearPick, right: false);
      expect(find.text('ねこ · cat'), findsOneWidget);
      expect(find.text('いぬ · dog'), findsOneWidget);
      expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);
    });

    testWidgets('the item picture of a pick shows its word after the answer',
        (tester) async {
      await _pump(tester, _lesson(const [_pickMeaning]));
      expect(find.byKey(const ValueKey('picture-label w1.webp')), findsNothing);
      await _answer(tester, _pickMeaning);
      expect(
          find.byKey(const ValueKey('picture-label w1.webp')), findsOneWidget);
    });

    testWidgets('a new card with no picture shows the word large',
        (tester) async {
      const bare = LessonTry(
          kind: TryKind.newCard,
          itemId: 'w9',
          format: null,
          prompt: 'みず',
          answer: 'みず',
          en: 'water');
      await _pump(tester, _lesson(const [bare]));
      expect(find.byKey(const ValueKey('new-card-word')), findsOneWidget);
      expect(find.text('みず'), findsOneWidget);
    });
  });

  group('voices (D17)', () {
    testWidgets('a role-play line plays with its role label', (tester) async {
      final run = await _pump(tester, _lesson(const [_staffLine]));
      expect(find.byKey(const ValueKey('role-label Staff')), findsOneWidget);
      expect(find.text('Play · Staff'), findsOneWidget);
      // The line stays hidden until the answer: the learner hears it.
      expect(find.text('いらっしゃいませ。'), findsNothing);
      await _tap(tester, const ValueKey('voice Staff'));
      expect(run.said, ['いらっしゃいませ。']);
      await _answer(tester, _staffLine);
      expect(find.text('The answer: いらっしゃいませ。 · Welcome.'), findsOneWidget);
    });

    testWidgets('a your-line role-play is said and graded with the You voice',
        (tester) async {
      const youLine = LessonTry(
        kind: TryKind.rolePlay,
        itemId: 'p1',
        format: AttemptFormat.say,
        prompt: 'ねこを ください。',
        answer: 'ねこを ください。',
        en: 'A cat, please.',
        speaker: 'you',
      );
      final run = await _pump(tester, _lesson(const [youLine]));
      expect(find.byKey(const ValueKey('role-label You')), findsOneWidget);
      await _tap(tester, const ValueKey('show-answer'));
      await _tap(tester, const ValueKey('voice You'));
      expect(run.said, ['ねこを ください。']);
      await _tap(tester, const ValueKey('got-it'));
      final a = (await run.store.attempts()).single;
      expect(a.template, 'sayCard');
      expect(a.selfGraded, isTrue);
      // Got it is the learner's own word: no speech is scored, so it earns no tick.
      expect(a.grade, Grade.self);
      expect(creditOf(a), AnswerCredit.none);
    });

    testWidgets('a word plays with the narrator label', (tester) async {
      final run = await _pump(tester, _lesson(const [_newCard]));
      await _tap(tester, const ValueKey('voice Narrator'));
      expect(run.said, ['ねこ']);
    });

    testWidgets('a voice that cannot play says so', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LessonSessionWidget(
            lesson: _lesson(const [_newCard]),
            store: JpStoreMemory(clock: () => _now),
            lookup: _lookup,
            clock: FixedClock(_now),
            speak: (_) async => 'No Japanese voice on this device.',
            picture: (context, file) => Text('[$file]'),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await _tap(tester, const ValueKey('voice Narrator'));
      expect(find.text('No Japanese voice on this device.'), findsOneWidget);
    });

    testWidgets('a voice that fails after the next try shows no error there',
        (tester) async {
      final held = Completer<String?>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LessonSessionWidget(
            lesson: _lesson(const [_newCard, _newCard]),
            store: JpStoreMemory(clock: () => _now),
            lookup: _lookup,
            clock: FixedClock(_now),
            speak: (_) => held.future,
            picture: (context, file) => Text('[$file]'),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await _tap(tester, const ValueKey('voice Narrator'));
      await _next(tester);
      expect(find.text('Try 2 of 2'), findsOneWidget);
      held.complete('No Japanese voice on this device.');
      await tester.pumpAndSettle();
      // The play belonged to the first try, so its error does not land on the second.
      expect(find.text('No Japanese voice on this device.'), findsNothing);
    });
  });

  group('the tries (PIN-7)', () {
    testWidgets('say it is graded by the learner after the reveal',
        (tester) async {
      final run = await _pump(tester, _lesson(const [_sayIt]));
      expect(find.byKey(const ValueKey('revealed-answer')), findsNothing);
      await _tap(tester, const ValueKey('show-answer'));
      expect(find.byKey(const ValueKey('revealed-answer')), findsOneWidget);
      await _tap(tester, const ValueKey('got-it'));
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      final a = (await run.store.attempts()).single;
      expect(a.revealed, isTrue);
      expect(a.usedHelp, isFalse);
      expect(a.grade, Grade.self);
    });

    testWidgets('a say try answered Got it earns no Say tick', (tester) async {
      final run = await _pump(tester, _lesson(const [_sayIt]));
      await _answer(tester, _sayIt);
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
      expect(_gainLine(tester), kNoNewTick);
      expect(run.answered.single.gain.grew, isFalse);
      final a = (await run.store.attempts()).single;
      expect(a.grade, Grade.self);
      expect(creditOf(a), AnswerCredit.none);
      expect(formatCredits('w1', await run.store.attempts())[AttemptFormat.say],
          isNull);
      final mastery = await run.store.mastery('w1');
      expect(mastery?.ticks(AttemptFormat.say) ?? 0, 0);
    });

    testWidgets('build with tiles checks the order the tiles were placed in',
        (tester) async {
      final run = await _pump(tester, _lesson(const [_build]));
      await _answer(tester, _build, right: false);
      expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);
      expect(find.text('The answer: ねこがいます。'), findsOneWidget);
      expect((await run.store.attempts()).single.grade, Grade.wrong);
    });

    // Two equal phrases once shared one key, which a debug build asserts on.
    const twin = LessonTry(
      kind: TryKind.buildTiles,
      itemId: 'p1',
      format: AttemptFormat.write,
      prompt: 'Hello (on the phone).',
      answer: 'もしもし',
      en: 'Hello (on the phone).',
      tiles: ['もし', 'もし'],
    );

    for (final order in const [
      ['tile もし', 'tile もし #1'],
      ['tile もし #1', 'tile もし'],
    ]) {
      testWidgets(
          'build with two equal tiles keys each one, tapped ${order[0]} first',
          (tester) async {
        final run = await _pump(tester, _lesson(const [twin]));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('tile もし')), findsOneWidget);
        expect(find.byKey(const ValueKey('tile もし #1')), findsOneWidget);
        await _tap(tester, ValueKey(order[0]));
        expect(tester.takeException(), isNull);
        expect(find.byKey(ValueKey(order[0])), findsNothing);
        expect(find.byKey(ValueKey(order[1])), findsOneWidget);
        await _tap(tester, ValueKey(order[1]));
        await _tap(tester, const ValueKey('check-answer'));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
        expect((await run.store.attempts()).single.grade, Grade.clear);
      });
    }

    test('a pool tile key numbers only the later equal tiles', () {
      const tiles = ['a', 'b', 'a', 'c', 'a', 'b'];
      expect([
        for (var i = 0; i < tiles.length; i++) poolTileKey(tiles, i)
      ], [
        'tile a',
        'tile b',
        'tile a #1',
        'tile c',
        'tile a #2',
        'tile b #1',
      ]);
      expect(poolTileKey(const ['ねこが', 'います。'], 1), 'tile います。');
    });

    testWidgets('fill the key takes a typed answer', (tester) async {
      await _pump(tester, _lesson(const [_fillKey]));
      await _answer(tester, _fillKey, right: false);
      expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);
      expect(find.text('The answer: ねこがいます。'), findsOneWidget);
    });

    testWidgets('fill the key logs nothing for an empty field', (tester) async {
      final run = await _pump(tester, _lesson(const [_fillKey, _pickMeaning]));
      // Check on an empty field, then Enter on a field of spaces.
      await _tap(tester, const ValueKey('check-answer'));
      expect(find.text('Type an answer first.'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('typed-answer')), '  ');
      await tester.pump();
      expect(find.text('Type an answer first.'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Type an answer first.'), findsOneWidget);

      expect(await run.store.attempts(), isEmpty);
      expect(run.answered, isEmpty);
      expect(find.byKey(const ValueKey('answer-sheet')), findsNothing);
      expect(find.byKey(const ValueKey('answer-wrong')), findsNothing);

      // A real answer clears the line and logs as usual.
      await tester.enterText(find.byKey(const ValueKey('typed-answer')), 'が');
      await tester.pump();
      expect(find.text('Type an answer first.'), findsNothing);
      await _tap(tester, const ValueKey('check-answer'));
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect((await run.store.attempts()).single.grade, Grade.clear);
    });

    testWidgets('a lesson of the made-up course starts on its first try',
        (tester) async {
      final sheets = buildLeanSheets(LeanDoc.fromJson(json
          .decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>));
      final lesson = sheets.first.lessons.first;
      final run = await _pump(tester, lesson);
      expect(find.text('Try 1 of ${lesson.tries.length}'), findsOneWidget);
      expect(run.shown.single.key, lesson.tries.first.key);
    });
  });

  group('the try decisions', () {
    test('every answerable try logs a template of its own format', () {
      for (final t in _allTries.where((t) => t.answerable)) {
        expect(formatOfTemplate(templateOf(t)!), t.format, reason: t.key);
      }
      expect(templateOf(_newCard), isNull);
      expect(templateOf(_rule), isNull);
    });

    test('a first run logs Source.lesson and a repeat Source.lessonRepeat', () {
      expect(lessonSourceOf(repeat: false), Source.lesson);
      expect(lessonSourceOf(repeat: true), Source.lessonRepeat);
    });

    test('choices and tiles keep every entry and a fixed order', () {
      for (final t in _allTries) {
        expect(choiceOrder(t).toSet(),
            {for (var i = 0; i < t.choices.length; i++) i});
        expect(choiceOrder(t), choiceOrder(t));
      }
      expect(tileOrder(_build), isNot([0, 1]));
      expect(tileOrder(_build).toSet(), {0, 1});
    });

    test('a typed answer compares without spaces and end marks', () {
      expect(isRightAnswer(_fillKey, ' が '), isTrue);
      expect(isRightAnswer(_fillKey, 'を'), isFalse);
      expect(isRightAnswer(_fillKey, ''), isFalse);
      expect(isRightAnswer(_build, 'ねこが います'), isTrue);
      expect(isRightAnswer(_pickMeaning, 'cat'), isTrue);
      expect(isRightAnswer(_pickMeaning, 'cat '), isFalse);
    });

    test('the gain says why nothing grew', () {
      const tick = AnswerProgress.tick(AttemptFormat.pick, 1);
      LessonGain gain(
              {AnswerProgress? progress,
              bool right = true,
              bool repeat = false,
              bool rule = false,
              TryRound round = TryRound.first}) =>
          lessonGainOf(
              progress: progress,
              right: right,
              repeat: repeat,
              ruleOpened: rule,
              round: round);
      expect(gain(progress: tick).progress, tick);
      expect(gain(progress: tick, repeat: true).line, kRepeatGrowsNothing);
      expect(gain(rule: true).line, kRuleCardNoTick);
      expect(gain(right: false).line, kMissComesBack);
      expect(gain(right: false, round: TryRound.misses).line, kMissNoTick);
      expect(gain().line, kNoNewTick);
    });

    test('credit progress caps at the format need', () {
      expect(creditProgress(AttemptFormat.write, 0, 1),
          const AnswerProgress.tick(AttemptFormat.write, 1));
      expect(creditProgress(AttemptFormat.write, 1, 1), isNull);
      expect(creditProgress(AttemptFormat.pick, 1, 2), isNull);
    });

    test('each voice carries a role label', () {
      expect(roleLabel('staff'), 'Staff');
      expect(roleLabel('you'), 'You');
      expect(roleLabel(null), 'Narrator');
    });

    test('the rule cards of a try put its own item first', () {
      const other = LessonTry(
          kind: TryKind.ruleCard,
          itemId: 'p2',
          format: null,
          prompt: 'N を ください',
          answer: 'Asks for N.');
      final lesson = _lesson(const [_rule, _pickMeaning, other]);
      expect(ruleCardsFor(lesson, 'p2').map((r) => r.itemId), ['p2', 'p1']);
      expect(ruleCardsFor(lesson, 'w1').map((r) => r.itemId), ['p1', 'p2']);
    });

    test('the rule cards of a lesson add the sheet cards of its own items', () {
      final later = _splitLater(own: true);
      final sheet = _splitSheet(later);
      List<String> ids(Iterable<LessonTry> rules) =>
          [for (final r in rules) r.itemId];
      // With no sheet a lesson has only the cards it holds.
      expect(ids(ruleCardsOf(later)), ['p2']);
      // The lesson's own card comes first, then the sheet's card of the split pattern.
      expect(ids(ruleCardsOf(later, sheet: sheet)), ['p2', 'p1']);
      expect(ids(ruleCardsFor(later, 'p1', sheet: sheet)), ['p1', 'p2']);
      expect(ids(ruleCardsFor(later, 'p2', sheet: sheet)), ['p2', 'p1']);
      // The sheet lists the lesson itself, and each card still shows once.
      expect(ids(ruleCardsOf(_splitFirst, sheet: sheet)), ['p1']);
      // p2 is no item of the first lesson, and no pattern is an item of the last.
      expect(ruleCardsOf(_noPattern, sheet: sheet), isEmpty);
      // A sheet with no lessons adds nothing.
      expect(
          ids(ruleCardsOf(later,
              sheet: const LessonSheet(
                  id: 'L01', number: 1, title: '', lessons: []))),
          ['p2']);
    });
  });
}
