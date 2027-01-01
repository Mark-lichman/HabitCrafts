// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Tonight card (plan 2026-11-30, Task 11, End state 15; Task 25): the daily practice card.
// The signed-in Today (quiet_room_today_widget.dart) shows it as its Daily practice card,
// through [TonightPanel]. Signed in, nav.dart serves Today at `/` and `/homePage`; signed out,
// the app opens on the login (Task 29), because the course loads from the account. The old
// Japanese home that also drew it is deleted (plan 2026-12-19-navigation-and-journeys, Task 3,
// D3), so Today is the one way in to the daily practice.
//
// The card holds:
//   * the practice card: "N to water" and "M to plant", each with its plain word beside it
//     and its "i" note (plan 2026-12-19-navigation-and-journeys, Task 14, D8, PIN-8, PIN-16,
//     tree_term_info.dart; [waterCountOf], [plantCountOf]), then one card count and its parts
//     ("12 cards: 2 new (4 cards), 5 practice, 3 surprise checks", [todaySectionsLine]; one
//     part names the count once, "4 cards: 2 new items to learn"), the saved study habit's
//     time line, and Start or Resume. No minutes. While the Discuss with
//     Mari list holds N marks, the card ends with "Discuss with Mari (N)" ([discussCountLabel],
//     plan 2026-12-19-navigation-and-journeys, Task 9, D13, PIN-13), which opens the list. On
//     a Welcome back day the same link sits under the Welcome back card (Task 12). At 0 it
//     shows no link: the list opens from Today's tools row (`kTodayPracticeTools`).
//     On a finished day: "Done. Close the app." ([kDoneCloseApp]) and what the practice moved
//     on the goal ([lessonMovedOf]). A day whose plan held nothing is never done (#322): the
//     card says the course is empty ([kTonightCourseEmpty]) or that nothing is due
//     ([kNothingDueToday]). Before the first seed, the card says the pace
//     ([kTodayPaceLine], onboarding plan 2026-12-11, Task 16, #328);
//   * on a finished day, the Extra practice card: a session on an extra plan
//     (`buildPlan(extra: true)`, [openExtraPractice]), New and Practice only, in the formats
//     not earned today. It writes its answers and leaves the day's record to the daily practice
//     (session_widget.dart). A tap that opens nothing says why ([extraPracticeEmptyLine]);
//   * then the home lesson card (plan 2026-12-16-lessons-and-learning-tree, Task 13, D11,
//     PIN-11, End states 9 and 15; plan 2026-12-16-sheet-upload-and-extraction, Task 14, board
//     LTHome): one lesson beside the daily practice. It names the oldest unfinished lesson
//     ([LessonStanding.oldestUnfinished], daily_choosing.dart), its items, its minutes and its
//     source ([homeLessonMetaLine]). Start lesson, or a tap on the card, opens that lesson's
//     session ([openLessonSession], the lesson session route). All parts opens that lesson's
//     sheet lesson page ([openSheetLessonPage], plan 2026-12-19-navigation-and-journeys, Task 5,
//     D12, PIN-12). "Choose another" lists the other unfinished lessons, oldest first, and a tap
//     opens one. With no sheet, or every lesson finished, the card says so and opens the main
//     goal's Little tree ([openTreeFromHome], plan 2026-12-26, Task 3.1). With no sheet and
//     no active goal it opens Library > Lessons, where Add a sheet sits at the top
//     ([openNoSheetFromHome], Task 4.1). Every lesson finished with no active goal opens the
//     Goals tab.
//     The home lesson card is the way in to New: daily practice takes New from the lessons the
//     learner added, and foundation items, which sit on no lesson, pass the filter, so a learner
//     with no lesson answer and no studied lesson gets New from a first lesson here;
//   * last, the Little tree card (Task 14, board LTHome, #492, D21, named by plan 2026-12-26,
//     Task 5.1, PIN-20): the course's items by stage ([gardenCountOf], the one count the core
//     skills' studied count calls too), each count beside the stage's icon and name, an "i" on
//     the stage names (PIN-16), and See your Little tree. It shows while the course holds a
//     sheet.
//
// Over the cards, [TonightPanel] shows the first-run tip once ([TreeTermsTip]). Under them it
// asks the study habit once ([StudyHabitCard], study_habit.dart), as the prototype's "when"
// card does. Both flags live in the study store's meta.
//
// [TonightCard] only draws: [TonightPanel] resolves the launch and hands it the launch, what
// moved, the home lesson ([HomeLesson]) and its taps: Start, Extra practice, `onOpenLesson`,
// `onOpenLessonPage`, `onOpenTree`, `onOpenNoSheet` and `onOpenDiscuss`. The panel opens the
// Review session for Start, which shows the seed confirmation itself on a first launch
// (review_page.dart).
//
// When the launch is a return after a break (`LaunchDecision.welcomeBack`, relaunch.dart, D9,
// PIN-9), [TonightPanel] shows the Welcome back card (welcome_back_widget.dart) in place of the
// Tonight card (plan 2026-12-19-navigation-and-journeys, Task 3, PIN-3). Its Start opens the
// session on the return plan, and Not now shows the Tonight card for the rest of that local
// day, also after a tab switch rebuilds Today. The pass belongs to the signed-in account, so
// another account on the same day still sees Welcome back. A later day asks again. A refresh
// that fails shows the Tonight card's error line, not the stale Welcome back card (Task 5).
//
// Over the card, [TonightPanel] shows the milestone reminders of the goals it loaded (Task 17,
// milestone_reminder.dart): the key phrase the day before a milestone, "Did it happen?" on the
// day.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart'
    show CourseNoMaterial, CourseUnavailable, kPickMaterialLine;
import '/quiet_room/course_source_firebase.dart' show signedInUid;
import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/milestone_reminder.dart';
import '/quiet_room/lessons/daily_choosing.dart'
    show LessonStanding, readLessonStanding;
import '/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets, mergedWordsOf, withOwnSheetItems;
import '/quiet_room/lessons/lesson_end_widget.dart'
    show kSeeYourTree, stageIcon, stageName;
import '/quiet_room/lessons/lesson_model.dart' show Lesson, LessonSheet;
import '/quiet_room/lessons/lesson_session_page.dart' show openLessonSession;
import '/quiet_room/lessons/sheet_lesson_page.dart'
    show openSheetLessonPage, sheetLessonPageName;
import '/quiet_room/report_caught.dart';
import '/quiet_room/study_habit.dart';
import '/quiet_room/tree/learning_tree.dart'
    show ItemStage, LearningTree, learningTreeOf, stageCountOf;
import '/quiet_room/tree/tree_panel_widget.dart' show lessonPillLabel;
import '/quiet_room/tree/tree_term_info.dart';
import '/quiet_room/goals/goal_tree_widget.dart'
    show leftLearningIn, mainGoalIdOf, openMainGoalTree;
import '/quiet_room/quiet_room_nav_bar.dart'
    show QuietRoomTab, goToQuietRoomTab;
import '/components/pages/quiet_room_library/quiet_room_library_widget.dart'
    show QuietRoomLibraryWidget;
import '/quiet_room/tree/tree_labels.dart' show kLittleTreeTitle;
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart';
import 'discuss_list_widget.dart' show DiscussListWidget, kDiscussWithMari;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'mastery_rule.dart';
import 'plan_builder.dart';
import 'relaunch.dart';
import 'review_page.dart' show QrLoudButton, openReviewSession;
import 'session_widget.dart' show SessionWidget;
import 'welcome_back_widget.dart' show WelcomeBackWidget;

/// The reason a failed launch of the practice card is reported with.
const kLaunchFailureReason = "resolving today's launch";

/// The practice card's default label. Today gives the card its own ([TonightPanel.label]).
const String kTonightLabel = 'TONIGHT';

/// The practice card's line when the course cannot load (plan 2026-11-30, Task 29, #306). The
/// card says it in plain words, never the [CourseUnavailable] type name.
const String kTonightCourseUnavailable = "Could not load today's plan: your "
    'course did not load. Check that you are signed in and online, then open the app again.';

/// The practice card's link to the Discuss with Mari list while it holds [count] marks (plan
/// 2026-12-19-navigation-and-journeys, Task 9, D13, PIN-13). At 0 the card shows no link.
String discussCountLabel(int count) => '$kDiscussWithMari ($count)';

/// The key of the practice card's Discuss with Mari link.
const ValueKey<String> kTonightDiscussKey = ValueKey('today-discuss');

/// The practice card's title on a finished day (plan 2026-11-30, Task 11).
const String kDoneCloseApp = 'Done. Close the app.';

/// The practice card's line on a day whose plan holds nothing. Such a day is never shown done
/// (#322): there was nothing to finish.
const String kNothingDueToday = 'Nothing is due today.';

/// The practice card's line when the course loaded but holds nothing to ask (#322).
const String kTonightCourseEmpty =
    'Your course has no lessons to study yet, so there is no practice today.';

/// The pace of the daily practice (onboarding plan 2026-12-11, Task 16, #328): the new items it
/// teaches a day ([kTeachPerDay], plan_builder.dart), and how to add more.
const String kTodayPaceLine =
    '$kTeachPerDay new items a day. Mark a lesson Studied to add its words.';

/// The practice card's line before the first seed, Today's first-run line: the pace
/// ([kTodayPaceLine]). Start opens the seed confirmation (review_page.dart).
const String kTonightFirstLaunch = kTodayPaceLine;

/// The Extra practice card (plan 2026-11-30, Task 11; Daily practice rule 7).
const String kExtraPractice = 'Extra practice';
const String kExtraPracticeAbout =
    'Only the formats you have not earned today. No surprise checks.';
const String kExtraPracticeStart = 'Start extra practice';
const String kExtraPracticeEmpty =
    'Nothing left to practice today. Every format '
    'is earned, and no new item is left for today.';

/// The Extra practice card's line when a tap found nothing because today's new items are all
/// used (#322).
const String kExtraPracticeCapSpent =
    "Nothing left to practice today. Today's new "
    'items are all used and every format is earned. More come tomorrow.';

/// The Extra practice card's line when a tap found nothing on a return after a break (#322).
const String kExtraPracticeAfterBreak =
    'Nothing left to practice today. New items '
    'wait after a break, and every format is earned.';

/// The Extra practice card's line when the course cannot load (#322).
const String kExtraPracticeCourseUnavailable =
    'Could not build extra practice: '
    'your course did not load. Check that you are signed in and online.';

/// The Extra practice card's line when building it failed for another reason (#322).
const String kExtraPracticeFailed =
    'Could not build extra practice. Try again later.';

/// Why an extra practice [plan] with no entries opens nothing (#322): a tap never does
/// nothing in silence.
String extraPracticeEmptyLine(DayPlan plan, {bool courseEmpty = false}) {
  if (courseEmpty) return kTonightCourseEmpty;
  return switch (plan.newSkip) {
    NewSkip.capReached => kExtraPracticeCapSpent,
    NewSkip.daysMissed => kExtraPracticeAfterBreak,
    _ => kExtraPracticeEmpty,
  };
}

/// The line for an extra practice that failed to build with [error] (#322). An account with
/// no course and no material is told to pick one (plan 2026-12-11-onboarding, Task 7).
String extraPracticeErrorLine(Object error) => error is CourseNoMaterial
    ? kPickMaterialLine
    : error is CourseUnavailable
        ? kExtraPracticeCourseUnavailable
        : kExtraPracticeFailed;

/// "1 card" or "N cards".
String _cards(int n) => n == 1 ? '1 card' : '$n cards';

/// The practice card's hero line: one card count, then its parts in session order, "12 cards:
/// 2 new (4 cards), 5 practice, 3 surprise checks" (plan 2026-11-30, Task 11, End state 15).
/// A new item not on a studied lesson opens with a teach card, then a pick, so it is two
/// cards; the new part names its cards when they differ from its items. Keep is named
/// surprise checks: its Mastered items resurface as surprises too. The parts add up to the
/// count. A stored stretch from before the daily practice adds nothing: it is no card of the
/// plan. Empty when the plan holds nothing.
///
/// A plan that holds one part names the card count once (plan 2026-12-06, Task 14, #323):
/// "4 cards: 2 new items to learn", "5 cards: all practice", "3 cards: all surprise checks".
String todaySectionsLine(DayPlan plan) {
  final fresh = plan.section(PlanSection.newItems);
  final newItems = {for (final e in fresh) e.itemId}.length;
  final newCards = cardsOf(fresh);
  final practice = plan.section(PlanSection.practice).length;
  final keep = plan.section(PlanSection.keep).length;
  final total = newCards + practice + keep;
  if (total == 0) return '';
  if (newCards == total) {
    return '${_cards(total)}: $newItems new '
        '${newItems == 1 ? 'item' : 'items'} to learn';
  }
  if (practice == total) return '${_cards(total)}: all practice';
  if (keep == total) {
    return '${_cards(total)}: '
        '${keep == 1 ? 'a surprise check' : 'all surprise checks'}';
  }
  return '${_cards(total)}: ${[
    if (newCards > 0)
      newCards == newItems
          ? '$newItems new'
          : '$newItems new (${_cards(newCards)})',
    if (practice > 0) '$practice practice',
    if (keep > 0) keep == 1 ? '1 surprise check' : '$keep surprise checks',
  ].join(', ')}';
}

/// The reviews [plan] waters today: its practice and its surprise checks, each one review
/// (D8, PIN-8). The prototype's Today counts them the same way.
int waterCountOf(DayPlan plan) =>
    plan.section(PlanSection.practice).length +
    plan.section(PlanSection.keep).length;

/// The new items [plan] plants today: each new item once, however many cards it takes.
int plantCountOf(DayPlan plan) =>
    {for (final e in plan.section(PlanSection.newItems)) e.itemId}.length;

/// The key of the practice card's water and plant row.
const ValueKey<String> kTodayWaterRowKey = ValueKey('today-water-plant');

/// The cards [entries] show: one each, and one more for an entry that opens with a teach card.
int cardsOf(Iterable<QueueEntry> entries) =>
    entries.length + entries.where((e) => e.teach).length;

/// The resume line under the hero line, in cards like it: the cards of the entries before
/// [position] out of the cards of the whole plan, "3 of 12 answered".
String answeredLine(DayPlan plan, int position) =>
    '${cardsOf(plan.entries.take(position))} of ${cardsOf(plan.entries)} answered';

/// What the practice moved, for the done card (plan 2026-11-30, Task 11; Daily practice
/// rule 6): items that left Learning, surprise checks passed, items Mastered, and small goals
/// that became ready. Counts no date: a check passed is news only once it is answered.
class LessonMoved {
  const LessonMoved({
    this.onGoal = false,
    this.leftLearning = 0,
    this.checksPassed = 0,
    this.mastered = 0,
    this.ready = const [],
  });

  /// The counts cover the items of the open small goals only. False with no goal: they cover
  /// every item.
  final bool onGoal;
  final int leftLearning;
  final int checksPassed;
  final int mastered;

  /// The can-do of each open small goal that became ready today: every item past Learning.
  final List<String> ready;
}

/// Whether [state] is past Learning: waiting for a surprise check, or Mastered.
bool _pastLearning(MasteryState? state) => switch (state?.status) {
      MasteryStatus.waiting || MasteryStatus.mastered => true,
      _ => false,
    };

/// What [today]'s answers moved, from the attempt log [attempts]. Pure.
///
/// Each item's attempts are replayed through the mastery rule (`masteryAfter`) in the
/// canonical replay order ([canonicalAttempts]), so two devices that hold the same attempts
/// show the same counts. Only attempts on or before [today] count. With an open small goal in
/// [goals], only its items count, and a small goal that is ready now and was not before today's
/// first answer is named. An item [lookup] does not know is skipped.
///
/// A goal item that the lessons merged into another word ([mergedWords]) reads that word's
/// state ([goalItemState]), so a skill is ready once the words its lessons teach are. The two
/// ids are one word here: it counts once, by the word the lessons teach.
LessonMoved lessonMovedOf(List<Attempt> attempts, ItemLookup lookup, int today,
    {GoalSnapshot goals = GoalSnapshot.empty,
    MergedWords mergedWords = const {}}) {
  final open = goals.openSmallGoals();
  final onGoal = open.isNotEmpty;
  final goalItems = {
    for (final s in open)
      for (final id in s.itemIds) mergedWords[id] ?? id
  };
  final now = <String, MasteryState>{};
  final morning = <String, MasteryState>{};
  var checks = 0;
  for (final a in canonicalAttempts(attempts)) {
    if (a.localDay > today) continue;
    final item = lookup(a.itemId);
    if (item == null) continue;
    final before = now[a.itemId] ?? MasteryState.initial(a.itemId);
    final after = masteryAfter(before, a, item);
    now[a.itemId] = after;
    if (a.localDay < today) {
      morning[a.itemId] = after;
      continue;
    }
    if (onGoal && !goalItems.contains(a.itemId)) continue;
    if (after.checks > before.checks) checks += after.checks - before.checks;
  }
  bool counts(String id) => !onGoal || goalItems.contains(id);
  var left = 0, mastered = 0;
  for (final e in now.entries) {
    if (!counts(e.key)) continue;
    final earlier = morning[e.key];
    if (_pastLearning(e.value) && !_pastLearning(earlier)) left++;
    if (e.value.status == MasteryStatus.mastered &&
        earlier?.status != MasteryStatus.mastered) {
      mastered++;
    }
  }
  final all = goals.smallGoals;
  bool readyIn(SmallGoal s, Map<String, MasteryState> states) =>
      skillStatus(s, all, leftLearning: leftLearningIn(states, mergedWords)) ==
      SkillStatus.ready;
  return LessonMoved(
    onGoal: onGoal,
    leftLearning: left,
    checksPassed: checks,
    mastered: mastered,
    ready: [
      for (final s in open)
        if (readyIn(s, now) && !readyIn(s, morning)) s.canDo,
    ],
  );
}

/// The done card's moved line: "On your goal: 2 left Learning · 3 checks passed · 1
/// Mastered", or "Today: ..." with no goal, or a plain line when nothing moved.
String movedLine(LessonMoved m) {
  final parts = [
    if (m.leftLearning > 0) '${m.leftLearning} left Learning',
    if (m.checksPassed > 0)
      m.checksPassed == 1
          ? '1 check passed'
          : '${m.checksPassed} checks passed',
    if (m.mastered > 0) '${m.mastered} Mastered',
  ];
  if (parts.isEmpty) {
    return m.onGoal
        ? 'On your goal: nothing left Learning today.'
        : 'Nothing left Learning today.';
  }
  return '${m.onGoal ? 'On your goal' : 'Today'}: ${parts.join(' · ')}';
}

/// The done card's line for a small goal that became ready today. Today's MAIN QUEST card shows
/// the same line for its first ready skill.
String readyLine(String canDo) => 'Ready: $canDo';

/// The home lesson card's label.
const String kHomeLessonLabel = 'LESSON';

/// The home lesson card's button that opens the named lesson's session, as a tap on the card
/// does (D12, PIN-12).
const String kHomeLessonStart = 'Start lesson';

/// The home lesson card's button that opens the named lesson's sheet lesson page (D12, PIN-12).
const String kHomeLessonAllParts = 'All parts';

/// The key of the home lesson card's [kHomeLessonStart] button.
const ValueKey<String> kHomeLessonStartKey = ValueKey('home-lesson-start');

/// The key of the home lesson card's [kHomeLessonAllParts] button.
const ValueKey<String> kHomeLessonAllPartsKey =
    ValueKey('home-lesson-all-parts');

/// The home lesson card's button that lists the other unfinished lessons.
const String kChooseAnother = 'Choose another';

/// The title of the list [kChooseAnother] opens.
const String kChooseALesson = 'Choose a lesson';

/// The home lesson card's line when the course's lessons did not load (reported).
const String kHomeLessonNotLoaded =
    'Could not load your lessons. Check that you are signed in and online, then open the '
    'app again.';

/// The home lesson card's line when the course holds no sheet. A tap opens the main goal's
/// Little tree, which offers Add a sheet. With no active goal it opens Library > Lessons,
/// where Add a sheet sits at the top, since the Goals tab has none ([openNoSheetFromHome],
/// plan 2026-12-26, Task 4.1).
const String kHomeLessonNoSheet =
    'No lessons yet. Add a sheet on your $kLittleTreeTitle to grow your first lesson.';

/// The home lesson card's line when every lesson has had its first run. A tap opens the main
/// goal's Little tree.
const String kHomeLessonAllDone =
    'Every lesson has had its first run. Daily practice keeps them growing.';

/// "1 item" or "N items": the items [lesson] teaches.
String homeLessonItemsLine(Lesson lesson) =>
    lesson.items.length == 1 ? '1 item' : '${lesson.items.length} items';

/// "13 min": [lesson]'s estimate as [Lesson.shownMinutes], the same number the review shows.
String homeLessonMinutesLine(Lesson lesson) => '${lesson.shownMinutes} min';

/// Where a lesson comes from: the learner's own [sheet], or the course. Empty for an unknown
/// sheet.
String homeLessonSourceLine(LessonSheet? sheet) => sheet == null
    ? ''
    : sheet.own
        ? 'From your sheet'
        : 'From the course';

/// The home lesson card's line under the title (board LTHome): "3 items · 12 min · From your
/// sheet". [sheet] is the lesson's sheet ([HomeLesson.sheetOf]).
String homeLessonMetaLine(Lesson lesson, LessonSheet? sheet) => [
      homeLessonItemsLine(lesson),
      homeLessonMinutesLine(lesson),
      homeLessonSourceLine(sheet),
    ].where((s) => s.isNotEmpty).join(' · ');

/// The Little tree card's stage counts: how many of [tree]'s items sit at each stage, by the one
/// count function ([stageCountOf], learning_tree.dart) the core skills' studied count calls too
/// (#488). An item on two lessons counts once. Every stage has an entry, zero when no item
/// sits there.
Map<ItemStage, int> gardenCountOf(LearningTree tree) => stageCountOf([
      for (final b in tree.branches)
        for (final p in b.pills)
          for (final i in p.items) i.itemId,
    ], (id) => tree.item(id)!.stage);

/// What the home lesson card and the Little tree card show: the unfinished lessons, oldest
/// first, and the stage counts. Pure: it holds what [homeLessonOf] read.
class HomeLesson {
  const HomeLesson({
    required this.sheets,
    required this.unfinished,
    required this.garden,
  });

  /// The course's sheets, each cut into lessons. The session opens on them.
  final List<LessonSheet> sheets;

  /// Every unfinished lesson, oldest first ([LessonStanding.unfinished]).
  final List<Lesson> unfinished;

  /// The course's items by stage ([gardenCountOf]).
  final Map<ItemStage, int> garden;

  /// The card's lesson: the oldest unfinished lesson (PIN-11), or null when none is left.
  Lesson? get lesson => unfinished.isEmpty ? null : unfinished.first;

  /// The lessons "Choose another" lists: every unfinished lesson but [lesson], oldest first.
  List<Lesson> get others => unfinished.skip(1).toList();

  /// The course holds no lesson.
  bool get noSheet => sheets.every((s) => s.lessons.isEmpty);

  /// [lesson]'s sheet, or null when no sheet holds it.
  LessonSheet? sheetOf(Lesson lesson) {
    for (final s in sheets) {
      if (s.id == lesson.sheetId) return s;
    }
    return null;
  }

  /// [lesson]'s title: its sheet's name and its number, as its pill reads. Two pages of one
  /// upload that would read one name add their page position ([sheetLessonPageName]), such as
  /// "Snack menu, page 2 · Lesson 1".
  String titleOf(Lesson lesson) {
    final s = sheetOf(lesson);
    return s == null
        ? lessonPillLabel(lesson)
        : lessonPillLabel(lesson, sheetTitle: sheetLessonPageName(s, sheets));
  }
}

/// The home lesson of [standing] over the fold's item states [mastery]. [formatsOf] names an
/// item's formats as the catalog does. Pure.
HomeLesson homeLessonOf({
  required LessonStanding standing,
  required Map<String, MasteryState> mastery,
  required Set<AttemptFormat>? Function(String itemId) formatsOf,
}) =>
    HomeLesson(
      sheets: standing.sheets,
      unfinished: standing.unfinished,
      garden: gardenCountOf(learningTreeOf(
        sheets: standing.sheets,
        mastery: mastery,
        formatsOf: formatsOf,
        lessonsDone: standing.done,
      )),
    );

/// Reads the home lesson of [sheets] from [store], or null when [sheets] is null (their load
/// failed and was reported, [launchLessons]) or the read fails. A failed read is reported
/// (S4), and the card says the lessons did not load.
Future<HomeLesson?> readHomeLesson(
    JpStore store, List<LessonSheet>? sheets, ItemLookup lookup) async {
  if (sheets == null) return null;
  try {
    return homeLessonOf(
      standing: await readLessonStanding(store, sheets),
      mastery: await store.allMastery(),
      formatsOf: (id) => lookup(id)?.formats,
    );
  } catch (e, s) {
    reportCaught(e, s, reason: 'while reading the lesson for home');
    return null;
  }
}

/// Opens the main goal's Little tree from Home ([openMainGoalTree], plan 2026-12-26, Task
/// 3.1): its route under the app's router, else the screen itself over [context] with what
/// the home holds. With no active goal it opens the Goals tab. Completes when it closes.
Future<void> openTreeFromHome(
  BuildContext context, {
  GoalSource? goals,
  JpStore? store,
  List<LessonSheet>? sheets,
  Clock clock = const SystemClock(),
}) =>
    openMainGoalTree(context,
        goals: goals,
        store: store,
        loadSheets: sheets == null ? null : () async => sheets,
        clock: clock);

/// Opens where the home lesson card's no-sheet line ([kHomeLessonNoSheet]) leads: the main
/// goal's Little tree, which offers Add a sheet ([openTreeFromHome]). With no active goal,
/// or a goal read that failed (reported), it opens Library > Lessons instead, where Add a
/// sheet sits at the top: the Goals tab has no Add a sheet (plan 2026-12-26, Task 4.1).
/// Under the app's router that is a tab switch ([goToQuietRoomTab]). With no router, as in a
/// widget test, it pushes the Library over [context]. Completes when the screen it opened
/// closes, or at once after a tab switch.
Future<void> openNoSheetFromHome(
  BuildContext context, {
  GoalSource? goals,
  JpStore? store,
  List<LessonSheet>? sheets,
  Clock clock = const SystemClock(),
}) async {
  final id = await mainGoalIdOf(goals: goals);
  if (!context.mounted) return;
  if (id != null && id.isNotEmpty) {
    return openTreeFromHome(context,
        goals: goals, store: store, sheets: sheets, clock: clock);
  }
  if (GoRouter.maybeOf(context) != null) {
    goToQuietRoomTab(context, QuietRoomTab.library);
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => QuietRoomLibraryWidget(goals: goals, clock: clock)));
}

/// Builds an extra practice for [launch]'s day (plan_builder.dart, `extra: true`) and opens it
/// on a session over [context], and completes when the session closes, with null. When the
/// plan is empty nothing opens, and it returns the line that says why
/// ([extraPracticeEmptyLine]). The plan is never stored: the day's record keeps daily
/// practice. [lessons] is the course cut into lessons ([launchLessons]), the same the launch
/// built the day's plan with, so both take New by one rule (plan 2026-12-16, Task 20, #453).
Future<String?> openExtraPractice(
  BuildContext context, {
  required Launch launch,
  required JpStore store,
  required ItemCatalog catalog,
  GoalSnapshot goals = GoalSnapshot.empty,
  Clock clock = const SystemClock(),
  List<LessonSheet>? lessons,
}) async {
  final plan = await buildPlan(
    day: launch.day,
    daysMissed: launch.daysMissed,
    store: store,
    catalog: catalog,
    goals: goals,
    extra: true,
    clock: clock,
    lessons: lessons,
  );
  if (plan.entries.isEmpty) {
    return extraPracticeEmptyLine(plan, courseEmpty: courseIsEmpty(catalog));
  }
  if (!context.mounted) return null;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => QrStudyScaffold(
      // SessionLayout sets its own widths: on a wide screen the tree panel sits beside it.
      maxWidth: double.infinity,
      child: SessionWidget(
          plan: plan, store: store, clock: clock, catalog: catalog),
    ),
  ));
  return null;
}

/// The Tonight card: the practice card, on a finished day the Extra practice card under it, then
/// the home lesson card ([homeLesson]), whose taps call [onOpenLesson], [onOpenLessonPage],
/// [onOpenTree] and [onOpenNoSheet], and last the Little tree card, whose See your Little tree
/// calls [onOpenTree].
/// It only draws; the screen that shows it resolves the launch (see the file comment).
class TonightCard extends StatelessWidget {
  const TonightCard({
    super.key,
    required this.launch,
    this.error,
    this.moved,
    this.onStart,
    this.onExtra,
    this.extraBusy = false,
    this.extraNote,
    this.courseEmpty = false,
    this.label = kTonightLabel,
    this.title,
    this.homeLesson,
    this.homeLessonFailed = false,
    this.onOpenLesson,
    this.onOpenLessonPage,
    this.onOpenTree,
    this.onOpenNoSheet,
    this.discussCount = 0,
    this.onOpenDiscuss,
    this.habit,
  });

  /// The learner's study habit, shown as the practice card's time line, or null for none.
  final StudyHabit? habit;

  /// The marks on the Discuss with Mari list. Above 0, the practice card shows
  /// [discussCountLabel], which calls [onOpenDiscuss].
  final int discussCount;

  /// Opens the Discuss with Mari list.
  final VoidCallback? onOpenDiscuss;

  /// Opens a lesson's sheet lesson page: All parts on the home lesson card (D12, PIN-12).
  final ValueChanged<Lesson>? onOpenLessonPage;

  /// The home lesson card's lessons and the Little tree card's stage counts. Null with
  /// [homeLessonFailed] false shows neither card: the lessons are still being read.
  final HomeLesson? homeLesson;

  /// The lessons did not load: the home lesson card says so.
  final bool homeLessonFailed;

  /// Opens a lesson's session: Start lesson or a tap on the home lesson card, or a lesson
  /// chosen under "Choose another".
  final ValueChanged<Lesson>? onOpenLesson;

  /// Opens the main goal's Little tree ([openTreeFromHome]): See your Little tree on the
  /// Little tree card, or a tap on the home lesson card when every lesson has had its first run.
  final VoidCallback? onOpenTree;

  /// Opens where the no-sheet line leads ([openNoSheetFromHome]): a tap on the home lesson
  /// card when the course holds no sheet. Null falls back to [onOpenTree].
  final VoidCallback? onOpenNoSheet;

  /// Today's launch. Null while it resolves, or when it failed ([error]).
  final Launch? launch;

  /// Why the launch failed, or null.
  final Object? error;

  /// What today's answers moved, for the done card. Null shows no moved line.
  final LessonMoved? moved;

  /// Start or Resume.
  final VoidCallback? onStart;

  /// Start extra practice.
  final VoidCallback? onExtra;

  /// Extra practice is being built or is open: its Start shows disabled.
  final bool extraBusy;

  /// Why the last Extra practice tap opened nothing ([openExtraPractice]), or null.
  final String? extraNote;

  /// The course loaded but holds nothing to ask ([courseIsEmpty]): an empty plan says so.
  final bool courseEmpty;

  /// The small label on top of the practice card.
  final String label;

  /// A title under [label], or none.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _lessonCard(t),
          if (_done) ...[
            const SizedBox(height: 12),
            _extraCard(t),
          ],
          if (homeLesson != null || homeLessonFailed) ...[
            const SizedBox(height: 12),
            _homeLessonCard(context, t),
          ],
          if (homeLesson case final home? when !home.noSheet) ...[
            const SizedBox(height: 12),
            _treeCard(t, home),
          ],
        ],
      ),
    );
  }

  /// The home lesson card (Task 13, PIN-11; Task 14, board LTHome): the oldest unfinished
  /// lesson, its items, minutes and source ([homeLessonMetaLine]), then Start lesson, All parts
  /// (plan 2026-12-19-navigation-and-journeys, Task 5, D12, PIN-12) and Choose another. The
  /// whole card is the tap target for Start lesson, and its buttons are quiet, so it adds no
  /// loud object beside the practice card's Start.
  Widget _homeLessonCard(BuildContext context, QuietRoomTokens t) {
    final home = homeLesson;
    final lesson = home?.lesson;
    final others = home?.others ?? const <Lesson>[];
    final VoidCallback? onTap = home == null
        ? null
        : lesson == null
            ? (home.noSheet ? (onOpenNoSheet ?? onOpenTree) : onOpenTree)
            : (onOpenLesson == null ? null : () => onOpenLesson!(lesson));
    Widget quiet(Key key, String label, VoidCallback onPressed) => TextButton(
          key: key,
          onPressed: onPressed,
          child: Text(label,
              style: qrText(t,
                  size: 13, weight: FontWeight.w600, color: t.sage700)),
        );
    final buttons = [
      if (lesson != null && onOpenLesson != null)
        quiet(
            kHomeLessonStartKey, kHomeLessonStart, () => onOpenLesson!(lesson)),
      if (lesson != null && onOpenLessonPage != null)
        quiet(kHomeLessonAllPartsKey, kHomeLessonAllParts,
            () => onOpenLessonPage!(lesson)),
      if (others.isNotEmpty && onOpenLesson != null)
        quiet(const ValueKey('home-lesson-choose'), kChooseAnother,
            () => unawaited(_chooseAnother(context, home!))),
    ];
    return QrCard(
      key: const ValueKey('home-lesson-card'),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(kHomeLessonLabel,
                style: qrText(t,
                        size: 11, weight: FontWeight.w600, color: t.sage700)
                    .copyWith(letterSpacing: 11 * 0.08)),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 22, color: t.inkMuted),
        ]),
        const SizedBox(height: 4),
        if (home == null)
          Text(kHomeLessonNotLoaded, style: qrText(t, color: t.clay600))
        else if (lesson == null)
          Text(home.noSheet ? kHomeLessonNoSheet : kHomeLessonAllDone,
              key: const ValueKey('home-lesson-none'),
              style: qrText(t, size: 13.5, color: t.inkMuted))
        else ...[
          Text(home.titleOf(lesson),
              key: const ValueKey('home-lesson-title'),
              style: qrText(t,
                  size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
          const SizedBox(height: 2),
          Text(homeLessonMetaLine(lesson, home.sheetOf(lesson)),
              key: const ValueKey('home-lesson-meta'),
              style: qrText(t, size: 13, color: t.inkMuted)),
        ],
        if (buttons.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 0, children: buttons),
        ],
      ]),
    );
  }

  /// Home's Little tree card (Task 14, board LTHome, #492, D21): its own card under the lesson
  /// card, with the course's items by stage, each count beside the stage's icon and name
  /// ([stageIcon], [stageName]), first stage to last, and See your Little tree.
  Widget _treeCard(QuietRoomTokens t, HomeLesson home) => QrCard(
        key: const ValueKey('home-tree-card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // The stage names are tree words, so their "i" sits beside the title (PIN-16).
          Row(children: [
            Text(kLittleTreeTitle,
                style: qrText(t,
                    size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
            const TreeTermInfoButton(term: TreeTerm.stages),
          ]),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final s in ItemStage.values)
                Semantics(
                  key: ValueKey('home-stage ${s.name}'),
                  container: true,
                  label: '${stageName(s)}: ${home.garden[s] ?? 0}',
                  excludeSemantics: true,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(stageIcon(s),
                        size: 16,
                        color: s == ItemStage.seed ? t.inkSubtle : t.sage600),
                    const SizedBox(width: 4),
                    Text(stageName(s),
                        style: qrText(t, size: 13, color: t.inkMuted)),
                    const SizedBox(width: 4),
                    Text('${home.garden[s] ?? 0}',
                        style: qrText(t,
                            size: 13, weight: FontWeight.w600, color: t.ink)),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('home-tree-see'),
              onPressed: onOpenTree,
              child: Text(kSeeYourTree,
                  style: qrText(t,
                      size: 13, weight: FontWeight.w600, color: t.sage700)),
            ),
          ),
        ]),
      );

  /// "Choose another": the other unfinished lessons, oldest first. A tap opens that lesson.
  Future<void> _chooseAnother(BuildContext context, HomeLesson home) async {
    final picked = await showModalBottomSheet<Lesson>(
      context: context,
      isScrollControlled: true,
      // Without it the sheet drops the top inset, and a long list puts the title under the
      // status bar (#674).
      useSafeArea: true,
      builder: (sheet) {
        final t = QuietRoomTokens.of(sheet);
        return SafeArea(
          child: ListView(
            key: const ValueKey('home-lesson-others'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            children: [
              Text(kChooseALesson, style: qrTitle(t, size: 20)),
              const SizedBox(height: 8),
              for (final l in home.others)
                ListTile(
                  key: ValueKey('home-lesson-other ${l.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(home.titleOf(l),
                      style: qrText(t,
                          size: 15, weight: FontWeight.w600, color: t.ink)),
                  subtitle: Text(homeLessonItemsLine(l),
                      style: qrText(t, size: 13, color: t.inkMuted)),
                  onTap: () => Navigator.of(sheet).pop(l),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null) onOpenLesson?.call(picked);
  }

  /// A finished day with a plan that held something. A day whose plan held nothing is never
  /// done (#322): its card says why it is empty instead.
  bool get _done {
    final launch = this.launch;
    return launch?.decision == LaunchDecision.done &&
        (launch!.plan?.entries.isNotEmpty ?? false);
  }

  /// The practice card (Task 20; plan 2026-11-30, Task 11): the card count and its parts and
  /// Start or Resume, or the done state with what the practice moved.
  Widget _lessonCard(QuietRoomTokens t) {
    final launch = this.launch;
    final head = [
      Text(label,
          style: qrText(t, size: 11, weight: FontWeight.w600, color: t.sage700)
              .copyWith(letterSpacing: 11 * 0.08)),
      if (title != null) ...[
        const SizedBox(height: 4),
        Text(title!,
            style: qrText(t,
                size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
      ],
      const SizedBox(height: 6),
    ];
    final discuss = [
      if (discussCount > 0 && onOpenDiscuss != null) ...[
        const SizedBox(height: 6),
        TextButton(
          key: kTonightDiscussKey,
          onPressed: onOpenDiscuss,
          child: Text(discussCountLabel(discussCount),
              style: qrText(t,
                  size: 13, weight: FontWeight.w600, color: t.sage700)),
        ),
      ],
    ];
    Widget card(List<Widget> body) => QrCard(
          key: const ValueKey('today-card'),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [...head, ...body, ...discuss]),
        );
    if (launch == null && error == null) {
      return card([
        Text("Loading tonight's practice.",
            style: qrText(t, size: 13, color: t.inkMuted)),
      ]);
    }
    if (launch?.decision == LaunchDecision.firstLaunch) {
      return card([
        Text(kTonightFirstLaunch,
            style: qrText(t, size: 13.5, color: t.inkMuted)),
        const SizedBox(height: 12),
        QrLoudButton(label: 'Start', onPressed: onStart),
      ]);
    }
    if (launch == null || launch.plan == null) {
      return card([
        Text(
            error is CourseNoMaterial
                ? kPickMaterialLine
                : error is CourseUnavailable
                    ? kTonightCourseUnavailable
                    : "Could not load today's plan: $error",
            style: qrText(t, color: t.clay600)),
      ]);
    }
    final plan = launch.plan!;
    final done = _done;
    final position = launch.record?.position ?? 0;
    final queue = todaySectionsLine(plan);
    final moved = this.moved;
    return card([
      if (done) ...[
        Text(kDoneCloseApp, style: qrTitle(t, size: 22)),
        if (moved != null) ...[
          const SizedBox(height: 6),
          Text(movedLine(moved),
              key: const ValueKey('home-moved'),
              style: qrText(t, size: 13.5, color: t.inkMuted)),
          for (final canDo in moved.ready) ...[
            const SizedBox(height: 2),
            Text(readyLine(canDo),
                style: qrText(t, size: 13.5, color: t.sage700)),
          ],
        ],
      ] else ...[
        if (queue.isNotEmpty) ...[
          _waterPlantRow(t, plan),
          const SizedBox(height: 2),
        ],
        Text(
            queue.isNotEmpty
                ? queue
                : courseEmpty
                    ? kTonightCourseEmpty
                    : kNothingDueToday,
            style: queue.isNotEmpty
                ? qrText(t, size: 13.5, color: t.inkMuted)
                : qrText(t,
                    size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
        if (habit case final h?) ...[
          const SizedBox(height: 4),
          Row(key: kStudyHabitLineKey, children: [
            Icon(Icons.schedule, size: 14, color: t.inkMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(h.timeLine,
                  style: qrText(t, size: 13, color: t.inkMuted)),
            ),
          ]),
        ],
        if (queue.isNotEmpty) ...[
          if (position > 0) ...[
            const SizedBox(height: 4),
            Text(answeredLine(plan, position),
                key: const ValueKey('home-answered'),
                style: qrText(t, size: 13, color: t.inkMuted)),
          ],
          const SizedBox(height: 12),
          QrLoudButton(
              label: position > 0 ? 'Resume' : 'Start', onPressed: onStart),
        ],
      ],
    ]);
  }

  /// The practice card's hero row (D8, PIN-8): "N to water" and "M to plant", each with its
  /// plain word beside it and its "i" ([TreeTermInfoButton], PIN-16).
  Widget _waterPlantRow(QuietRoomTokens t, DayPlan plan) {
    final hero =
        qrText(t, size: 15.5, weight: FontWeight.w600, color: t.inkStrong);
    final plain = qrText(t, size: 13.5, color: t.inkMuted);
    Widget term(TreeTerm term, String line, String word, int count) => Row(
          key: ValueKey('today-${term.name}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(line, style: hero),
            const SizedBox(width: 6),
            Text(word, style: plain),
            TreeTermInfoButton(term: term, count: count),
          ],
        );
    final water = waterCountOf(plan);
    final plant = plantCountOf(plan);
    return Wrap(
      key: kTodayWaterRowKey,
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        term(TreeTerm.water, waterLine(water), waterPlainWord(water), water),
        term(TreeTerm.plant, plantLine(plant), plantPlainWord(plant), plant),
      ],
    );
  }

  /// The Extra practice card, on a finished day only (Daily practice rule 7). Its Start is the
  /// one loud object then: the practice card has none.
  Widget _extraCard(QuietRoomTokens t) => QrCard(
        key: const ValueKey('extra-card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kExtraPractice,
              style: qrText(t,
                  size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
          const SizedBox(height: 4),
          Text(extraNote ?? kExtraPracticeAbout,
              key: const ValueKey('extra-note'),
              style: qrText(t, size: 13, color: t.inkMuted)),
          const SizedBox(height: 12),
          QrLoudButton(
              label: kExtraPracticeStart,
              onPressed: extraBusy ? null : onExtra),
        ]),
      );
}

/// The goals the panel already loaded, handed to the launch so it loads them once.
class _Loaded extends GoalSource {
  const _Loaded(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// The account and the local day whose Welcome back the learner passed, with Not now or Start.
/// It lives outside [TonightPanelState], because a tab switch disposes Today and its panel
/// (`goToQuietRoomTab` calls `goNamed`), and the choice must hold for the rest of that local
/// day. It holds only for the account that passed it (operator ruling, 2026-12-23), so another
/// account signed in on the same day after its own break still sees Welcome back. Welcome back
/// shows again on a later day, so a return after a break is never skipped.
({String? uid, int day})? _welcomePassed;

/// Clears the passed Welcome back day, so each test starts with none.
@visibleForTesting
void resetWelcomePassedDay() => _welcomePassed = null;

/// The [TonightCard] on the signed-in Today. It resolves today's launch (`onLaunch`, which
/// writes only today's `DayRecord`), reads what the practice moved, opens the Review session
/// for Start and the extra practice for its card, and reads both again when they close. On a
/// return after a break it shows the Welcome back card in place of the Tonight card (see the
/// file comment). A warm app resumed on a later local day resolves the launch again, so the
/// card never keeps yesterday's done state, and a return after a break is never skipped. A
/// screen that pushes another screen that writes attempts calls [TonightPanelState.refresh]
/// when that screen returns.
class TonightPanel extends StatefulWidget {
  const TonightPanel({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
    this.label = kTonightLabel,
    this.title,
    this.uid = signedInUid,
    this.onDiscussReturn,
  });

  /// Called after the Discuss with Mari list returns and the card reads again, so the screen
  /// can read its other cards again: the list's item pages may write answers.
  final VoidCallback? onDiscussReturn;

  /// The uid of the signed-in account, or null when nobody is. A passed Welcome back holds only
  /// for the account that passed it.
  final String? Function() uid;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog, or none for an account with no course
  /// ([ItemCatalog.loadOrNoCourse]). Either way the items of the learner's own ready sheets
  /// follow (`withOwnSheetItems`).
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals: the daily practice and the extra practice draw from them, and the done
  /// card says what the practice moved on them. The default reads the signed-in learner's goals.
  final GoalSource goals;

  /// The card's label and title ([TonightCard.label], [TonightCard.title]).
  final String label;
  final String? title;

  @override
  State<TonightPanel> createState() => TonightPanelState();
}

/// Public so a screen can hold it in a `GlobalKey` and call [refresh].
class TonightPanelState extends State<TonightPanel>
    with WidgetsBindingObserver {
  JpStore? _store;

  /// The course catalog, loaded once. [ItemCatalog.noCourse] is never kept here.
  ItemCatalog? _courseCatalog;

  /// [_courseCatalog] with the items of the learner's own ready sheets, per resolution.
  ItemCatalog? _catalog;
  Launch? _launch;
  Object? _error;
  LessonMoved? _moved;
  GoalSnapshot _goals = GoalSnapshot.empty;

  /// The lessons the launch built the day's plan with; extra practice uses them too.
  List<LessonSheet>? _lessons;
  bool _extraBusy = false;
  String? _extraNote;

  /// The home lesson card's lessons, or null when they did not load ([_homeLessonRead]).
  HomeLesson? _home;

  /// The home lesson was read, so a null [_home] means it failed.
  bool _homeLessonRead = false;

  /// The marks on the Discuss with Mari list, for the practice card's link.
  int _discuss = 0;

  /// The saved study habit, or null for none.
  StudyHabit? _habit;

  /// Today has not asked the study habit yet: the ask shows under the cards.
  bool _askHabit = false;

  /// The learner answered the habit ask on this panel. A later read keeps the ask hidden and
  /// keeps the answer, even when the save failed or had not landed yet.
  bool _habitAnswered = false;

  /// The first-run tip shows over the cards. It stays for this panel's life once it showed,
  /// until Got it.
  bool _showTip = false;

  /// Only the latest resolution lands.
  int _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resolve();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Only resumed counts, and only on a later local day; behind a pushed screen the panel
  /// waits, and reads again when that screen returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final launch = _launch;
    if (launch == null || localDay(widget.clock.now()) == launch.day) return;
    _resolve();
  }

  Future<void> _resolve() async {
    final run = ++_run;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final course = _courseCatalog ??
          widget.catalog ??
          await ItemCatalog.loadOrNoCourse();
      // Only a real course catalog is kept, so a course added later loads (#564).
      if (!identical(course, ItemCatalog.noCourse)) _courseCatalog = course;
      final goals = await _loadGoals();
      Object? failure;
      final lessons =
          await launchLessons(courseLessonSheets, (e) => failure = e);
      // An account with no course plans from its own ready sheets alone. With none, the card
      // says to pick a sample or the starter course; with a failed read, it shows the failure
      // (noCourseError). launchLessons has reported it.
      if (identical(course, ItemCatalog.noCourse) &&
          (lessons == null || lessons.isEmpty)) {
        final error = await noCourseError(failure);
        if (mounted && run == _run) setState(() => _error = error);
        return;
      }
      // The items of the learner's own ready sheets join, so the plan, the fold and the home
      // lesson card know them (ownSheetItems, lesson_builder.dart).
      final catalog = _catalog = withOwnSheetItems(course, lessons);
      final launch = await onLaunch(widget.clock.now(), store, catalog,
          LaunchSettings(goals: _Loaded(goals), lessons: lessons));
      final moved = launch.decision == LaunchDecision.firstLaunch
          ? null
          : lessonMovedOf(await store.attempts(), catalog.byId, launch.day,
              goals: goals, mergedWords: mergedWordsOf(lessons));
      final home = await readHomeLesson(store, lessons, catalog.byId);
      final discuss = await _discussCount(store);
      final flags = await _todayFlags(store);
      if (mounted && run == _run) {
        setState(() {
          _habit = flags.habit ?? _habit;
          _askHabit = !flags.asked && !_habitAnswered;
          _showTip = _showTip || flags.tipFirst;
          _discuss = discuss;
          _launch = launch;
          _moved = moved;
          _goals = goals;
          _lessons = lessons;
          _home = home;
          _homeLessonRead = true;
          _extraNote = null;
          _error = null;
        });
        // The tip is marked seen only once this read draws it, so a superseded or disposed
        // read never marks a tip it did not show.
        if (flags.tipFirst) await _markTipSeen(store);
      }
    } catch (e, st) {
      // The card shows the failure, and the report keeps a record of it (S4).
      reportCaught(e, st, reason: kLaunchFailureReason);
      if (mounted && run == _run) setState(() => _error = e);
    }
  }

  /// Resolves the launch and reads what the practice moved again, as after Start. A screen
  /// that pushes a screen that writes attempts calls it when that screen returns.
  Future<void> refresh() => _resolve();

  /// The marks on the Discuss with Mari list, or 0 when they fail to read. The failure is
  /// reported (S4), and the card still shows the practice.
  Future<int> _discussCount(JpStore store) async {
    try {
      return (await store.discussMarks()).length;
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while counting the Discuss marks for Today');
      return 0;
    }
  }

  /// Today's flags in the study store: the saved habit, whether the habit was asked, and
  /// whether the first-run tip shows now. It only reads: [_resolve] marks the tip seen after it
  /// draws it ([_markTipSeen]). A failed read is reported (S4) and shows neither ask nor tip.
  Future<({StudyHabit? habit, bool asked, bool tipFirst})> _todayFlags(
      JpStore store) async {
    try {
      final habit = StudyHabit.decode(await store.meta(kStudyHabitMetaKey));
      final asked = await store.meta(kStudyHabitAskedMetaKey) != null;
      final tipFirst = await store.meta(kTreeTipSeenMetaKey) == null;
      return (habit: habit, asked: asked, tipFirst: tipFirst);
    } on Object catch (e, s) {
      reportCaught(e, s, reason: "while reading Today's habit and tip flags");
      return (habit: null, asked: true, tipFirst: false);
    }
  }

  /// Marks the first-run tip seen, so the next Today shows none. A failed write is reported
  /// (S4): the tip and the habit still show, and the next Today may show the tip again.
  Future<void> _markTipSeen(JpStore store) async {
    try {
      await store.putMeta(kTreeTipSeenMetaKey, '1');
    } on Object catch (e, s) {
      reportCaught(e, s, reason: "while marking Today's first-run tip seen");
    }
  }

  /// Saves the habit ask's answer: [habit], or none on Skip. Either way Today asks no more.
  /// A failed save is reported (S4). The ask stays hidden and the answer stays for this
  /// panel's life ([_habitAnswered]), and the next Today asks again.
  Future<void> _saveHabit(StudyHabit? habit) async {
    setState(() {
      _habitAnswered = true;
      _askHabit = false;
      if (habit != null) _habit = habit;
    });
    final store = _store;
    if (store == null) return;
    try {
      await saveStudyHabit(store, habit);
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while saving the study habit');
    }
  }

  /// Opens the Discuss with Mari list from the practice card, then reads the card again: the
  /// list's Discussed and the item pages it opens change the marks and may write answers.
  Future<void> _openDiscuss() async {
    await context.pushNamed<void>(DiscussListWidget.routeName);
    if (!mounted) return;
    await _resolve();
    if (mounted) widget.onDiscussReturn?.call();
  }

  /// The learner's goals, or none when they fail to load. The failure is reported (S4), and
  /// the card still shows the lesson.
  Future<GoalSnapshot> _loadGoals() async {
    try {
      return await widget.goals.load();
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goals for Tonight');
      return GoalSnapshot.empty;
    }
  }

  Future<void> _start() async {
    await openReviewSession(context,
        store: _store, catalog: _catalog, clock: widget.clock);
    if (!mounted) return;
    await _resolve();
  }

  /// Start on the Welcome back card: the session on the return plan. A session left with no
  /// answer leaves a return plan, so Welcome back stays passed for the rest of that day.
  Future<void> _startFromWelcome(int day) async {
    _passWelcome(day);
    await _start();
  }

  /// Marks Welcome back passed on [day] for the signed-in account.
  void _passWelcome(int day) => _welcomePassed = (uid: widget.uid(), day: day);

  /// Whether [launch] shows the Welcome back card in place of the Tonight card. A day the
  /// signed-in account passed shows the Tonight card. Another account's pass does not count.
  bool _welcomeBack(Launch? launch) =>
      launch != null &&
      launch.decision == LaunchDecision.welcomeBack &&
      launch.plan != null &&
      _welcomePassed != (uid: widget.uid(), day: launch.day);

  Future<void> _extra() async {
    final launch = _launch;
    final store = _store;
    final catalog = _catalog;
    if (_extraBusy || launch == null || store == null || catalog == null) {
      return;
    }
    setState(() => _extraBusy = true);
    try {
      final note = await openExtraPractice(context,
          launch: launch,
          store: store,
          catalog: catalog,
          goals: _goals,
          clock: widget.clock,
          lessons: _lessons);
      if (!mounted) return;
      if (note != null) {
        setState(() => _extraNote = note);
        return;
      }
      await _resolve();
    } catch (e, s) {
      // The card says the tap failed, and the report keeps a record of it (S4).
      reportCaught(e, s, reason: 'while building the extra practice');
      if (mounted) setState(() => _extraNote = extraPracticeErrorLine(e));
    } finally {
      if (mounted) setState(() => _extraBusy = false);
    }
  }

  /// Opens [lesson]'s session from the home lesson card, then reads the card again: the
  /// lesson's answers move the stage counts, and a finished first run moves the suggestion on.
  Future<void> _openLesson(Lesson lesson) async {
    await openLessonSession(context, lesson.id,
        store: _store,
        sheets: _home?.sheets,
        lookup: _catalog?.byId,
        clock: widget.clock);
    if (mounted) await _resolve();
  }

  /// Opens [lesson]'s sheet lesson page from All parts on the home lesson card, then reads the
  /// card again: the page's parts write answers too.
  Future<void> _openLessonPage(Lesson lesson) async {
    await openSheetLessonPage(context, lesson.id,
        store: _store,
        sheets: _home?.sheets,
        catalog: _catalog,
        clock: widget.clock);
    if (mounted) await _resolve();
  }

  /// Opens where the no-sheet line leads ([openNoSheetFromHome]), then reads the card again.
  Future<void> _openNoSheet() async {
    await openNoSheetFromHome(context,
        goals: widget.goals,
        store: _store,
        sheets: _home?.sheets,
        clock: widget.clock);
    if (mounted) await _resolve();
  }

  /// Opens the main goal's Little tree from Home, then reads the card again.
  Future<void> _openTree() async {
    await openTreeFromHome(context,
        goals: widget.goals,
        store: _store,
        sheets: _home?.sheets,
        clock: widget.clock);
    if (mounted) await _resolve();
  }

  /// Opens a milestone reminder's "I did it", then reads the goals again.
  Future<void> _afterReminder() async {
    if (mounted) await _resolve();
  }

  @override
  Widget build(BuildContext context) {
    final launch = _launch;
    final welcome = _welcomeBack(launch);
    // After a break, the Welcome back card stands in for the Tonight card until the learner
    // starts the return plan or picks Not now (D3, PIN-3), as the old home did. When the latest
    // refresh failed, the Tonight card shows its error line in place of the stale Welcome back
    // card (operator ruling, 2026-12-23).
    final Widget card = welcome && _error != null
        ? _tonightCard(launch: null)
        : welcome
            ? _welcomeBackCard(launch!)
            : _tonightCard(launch: launch);
    // The milestone reminders (Task 17) sit over the card, from the goals already loaded.
    final reminders =
        milestoneRemindersOf(_goals, localDay(widget.clock.now()));
    // The first-run tip sits on top, once (plan 2026-12-19-navigation-and-journeys, Task 14).
    // The habit ask sits under the cards, so Start stays the first loud object.
    final tip = _showTip;
    final ask = _askHabit;
    if (reminders.isEmpty && !tip && !ask) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tip) ...[
          TreeTermsTip(onDismiss: () => setState(() => _showTip = false)),
          const SizedBox(height: 12),
        ],
        if (reminders.isNotEmpty)
          MilestoneReminderCard(
            reminders: reminders,
            goals: widget.goals,
            store: _store,
            catalog: _catalog,
            clock: widget.clock,
            onClosed: _afterReminder,
          ),
        card,
        if (ask) ...[
          const SizedBox(height: 12),
          StudyHabitCard(onSave: (h) => unawaited(_saveHabit(h))),
        ],
      ],
    );
  }

  /// The Welcome back card on [launch]. While the Discuss with Mari list holds N marks, the
  /// same "Discuss with Mari (N)" link the practice card ends with sits under it, so the list
  /// stays 1 tap from Today (operator ruling 2026-12-24). At 0 it shows no link.
  Widget _welcomeBackCard(Launch launch) {
    final welcome = WelcomeBackWidget(
      key: ValueKey('welcome-${launch.day}'),
      launch: launch,
      store: _store,
      catalog: _catalog,
      clock: widget.clock,
      onStart: () => unawaited(_startFromWelcome(launch.day)),
      onLater: () => setState(() => _passWelcome(launch.day)),
    );
    if (_discuss <= 0) return welcome;
    final t = QuietRoomTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        welcome,
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: kTonightDiscussKey,
            onPressed: () => unawaited(_openDiscuss()),
            child: Text(discussCountLabel(_discuss),
                style: qrText(t,
                    size: 13, weight: FontWeight.w600, color: t.sage700)),
          ),
        ),
      ],
    );
  }

  /// The Tonight card on [launch]: the panel's launch, or null to show only [_error].
  Widget _tonightCard({required Launch? launch}) => TonightCard(
        launch: launch,
        error: _error,
        moved: _moved,
        onStart: _start,
        onExtra: _extra,
        extraBusy: _extraBusy,
        extraNote: _extraNote,
        courseEmpty: _catalog != null && courseIsEmpty(_catalog!),
        label: widget.label,
        title: widget.title,
        homeLesson: _home,
        homeLessonFailed: _homeLessonRead && _home == null,
        onOpenLesson: (l) => unawaited(_openLesson(l)),
        onOpenLessonPage: (l) => unawaited(_openLessonPage(l)),
        onOpenTree: () => unawaited(_openTree()),
        onOpenNoSheet: () => unawaited(_openNoSheet()),
        discussCount: _discuss,
        onOpenDiscuss: () => unawaited(_openDiscuss()),
        habit: _habit,
      );
}
