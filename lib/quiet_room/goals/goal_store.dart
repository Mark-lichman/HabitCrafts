// The goal store (plan docs/plans/2026-11-30-learning-mastery-build.md, Task 14, D7).
//
// The goal model (goal_model.dart, Task 23) lives in Firestore under `users/{uid}/jp_goals`.
// The old top-level `goals` collection is retired (Task 18) and is never read or written here.
// The rules in firebase/firestore.rules let only the owner, signed in with a real account and
// with a `users/{uid}` profile, read or write these documents. Account delete removes them with
// the rest of `users/{uid}` (custom_cloud_functions/delete_all_user_data.js).
//
// One document per record, its `kind` naming the type:
//   big-{id}                       {kind: 'big', ...BigGoal.toMap()}
//   small-{id}                     {kind: 'small', ...SmallGoal.toMap()}
//   assessment-{smallGoalId}-{day} {kind: 'assessment', ...SelfAssessment.toMap()}
// Each id part is URI-encoded, so an id holding `/` stays one document.
//
// A save replaces the whole document: goals are edited in place, unlike the append-only event
// log. Saves and loads use Firestore's default options, so the offline cache serves a load and
// queues a save while the phone is offline.
//
// Live goals (plan 2026-12-09 starter tree, Task 2, PIN-3): [GoalStore.changes] streams the
// goals from a snapshot listener on the same collection, so a goal saved on the web shows on
// an open phone, and the other way round. [GoalStore.load] stays the one-time read.
//
// Unknown values: a document whose `kind` this build does not know is skipped and never
// rewritten. An unknown status, judge, measure kind, core skill or answer inside a goal reads
// as the model's `unknown` member and is written back unchanged (goal_model.dart). A field this
// build does not know is dropped when the goal is saved, because a save replaces the whole
// document.

import 'package:cloud_firestore/cloud_firestore.dart';

import 'goal_model.dart';
import 'goal_source.dart';

/// The `kind` of a big goal document.
const String kGoalKindBig = 'big';

/// The `kind` of a small goal document.
const String kGoalKindSmall = 'small';

/// The `kind` of a self-assessment document.
const String kGoalKindAssessment = 'assessment';

/// Stores the signed-in learner's goals, and loads them for the daily practice.
class GoalStore extends GoalSource {
  GoalStore({required this.firestore, required this.uid});

  final FirebaseFirestore firestore;

  /// The signed-in, non-anonymous user's id.
  final String uid;

  CollectionReference<Map<String, dynamic>> get _goals =>
      firestore.collection('users').doc(uid).collection('jp_goals');

  static String _part(String id) => Uri.encodeComponent(id);

  /// Every big and small goal on the account, read once.
  @override
  Future<GoalSnapshot> load() async => _snapshotOf((await _goals.get()).docs);

  /// Every big and small goal on the account now, then again each time a goal document
  /// changes, here or on another device signed in to the same account (plan 2026-12-09, Task
  /// 2, PIN-3). A snapshot listener on `users/{uid}/jp_goals` drives it. A change to a
  /// self-assessment emits too, so a screen that shows feelings reloads them.
  @override
  Stream<GoalSnapshot> changes() =>
      _goals.snapshots().map((q) => _snapshotOf(q.docs));

  static GoalSnapshot _snapshotOf(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final big = <BigGoal>[];
    final small = <SmallGoal>[];
    for (final d in docs) {
      final data = d.data();
      switch (data['kind']) {
        case kGoalKindBig:
          big.add(BigGoal.fromMap(data));
        case kGoalKindSmall:
          small.add(SmallGoal.fromMap(data));
      }
    }
    return GoalSnapshot(bigGoals: big, smallGoals: small);
  }

  /// Every self-assessment on the account.
  Future<List<SelfAssessment>> assessments() async {
    final docs = (await _goals.get()).docs;
    return [
      for (final d in docs)
        if (d.data()['kind'] == kGoalKindAssessment)
          SelfAssessment.fromMap(d.data())
    ];
  }

  /// Saves [goal], replacing any earlier save of the same id.
  Future<void> saveBigGoal(BigGoal goal) => _goals
      .doc('$kGoalKindBig-${_part(goal.id)}')
      .set({...goal.toMap(), 'kind': kGoalKindBig});

  DocumentReference<Map<String, dynamic>> _smallDoc(SmallGoal goal) =>
      _goals.doc('$kGoalKindSmall-${_part(goal.id)}');

  static Map<String, dynamic> _smallData(SmallGoal goal) =>
      {...goal.toMap(), 'kind': kGoalKindSmall};

  /// Saves [goal], replacing any earlier save of the same id.
  Future<void> saveSmallGoal(SmallGoal goal) =>
      _smallDoc(goal).set(_smallData(goal));

  /// Saves every goal of [goals] in one batch, each as [saveSmallGoal] saves it: all land or
  /// none do (the starter tree's Save, plan 2026-12-09, Task 8, D2). A starter tree holds far
  /// fewer goals than Firestore's 500 writes a batch.
  Future<void> saveSmallGoals(Iterable<SmallGoal> goals) {
    final batch = firestore.batch();
    for (final g in goals) {
      batch.set(_smallDoc(g), _smallData(g));
    }
    return batch.commit();
  }

  /// Saves [assessment]. A second assessment of the same small goal on the same day replaces
  /// the first.
  Future<void> saveAssessment(SelfAssessment assessment) => _goals
      .doc('$kGoalKindAssessment-${_part(assessment.smallGoalId)}'
          '-${assessment.day}')
      .set({...assessment.toMap(), 'kind': kGoalKindAssessment});
}
