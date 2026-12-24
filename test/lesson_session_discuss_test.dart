// The Discuss toggle on lesson session cards (plan 2026-12-19-navigation-and-journeys,
// Task 7, End state 6).
//
// Each lesson session card shows the quiet "Discuss with Mari" toggle for its own item, as
// the daily practice cards do. A tap marks the item and a second tap clears it. A mark is
// never an attempt: it logs no answer, and the card still answers as before.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart';

final DateTime _now = DateTime.utc(2026, 12, 24, 12);

const _w1 = LessonItem(
    id: 'w1', kind: LessonItemKind.word, label: 'ねこ', kana: 'ねこ', en: 'cat');
const _p1 =
    LessonItem(id: 'p1', kind: LessonItemKind.pattern, label: 'N が います');

const _pickMeaning = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w1',
  format: AttemptFormat.pick,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
  choiceMode: ChoiceMode.english,
);
const _rule = LessonTry(
  kind: TryKind.ruleCard,
  itemId: 'p1',
  format: null,
  prompt: 'N が います',
  answer: 'が marks who is there.',
);

const _lesson = Lesson(
  sheetId: 'L01',
  number: 1,
  items: [_w1, _p1],
  tries: [_pickMeaning, _rule],
  minutes: 1,
);

Future<void> _pump(WidgetTester tester, JpStoreMemory store) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonSessionWidget(
        lesson: _lesson,
        store: store,
        lookup: (_) => null,
        clock: FixedClock(_now),
        sessionId: 'test',
        speak: (_) async => null,
        picture: (context, file) => Text('[$file]'),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('each lesson card shows the Discuss toggle for its own item',
      (tester) async {
    final store = JpStoreMemory(clock: () => _now);
    await _pump(tester, store);

    expect(find.byKey(const ValueKey('discuss-toggle-w1')), findsOneWidget);
    expect(find.text(kDiscussWithMari), findsOneWidget);

    await _tap(tester, find.text('cat'));
    await _tap(tester, find.byKey(const ValueKey('lesson-next')));

    // The rule card credits p1, so its toggle names p1.
    expect(find.byKey(const ValueKey('discuss-toggle-w1')), findsNothing);
    expect(find.byKey(const ValueKey('discuss-toggle-p1')), findsOneWidget);
  });

  testWidgets(
      'a tap marks the item, a second tap clears it, and no attempt logs',
      (tester) async {
    final store = JpStoreMemory(clock: () => _now);
    await _pump(tester, store);

    await _tap(tester, find.byKey(const ValueKey('discuss-toggle-w1')));
    expect(find.text(kDiscussMarked), findsOneWidget);
    expect(await store.discuss('w1'), isNotNull);
    expect(await store.attempts(itemId: 'w1'), isEmpty);

    await _tap(tester, find.byKey(const ValueKey('discuss-toggle-w1')));
    expect(find.text(kDiscussWithMari), findsOneWidget);
    expect(await store.discuss('w1'), isNull);

    // The card still answers, and the answer logs as one attempt.
    await _tap(tester, find.text('cat'));
    expect(find.text(kLessonRight), findsOneWidget);
    expect(await store.attempts(itemId: 'w1'), hasLength(1));
  });

  testWidgets('a mark set elsewhere shows on the lesson card', (tester) async {
    final store = JpStoreMemory(clock: () => _now);
    await store.setDiscuss('w1', atUtc: _now);
    await _pump(tester, store);

    expect(find.text(kDiscussMarked), findsOneWidget);
  });
}
