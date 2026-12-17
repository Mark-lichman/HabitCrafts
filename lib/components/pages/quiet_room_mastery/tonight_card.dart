// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Tonight card (plan 2026-11-30, Task 11, End state 15; Task 25): the one card both
// entries to the daily lesson show.
//   * the Japanese home (quiet_room_japanese_widget.dart), at its named route, shows it as its
//     lesson card. Signed out, the app opens on the login instead (Task 29), because the course
//     loads from the account;
//   * the signed-in Today (quiet_room_today_widget.dart) shows it as its Daily lesson card,
//     through [TonightPanel]. Signed in, nav.dart serves Today at `/` and `/homePage`, not the
//     Japanese home, so without it a signed-in learner never saw the card count, the done
//     state or Extra practice.
//
// The card holds:
//   * the lesson card: one card count, then its parts ("12 cards: 2 new (4 cards), 5
//     practice, 3 surprise checks", [todaySectionsLine]; one part names the count once, "4
//     cards: 2 new items to learn"), and Start or Resume. No minutes.
//     On a finished day: "Done. Close the app." ([kDoneCloseApp]) and what the lesson moved
//     on the goal ([lessonMovedOf]). A day whose plan held nothing is never done (#322): the
//     card says the course is empty ([kTonightCourseEmpty]) or that nothing is due
//     ([kNothingDueToday]). Before the first seed, the card says the pace
//     ([kTodayPaceLine], onboarding plan 2026-12-11, Task 16, #328);
//   * on a finished day, the Extra practice card: a session on an extra plan
//     (`buildPlan(extra: true)`, [openExtraPractice]), New and Practice only, in the formats
//     not earned today. It writes its answers and leaves the day's record to the daily lesson
//     (session_widget.dart). A tap that opens nothing says why ([extraPracticeEmptyLine]).
//
// [TonightCard] only draws: the screen that shows it resolves the launch and hands it the
// launch, what moved and the two taps. The Japanese home resolves its own launch, because the
// seed confirmation and Welcome back replace the whole home. [TonightPanel] resolves the launch
// for a screen that has no other use for it, and opens the Review session for Start, which
// shows the seed confirmation itself on a first launch.
//
// Over the card, [TonightPanel] shows the milestone reminders of the goals it loaded (Task 17,
// milestone_reminder.dart): the key phrase the day before a milestone, "Did it happen?" on the
// day. The Japanese home shows the same reminders over its own card.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart'
    show CourseNoMaterial, CourseUnavailable, kPickMaterialLine;
import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/milestone_reminder.dart';
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet;
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'mastery_rule.dart';
import 'plan_builder.dart';
import 'relaunch.dart';
import 'review_page.dart' show QrLoudButton, openReviewSession;
import 'session_widget.dart' show SessionWidget;

/// The reason a failed launch of the lesson card is reported with.
const kLaunchFailureReason = "resolving today's launch";

/// The lesson card's label on the Japanese home.
const String kTonightLabel = 'TONIGHT';

/// The lesson card's line when the course cannot load (plan 2026-11-30, Task 29, #306). The
/// card says it in plain words, never the [CourseUnavailable] type name.
const String kTonightCourseUnavailable = "Could not load today's plan: your "
    'course did not load. Check that you are signed in and online, then open the app again.';

/// The lesson card's title on a finished day (plan 2026-11-30, Task 11).
const String kDoneCloseApp = 'Done. Close the app.';

/// The lesson card's line on a day whose plan holds nothing. Such a day is never shown done
/// (#322): there was nothing to finish.
const String kNothingDueToday = 'Nothing is due today.';

/// The lesson card's line when the course loaded but holds nothing to ask (#322).
const String kTonightCourseEmpty =
    'Your course has no lessons to study yet, so there is no lesson today.';

/// The pace of the daily lesson (onboarding plan 2026-12-11, Task 16, #328): the new items it
/// teaches a day ([kTeachPerDay], plan_builder.dart), and how to add more. The first lesson
/// step of onboarding shows it too (onboarding/first_day_step.dart).
const String kTodayPaceLine =
    '$kTeachPerDay new items a day. Mark a lesson Studied to add its words.';

/// The lesson card's line before the first seed, Today's first-run line: the pace
/// ([kTodayPaceLine]). Start opens the seed confirmation. Only [TonightPanel] shows it: the
/// Japanese home opens the seed confirmation in its place.
const String kTonightFirstLaunch = kTodayPaceLine;

/// The Extra practice card (plan 2026-11-30, Task 11; Daily lesson rule 7).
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

/// The lesson card's hero line: one card count, then its parts in session order, "12 cards:
/// 2 new (4 cards), 5 practice, 3 surprise checks" (plan 2026-11-30, Task 11, End state 15).
/// A new item not on a studied lesson opens with a teach card, then a pick, so it is two
/// cards; the new part names its cards when they differ from its items. Keep is named
/// surprise checks: its Mastered items resurface as surprises too. The parts add up to the
/// count. A stored stretch from before the daily lesson adds nothing: it is no card of the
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

/// The cards [entries] show: one each, and one more for an entry that opens with a teach card.
int cardsOf(Iterable<QueueEntry> entries) =>
    entries.length + entries.where((e) => e.teach).length;

/// The resume line under the hero line, in cards like it: the cards of the entries before
/// [position] out of the cards of the whole plan, "3 of 12 answered".
String answeredLine(DayPlan plan, int position) =>
    '${cardsOf(plan.entries.take(position))} of ${cardsOf(plan.entries)} answered';

/// What the day's lesson moved, for the done card (plan 2026-11-30, Task 11; Daily lesson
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
      MasteryStatus.waiting ||
      MasteryStatus.mastered ||
      MasteryStatus.shaky =>
        true,
      _ => false,
    };

/// What [today]'s answers moved, from the attempt log [attempts]. Pure.
///
/// Each item's attempts are replayed through the mastery rule (`masteryAfter`) in the
/// canonical replay order ([canonicalAttempts]), as the kept rate does, so two devices that
/// hold the same attempts show the same counts. Only attempts on or before [today] count. With
/// an open small goal in [goals], only its items count, and a small goal that is ready now and
/// was not before today's first answer is named. An item [lookup] does not know is skipped.
LessonMoved lessonMovedOf(List<Attempt> attempts, ItemLookup lookup, int today,
    {GoalSnapshot goals = GoalSnapshot.empty}) {
  final open = goals.openSmallGoals();
  final onGoal = open.isNotEmpty;
  final goalItems = {for (final s in open) ...s.itemIds};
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
  return LessonMoved(
    onGoal: onGoal,
    leftLearning: left,
    checksPassed: checks,
    mastered: mastered,
    ready: [
      for (final s in open)
        if (skillStatus(s, all, leftLearning: (id) => _pastLearning(now[id])) ==
                SkillStatus.ready &&
            skillStatus(s, all,
                    leftLearning: (id) => _pastLearning(morning[id])) !=
                SkillStatus.ready)
          s.canDo,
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

/// Builds an extra practice for [launch]'s day (plan_builder.dart, `extra: true`) and opens it
/// on a session over [context], and completes when the session closes, with null. When the
/// plan is empty nothing opens, and it returns the line that says why
/// ([extraPracticeEmptyLine]). The plan is never stored: the day's record keeps the daily
/// lesson. [lessons] is the course cut into lessons ([launchLessons]), the same the launch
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

/// The Tonight card: the lesson card, and on a finished day the Extra practice card under it.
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
  });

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

  /// The small label on top of the lesson card.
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
        ],
      ),
    );
  }

  /// A finished day with a plan that held something. A day whose plan held nothing is never
  /// done (#322): its card says why it is empty instead.
  bool get _done {
    final launch = this.launch;
    return launch?.decision == LaunchDecision.done &&
        (launch!.plan?.entries.isNotEmpty ?? false);
  }

  /// The lesson card (Task 20; plan 2026-11-30, Task 11): the card count and its parts and
  /// Start or Resume, or the done state with what the lesson moved.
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
    Widget card(List<Widget> body) => QrCard(
          key: const ValueKey('today-card'),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [...head, ...body]),
        );
    if (launch == null && error == null) {
      return card([
        Text("Loading tonight's lesson.",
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
        Text(
            queue.isNotEmpty
                ? queue
                : courseEmpty
                    ? kTonightCourseEmpty
                    : kNothingDueToday,
            style: qrText(t,
                size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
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

  /// The Extra practice card, on a finished day only (Daily lesson rule 7). Its Start is the
  /// one loud object then: the lesson card has none.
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

/// The [TonightCard] for a screen with no other use for the launch: the signed-in Today. It
/// resolves today's launch (`onLaunch`, which writes only today's `DayRecord`), reads what
/// the lesson moved, opens the Review session for Start and the extra practice for its card,
/// and reads both again when they close. A warm app resumed on a later local day resolves the
/// launch again, so the card never keeps yesterday's done state. A screen that pushes another
/// screen that writes attempts calls [TonightPanelState.refresh] when that screen returns.
class TonightPanel extends StatefulWidget {
  const TonightPanel({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
    this.label = kTonightLabel,
    this.title,
  });

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals: the daily lesson and the extra practice draw from them, and the done
  /// card says what the lesson moved on them. The default reads the signed-in learner's goals.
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
  ItemCatalog? _catalog;
  Launch? _launch;
  Object? _error;
  LessonMoved? _moved;
  GoalSnapshot _goals = GoalSnapshot.empty;

  /// The lessons the launch built the day's plan with; extra practice uses them too.
  List<LessonSheet>? _lessons;
  bool _extraBusy = false;
  String? _extraNote;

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
      final catalog = _catalog ??= widget.catalog ?? await ItemCatalog.load();
      final goals = await _loadGoals();
      final lessons = await launchLessons();
      final launch = await onLaunch(widget.clock.now(), store, catalog,
          LaunchSettings(goals: _Loaded(goals), lessons: lessons));
      final moved = launch.decision == LaunchDecision.firstLaunch
          ? null
          : lessonMovedOf(await store.attempts(), catalog.byId, launch.day,
              goals: goals);
      if (mounted && run == _run) {
        setState(() {
          _launch = launch;
          _moved = moved;
          _goals = goals;
          _lessons = lessons;
          _extraNote = null;
          _error = null;
        });
      }
    } catch (e, st) {
      // The card shows the failure, and the report keeps a record of it (S4).
      reportCaught(e, st, reason: kLaunchFailureReason);
      if (mounted && run == _run) setState(() => _error = e);
    }
  }

  /// Resolves the launch and reads what the lesson moved again, as after Start. The quiet
  /// links on Today call it when a drill, the Discuss list or the Study record returns.
  Future<void> refresh() => _resolve();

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

  /// Opens a milestone reminder's "I did it", then reads the goals again.
  Future<void> _afterReminder() async {
    if (mounted) await _resolve();
  }

  @override
  Widget build(BuildContext context) {
    final card = TonightCard(
      launch: _launch,
      error: _error,
      moved: _moved,
      onStart: _start,
      onExtra: _extra,
      extraBusy: _extraBusy,
      extraNote: _extraNote,
      courseEmpty: _catalog != null && courseIsEmpty(_catalog!),
      label: widget.label,
      title: widget.title,
    );
    // The milestone reminders (Task 17) sit over the card, from the goals already loaded.
    final reminders =
        milestoneRemindersOf(_goals, localDay(widget.clock.now()));
    if (reminders.isEmpty) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MilestoneReminderCard(
          reminders: reminders,
          goals: widget.goals,
          store: _store,
          catalog: _catalog,
          clock: widget.clock,
          onClosed: _afterReminder,
        ),
        card,
      ],
    );
  }
}
