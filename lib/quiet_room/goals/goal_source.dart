// The goals the daily lesson reads (plan docs/plans/2026-11-30-learning-mastery-build.md,
// Task 23, D14).
//
// The lesson builder stays pure: it takes a [GoalSnapshot], and a [GoalSource] loads one. The
// account's goals load through `GoalStore` (goal_store.dart, Task 14), which reads
// `users/{uid}/jp_goals`. With no goals, or with [EmptyGoalSource], the daily lesson draws only
// from studied lessons.
//
// Every consumer still defaults to [EmptyGoalSource]: the daily lesson (relaunch.dart) and the
// Studied toggles (LessonPageWidget, QuietRoomGrammarWidget, and StudiedSheetsList through
// StudiedLessonToggle and changeStudied). Until a caller passes the goal store to each, the
// "goal words move" notice never shows in the app.

import 'goal_model.dart';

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

  Future<GoalSnapshot> load();
}

/// The source until goals are stored: it holds no goals (D14).
class EmptyGoalSource extends GoalSource {
  const EmptyGoalSource();

  @override
  Future<GoalSnapshot> load() async => GoalSnapshot.empty;
}
