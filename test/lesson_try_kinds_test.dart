// The two try kinds of contract v2 (plan 2026-12-16-sheet-upload-and-extraction, Task 15,
// D13, PIN-13, End state 13).
//
// A `kanji` item picks its reading (`TryKind.pickReading`) and a correction picks the right
// sentence over the wrong one (`TryKind.pickCorrection`). Both play no voice, since the voice
// would say the answer, and each shows its own heading in the session. The tries here come
// from the builder, so the session renders what a v2 sheet builds.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart';

final DateTime _now = DateTime.utc(2026, 12, 19, 12);

/// A made-up v2 sheet: two words, a kanji with on and kun readings, and a correction.
LessonSheet _sheet() => buildLeanSheets(LeanDoc(sheets: [
      LeanSheet.fromJson({
        'id': 'V01',
        'title': 'Made-up v2 sheet',
        'items': [
          {'kind': 'vocabulary', 'surface': 'ねこ', 'kana': 'ねこ', 'en': 'cat'},
          {'kind': 'vocabulary', 'surface': 'いぬ', 'kana': 'いぬ', 'en': 'dog'},
          {
            'kind': 'kanji',
            'surface': '日',
            'kana': 'ひ',
            'en': 'sun; day',
            'on': ['ニチ', 'ジツ'],
            'kun': ['ひ', 'か'],
          },
        ],
        'examples': [
          {
            'text': '映画館{えいがかん}へ 行{い}きました。',
            'en': 'I went to the cinema.',
            'wrong': '映画館{えいがかん}を 行{い}きました。',
            'why': '行く takes へ or に, not を.',
          },
        ],
      }),
    ])).single;

/// The tries of [kind] the made-up sheet builds.
List<LessonTry> _built(TryKind kind) => [
      for (final l in _sheet().lessons)
        for (final t in l.tries)
          if (t.kind == kind) t
    ];

LessonTry get _reading => _built(TryKind.pickReading).single;
LessonTry get _correction => _built(TryKind.pickCorrection).single;

class _Run {
  final List<String> said = [];
  final List<LessonAnswered> answered = [];
}

Future<_Run> _pump(WidgetTester tester, List<LessonTry> tries) async {
  final run = _Run();
  final lesson = Lesson(
      sheetId: 'V01',
      number: 1,
      items: const [],
      tries: tries,
      minutes: tries.length * kSecondsPerTry / 60);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonSessionWidget(
        lesson: lesson,
        store: JpStoreMemory(clock: () => _now),
        lookup: (_) => null,
        clock: FixedClock(_now),
        sessionId: 'test',
        speak: (text) async {
          run.said.add(text);
          return null;
        },
        picture: (context, file) => Center(child: Text('[$file]')),
        onAnswered: run.answered.add,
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

/// No voice button of any role is on screen.
void _expectNoVoice() {
  for (final role in ['Narrator', 'Staff', 'You']) {
    expect(find.byKey(ValueKey('voice $role')), findsNothing, reason: role);
  }
}

void main() {
  group('the builder', () {
    test('gives the kanji one pick the reading and the correction one pick',
        () {
      expect(_reading.itemId, 'V01.kanji:日');
      expect(_reading.choices, ['ひ', 'ニチ', 'ジツ', 'か']);
      expect(_correction.choices, ['映画館へ 行きました。', '映画館を 行きました。']);
      expect(_built(TryKind.sayIt).map((t) => t.itemId),
          isNot(contains('V01.kanji:日')));
    });
  });

  group('the try helpers', () {
    test('both kinds play no voice', () {
      expect(voiceTextOf(_reading), '');
      expect(voiceTextOf(_correction), '');
    });

    test('both kinds log a pick as a choose answer', () {
      expect(templateOf(_reading), AttemptTemplate.choose.name);
      expect(templateOf(_correction), AttemptTemplate.choose.name);
      expect(isChoiceTry(_reading), isTrue);
      expect(isChoiceTry(_correction), isTrue);
    });

    test(
        'the right answer names the kanji and its reading, or the sentence '
        'and its reason', () {
      expect(rightAnswerText(_reading), '日 · ひ');
      expect(rightAnswerText(_correction),
          '映画館へ 行きました。 · 行く takes へ or に, not を.');
    });

    test('each kind has its own heading', () {
      expect(kPickReadingHeading, isNot(kPickCorrectionHeading));
      expect(kPickReadingHeading, isNotEmpty);
      expect(kPickCorrectionHeading, isNotEmpty);
    });
  });

  group('the session', () {
    testWidgets('renders pick the reading with its heading and no voice',
        (tester) async {
      final run = await _pump(tester, [_reading]);
      expect(find.byKey(const ValueKey('try-heading pickReading')),
          findsOneWidget);
      expect(find.text(kPickReadingHeading), findsOneWidget);
      expect(find.text(kPickCorrectionHeading), findsNothing);
      expect(find.text('日'), findsOneWidget);
      for (final c in _reading.choices) {
        expect(find.byKey(ValueKey('choice $c')), findsOneWidget, reason: c);
      }
      _expectNoVoice();

      await _tap(tester, const ValueKey('choice ひ'));
      expect(find.byKey(const ValueKey('answer-right')), findsOneWidget);
      expect(find.text('The answer: 日 · ひ'), findsOneWidget);
      expect(run.answered.single.right, isTrue);
      expect(
          run.answered.single.attempt!.template, AttemptTemplate.choose.name);
      expect(run.said, isEmpty);
    });

    testWidgets('renders pick the correction with its heading and no voice',
        (tester) async {
      final run = await _pump(tester, [_correction]);
      expect(find.byKey(const ValueKey('try-heading pickCorrection')),
          findsOneWidget);
      expect(find.text(kPickCorrectionHeading), findsOneWidget);
      expect(find.text(kPickReadingHeading), findsNothing);
      expect(find.text('I went to the cinema.'), findsOneWidget);
      expect(find.byKey(const ValueKey('choice 映画館へ 行きました。')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice 映画館を 行きました。')), findsOneWidget);
      _expectNoVoice();

      await _tap(tester, const ValueKey('choice 映画館を 行きました。'));
      expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);
      expect(find.text('The answer: 映画館へ 行きました。 · 行く takes へ or に, not を.'),
          findsOneWidget);
      expect(run.answered.single.right, isFalse);
      expect(run.said, isEmpty);
    });

    testWidgets('runs every try the v2 sheet builds to the end',
        (tester) async {
      final tries = _sheet().lessons.single.tries;
      expect(tries.map((t) => t.kind),
          containsAll([TryKind.pickReading, TryKind.pickCorrection]));
      await _pump(tester, tries);
      for (final t in tries) {
        expect(
            find.byKey(ValueKey('lesson-try ${t.key} first')), findsOneWidget,
            reason: t.key);
        switch (t.kind) {
          case TryKind.newCard || TryKind.ruleCard:
            break;
          case TryKind.sayIt:
            await _tap(tester, const ValueKey('show-answer'));
            await _tap(tester, const ValueKey('got-it'));
          case TryKind.buildTiles:
            for (final tile in t.tiles) {
              await _tap(tester, ValueKey('tile $tile'));
            }
            await _tap(tester, const ValueKey('check-answer'));
          case TryKind.hearPick ||
                TryKind.pickMeaning ||
                TryKind.pickReading ||
                TryKind.pickCorrection ||
                TryKind.pickCell ||
                TryKind.rolePlay ||
                TryKind.fillKey:
            await _tap(tester, ValueKey('choice ${t.answer}'));
        }
        await _tap(tester, const ValueKey('lesson-next'));
      }
      expect(find.byKey(const ValueKey('lesson-end')), findsOneWidget);
    });
  });
}
