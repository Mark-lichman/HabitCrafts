// The lesson label (onboarding plan 2026-12-11, Task 18, operator ruling A 2026-12-13).
//
// A course lesson of 1 or more reads 第N課. The starter course numbers its lessons from
// -19 to 0, so they sort before lesson 1, and each one reads "Starter lesson K", where K
// counts from 1 in sort order.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart'
    show ItemDef, ProbeDef;
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart'
    show ReviewLessonLink, kReviewTheLesson, reviewLessonName;
import 'package:habit_craft/quiet_room/lesson_label.dart';

void main() {
  group('lessonLabel', () {
    test('a course lesson keeps its 第N課 label', () {
      expect(lessonLabel(1), '第1課');
      expect(lessonLabel(12), '第12課');
    });

    test('a starter lesson counts from 1 in sort order', () {
      expect(lessonLabel(-19), 'Starter lesson 1');
      expect(lessonLabel(0), 'Starter lesson 20');
    });

    test('the starter lesson count matches the starter course file', () {
      final doc = jsonDecode(File('assets/jsons/starter_course/jp_lessons.json')
          .readAsStringSync()) as Map<String, dynamic>;
      final lessons = [
        for (final l in doc['lessons'] as List) (l as Map)['lesson'] as int
      ]..sort();
      expect(doc['lessonCount'], kStarterLessonCount);
      expect(lessons.length, kStarterLessonCount);
      // The first starter lesson reads 1 and the last reads the count.
      expect(lessonLabel(lessons.first), 'Starter lesson 1');
      expect(lessonLabel(lessons.last), 'Starter lesson $kStarterLessonCount');
      expect(lessons.last, 0);
    });
  });

  group('a starter word card', () {
    final word = ItemDef(
        id: 'starter_hira_a',
        kind: ItemKind.word,
        title: 'あ',
        prereqLevel: 0,
        lesson: -19,
        probes: const [
          ProbeDef(
              id: 'typed', template: 'typed', text: 'the sound a', answer: 'あ')
        ]);

    test('its link names the starter lesson', () {
      expect(reviewLessonName(word), 'Starter lesson 1');
    });

    testWidgets('its link shows Starter lesson, never 第-19課', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: ReviewLessonLink(item: word, onTap: () {})))));
      await tester.pump();
      expect(find.text(kReviewTheLesson), findsOneWidget);
      expect(find.textContaining('Starter lesson'), findsOneWidget);
      expect(find.textContaining('第-19課'), findsNothing);
    });
  });
}
