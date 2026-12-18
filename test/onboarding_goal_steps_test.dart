// The onboarding goal steps (plan 2026-12-11-onboarding, Task 15, D1, D4, D5, End states 5
// and 6). After the level, the north star step saves a big goal. The goal step saves a first
// goal that supports it (`supportsGoalId`, Task 10). The habit step saves "After I …, I will …"
// in `ifThen` on both goals (D5). The tree step runs the starter tree on the account's course
// and saves it through the starter tree screen's save path (`starterSmallGoals`, then
// `GoalStore.saveSmallGoals`). Each step saves the next step to the onboarding document, so a
// restart opens the step the learner was on, with its answers filled in. No line on these
// steps says kana or names a test level (D4).
//
// Firestore is fake_cloud_firestore. A second widget on the same fake is a restart or a second
// device. The course is made up: four word lessons of three words each.

import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart'
    show EmptyGoalSource;
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree_widget.dart'
    show starterSmallGoals;
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/goal_steps.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

final clock = FixedClock(DateTime(2026, 12, 12, 12));
int get today => clock.today();

/// Four word lessons, three words each.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    for (final (l, tail) in const [(1, 'あ'), (2, 'い'), (3, 'う'), (4, 'え')])
      {
        'lesson': l,
        'items': [
          for (final k in const ['か', 'き', 'く'])
            {'id': '$k$tail', 'kana': '$k$tail', 'gloss': 'thing $l $k'},
        ],
      },
  ],
});

/// The account's materials. The goal steps never add one.
class _Materials implements MaterialsRemote {
  @override
  Future<List<CourseMaterial>> materials() async => const [];

  @override
  Future<void> add(CourseMaterial material) async =>
      throw UnimplementedError('the goal steps add no material');

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError('the goal steps read no sample');
}

/// A goal store whose saves fail while [fail] is set.
class _FlakyGoalStore extends GoalStore {
  _FlakyGoalStore({required super.firestore, required super.uid});

  Object? fail;

  @override
  Future<void> saveBigGoal(BigGoal goal) {
    final f = fail;
    if (f != null) return Future.error(f);
    return super.saveBigGoal(goal);
  }

  @override
  Future<void> saveSmallGoals(Iterable<SmallGoal> goals) {
    final f = fail;
    if (f != null) return Future.error(f);
    return super.saveSmallGoals(goals);
  }
}

/// An onboarding store whose next [failures] saves fail.
class _FlakyOnboardingStore extends OnboardingStore {
  _FlakyOnboardingStore({required super.firestore, required super.uid});

  int failures = 0;

  @override
  Future<void> save(OnboardingState state) {
    if (failures > 0) {
      failures--;
      return Future.error(StateError('offline'));
    }
    return super.save(state);
  }
}

class _Harness {
  _Harness() : firestore = FakeFirebaseFirestore() {
    goals = _FlakyGoalStore(firestore: firestore, uid: 'u1');
  }

  final FakeFirebaseFirestore firestore;
  late final _FlakyGoalStore goals;
  final jp = JpStoreMemory();
  int catalogLoads = 0;

  OnboardingStore get store => OnboardingStore(firestore: firestore, uid: 'u1');

  OnboardingGoalDeps deps() => OnboardingGoalDeps(
        goals: goals,
        catalog: () async {
          catalogLoads++;
          return catalog;
        },
        jpStore: () async => jp,
        clock: clock,
      );

  Future<Map<String, dynamic>?> doc() async =>
      (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();

  Future<BigGoal?> big(String id) async {
    final snap = await goals.load();
    return snap.bigGoals.where((g) => g.id == id).firstOrNull;
  }

  Future<List<SmallGoal>> small() async => (await goals.load()).smallGoals;

  Future<void> at(String step) => store.save(OnboardingState(
      step: step, material: 'starter', level: 'new', done: false));

  /// The north star, saved as its step saves it.
  BigGoal northStar() => BigGoal(
        id: kOnboardingNorthStarId,
        why: 'I want to talk with my friend.',
        endState: 'A long talk with Takako in Japanese',
        startDay: today,
        dueDay: today + 52 * 7,
        checkInWeekday: DateTime.sunday,
        ifThen: const IfThen(cue: '', action: ''),
      );

  /// The first goal, saved as its step saves it.
  BigGoal firstGoal({IfThen ifThen = const IfThen(cue: '', action: '')}) =>
      BigGoal(
        id: kOnboardingFirstGoalId,
        why: 'I want to talk with my friend.',
        endState: 'Order a coffee in Japanese',
        startDay: today,
        dueDay: today + 12 * 7,
        checkInWeekday: DateTime.sunday,
        ifThen: ifThen,
        practiceDaysPerWeek: 5,
        supportsGoalId: kOnboardingNorthStarId,
      );

  Widget widget({OnboardingStore? onboarding}) => OnboardingWidget(
        store: onboarding ?? store,
        materials: _Materials(),
        shelf: SampleShelf(
          readIndex: () => throw UnimplementedError('no shelf'),
          readSample: (_, __) => throw UnimplementedError('no shelf'),
        ),
        onMaterialAdded: () {},
        laterSteps: onboardingGoalSteps(deps),
      );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  // A new key each time, so a second pump is a fresh start of the screen.
  await tester.pumpWidget(
      MaterialApp(home: KeyedSubtree(key: UniqueKey(), child: child)));
  await _settle(tester);
}

/// Lets the fake stores answer, then settles the screen.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.enterText(f, text);
  await tester.pumpAndSettle();
}

String _field(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widget<ButtonStyleButton>(find
            .ancestor(
                of: find.text(label),
                matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))
            .first)
        .onPressed !=
    null;

/// Every text on screen, joined, with each text field's label and text.
String _screenText(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        t.data ?? t.textSpan?.toPlainText() ?? '',
      for (final f in tester.widgetList<TextField>(find.byType(TextField))) ...[
        f.decoration?.labelText ?? '',
        f.decoration?.hintText ?? '',
      ],
    ].join('\n');

/// D4: no onboarding line says kana or names a test level.
final RegExp _notPlain =
    RegExp(r'kana|hiragana|katakana|jlpt|\bN[1-5]\b', caseSensitive: false);

void _expectPlainWords(WidgetTester tester) {
  final text = _screenText(tester);
  expect(_notPlain.hasMatch(text), isFalse, reason: text);
}

void main() {
  setUpAll(holdHttpRequests);

  group('the habit wording (D5)', () {
    test('"After I" text saves as the if-then cue an older build reads', () {
      final h = habitIfThen(after: ' finish dinner ', will: 'do one lesson.');
      expect(h.cue, 'I finish dinner');
      expect(h.action, 'do one lesson');
      expect(h.sentence, 'If I finish dinner, then I will do one lesson.');
      expect(habitSentence(h), 'After I finish dinner, I will do one lesson.');
    });

    test('a leading "I" or "After I" typed by the learner is not doubled', () {
      expect(habitIfThen(after: 'I brush my teeth', will: 'I will study').cue,
          'I brush my teeth');
      expect(habitIfThen(after: 'after I brush my teeth', will: 'study').cue,
          'I brush my teeth');
      expect(habitIfThen(after: 'x', will: 'I will study').action, 'study');
      expect(
          habitAfterOf(const IfThen(cue: 'I wake up', action: 'a')), 'wake up');
      expect(
          habitAfterOf(const IfThen(cue: 'it rains', action: 'a')), 'it rains');
    });
  });

  testWidgets('the level step leads to the north star step', (tester) async {
    final h = _Harness();
    await h.at(kOnboardingStepLevel);
    await _pump(tester, h.widget());

    await _tap(tester, find.byKey(const ValueKey('level-new')));

    expect(find.byKey(const ValueKey('onboarding-north-star')), findsOneWidget);
    expect((await h.doc())!['step'], kOnboardingStepNorthStar);
    _expectPlainWords(tester);
  });

  testWidgets(
      'the north star step saves a big goal that supports none, then opens the goal step',
      (tester) async {
    final h = _Harness();
    await h.at(kOnboardingStepNorthStar);
    await _pump(tester, h.widget());

    expect(find.text(kNorthStarTitle), findsOneWidget);
    _expectPlainWords(tester);
    expect(_enabled(tester, kGoalStepNextLabel), isFalse,
        reason: 'the goal, the why and the date are needed first');

    await _enter(tester, 'north-star-goal', 'A long talk with Takako');
    await _enter(tester, 'north-star-why', 'She is my oldest friend.');
    expect(_enabled(tester, kGoalStepNextLabel), isFalse);
    await _tap(tester, find.byKey(const ValueKey('north-star-due-52')));
    expect(_enabled(tester, kGoalStepNextLabel), isTrue);

    await _tap(tester, find.text(kGoalStepNextLabel));

    final star = await h.big(kOnboardingNorthStarId);
    expect(star, isNotNull);
    expect(star!.endState, 'A long talk with Takako');
    expect(star.why, 'She is my oldest friend.');
    expect(star.startDay, today);
    expect(star.dueDay, today + 52 * 7);
    expect(star.status, GoalStatus.active);
    expect(star.supportsGoalId, isNull);
    final raw = (await h.firestore
            .doc('users/u1/jp_goals/big-$kOnboardingNorthStarId')
            .get())
        .data()!;
    expect(raw.containsKey('supportsGoalId'), isFalse,
        reason: 'an older build reads the north star as it reads any goal');
    expect((await h.doc())!['step'], kOnboardingStepGoal);
    expect((await h.doc())!['level'], 'new', reason: 'the step keeps answers');
    expect(find.byKey(const ValueKey('onboarding-goal')), findsOneWidget);
  });

  testWidgets(
      'the goal step saves a first goal that supports the north star (Task 10)',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    await h.at(kOnboardingStepGoal);
    await _pump(tester, h.widget());

    expect(find.text(kFirstGoalTitle), findsOneWidget);
    expect(find.textContaining(h.northStar().endState), findsOneWidget,
        reason: 'the step names the goal it supports');
    _expectPlainWords(tester);

    await _enter(tester, 'first-goal', 'Order a coffee in Japanese');
    await _tap(tester, find.byKey(const ValueKey('first-goal-due-12')));
    await _tap(tester, find.byKey(const ValueKey('first-goal-pace-3')));
    await _tap(tester, find.text(kGoalStepNextLabel));

    final first = await h.big(kOnboardingFirstGoalId);
    expect(first, isNotNull);
    expect(first!.endState, 'Order a coffee in Japanese');
    expect(first.supportsGoalId, kOnboardingNorthStarId);
    expect(supportedGoalOf(first, [h.northStar(), first])!.id,
        kOnboardingNorthStarId);
    expect(first.why, h.northStar().why,
        reason: 'the first goal serves the north star\'s reason');
    expect(first.dueDay, today + 12 * 7);
    expect(first.practiceDaysPerWeek, 3);
    expect(first.status, GoalStatus.active);
    expect((await h.doc())!['step'], kOnboardingStepHabit);
    expect(find.byKey(const ValueKey('onboarding-habit')), findsOneWidget);
  });

  testWidgets('the goal step with no north star sends the learner back to it',
      (tester) async {
    final h = _Harness();
    await h.at(kOnboardingStepGoal);
    await _pump(tester, h.widget());

    expect(find.text(kNoNorthStarLine), findsOneWidget);
    await _tap(tester, find.text(kOnboardingBackLabel));
    expect((await h.doc())!['step'], kOnboardingStepNorthStar);
  });

  testWidgets(
      'the habit step saves "After I …, I will …" in ifThen on both goals (D5)',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    await h.goals.saveBigGoal(h.firstGoal());
    await h.at(kOnboardingStepHabit);
    await _pump(tester, h.widget());

    expect(find.text(kHabitLabel), findsOneWidget);
    expect(find.text('If-then'), findsNothing);
    _expectPlainWords(tester);
    expect(_enabled(tester, kGoalStepNextLabel), isFalse);

    await _enter(tester, 'habit-after', 'finish dinner');
    await _enter(tester, 'habit-will', 'do one lesson');
    expect(find.text('After I finish dinner, I will do one lesson.'),
        findsOneWidget);
    await _tap(tester, find.text(kGoalStepNextLabel));

    for (final id in [kOnboardingFirstGoalId, kOnboardingNorthStarId]) {
      final g = (await h.big(id))!;
      expect(g.ifThen.cue, 'I finish dinner', reason: id);
      expect(g.ifThen.action, 'do one lesson', reason: id);
    }
    final first = (await h.big(kOnboardingFirstGoalId))!;
    expect(first.supportsGoalId, kOnboardingNorthStarId,
        reason: 'the habit save keeps the link');
    expect(first.practiceDaysPerWeek, 5, reason: 'and keeps the pace');
    expect((await h.doc())!['step'], kOnboardingStepTree);
  });

  testWidgets(
      'a restart opens the step the learner was on, with its answers filled in',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    await h.goals.saveBigGoal(h.firstGoal(
        ifThen: const IfThen(cue: 'I wake up', action: 'do one lesson')));
    await h.at(kOnboardingStepHabit);
    await _pump(tester, h.widget());
    expect(_field(tester, 'habit-after'), 'wake up');
    expect(_field(tester, 'habit-will'), 'do one lesson');

    // Back to the goal step, as on another device.
    await h.at(kOnboardingStepGoal);
    await _pump(tester, h.widget());
    expect(_field(tester, 'first-goal'), 'Order a coffee in Japanese');
    expect(_enabled(tester, kGoalStepNextLabel), isTrue);

    await h.at(kOnboardingStepNorthStar);
    await _pump(tester, h.widget());
    expect(_field(tester, 'north-star-goal'),
        'A long talk with Takako in Japanese');
    expect(_field(tester, 'north-star-why'), 'I want to talk with my friend.');
    expect(_enabled(tester, kGoalStepNextLabel), isTrue);

    // A second Next updates the same goal: still one north star.
    await _tap(tester, find.text(kGoalStepNextLabel));
    expect((await h.goals.load()).bigGoals, hasLength(2));
    expect((await h.big(kOnboardingNorthStarId))!.startDay, today);
  });

  testWidgets(
      'the tree step runs the starter tree and saves through the screen\'s save path',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    final first = h.firstGoal(
        ifThen: const IfThen(cue: 'I wake up', action: 'do one lesson'));
    await h.goals.saveBigGoal(first);
    await h.at(kOnboardingStepTree);
    await _pump(tester, h.widget());

    expect(find.byKey(const ValueKey('onboarding-tree')), findsOneWidget);
    for (final t in StarterTemplate.values) {
      expect(find.text(t.label), findsOneWidget);
    }
    _expectPlainWords(tester);

    await _tap(
        tester, find.byKey(const ValueKey('tree-template-everydayTalk')));

    final skills = starterTree(
      big: first,
      template: StarterTemplate.everydayTalk,
      catalog: catalog,
      today: today,
      practiceDaysPerWeek: 5,
      leftLearning: (_) => false,
    );
    expect(skills, hasLength(4));
    for (final s in skills) {
      expect(find.text(s.draft.canDo), findsOneWidget);
    }
    _expectPlainWords(tester);
    expect(await h.small(), isEmpty, reason: 'nothing saves before Save');

    await _tap(tester, find.text(kTreeSaveLabel));

    final want = starterSmallGoals(skills,
        big: first, idOf: onboardingSkillId, catalog: catalog);
    final saved = {for (final g in await h.small()) g.id: g};
    expect(saved.keys.toSet(), {for (final g in want) g.id});
    for (final g in want) {
      final s = saved[g.id]!;
      expect(s.toMap(), g.toMap(), reason: g.id);
      expect(s.bigGoalId, kOnboardingFirstGoalId);
    }
    // Each skill after the first is gated on the one before, by small goal id.
    expect(saved[want[1].id]!.gate, [want[0].id]);
    expect((await h.doc())!['step'], kOnboardingStepFirstDay);
  });

  testWidgets('a tree already saved is not saved twice after a restart',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    final first = h.firstGoal();
    await h.goals.saveBigGoal(first);
    final skills = starterTree(
      big: first,
      template: StarterTemplate.talkWithAPerson,
      catalog: catalog,
      today: today,
      practiceDaysPerWeek: 5,
      leftLearning: (_) => false,
    );
    await h.goals.saveSmallGoals(starterSmallGoals(skills,
        big: first, idOf: onboardingSkillId, catalog: catalog));
    final before = (await h.small()).length;
    await h.at(kOnboardingStepTree);
    await _pump(tester, h.widget());

    expect(find.text(kTreeSavedLine), findsOneWidget);
    expect(
        find.byKey(const ValueKey('tree-template-everydayTalk')), findsNothing);
    _expectPlainWords(tester);
    await _tap(tester, find.text(kTreeContinueLabel));

    expect((await h.small()).length, before);
    expect((await h.doc())!['step'], kOnboardingStepFirstDay);
  });

  testWidgets('the tree preview of every shape uses plain words (D4)',
      (tester) async {
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    await h.goals.saveBigGoal(h.firstGoal());
    await h.at(kOnboardingStepTree);
    await _pump(tester, h.widget());

    for (final t in StarterTemplate.values) {
      await _tap(tester, find.byKey(ValueKey('tree-template-${t.id}')));
      expect(
          find.text(kTreeSaveLabel).evaluate().isNotEmpty ||
              find.text(kTreeEmptyLine).evaluate().isNotEmpty,
          isTrue,
          reason: t.id);
      _expectPlainWords(tester);
      await _tap(tester, find.text(kTreeOtherShapeLabel));
    }
    expect(await h.small(), isEmpty);
  });

  testWidgets('a failed goal save keeps the step on screen and says why',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    await h.at(kOnboardingStepNorthStar);
    h.goals.fail = StateError('offline');
    await _pump(tester, h.widget());

    await _enter(tester, 'north-star-goal', 'A long talk with Takako');
    await _enter(tester, 'north-star-why', 'She is my oldest friend.');
    await _tap(tester, find.byKey(const ValueKey('north-star-due-26')));
    await _tap(tester, find.text(kGoalStepNextLabel));

    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-north-star')), findsOneWidget);
    expect((await h.doc())!['step'], kOnboardingStepNorthStar);
    expect(capture.reasons, contains(kGoalStepSaveFailedReason));

    h.goals.fail = null;
    await _tap(tester, find.text(kGoalStepNextLabel));
    expect((await h.doc())!['step'], kOnboardingStepGoal);
    expect((await h.big(kOnboardingNorthStarId))!.dueDay, today + 26 * 7);
  });

  test('the app\'s onboarding route gets the four goal steps', () {
    expect(firebaseOnboardingGoalSteps().keys.toSet(), {
      kOnboardingStepNorthStar,
      kOnboardingStepGoal,
      kOnboardingStepHabit,
      kOnboardingStepTree,
    });
  });

  testWidgets('with no signed-in goal store a step saves nothing and says why',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    await h.at(kOnboardingStepNorthStar);
    await _pump(
        tester,
        OnboardingWidget(
          store: h.store,
          materials: _Materials(),
          shelf: SampleShelf(
            readIndex: () => throw UnimplementedError('no shelf'),
            readSample: (_, __) => throw UnimplementedError('no shelf'),
          ),
          onMaterialAdded: () {},
          laterSteps: onboardingGoalSteps(() => OnboardingGoalDeps(
                goals: const EmptyGoalSource(),
                catalog: () async => catalog,
                jpStore: () async => h.jp,
                clock: clock,
              )),
        ));

    await _enter(tester, 'north-star-goal', 'A long talk with Takako');
    await _enter(tester, 'north-star-why', 'She is my oldest friend.');
    await _tap(tester, find.byKey(const ValueKey('north-star-due-52')));
    await _tap(tester, find.text(kGoalStepNextLabel));

    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect((await h.doc())!['step'], kOnboardingStepNorthStar);
    expect(capture.reasons, contains(kGoalStepSaveFailedReason));
  });

  testWidgets('a failed tree save saves no step and says why', (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    await h.goals.saveBigGoal(h.northStar());
    await h.goals.saveBigGoal(h.firstGoal());
    await h.at(kOnboardingStepTree);
    await _pump(tester, h.widget());
    await _tap(
        tester, find.byKey(const ValueKey('tree-template-everydayTalk')));

    h.goals.fail = StateError('offline');
    await _tap(tester, find.text(kTreeSaveLabel));

    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect((await h.doc())!['step'], kOnboardingStepTree);
    expect(await h.small(), isEmpty);
    expect(capture.reasons, contains(kGoalStepSaveFailedReason));
  });

  testWidgets(
      'a saved tree whose step save fails shows as saved, so no second shape saves',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    final first = h.firstGoal();
    await h.goals.saveBigGoal(h.northStar());
    await h.goals.saveBigGoal(first);
    await h.at(kOnboardingStepTree);
    final onboarding = _FlakyOnboardingStore(firestore: h.firestore, uid: 'u1');
    await _pump(tester, h.widget(onboarding: onboarding));
    await _tap(
        tester, find.byKey(const ValueKey('tree-template-everydayTalk')));

    onboarding.failures = 1;
    await _tap(tester, find.text(kTreeSaveLabel));

    final want = {
      for (final g in starterSmallGoals(
          starterTree(
            big: first,
            template: StarterTemplate.everydayTalk,
            catalog: catalog,
            today: today,
            practiceDaysPerWeek: 5,
            leftLearning: (_) => false,
          ),
          big: first,
          idOf: onboardingSkillId,
          catalog: catalog))
        g.id,
    };
    expect(want, isNotEmpty);
    expect({for (final g in await h.small()) g.id}, want);
    expect((await h.doc())!['step'], kOnboardingStepTree);
    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect(capture.reasons, contains(kOnboardingSaveFailedReason));

    // The step shows the saved tree: no shape to pick, no Save, no other shape.
    expect(find.text(kTreeSavedLine), findsOneWidget);
    for (final t in StarterTemplate.values) {
      expect(find.byKey(ValueKey('tree-template-${t.id}')), findsNothing);
    }
    expect(find.text(kTreeSaveLabel), findsNothing);
    expect(find.text(kTreeOtherShapeLabel), findsNothing);

    // The retry only moves the step. The saved small goals stay the first shape's.
    await _tap(tester, find.text(kTreeContinueLabel));
    expect((await h.doc())!['step'], kOnboardingStepFirstDay);
    expect({for (final g in await h.small()) g.id}, want);
  });
}
