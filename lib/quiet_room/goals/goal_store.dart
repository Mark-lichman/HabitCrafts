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

/// Stores the signed-in learner's goals, and loads them for the daily lesson.
class GoalStore extends GoalSource {
  GoalStore({required this.firestore, required this.uid});

  final FirebaseFirestore firestore;

  /// The signed-in, non-anonymous user's id.
  final String uid;

  CollectionReference<Map<String, dynamic>> get _goals =>
      firestore.collection('users').doc(uid).collection('jp_goals');

  static String _part(String id) => Uri.encodeComponent(id);

  /// Every big and small goal on the account.
  @override
  Future<GoalSnapshot> load() async {
    final docs = (await _goals.get()).docs;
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

  /// Saves [goal], replacing any earlier save of the same id.
  Future<void> saveSmallGoal(SmallGoal goal) => _goals
      .doc('$kGoalKindSmall-${_part(goal.id)}')
      .set({...goal.toMap(), 'kind': kGoalKindSmall});

  /// Saves [assessment]. A second assessment of the same small goal on the same day replaces
  /// the first.
  Future<void> saveAssessment(SelfAssessment assessment) => _goals
      .doc('$kGoalKindAssessment-${_part(assessment.smallGoalId)}'
          '-${assessment.day}')
      .set({...assessment.toMap(), 'kind': kGoalKindAssessment});
}
