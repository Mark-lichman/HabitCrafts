// Tests for the goal store (plan 2026-11-30, Task 14, D7): goals save to and load from
// users/{uid}/jp_goals, and the store is the GoalSource the daily practice reads. Runs on a fake
// Firestore. The owner-only rules are tested on the emulator in
// firebase/rules-tests/goals_rules.test.js.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';

const _uid = 'learner-1';

BigGoal _big({String id = 'coffee', GoalStatus status = GoalStatus.active}) =>
    BigGoal(
      id: id,
      why: 'I want to talk with Takako-san in her language.',
      endState: 'A 30-minute coffee with no English, or a little.',
      startDay: 300,
      dueDay: 450,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(
          cue: 'I feel too tired to study',
          action: 'do the daily practice before dinner'),
      status: status,
    );

SmallGoal _small({
  String id = 'food',
  String bigGoalId = 'coffee',
  List<String> itemIds = const ['w:sushi', 'w:ramen'],
  int endDay = 340,
}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigGoalId,
      canDo: 'I can tell Takako-san what I like to eat.',
      itemIds: itemIds,
      roots: const {CoreSkill.words, CoreSkill.conversation},
      startDay: 300,
      endDay: endDay,
      milestoneDay: endDay - 2,
      keyPhrase: 'お寿司が好きです。',
      successQuestions: const ['Did I say it?', 'Did I ask?', 'Did I listen?'],
      ifThen: const IfThen(cue: 'I sit down for lunch', action: 'say one food'),
    );

void main() {
  late FakeFirebaseFirestore db;
  late GoalStore store;

  setUp(() {
    db = FakeFirebaseFirestore();
    store = GoalStore(firestore: db, uid: _uid);
  });

  test('is a GoalSource, and an account with no goals loads empty', () async {
    final GoalSource source = store;
    final snap = await source.load();
    expect(snap.isEmpty, isTrue);
  });

  test('saves goals under users/{uid}/jp_goals', () async {
    await store.saveBigGoal(_big());
    await store.saveSmallGoal(_small());
    final docs =
        await db.collection('users').doc(_uid).collection('jp_goals').get();
    expect(docs.size, 2);
    final kinds = {for (final d in docs.docs) d.data()['kind']};
    expect(kinds, {'big', 'small'});
    // Nothing is written to the retired top-level collection.
    expect((await db.collection('goals').get()).size, 0);
  });

  test('a saved big and small goal load back unchanged', () async {
    await store.saveBigGoal(_big());
    await store.saveSmallGoal(_small());
    final snap = await store.load();
    expect(snap.bigGoals.map((g) => g.toMap()).toList(), [_big().toMap()]);
    expect(snap.smallGoals.map((g) => g.toMap()).toList(), [_small().toMap()]);
  });

  test('saving a goal again replaces it, so edits persist', () async {
    await store.saveBigGoal(_big());
    await store.saveBigGoal(_big().copyWith(status: GoalStatus.paused));
    final snap = await store.load();
    expect(snap.bigGoals, hasLength(1));
    expect(snap.bigGoals.single.status, GoalStatus.paused);
  });

  test('the daily practice reads open small goals and goal items from it',
      () async {
    await store.saveBigGoal(_big());
    await store
        .saveSmallGoal(_small(id: 'later', endDay: 360, itemIds: ['w:a']));
    await store
        .saveSmallGoal(_small(id: 'sooner', endDay: 330, itemIds: ['w:b']));
    final snap = await store.load();
    expect(snap.openSmallGoals().map((s) => s.id), ['sooner', 'later']);
    expect(snap.goalItemIds(), ['w:b', 'w:a']);
  });

  test('goals of one account never load for another', () async {
    await store.saveBigGoal(_big());
    final other = GoalStore(firestore: db, uid: 'learner-2');
    expect((await other.load()).isEmpty, isTrue);
  });

  test('self-assessments save and load, one per small goal and day', () async {
    const a = SelfAssessment(
      smallGoalId: 'food',
      day: 341,
      answers: [SuccessAnswer.yes, SuccessAnswer.yes, SuccessAnswer.notYet],
      help: HelpLevel.aLittle,
      english: EnglishLevel.none,
      feeling: 'proud',
    );
    await store.saveAssessment(a);
    await store.saveAssessment(a);
    final loaded = await store.assessments();
    expect(loaded.map((x) => x.toMap()).toList(), [a.toMap()]);
    // An assessment is not a goal.
    expect((await store.load()).isEmpty, isTrue);
  });

  test('a goal id with a slash still saves as one document', () async {
    await store.saveBigGoal(_big(id: 'a/b'));
    final snap = await store.load();
    expect(snap.bigGoals.single.id, 'a/b');
  });

  test('an unknown kind or status from a later build never throws', () async {
    final col = db.collection('users').doc(_uid).collection('jp_goals');
    await col.doc('later-kind').set({'kind': 'futureKind', 'x': 1});
    await col.doc('no-kind').set({'id': 'orphan'});
    await col.doc('big-weird').set({
      ..._big(id: 'weird').toMap(),
      'kind': 'big',
      'status': 'snoozedLater',
    });
    final snap = await store.load();
    expect(snap.bigGoals.single.status, GoalStatus.unknown);
    expect(snap.bigGoals.single.toMap()['status'], 'snoozedLater');
    // The unknown documents stay as they were.
    expect((await col.doc('later-kind').get()).data(),
        {'kind': 'futureKind', 'x': 1});
  });
}
