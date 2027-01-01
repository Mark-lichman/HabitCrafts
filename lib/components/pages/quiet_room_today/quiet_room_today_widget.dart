// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Quiet Room Today screen, built to the Today board of the target design canvas (plan
// 2026-12-06 design update, Task 1). Top to bottom: the wordmark, the greeting, the MAIN QUEST
// card, the Daily practice card, the tools row, and the shared Quiet Room nav bar
// ([QuietRoomNavBar], quiet_room_nav_bar.dart) pinned at the bottom.
//
// The habit card, "Add a habit" and the 14-day dots are retired (PIN-2), so Today reads no
// `habits` documents. The Daily practice card's panel asks the study habit once and keeps it
// in the study store (study_habit.dart, plan 2026-12-19-navigation-and-journeys, Task 14).
// The MAIN QUEST card ([MainQuestCard]) shows the short-term goal in progress
// ([shortTermGoalOf]), never the north star it supports (operator ruling 1, 2026-12-13; plan
// 2026-12-11 onboarding, Task 23): its name, its skills done ("2 of 7 skills done"), and the
// first skill ready for "I did it" when one is. A can-do is a full sentence, so that line reads
// "Ready: I can order food." ([readyLine]), the Daily practice card's done-card line. A tap opens
// that goal's own tree (`/quietRoomGoalTree?goal=<id>`). With no big goal it reads "Set
// your first goal" and opens the big goal setup. With goals but none active it opens All goals.
// The card listens to the live goals (`listenToGoals`, goal_source.dart, plan 2026-12-09, Task
// 2) and reloads when a goal changes, so a goal saved on the web shows on an open phone.
//
// The DAILY PRACTICE card ([DailyPracticeCard]) is the Tonight card (TonightPanel,
// tonight_card.dart, plan 2026-11-30, Task 25): one card count and its parts with Start or
// Resume, which opens the Japanese Review session (`openReviewSession`, plan 2026-11-02, Task
// 27, D20); on a finished day "Done. Close the app." with what the practice moved, and the Extra
// practice card. After a break the panel shows the Welcome back card in its place (plan
// 2026-12-19-navigation-and-journeys, Task 3). Signed in, nav.dart serves this screen, and the
// old Japanese home is deleted, so the card is the learner's only view of daily practice. It
// never opens a fixed vocabulary lesson. Under it the same panel shows the home lesson card
// (plan 2026-12-16-lessons-and-learning-tree, Task 13): the oldest unfinished lesson with its
// items, minutes and source and Choose another, and a tap opens that lesson's session. Under the
// lesson card, the Little tree card while the course holds a sheet shows the course's items by
// stage and See your Little tree.
//
// Under the Daily practice card sits the tools row ([kTodayPracticeTools], plan
// 2026-12-26-two-trees-and-design-gaps, Task 3.2, #640): Conjugation, Verb pairs, Numbers and
// counters and Discuss with Mari, each one tap from Today. A tool's return reads the practice
// card and the MAIN QUEST card again. The Study record opens from Progress only. The practice
// card keeps its own Discuss rule: while the Discuss list holds N marks it shows "Discuss with
// Mari (N)" (tonight_card.dart), and at 0 nothing. Neither card waits on the other: the Daily
// practice card shows while the goals load.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/auth/firebase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/quiet_room.dart';
import '/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart'
    show QuietRoomDrillsWidget;
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget, kDiscussWithMari;
import '/components/pages/quiet_room_mastery/item_catalog.dart'
    show ItemCatalog;
import '/components/pages/quiet_room_mastery/jp_store.dart' show JpStore;
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart'
    show Clock, SystemClock;
import '/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightPanel, TonightPanelState, readyLine;
import '/quiet_room/goals/all_goals_widget.dart' show AllGoalsWidget;
import '/quiet_room/goals/big_goal_widget.dart' show BigGoalWidget;
import '/quiet_room/goals/goal_model.dart' show MergedWords, SkillStatus;
import '/quiet_room/goals/goal_source.dart'
    show GoalSnapshot, GoalSource, SharedGoalSource, listenToGoals;
import '/quiet_room/goals/goal_tree_widget.dart'
    show
        GoalTree,
        GoalTreeWidget,
        crownLine,
        goalTreeOf,
        kSetFirstGoalLine,
        shortTermGoalOf;
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';

/// The key of Today's tools row.
const ValueKey<String> kTodayPracticeToolsKey =
    ValueKey('today-practice-tools');

/// One tool on Today's tools row: its button's label, and the route and query it opens.
typedef TodayPracticeTool = ({
  String label,
  String route,
  Map<String, String> params,
});

/// The tools on Today's row, in the order it shows them: the Conjugation, Verb pairs and
/// Numbers and counters drills, then the Discuss with Mari list (#640).
final List<TodayPracticeTool> kTodayPracticeTools = [
  (
    label: 'Conjugation',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'conjugation'},
  ),
  (
    label: 'Verb pairs',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'pairs'},
  ),
  (
    label: 'Numbers and counters',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'reference'},
  ),
  (
    label: kDiscussWithMari,
    route: DiscussListWidget.routeName,
    params: const {},
  ),
];

class QuietRoomTodayWidget extends StatefulWidget {
  const QuietRoomTodayWidget({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
  });

  /// The Japanese record the Daily practice card and the MAIN QUEST card read. Null uses the
  /// app's shared store.
  final JpStore? store;

  /// Null loads the shipped catalog, or none for an account with no course
  /// ([ItemCatalog.loadOrNoCourse]). Either way the items of the learner's own ready sheets
  /// follow (`withOwnSheetItems`, in the panel).
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals, for the MAIN QUEST card and the Daily practice card. The default
  /// reads the signed-in learner's goals.
  final GoalSource goals;

  static String routeName = 'quietRoomToday';
  static String routePath = '/quietRoomToday';

  @override
  State<QuietRoomTodayWidget> createState() => _QuietRoomTodayWidgetState();
}

class _QuietRoomTodayWidgetState extends State<QuietRoomTodayWidget> {
  /// The MAIN QUEST card, read again when a screen it opened returns.
  final _quest = GlobalKey<_MainQuestCardState>();

  /// The Daily practice card's panel, read again when a tool it does not own returns.
  final _panel = GlobalKey<TonightPanelState>();

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);

    return Scaffold(
      backgroundColor: t.canvas,
      bottomNavigationBar: const QuietRoomNavBar(current: QuietRoomTab.today),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _wordmark(t),
                  const SizedBox(height: 18),
                  _greeting(t),
                  const SizedBox(height: 18),
                  MainQuestCard(
                    key: _quest,
                    goals: widget.goals,
                    store: widget.store,
                  ),
                  const SizedBox(height: 9),
                  _dailyPractice(),
                  const SizedBox(height: 12),
                  _tools(t),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The Daily practice card. Its key keeps the card's resolved launch when the cards around it
  /// rebuild.
  Widget _dailyPractice() => DailyPracticeCard(
        key: const ValueKey('daily-practice'),
        store: widget.store,
        catalog: widget.catalog,
        clock: widget.clock,
        goals: widget.goals,
        panelKey: _panel,
        onDiscussReturn: () => _quest.currentState?.refresh(),
      );

  /// The tools row: the three drills and the Discuss with Mari list, each one tap from Today.
  Widget _tools(QuietRoomTokens t) => Wrap(
        key: kTodayPracticeToolsKey,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tool in kTodayPracticeTools) _toolButton(t, tool),
        ],
      );

  Widget _toolButton(QuietRoomTokens t, TodayPracticeTool tool) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => unawaited(_openTool(tool)),
          child: Container(
            constraints:
                const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(tool.label,
                style: GoogleFonts.schibstedGrotesk(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: t.inkStrong)),
          ),
        ),
      );

  /// Opens [tool], then reads the Daily practice card and the MAIN QUEST card again: a drill
  /// writes self-graded marks, and the Discuss list changes the marks and may write answers.
  Future<void> _openTool(TodayPracticeTool tool) async {
    await context.pushNamed(tool.route, queryParameters: tool.params);
    if (!mounted) return;
    await _panel.currentState?.refresh();
    if (mounted) _quest.currentState?.refresh();
  }

  Widget _wordmark(QuietRoomTokens t) => Row(
        children: [
          // The wordmark text sits right beside it, so the image itself is decorative.
          ExcludeSemantics(
            child: Image.asset('assets/images/Habit_Craft_Logo_File-06.png',
                width: 30, height: 30, fit: BoxFit.contain),
          ),
          const SizedBox(width: 7),
          Text(
            'HabitCrafts',
            style: GoogleFonts.fraunces(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 14 * -0.005,
              color: t.inkMuted,
            ),
          ),
        ],
      );

  Widget _greeting(QuietRoomTokens t) {
    final hour = widget.clock.now().hour;
    final part = hour < 12 ? 'morning' : (hour < 18 ? 'afternoon' : 'evening');
    final name = (currentUserDisplayName).split(' ').first;
    return Text(
      name.isEmpty ? 'Good $part' : 'Good $part, $name',
      style: GoogleFonts.fraunces(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        letterSpacing: 26 * -0.015,
        height: 1.15,
        color: t.inkStrong,
      ),
    );
  }
}

/// What the MAIN QUEST card shows: the short-term goal's tree, or why there is none.
class _Quest {
  const _Quest({this.treeOf, this.anyGoal = false});

  /// The short-term goal ([shortTermGoalOf]) as a tree, given the words the lessons merged into
  /// another word. Null when no goal is active.
  final GoalTree Function(MergedWords mergedWords)? treeOf;

  /// Whether the account holds any big goal at all, active or not.
  final bool anyGoal;
}

/// The MAIN QUEST card on Today: the short-term goal's name, its skills done and the ready
/// skill, opening that goal's own tree. With no big goal: "Set your first goal", opening the big
/// goal setup.
class MainQuestCard extends StatefulWidget {
  const MainQuestCard({super.key, required this.goals, this.store});

  static const String label = 'MAIN QUEST';

  final GoalSource goals;

  /// Null uses the app's shared store.
  final JpStore? store;

  @override
  State<MainQuestCard> createState() => _MainQuestCardState();
}

class _MainQuestCardState extends State<MainQuestCard> {
  late Future<_Quest> _quest;

  /// The words the lessons merged into another word (`goalItemState`, goal_model.dart, #673).
  /// None until they load: the card shows first, since the ready sheets can load slowly.
  MergedWords _mergedWords = const {};

  /// Reloads the card when a goal changes on this or another device (plan 2026-12-09, Task 2).
  StreamSubscription<GoalSnapshot>? _live;

  @override
  void initState() {
    super.initState();
    _quest = _load();
    _listen();
  }

  @override
  void didUpdateWidget(MainQuestCard old) {
    super.didUpdateWidget(old);
    if (old.goals != widget.goals) _listen();
    if (old.goals != widget.goals || old.store != widget.store) refresh();
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  void _listen() {
    _live?.cancel();
    _live = listenToGoals(widget.goals, refresh,
        reason: 'on Today\'s main quest card');
  }

  /// Reads the goals and the item states again.
  void refresh() {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _quest = next;
    });
  }

  Future<_Quest> _load() async {
    try {
      final goals = await widget.goals.load();
      final short = shortTermGoalOf(goals.bigGoals);
      if (short == null) return _Quest(anyGoal: goals.bigGoals.isNotEmpty);
      final store = widget.store ?? await sharedJpStore();
      final mastery = await store.allMastery();
      unawaited(_loadMergedWords());
      return _Quest(
          treeOf: (mergedWords) => goalTreeOf(short, goals.smallGoals, mastery,
              mergedWords: mergedWords),
          anyGoal: true);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the main quest on Today');
      rethrow;
    }
  }

  /// Reads the merged words after the goals. [loadMergedWords] reports a failure and gives
  /// none, so an empty read keeps the ones the card holds.
  Future<void> _loadMergedWords() async {
    final merged = await loadMergedWords();
    if (mounted && merged.isNotEmpty) setState(() => _mergedWords = merged);
  }

  Future<void> _open(String route, Map<String, String> query) async {
    await context.pushNamed(route, queryParameters: query);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return FutureBuilder<_Quest>(
      future: _quest,
      builder: (context, snap) {
        if (snap.hasError) {
          return _card(t,
              title: 'Your goals did not load.',
              lines: const ['Open your goals to try again.'],
              route: GoalTreeWidget.routeName);
        }
        final quest = snap.data;
        // The Daily practice card below does not wait on the goals.
        if (quest == null) return const SizedBox.shrink();
        final tree = quest.treeOf?.call(_mergedWords);
        if (tree == null) {
          return quest.anyGoal
              ? _card(t,
                  title: 'No goal is active',
                  lines: const ['See your goals to take one up again.'],
                  route: AllGoalsWidget.routeName)
              : _card(t,
                  title: kSetFirstGoalLine,
                  lines: const [],
                  route: BigGoalWidget.routeName);
        }
        final ready = tree.branches
            .where((b) => b.status == SkillStatus.ready)
            .firstOrNull;
        return _card(t,
            title: tree.goal.endState,
            lines: [crownLine(tree)],
            ready: ready == null ? null : readyLine(ready.skill.canDo),
            route: GoalTreeWidget.routeName,
            query: {'goal': tree.goal.id});
      },
    );
  }

  Widget _card(QuietRoomTokens t,
          {required String title,
          required List<String> lines,
          String? ready,
          required String route,
          Map<String, String> query = const {}}) =>
      Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('quest-card'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => _open(route, query),
          child: Container(
            constraints:
                const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
            width: double.infinity,
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(MainQuestCard.label,
                          style: GoogleFonts.schibstedGrotesk(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 11 * 0.08,
                              color: t.inkMuted)),
                      const SizedBox(height: 6),
                      Text(title,
                          style: GoogleFonts.fraunces(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                              color: t.inkStrong)),
                      for (final line in lines) ...[
                        const SizedBox(height: 4),
                        Text(line,
                            style: GoogleFonts.schibstedGrotesk(
                                fontSize: 13.5, color: t.inkMuted)),
                      ],
                      if (ready != null) ...[
                        const SizedBox(height: 4),
                        Text(ready,
                            style: GoogleFonts.schibstedGrotesk(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: t.sage700)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(Icons.chevron_right, size: 22, color: t.inkMuted),
              ],
            ),
          ),
        ),
      );
}

/// The DAILY PRACTICE card: the Tonight card (tonight_card.dart, Task 25), under its own label
/// and title. One card count and its parts with Start or Resume, which opens today's Japanese
/// Review session; on a finished day "Done. Close the app." with what the practice moved, and
/// the Extra practice card; after a break, the Welcome back card in its place. While the
/// Discuss list holds marks, the practice card opens it ("Discuss with Mari (N)").
class DailyPracticeCard extends StatelessWidget {
  const DailyPracticeCard({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
    this.panelKey,
    this.onDiscussReturn,
  });

  static const String label = 'DAILY PRACTICE';
  static const String title = 'Japanese review';

  /// The Japanese record. Null uses the app's shared store and the shipped catalog, or no
  /// catalog for an account with no course ([ItemCatalog.loadOrNoCourse]). Either way the
  /// items of the learner's own ready sheets follow (`withOwnSheetItems`, in the panel).
  final JpStore? store;
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals, which the daily practice draws from.
  final GoalSource goals;

  /// The panel's key, so the screen can call [TonightPanelState.refresh].
  final GlobalKey<TonightPanelState>? panelKey;

  /// Passed to [TonightPanel.onDiscussReturn].
  final VoidCallback? onDiscussReturn;

  @override
  Widget build(BuildContext context) => TonightPanel(
        key: panelKey,
        store: store,
        catalog: catalog,
        clock: clock,
        goals: goals,
        label: label,
        title: title,
        onDiscussReturn: onDiscussReturn,
      );
}
