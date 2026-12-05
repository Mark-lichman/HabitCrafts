// The old top-level `goals` record and the life areas are gone (plan 2026-11-30, Task 18,
// D7 and D12). Habit screens no longer read or write `goals`, the habit record no longer
// carries a goal reference, and the progress screen has no Lifestyle tab. The Japanese goals
// live in `users/{uid}/jp_goals` and are not touched here.
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart';

/// Every Dart file under lib/, read once.
Map<String, String> _libSources() => {
      for (final f in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };

void main() {
  group('the goals record is retired (D7)', () {
    test('no file under lib reads or writes the goals collection', () {
      final pattern = RegExp(
          r'''GoalsRecord|goals_record|collection\(['"]goals['"]\)''',
          caseSensitive: false);
      final hits = [
        for (final e in _libSources().entries)
          if (pattern.hasMatch(e.value)) e.key,
      ];
      expect(hits, isEmpty);
    });

    test('a new habit is written with no goal field', () {
      final data = createHabitsRecordData(
        behavior: 'Drink water',
        prompt: 'After I wake up',
        why: 'Health',
      );
      expect(data.containsKey('goal'), isFalse);
      expect(data['behavior'], 'Drink water');
    });

    test('an old habit that still holds a goal reference reads unchanged',
        () async {
      final db = FakeFirebaseFirestore();
      final ref = db.collection('habits').doc('h1');
      await ref.set({
        'behavior': 'Stretch',
        'goal': db.collection('goals').doc('old-goal'),
        'is_finished': false,
      });
      final habit = HabitsRecord.fromSnapshot(await ref.get());
      expect(habit.behavior, 'Stretch');
      expect(habit.isFinished, isFalse);
    });

    test('the create habit route takes no goal parameters', () {
      final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
      final push =
          File('lib/backend/push_notifications/push_notifications_handler.dart')
              .readAsStringSync();
      for (final src in [nav, push]) {
        expect(src.contains('prefillGoal'), isFalse);
      }
    });
  });

  group('life areas are removed (D12)', () {
    test('the progress screen has no Lifestyle tab', () {
      final src =
          File('lib/components/pages/progress_page/progress_page_widget.dart')
              .readAsStringSync();
      expect(src.contains("'Lifestyle'"), isFalse);
      expect(src.contains('TabBar('), isFalse);
      expect(src.contains('LifestyleListComponent'), isFalse);
    });

    test('the life-area list component is deleted', () {
      expect(
          File('lib/components/lifestyle_list_component_widget.dart')
              .existsSync(),
          isFalse);
      expect(
          File('lib/components/lifestyle_list_component_model.dart')
              .existsSync(),
          isFalse);
      final users = [
        for (final e in _libSources().entries)
          if (e.value.contains('LifestyleListComponent')) e.key,
      ];
      expect(users, isEmpty);
    });
  });
}
