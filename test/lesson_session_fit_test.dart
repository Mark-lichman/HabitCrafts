// The lesson session on a small phone (plan 2026-12-16-sheet-upload-and-extraction, Task 9,
// End state 9, PIN-11, #484, #485).
//
// * Each picture choice is a button for a screen reader. Before the answer its label is
//   neutral: it names the picture's place, never its word or meaning. After the answer the
//   label carries the word and meaning the picture shows (#484).
// * On a 360 x 640 surface, an answer to a picture card scrolls the answer sheet and Next
//   into view (#485). With reduced motion the scroll jumps; without it, it animates.

import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';

class _Item implements ItemDefLike {
  const _Item(this.id);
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
  Set<AttemptFormat> get formats =>
      const {AttemptFormat.pick, AttemptFormat.hear};
}

const _words = [
  ('w1', 'ねこ', 'cat'),
  ('w2', 'いぬ', 'dog'),
  ('w3', 'とり', 'bird'),
  ('w4', 'さかな', 'fish'),
];

final List<LessonItem> _items = [
  for (final (id, label, en) in _words)
    LessonItem(
        id: id,
        kind: LessonItemKind.word,
        label: label,
        kana: label,
        en: en,
        picture: '$id.webp'),
];

final LessonTry _hearPick = LessonTry(
  kind: TryKind.hearPick,
  itemId: 'w1',
  format: AttemptFormat.hear,
  prompt: 'ねこ',
  answer: 'cat',
  choices: [for (final w in _words) w.$3],
  choicePictures: [for (final w in _words) '${w.$1}.webp'],
  choiceMode: ChoiceMode.picture,
  picture: 'w1.webp',
);

const LessonTry _pickMeaning = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w2',
  format: AttemptFormat.pick,
  prompt: 'いぬ',
  answer: 'dog',
  choices: ['dog', 'cat'],
  choiceMode: ChoiceMode.english,
);

Lesson _lesson() => Lesson(
      sheetId: 'L01',
      number: 1,
      items: _items,
      tries: [_hearPick, _pickMeaning],
      minutes: 2 * kSecondsPerTry / 60,
    );

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

/// Pumps the session on a 360 x 640 phone surface.
Future<void> _pump(WidgetTester tester, {bool reducedMotion = false}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final lesson = _lesson();
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: Scaffold(
          body: LessonSessionWidget(
            lesson: lesson,
            store: JpStoreMemory(clock: () => _now),
            lookup: (id) => _Item(id),
            clock: FixedClock(_now),
            sessionId: 'fit',
            speak: (text) async => null,
            // A tall picture, as a real photo is: the choices fill the first screen.
            picture: (context, file) => const SizedBox.expand(),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _choice(String file) => find.byKey(ValueKey('picture-choice $file'));

/// Whether the whole of [f] lies inside the 360 x 640 screen.
bool _inView(WidgetTester tester, Finder f) {
  final r = tester.getRect(f);
  return r.top >= 0 && r.left >= 0 && r.bottom <= 640 && r.right <= 360;
}

const _sheet = ValueKey('answer-sheet');
const _next = ValueKey('lesson-next');

/// Taps the first picture choice on screen, without scrolling, and builds until the answer
/// sheet shows.
Future<void> _answerFirstOnScreen(WidgetTester tester) async {
  final file =
      _hearPick.choicePictures.firstWhere((f) => _inView(tester, _choice(f!)))!;
  await tester.tap(_choice(file));
  for (var i = 0; i < 20 && find.byKey(_sheet).evaluate().isEmpty; i++) {
    await tester.pump();
  }
  expect(find.byKey(_sheet), findsOneWidget);
}

void main() {
  testWidgets(
      'each picture choice is a button with no meaning before the answer',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    for (final (id, _, _) in _words) {
      final node = tester.getSemantics(_choice('$id.webp'));
      expect(node, isSemantics(isButton: true, hasTapAction: true), reason: id);
      final label = node.getSemanticsData().label;
      expect(label, startsWith('Picture '), reason: id);
      // No word and no meaning of any choice, so the label gives no answer away.
      for (final (_, word, meaning) in _words) {
        expect(label, isNot(contains(word)), reason: '$id before the answer');
        expect(label, isNot(contains(meaning)),
            reason: '$id before the answer');
      }
    }

    // The tap action answers the try, as a tap on the picture does.
    final w2 = tester.getSemantics(_choice('w2.webp'));
    w2.owner!.performAction(w2.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('answer-wrong')), findsOneWidget);

    // After the answer, each label names the picture's word and meaning.
    for (final (id, word, meaning) in _words) {
      final node = tester.getSemantics(_choice('$id.webp'));
      expect(node, isSemantics(isButton: true), reason: id);
      final label = node.getSemanticsData().label;
      expect(label, contains(word), reason: id);
      expect(label, contains(meaning), reason: id);
    }
    handle.dispose();
  });

  testWidgets('a 360 x 640 answer to a picture card shows the sheet and Next',
      (tester) async {
    await _pump(tester);
    // The choices fill the first screen, so the sheet would open below it.
    expect(find.byKey(_next), findsNothing);

    await _answerFirstOnScreen(tester);
    await tester.pumpAndSettle();

    expect(_inView(tester, find.byKey(_sheet)), isTrue,
        reason: 'answer sheet ${tester.getRect(find.byKey(_sheet))}');
    expect(_inView(tester, find.byKey(_next)), isTrue,
        reason: 'Next ${tester.getRect(find.byKey(_next))}');
  });

  testWidgets('with reduced motion the scroll jumps, with no animation',
      (tester) async {
    await _pump(tester, reducedMotion: true);
    await _answerFirstOnScreen(tester);
    // One frame for the jump, one to lay it out. No animation time passes.
    await tester.pump();
    await tester.pump();

    expect(_inView(tester, find.byKey(_sheet)), isTrue);
    expect(_inView(tester, find.byKey(_next)), isTrue);
  });

  testWidgets('without reduced motion the scroll animates', (tester) async {
    await _pump(tester);
    await _answerFirstOnScreen(tester);
    // The same two frames, with no time passed: the scroll has only begun.
    await tester.pump();
    await tester.pump();
    expect(_inView(tester, find.byKey(_next)), isFalse);

    await tester.pumpAndSettle();
    expect(_inView(tester, find.byKey(_sheet)), isTrue);
    expect(_inView(tester, find.byKey(_next)), isTrue);
  });
}
