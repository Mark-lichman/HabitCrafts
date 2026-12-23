// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Japanese home. Signed out, the app opens on the login instead (plan 2026-11-30, Task 29),
// because the course loads from the signed-in account (Task 19). The home reads the course,
// the study record and the learner's goals (goal_source.dart).
//
// The home is Tonight (plan 2026-11-02, Task 27, D20; plan 2026-11-30, Task 11, End state 15).
// Quiet Room: one loud object, and on Tonight it is the daily practice card. The screen holds:
//   * the Tonight card ([TonightCard], tonight_card.dart, Task 25), shared with the signed-in
//     Today: the daily practice card with one card count, then its parts ("12 cards: 2 new
//     (4 cards), 5 practice, 3 surprise checks", [todaySectionsLine]), and Start or Resume, no
//     minutes.
//     On a finished day: "Done. Close the app." ([kDoneCloseApp]) with what the practice moved
//     on the goal ([lessonMovedOf]), and the Extra practice card ([openExtraPractice]). Under
//     them, the home lesson card (plan 2026-12-16-lessons-and-learning-tree, Task 13): the
//     oldest unfinished lesson ([readHomeLesson]) with its items, minutes and source, and
//     Choose another. A tap opens that lesson's session ([openLessonSession]). Under it, the
//     Your tree card while the course holds a sheet, with the course's items by stage and See
//     your tree;
//   * over the Tonight card, the milestone reminders of the learner's goals
//     (milestone_reminder.dart, plan 2026-11-30, Task 17), the same ones the signed-in Today
//     shows;
//   * the mastered count, the kept rate over the last [kKeptRateDays] days, and the habit line:
//     the study nights, counted from finished practices. No session dots (D6): they worked like
//     a streak;
//   * the core skills (core_skills.dart, plan 2026-11-30, Task 12): Words and Grammar as
//     Mastered and studied out of everything on the sheets, and Listening and Conversation at
//     a named level;
//   * quiet links: the conjugation, verb pair and number drills, the Discuss with Mari list
//     (discuss_list_widget.dart, plan 2026-11-06, Task 4, PIN-6) with its count, the
//     study record page, and Sign in to sync (the way into sign-in from this home, reached
//     by its named route, so the phone can join the synced record of plan 2026-11-19);
//   * a bottom nav of Today, Lessons (lessons_path_widget.dart) and Topics (topics_widget.dart).
// Search and the By use set live in Topics. The lesson numbers live in Lessons, so the home
// holds no number strip.
//
// The tabs switch with `go` under the app's router (`?tab=lessons`, `?tab=topics`), so the
// back stack never grows and each tab has a URL. Without a router (widget tests) the tab is
// local state.
//
// Before it builds, the screen resolves the launch (`onLaunch`, relaunch.dart, D9, PIN-9):
//   * firstLaunch: the seed confirmation (seed_confirm_widget.dart), then Today;
//   * welcomeBack: the Welcome back screen (welcome_back_widget.dart), then the session;
//   * today, resume and done: Today.
//
// The home is the app's home, so the OS keeps it warm overnight. The launch is resolved
// again when the app resumes on a later local day than the one it resolved, when a screen
// the home opened returns on a later day, and when the Today tab comes back on a later day:
// without that, a finished day's end card would stay up the next morning with no Start, and
// a return after a break would skip Welcome back. A resume behind a pushed screen waits for
// that screen to return, so a session under way across the 04:00 day change keeps its plan
// and tomorrow's is built after it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/flutter_flow/quiet_room.dart';
import '/components/pages/quiet_room_mastery/attempt.dart';
import '/components/pages/quiet_room_mastery/core_skills.dart';
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/lessons_path_widget.dart';
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/plan_builder.dart'
    show courseIsEmpty;
import '/components/pages/quiet_room_mastery/relaunch.dart';
import '/components/pages/quiet_room_mastery/review_page.dart';
import '/components/pages/quiet_room_mastery/seed_confirm_widget.dart';
import '/components/pages/quiet_room_mastery/tonight_card.dart';
import '/components/pages/quiet_room_mastery/topics_widget.dart';
import '/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/milestone_reminder.dart';
import '/quiet_room/lessons/lesson_builder.dart' show withOwnSheetItems;
import '/quiet_room/lessons/lesson_model.dart' show Lesson, LessonSheet;
import '/quiet_room/lessons/lesson_session_page.dart' show openLessonSession;
import '/quiet_room/report_caught.dart';
import 'jp_study_kit.dart';
import 'quiet_room_drills_widget.dart';

// The Tonight card's lines and constants moved to tonight_card.dart (Task 25). They stay
// reachable through this home, where its readers have always found them.
export '/components/pages/quiet_room_mastery/tonight_card.dart'
    show
        kLaunchFailureReason,
        kDoneCloseApp,
        kExtraPractice,
        kExtraPracticeAbout,
        kExtraPracticeStart,
        kExtraPracticeEmpty,
        kExtraPracticeCapSpent,
        kNothingDueToday,
        kTonightCourseEmpty,
        todaySectionsLine,
        cardsOf,
        answeredLine,
        LessonMoved,
        lessonMovedOf,
        movedLine,
        readyLine;

/// The route the Sign in to sync link opens: `QuietRoomLoginWidget.routeName`
/// (quiet_room_login_widget.dart), the Quiet Room sign-in with email, Google and, on iOS,
/// Apple. Named here, not imported, because that page pulls in
/// the auth and backend libraries, and an import from this home risks the web debug
/// build's import-cycle load error. test/discuss_test.dart pins the two names equal.
const kSignInRouteName = 'quietRoomLogin';

/// The days the kept rate looks back over, today included.
const int kKeptRateDays = 30;

/// The kept rate (A1): of the reviews of Mastered items in the window, the clear ones.
class KeptRate {
  const KeptRate({required this.kept, required this.reviews});

  final int kept;
  final int reviews;

  /// Null when the window holds no review of a Mastered item.
  double? get rate => reviews == 0 ? null : kept / reviews;
}

/// The kept rate over the [days] local days ending on [today], from the attempt log
/// [attempts]. Pure.
///
/// [attempts] may come in any order: the store returns row order, which after a sync is not
/// time order. The fold uses the canonical replay order ([canonicalAttempts]), so two devices
/// that hold the same attempts show the same rate.
///
/// Each item's attempts are replayed through the mastery rule (`masteryAfter`), so an attempt
/// counts exactly as the rule counts a kept review: a scored due answer, or one with the
/// legacy `Source.keepSharp` source (D18), not Say it and not early practice, on an item that
/// was Mastered before it. It is kept when it earns a credit: right, with no help. An item
/// [lookup] does not know is skipped.
KeptRate keptRateOf(List<Attempt> attempts, ItemLookup lookup, int today,
    {int days = kKeptRateDays}) {
  final states = <String, MasteryState>{};
  final from = today - days + 1;
  var kept = 0, reviews = 0;
  for (final a in canonicalAttempts(attempts)) {
    final item = lookup(a.itemId);
    if (item == null) continue;
    final before = states[a.itemId] ?? MasteryState.initial(a.itemId);
    final after = masteryAfter(before, a, item);
    states[a.itemId] = after;
    if (a.localDay < from || a.localDay > today) continue;
    reviews += after.keptReviews - before.keptReviews;
    kept += after.keptClear - before.keptClear;
  }
  return KeptRate(kept: kept, reviews: reviews);
}

/// The kept rate line: the share as a whole percent with its counts, or a plain line when
/// the window holds no review of a Mastered item.
String keptRateLine(KeptRate r) {
  final rate = r.rate;
  if (rate == null) {
    return 'Kept rate: no reviews of mastered items in the last $kKeptRateDays days';
  }
  return 'Kept rate ${(rate * 100).round()}% over $kKeptRateDays days '
      '· ${r.kept} of ${r.reviews}';
}

/// "12 mastered".
String masteredLine(int n) => '$n mastered';

/// The habit line: the study nights, a plain count with no window and no run of days.
String studyNightsLine(int n) => switch (n) {
      0 => 'No study nights yet',
      1 => '1 study night',
      _ => '$n study nights',
    };

/// What Tonight shows around the daily practice card, read from the store.
class HomeRecord {
  const HomeRecord(
      {required this.mastered,
      required this.kept,
      required this.studyNights,
      this.moved = const LessonMoved(),
      this.discuss = 0});

  final int mastered;
  final KeptRate kept;

  /// The Discuss marks on the list (PIN-6).
  final int discuss;

  /// The local days, up to today, whose daily practice finished: the `DayRecord` is completed.
  final int studyNights;

  /// What today's answers moved ([lessonMovedOf]).
  final LessonMoved moved;
}

/// Reads [HomeRecord] for [today] from [store], with [goals] for what moved. Writes nothing.
///
/// The study nights walk the local days from the first seed or answer to [today]: no practice
/// day predates both.
Future<HomeRecord> loadHomeRecord(JpStore store, ItemLookup lookup, int today,
    {GoalSnapshot goals = GoalSnapshot.empty}) async {
  final mastery = await store.allMastery();
  final mastered =
      mastery.values.where((m) => m.status == MasteryStatus.mastered).length;
  final attempts = await store.attempts();
  int? first;
  for (final s in await store.seeds()) {
    final d = localDay(s.atUtc);
    if (first == null || d < first) first = d;
  }
  for (final a in attempts) {
    if (first == null || a.localDay < first) first = a.localDay;
  }
  var nights = 0;
  for (var d = first ?? today + 1; d <= today; d++) {
    final record = await store.day(d);
    if (record != null && record.completed) nights++;
  }
  return HomeRecord(
    mastered: mastered,
    kept: keptRateOf(attempts, lookup, today),
    studyNights: nights,
    moved: lessonMovedOf(attempts, lookup, today, goals: goals),
    discuss: (await store.discussMarks()).length,
  );
}

/// The goals Tonight already loaded, handed to the launch so it loads them once.
class _Loaded extends GoalSource {
  const _Loaded(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// The home's three tabs.
enum HomeTab { today, lessons, topics }

/// The tab a `tab` query parameter names; Today for anything else.
HomeTab homeTabOf(String? name) => HomeTab.values
    .firstWhere((t) => t.name == name, orElse: () => HomeTab.today);

String homeTabLabel(HomeTab tab) => switch (tab) {
      HomeTab.today => 'Today',
      HomeTab.lessons => 'Lessons',
      HomeTab.topics => 'Topics',
    };

class QuietRoomJapaneseWidget extends StatefulWidget {
  const QuietRoomJapaneseWidget({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.tab = HomeTab.today,
    this.goals = const SharedGoalSource(),
  });

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog. Either way the items of the learner's own ready sheets
  /// follow (`withOwnSheetItems`).
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals: the daily practice and the extra practice draw from them, and the done
  /// card says what the practice moved on them. The default reads the signed-in learner's goal
  /// store, and none when signed out (D14).
  final GoalSource goals;

  /// The tab shown. Under the router it comes from the `tab` query parameter.
  final HomeTab tab;

  static String routeName = 'quietRoomJapanese';
  static String routePath = '/quietRoomJapanese';

  @override
  State<QuietRoomJapaneseWidget> createState() =>
      _QuietRoomJapaneseWidgetState();
}

class _QuietRoomJapaneseWidgetState extends State<QuietRoomJapaneseWidget>
    with WidgetsBindingObserver {
  JpStore? _store;

  /// The course catalog, loaded once.
  ItemCatalog? _courseCatalog;

  /// [_courseCatalog] with the items of the learner's own ready sheets, per launch.
  ItemCatalog? _catalog;
  Launch? _launch;
  Object? _launchError;
  HomeRecord? _record;

  /// The core skills, or null when they failed to load (the failure is reported).
  CoreSkills? _skills;
  GoalSnapshot _goals = GoalSnapshot.empty;

  /// The lessons the launch built the day's plan with; extra practice uses them too.
  List<LessonSheet>? _lessons;

  /// The home lesson card's lessons, or null when they did not load ([_homeLessonRead]).
  HomeLesson? _home;

  /// The home lesson was read, so a null [_home] means it failed.
  bool _homeLessonRead = false;
  late HomeTab _tab = widget.tab;

  /// Extra practice is being built or is open, so a second tap does nothing.
  bool _extraBusy = false;

  /// The last Extra practice tap found nothing to practice.
  String? _extraNote;

  /// "Not now" on Welcome back: the home for the rest of this visit.
  bool _pastWelcome = false;

  /// Only the latest launch resolution lands (a return from the session or a resume on a
  /// new day can overlap one).
  int _launchRun = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _relaunch();
  }

  @override
  void didUpdateWidget(QuietRoomJapaneseWidget old) {
    super.didUpdateWidget(old);
    // The build that follows shows the new tab, so no setState here.
    if (old.tab != widget.tab) {
      _tab = widget.tab;
      _refreshToday();
    }
  }

  /// A warm app resumed on a later local day resolves the launch again, so the home never
  /// keeps yesterday's card. Only resumed counts: inactive and hidden come with a
  /// permission dialog or the notification shade, and paused shows nothing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Behind a pushed screen the home waits: `_open`, `_openDiscuss`, `_openRecord`,
    // `_openLesson` and `_openTree` read Today again, and `_startSession` resolves the launch
    // again, when that screen returns, after its answers are in.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _relaunchIfNewDay();
  }

  /// Resolves the launch again when the local day moved past the one it resolved. Welcome
  /// back may show again on the new day, so "Not now" is forgotten with the old day.
  void _relaunchIfNewDay() {
    final launch = _launch;
    if (launch == null || localDay(widget.clock.now()) == launch.day) return;
    _pastWelcome = false;
    _relaunch();
  }

  /// Resolves today's launch, then reads the record Today shows. Writes only today's
  /// `DayRecord`, through `onLaunch`.
  Future<void> _relaunch() async {
    final run = ++_launchRun;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final course =
          _courseCatalog ??= widget.catalog ?? await ItemCatalog.load();
      final goals = await _loadGoals();
      final lessons = await launchLessons();
      // The items of the learner's own ready sheets join, so the plan, the fold and the home
      // lesson card know them (ownSheetItems, lesson_builder.dart).
      final catalog = _catalog = withOwnSheetItems(course, lessons);
      final launch = await onLaunch(widget.clock.now(), store, catalog,
          LaunchSettings(goals: _Loaded(goals), lessons: lessons));
      final record =
          await loadHomeRecord(store, catalog.byId, launch.day, goals: goals);
      final skills = await _loadSkills(store, catalog, goals);
      final home = await readHomeLesson(store, lessons, catalog.byId);
      if (mounted && run == _launchRun) {
        setState(() {
          _launch = launch;
          _record = record;
          _skills = skills;
          _goals = goals;
          _lessons = lessons;
          _home = home;
          _homeLessonRead = true;
          _extraNote = null;
          _launchError = null;
        });
      }
    } catch (e, st) {
      // The screen shows the failure, and the report keeps a record of it (S4).
      reportCaught(e, st, reason: kLaunchFailureReason);
      if (mounted && run == _launchRun) setState(() => _launchError = e);
    }
  }

  /// The learner's goals, or none when they fail to load. The failure is reported (S4), and
  /// Tonight still shows the daily practice.
  Future<GoalSnapshot> _loadGoals() async {
    try {
      return await widget.goals.load();
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goals for Tonight');
      return GoalSnapshot.empty;
    }
  }

  /// The core skills, or null when they fail to load. The failure is reported (S4), and
  /// Tonight still shows the daily practice.
  Future<CoreSkills?> _loadSkills(
      JpStore store, ItemCatalog catalog, GoalSnapshot goals) async {
    try {
      return await loadCoreSkills(store, catalog, goals: goals);
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while loading the core skills for Tonight');
      return null;
    }
  }

  Future<void> _startSession() async {
    await openReviewSession(context,
        store: _store, catalog: _catalog, clock: widget.clock);
    if (!mounted) return;
    _pastWelcome = true;
    await _relaunch();
  }

  /// Opens an extra practice for today over the home ([openExtraPractice]), then reads Tonight
  /// again. An empty plan opens nothing and says why, and so does a failed build (#322).
  Future<void> _startExtra() async {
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
      _refreshToday();
    } catch (e, s) {
      reportCaught(e, s, reason: 'while building the extra practice');
      if (mounted) setState(() => _extraNote = extraPracticeErrorLine(e));
    } finally {
      if (mounted) setState(() => _extraBusy = false);
    }
  }

  /// Opens [lesson]'s session from the home lesson card (Task 13), then reads Today again:
  /// the lesson's answers move the tree, and a finished first run moves the suggestion on.
  Future<void> _openLesson(Lesson lesson) async {
    await openLessonSession(context, lesson.id,
        store: _store,
        sheets: _home?.sheets,
        lookup: _catalog?.byId,
        clock: widget.clock);
    if (!mounted) return;
    _refreshToday();
  }

  /// Opens Your tree from the home lesson card, then reads Today again.
  Future<void> _openTree() async {
    await openYourTreeFromHome(context,
        store: _store,
        sheets: _home?.sheets,
        lookup: _catalog?.byId,
        clock: widget.clock);
    if (!mounted) return;
    _refreshToday();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Opens a quiet link's screen (a drill or Sign in), then reads Today again: the day may
  /// have moved while that screen was up, and a drill writes attempts the moved line counts.
  Future<void> _open(String route,
      [Map<String, dynamic> params = const {}]) async {
    await context.pushNamed(route, queryParameters: params);
    if (!mounted) return;
    _refreshToday();
  }

  /// Opens the Discuss with Mari list, then reads Today again, so the link's count shows
  /// the marks cleared or set while the list was up.
  Future<void> _openDiscuss() async {
    await context.pushNamed(DiscussListWidget.routeName);
    if (!mounted) return;
    _refreshToday();
  }

  /// Opens the study record page, then reads Today again: its item pages set and clear
  /// Discuss marks, and its Import replaces them, so the link's count would lag otherwise.
  Future<void> _openRecord() async {
    await context.pushNamed(MasteryDebugWidget.routeName);
    if (!mounted) return;
    _refreshToday();
  }

  /// A tap on a tab: `go` under the router, so the URL names the tab and the stack stays
  /// flat; local state without one.
  ///
  /// The `go` keeps the path the home is already on. nav.dart serves this home by its
  /// named route at [QuietRoomJapaneseWidget.routePath] (`/` and `/homePage` open the
  /// login or Today, plan 2026-11-30, Task 29), and go_router keys a page by its matched
  /// path, so the same path with a new `tab` updates this State through
  /// `didUpdateWidget`. A `goNamed` from another path would build a second page, drop this
  /// State with its `_pastWelcome`, and ask Welcome back again after Not now.
  ///
  /// The location comes from the router, not `GoRouterState.of`, so a home built outside
  /// go_router's State registry does not throw. Off the named path, the `go` lands on `/`.
  void _selectTab(HomeTab tab) {
    if (tab == _tab) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final here = router.routeInformationProvider.value.uri;
      final path =
          here.path == QuietRoomJapaneseWidget.routePath ? here.path : '/';
      context.go(Uri(
        path: path,
        queryParameters: tab == HomeTab.today ? null : {'tab': tab.name},
      ).toString());
      return;
    }
    setState(() => _tab = tab);
    _refreshToday();
  }

  /// Today again: the day may have moved while another tab was up, and the record may have,
  /// through a practice run from Lessons or Topics. `onLaunch` keeps a stored plan, so a
  /// same-day refresh builds no second plan.
  void _refreshToday() {
    final launch = _launch;
    if (_tab != HomeTab.today || launch == null) return;
    if (localDay(widget.clock.now()) != launch.day) {
      _relaunchIfNewDay();
    } else {
      _relaunch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final launch = _launch;
    if (launch == null && _launchError == null) {
      return QrStudyScaffold(
          showBack: false, child: qrLoadingOr(context, null, ''));
    }
    if (launch?.decision == LaunchDecision.firstLaunch) {
      return SeedConfirmWidget(
        store: _store,
        catalog: _catalog,
        clock: widget.clock,
        onSeeded: _relaunch,
      );
    }
    if (launch?.decision == LaunchDecision.welcomeBack && !_pastWelcome) {
      return WelcomeBackWidget(
        key: ValueKey('welcome-${launch!.day}'),
        launch: launch,
        store: _store,
        catalog: _catalog,
        clock: widget.clock,
        onStart: _startSession,
        onLater: () => setState(() => _pastWelcome = true),
      );
    }
    final t = QuietRoomTokens.of(context);
    final Widget body = switch (_tab) {
      HomeTab.today => QrStudyScaffold(showBack: false, child: _today(t)),
      HomeTab.lessons => LessonsPathWidget(
          key: const ValueKey('home-lessons'),
          store: widget.store,
          catalog: widget.catalog,
          clock: widget.clock,
          showBack: false,
        ),
      HomeTab.topics => QuietRoomTopicsWidget(
          key: const ValueKey('home-topics'),
          store: widget.store,
          catalog: widget.catalog,
          clock: widget.clock,
          showBack: false,
        ),
    };
    return Scaffold(
      backgroundColor: t.canvas,
      body: Column(children: [
        Expanded(child: body),
        _bottomNav(t),
      ]),
    );
  }

  Widget _today(QuietRoomTokens t) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        children: [
          Text('日本語', style: qrTitle(t, size: 30)),
          const SizedBox(height: 16),
          // The milestone reminders (Task 17): the key phrase the day before a small goal's
          // milestone, "Did it happen?" on the day. The signed-in Today shows the same ones.
          MilestoneReminderCard(
            reminders:
                milestoneRemindersOf(_goals, localDay(widget.clock.now())),
            goals: widget.goals,
            store: _store,
            catalog: _catalog,
            clock: widget.clock,
            onClosed: _relaunch,
          ),
          // The practice card, on a finished day the Extra practice card, then the home
          // lesson card: the shared Tonight card, the same pair the signed-in Today shows
          // (Task 25; plan 2026-12-16-lessons-and-learning-tree, Task 13).
          TonightCard(
            launch: _launch,
            error: _launchError,
            moved: _record?.moved,
            onStart: _startSession,
            onExtra: _startExtra,
            extraBusy: _extraBusy,
            extraNote: _extraNote,
            courseEmpty: _catalog != null && courseIsEmpty(_catalog!),
            homeLesson: _home,
            homeLessonFailed: _homeLessonRead && _home == null,
            onOpenLesson: (l) => unawaited(_openLesson(l)),
            onOpenTree: () => unawaited(_openTree()),
          ),
          const SizedBox(height: 18),
          if (_record != null) ..._recordLines(t, _record!),
          if (_skills != null) ...[
            const SizedBox(height: 14),
            CoreSkillsPanel(skills: _skills!),
          ],
          const SizedBox(height: 18),
          _quietLinks(t),
        ],
      );

  /// The mastered count, the kept rate and the habit line: quiet lines under the cards. The
  /// habit line is a plain count of study nights, never a run of days: no session dots (D6).
  List<Widget> _recordLines(QuietRoomTokens t, HomeRecord r) => [
        Text(masteredLine(r.mastered),
            key: const ValueKey('home-mastered'),
            style: qrText(t,
                size: 15, weight: FontWeight.w600, color: t.inkStrong)),
        const SizedBox(height: 4),
        Text(keptRateLine(r.kept),
            key: const ValueKey('home-kept'),
            style: qrText(t, size: 13, color: t.inkMuted)),
        const SizedBox(height: 4),
        Text(studyNightsLine(r.studyNights),
            key: const ValueKey('home-nights'),
            style: qrText(t, size: 13, color: t.inkMuted)),
      ];

  /// The drills, the Discuss with Mari list and the study record debug page (Task 13): plain
  /// text links, last.
  Widget _quietLinks(QuietRoomTokens t) {
    Widget link(String label, VoidCallback onTap) => TextButton(
          onPressed: onTap,
          child: Text(label, style: qrText(t, size: 12.5, color: t.inkSubtle)),
        );
    return Center(
      child: Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
        link(
            'Conjugation',
            () => _open(
                QuietRoomDrillsWidget.routeName, {'mode': 'conjugation'})),
        link('Verb pairs',
            () => _open(QuietRoomDrillsWidget.routeName, {'mode': 'pairs'})),
        link(
            'Numbers and counters',
            () =>
                _open(QuietRoomDrillsWidget.routeName, {'mode': 'reference'})),
        link(discussLinkLabel(_record?.discuss ?? 0), _openDiscuss),
        link('Study record', _openRecord),
        link(
            'Sign in to sync',
            () => _open(
                kSignInRouteName, {'next': QuietRoomJapaneseWidget.routeName})),
      ]),
    );
  }

  Widget _bottomNav(QuietRoomTokens t) => Container(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border(top: BorderSide(color: t.border, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(t, HomeTab.today, Icons.home_outlined),
                _navItem(t, HomeTab.lessons, Icons.menu_book_outlined),
                _navItem(t, HomeTab.topics, Icons.search),
              ],
            ),
          ),
        ),
      );

  Widget _navItem(QuietRoomTokens t, HomeTab tab, IconData icon) {
    final active = tab == _tab;
    final c = active ? t.ink : t.inkMuted;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        key: ValueKey('tab-${tab.name}'),
        onTap: () => _selectTab(tab),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
              minWidth: QuietRoomMetrics.targetMin,
              minHeight: QuietRoomMetrics.targetMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: c),
                const SizedBox(height: 3),
                Text(homeTabLabel(tab),
                    style: qrText(t,
                        size: 11,
                        weight: active ? FontWeight.w600 : FontWeight.w500,
                        color: c)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
