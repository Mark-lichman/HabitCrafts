// The goal source the goal screens read when no test passes one (plan 2026-11-30, Task 15).
//
// A learner signed in with a real account reads the goal store (`users/{uid}/jp_goals`,
// goal_store.dart, Task 14). Anyone else has no stored goals, so the screens read
// [EmptyGoalSource] and say there is no goal yet.

import 'package:cloud_firestore/cloud_firestore.dart';

import '/auth/base_auth_user_provider.dart';
import 'goal_source.dart';
import 'goal_store.dart';

/// The signed-in learner's goal store, or [EmptyGoalSource] when no real account is signed in.
GoalSource accountGoalSource() {
  final uid = currentUser?.uid;
  if (!loggedIn || uid == null || uid.isEmpty) return const EmptyGoalSource();
  return GoalStore(firestore: FirebaseFirestore.instance, uid: uid);
}
