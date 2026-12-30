// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The tree labels (plan 2026-12-26 two trees and design gaps, Task 3.1, D15, PIN-15). The
// retired Library tree page held these helpers, and the screens that outlived it still read
// them:
//   * [kLittleTreeTitle], the title of Home's tree card;
//   * [sheetBranchTitle], the title a sheet shows on the Library's Lessons rows, the sheet
//     lesson page, Home's lesson card and the Little tree pill;
//   * [treeGoalsOf], the small goals the goal offer (goal_linking_widget.dart) and the goal
//     picker of Add a sheet list.
// The two trees are the Big tree (the subject tree: goals as branches, the fixed core skills)
// and the Little tree (one goal's tree: skills as branches, lessons inside), plan 2026-12-26,
// Task 5.1, D20, PIN-20.
// [sheetBranchTitle] holds the upload title fallback (Phase 4 Checkpoint ruling, fork B,
// 2026-12-29), so the Little tree pill and the screens listed above name a sheet one way.

import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_source.dart' show GoalSnapshot;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet;

/// The name of one goal's tree: the title of Home's tree card, the lesson session's tree
/// button and its panel.
const String kLittleTreeTitle = 'Little tree';

/// The title of [sheet]: its title, else its upload's title ([LessonSheet.sheetSkill]), else
/// its lesson label, else its id. These screens name a sheet this way: Library > Lessons,
/// Tonight, the sheet lesson page and the Little tree pill. An uploaded page has no number,
/// so a blank-title page with no upload title reads its raw id.
String sheetBranchTitle(LessonSheet sheet) {
  if (sheet.title.isNotEmpty) return sheet.title;
  final upload = sheet.sheetSkill?.title ?? '';
  if (upload.isNotEmpty) return upload;
  final n = sheet.number;
  return n == null ? sheet.id : lessonLabel(n);
}

/// The small goals a sheet can be linked to: the active ones of active big goals. A paused,
/// dropped or done goal is left out. A locked goal stays, as a sheet can wait for it.
List<SmallGoal> treeGoalsOf(GoalSnapshot goals) {
  final activeBig = {
    for (final b in goals.bigGoals)
      if (b.status == GoalStatus.active) b.id
  };
  return [
    for (final s in goals.smallGoals)
      if (s.status == GoalStatus.active &&
          !s.isDone &&
          activeBig.contains(s.bigGoalId))
        s
  ];
}
