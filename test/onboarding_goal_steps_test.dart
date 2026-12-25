// The goal, habit and tree steps are out of the first run (plan
// 2026-12-19-navigation-and-journeys, Task 13, D9; they were plan 2026-12-11-onboarding,
// Task 15). The one-screen start asks only What will you study?. A goal lives on the Goals tab
// and the habit is asked on Today, so the first run saves no goal and shows no goal, habit or
// tree screen. The steps' file is deleted with no redirect for an old saved step: an account
// whose document names one sees the one question (test/one_screen_start_test.dart).
//
// Firestore is fake_cloud_firestore. The practice and Today are fakes of the screen's seams.

import 'dart:io';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

class _Materials implements MaterialsRemote {
  final List<CourseMaterial> added = [];

  @override
  Future<List<CourseMaterial>> materials() async => [...added];

  @override
  Future<void> add(CourseMaterial material) async => added.add(material);

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError();
}

/// The headings of the retired goal, habit and tree steps.
const _goneHeadings = [
  'Your big goal',
  'A first goal on the way',
  'Your habit',
  'Your tree',
  'Save my tree',
  'Pick another shape',
];

void main() {
  setUpAll(holdHttpRequests);

  test('the goal steps file is gone, and no lib file names a goal step', () {
    expect(File('lib/quiet_room/onboarding/goal_steps.dart').existsSync(),
        isFalse);
    final names = RegExp(
        r'\b(NorthStarStep|FirstGoalStep|HabitStep|TreeStep|onboardingGoalSteps|'
        r'firebaseOnboardingGoalSteps|OnboardingGoalDeps|kOnboardingStepNorthStar|'
        r'kOnboardingStepGoal|kOnboardingStepHabit|kOnboardingStepTree)\b');
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (names.hasMatch(f.readAsStringSync())) hits.add(f.path);
    }
    expect(hits, isEmpty);
  });

  testWidgets(
      'the first run saves no goal and shows no goal, habit or tree step',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final store = OnboardingStore(firestore: firestore, uid: 'u1');
    final seen = <String>[];
    void look() {
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        seen.add(t.data ?? t.textSpan?.toPlainText() ?? '');
      }
    }

    var todayOpened = 0;
    await tester.pumpWidget(MaterialApp(
      home: OnboardingWidget(
        store: store,
        materials: _Materials(),
        shelf: SampleShelf(
          readIndex: () => throw UnimplementedError(),
          readSample: (_, __) => throw UnimplementedError(),
        ),
        onMaterialAdded: () {},
        openFirstPractice: (context) async => look(),
        openToday: (_) => todayOpened++,
      ),
    ));
    await tester.pumpAndSettle();
    look();

    await tester.tap(find.text(kNewToJapaneseLabel));
    await tester.pumpAndSettle();
    look();

    expect(todayOpened, 1, reason: 'the first run ends at Today');
    for (final heading in _goneHeadings) {
      expect(seen, isNot(contains(heading)), reason: heading);
    }
    expect(
        (await firestore.collection('users/u1/jp_goals').get()).docs, isEmpty,
        reason: 'goals wait for the Goals tab');
    expect((await store.load())!.done, isTrue);
  });
}
