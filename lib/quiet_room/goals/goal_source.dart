// The goals the daily practice reads (plan docs/plans/2026-11-30-learning-mastery-build.md,
// Task 23, D14).
//
// The lesson builder stays pure: it takes a [GoalSnapshot], and a [GoalSource] loads one. The
// account's goals load through `GoalStore` (goal_store.dart, Task 14), which reads
// `users/{uid}/jp_goals`. With no goals, or with [EmptyGoalSource], the daily practice draws only
// from studied lessons.
//
// One shared default, [SharedGoalSource] (Task 26), reads [sharedGoalSource] on each load: the
// goal store of the signed-in, non-anonymous user, else [EmptyGoalSource]. It resolves the
// user per load, so a sign-in, sign-out or account switch takes effect on the next load.
// Every reader defaults to it:
//   - the daily practice: LaunchSettings (relaunch.dart);
//   - the Japanese home: QuietRoomJapaneseWidget (quiet_room_japanese_widget.dart);
//   - the signed-in Today screen: QuietRoomTodayWidget and DailyPracticeCard
//     (quiet_room_today_widget.dart), and TonightPanel (tonight_card.dart);
//   - the Studied toggles: changeStudied, StudiedLessonToggle, StudiedSheetsList and
//     SheetStudiedSwitch (studied_toggle.dart), which LessonPageWidget, QuietRoomGrammarWidget
//     and Your tree in the Library (YourTree, your_tree_widget.dart) show.
// So the daily practice draws from stored goals, and the Studied notice names goal words.
// The small goal setup (GoalSetupWidget, goal_setup_widget.dart, Task 16) also reads
// [sharedGoalSource] when no source is passed, and saves to it when it is the goal store.
// The big goal screen (BigGoalWidget, big_goal_widget.dart, Task 24) does the same.
// "I did it" and then-and-now (self_assessment_widget.dart, Task 17) do the same. The goal
// screens, GoalTreeWidget (goal_tree_widget.dart), SkillDetailWidget (skill_detail_widget.dart)
// and AllGoalsWidget (all_goals_widget.dart), also read [sharedGoalSource] when no source is
// passed, as does the north star tree (NorthStarTreeWidget). The milestone reminders
// (milestone_reminder.dart, Task 17) read the snapshot the Japanese home and TonightPanel already
// loaded.
// A test passes its own source, or sets one with [debugSetSharedGoalSource].
//
// Live goals (plan 2026-12-09 starter tree, Task 2, PIN-3): [GoalSource.changes] streams the
// goals each time they change. The goal store streams them from a snapshot listener on
// `users/{uid}/jp_goals`, so a goal saved on the web reaches an open phone, and the other way
// round. Today's MAIN QUEST card, the quest tree (GoalTreeWidget), the north star tree
// (NorthStarTreeWidget, north_star_tree_widget.dart, plan 2026-12-11 onboarding, Task 10) and
// the quest log (AllGoalsWidget) listen through [listenToGoals] and reload on each emit. Every
// other reader keeps the one-time [GoalSource.load].

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '/auth/base_auth_user_provider.dart' show currentUser;
import '/quiet_room/report_caught.dart';
import 'goal_model.dart';
import 'goal_store.dart' show GoalStore;

/// The learner's goals at one moment.
class GoalSnapshot {
  const GoalSnapshot({this.bigGoals = const [], this.smallGoals = const []});

  /// No goals.
  static const GoalSnapshot empty = GoalSnapshot();

  final List<BigGoal> bigGoals;
  final List<SmallGoal> smallGoals;

  bool get isEmpty => bigGoals.isEmpty && smallGoals.isEmpty;

  /// The small goals New draws from, nearest end day first (ties by id). A small goal is open
  /// when it is active, not done, not locked, and its big goal is active.
  List<SmallGoal> openSmallGoals() {
    final activeBig = {
      for (final b in bigGoals)
        if (b.status == GoalStatus.active) b.id
    };
    final open = [
      for (final s in smallGoals)
        if (s.status == GoalStatus.active &&
            !s.isDone &&
            activeBig.contains(s.bigGoalId) &&
            openGates(s, smallGoals).isEmpty)
          s
    ]..sort((a, b) {
        final byEnd = a.endDay.compareTo(b.endDay);
        return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
      });
    return open;
  }

  /// The item ids of the open small goals, each once, nearest end day first. Practice draws
  /// these first.
  List<String> goalItemIds() => {
        for (final s in openSmallGoals()) ...s.itemIds,
      }.toList();
}

/// Loads the learner's goals.
abstract class GoalSource {
  const GoalSource();

  /// The goals now, read once.
  Future<GoalSnapshot> load();

  /// The goals each time they change, on this device or another one signed in to the same
  /// account (plan 2026-12-09, Task 2, PIN-3). A source with no live goals emits nothing.
  Stream<GoalSnapshot> changes() => const Stream.empty();
}

/// The source with no goals: signed out, anonymous, or a test (D14).
class EmptyGoalSource extends GoalSource {
  const EmptyGoalSource();

  @override
  Future<GoalSnapshot> load() async => GoalSnapshot.empty;
}

/// Calls [reload] each time [source] emits, so an open screen shows a goal saved on another
/// device. A stream error is reported with [reason] and the screen keeps what it shows. Cancel
/// the subscription when the screen closes.
StreamSubscription<GoalSnapshot> listenToGoals(
        GoalSource source, void Function() reload, {required String reason}) =>
    source.changes().listen((_) => reload(),
        onError: (Object e, StackTrace s) => reportCaught(e, s,
            reason: 'while listening to live goals $reason'));

GoalSource? _sharedOverride;

FirebaseFirestore? _firestoreOverride;

/// The app's goal source now: the goal store ([GoalStore]) of the signed-in, non-anonymous
/// user, else [EmptyGoalSource]. A source set by [debugSetSharedGoalSource] wins.
GoalSource sharedGoalSource() {
  final override = _sharedOverride;
  if (override != null) return override;
  final user = currentUser;
  final uid = user?.uid;
  if (user == null || !user.loggedIn || uid == null || uid.isEmpty) {
    return const EmptyGoalSource();
  }
  return GoalStore(
      firestore: _firestoreOverride ?? FirebaseFirestore.instance, uid: uid);
}

/// The default goal source of every reader. Each load reads [sharedGoalSource], so it follows
/// the signed-in user. A failure comes back as the load's error, never a synchronous throw.
class SharedGoalSource extends GoalSource {
  const SharedGoalSource();

  @override
  Future<GoalSnapshot> load() async => sharedGoalSource().load();

  /// The changes of the source [sharedGoalSource] gives when the stream is listened to. A
  /// sign-in or account switch after that takes effect when a screen listens again.
  @override
  Stream<GoalSnapshot> changes() async* {
    yield* sharedGoalSource().changes();
  }
}

/// Replaces the source [sharedGoalSource] hands out, for tests. Null forgets it.
@visibleForTesting
void debugSetSharedGoalSource(GoalSource? source) => _sharedOverride = source;

/// Replaces the Firestore the signed-in goal store reads, for tests. Null forgets it.
@visibleForTesting
void debugSetGoalFirestore(FirebaseFirestore? firestore) =>
    _firestoreOverride = firestore;
