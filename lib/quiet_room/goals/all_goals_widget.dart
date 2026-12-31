// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// All goals (plan 2026-11-30, Task 15). It lists, Core skills first (plan 2026-12-26, Task 2.2,
// #641, PIN-4: the core skills panel sits above Main goal and the other goal sections, with
// the headings unchanged):
//   * the core skills panel ([CoreSkillBars], core_skills.dart; design update plan 2026-12-06,
//     Task 7, board MTQuestLog): a bar per skill, Kanji included. Words, Kanji and Grammar read
//     as Mastered and studied out of the sheets, Listening and Conversation as N of 10, and
//     each skill has a "Next: …" line. Studied counts the items past Seed, by the count Home's
//     Little tree card uses (#488);
//   * the main goal ([mainGoalOf], goal_tree_widget.dart): the active goal due first, with its
//     skills done ("2 of 7 skills done");
//   * the other goals, each with its skills done, and "Paused", "Dropped" or "Complete" when it
//     is not active. Pausing or dropping is a normal choice, so the words stay plain.
// Its title is Progress ([kQuestLogTitle], #491, D14): it keeps the goal list, Core skills
// and Study record.
// The main goal always comes first in the quest list, above the other goals.
// Tapping a goal opens its tree. With no goal the screen says so and still shows the core
// skills. "Set a big goal" opens the big goal setup (big_goal_widget.dart, Task 24). No check
// date is shown.
//
// All goals is the quest log and the Progress tab (plan 2026-12-06 design update, Task 1): it
// shows the shared Quiet Room nav bar ([QuietRoomNavBar]) in every state, and a "Study record"
// link that opens the Study record (`/quietRoomStudyRecord`).
//
// It wears the shared Quiet Room controls (quiet_room_controls.dart, plan 2026-12-09, Task 5):
// its title is a Quiet Room heading ([QrHeading]), "Set a big goal" is a secondary button and
// "Study record" is a quiet link. It shows a back arrow only when a screen sits below it
// (Navigator.canPop): pushed over the goal tree it has one, as the router's Progress tab page
// it has none (operator ruling, Checkpoint 2, 2026-12-10). The nav bar moves between tabs.
//
// The screen listens to the live goals (`listenToGoals`, goal_source.dart, plan 2026-12-09,
// Task 2) and reloads when a goal changes, so a goal saved on the web shows on an open phone.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/core_skills.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/mastery_debug_widget.dart'
    show MasteryDebugWidget;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/relaunch.dart' show launchLessons;
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_builder.dart'
    show mergedWordsOf, withOwnSheetItems;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import 'big_goal_widget.dart';
import 'goal_model.dart';
import 'goal_source.dart';
import 'goal_tree_widget.dart';

/// The quest log's title: the page is the Progress tab (plan
/// 2026-12-16-sheet-upload-and-extraction, Task 14, #491, D14). Nothing else on it changes.
const String kQuestLogTitle = 'Progress';

/// The words for a goal that is not active, or null for an active one. An unknown status a
/// later build writes shows no words.
String? goalStatusLabel(GoalStatus s) => switch (s) {
      GoalStatus.paused => 'Paused',
      GoalStatus.dropped => 'Dropped',
      GoalStatus.complete => 'Complete',
      GoalStatus.active || GoalStatus.unknown => null,
    };

/// The All goals screen.
class AllGoalsWidget extends StatefulWidget {
  const AllGoalsWidget({super.key, this.goals, this.store, this.catalog});

  static String routeName = 'quietRoomGoals';
  static String routePath = '/quietRoomGoals';

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog for the core skills. Either way the items of the learner's
  /// own ready sheets follow (`withOwnSheetItems`).
  final ItemCatalog? catalog;

  @override
  State<AllGoalsWidget> createState() => _AllGoalsWidgetState();
}

class _AllGoalsWidgetState extends State<AllGoalsWidget> {
  GoalSource? _source;
  JpStore? _store;

  /// The course catalog, loaded once.
  ItemCatalog? _courseCatalog;

  /// [_courseCatalog] with the items of the learner's own ready sheets, per load.
  ItemCatalog? _catalog;
  GoalSnapshot _goals = GoalSnapshot.empty;
  Map<String, MasteryState> _mastery = const {};

  /// The words the lessons merged into another word (`goalItemState`, goal_model.dart, #673).
  /// None until the lessons load with the core skills.
  MergedWords _mergedWords = const {};
  CoreSkills? _skills;
  bool _loaded = false;
  Object? _error;

  int _loads = 0;

  /// Reloads the screen when a goal changes on this or another device (plan 2026-12-09, Task
  /// 2).
  StreamSubscription<GoalSnapshot>? _live;

  @override
  void initState() {
    super.initState();
    _load();
    _listen();
  }

  @override
  void didUpdateWidget(AllGoalsWidget old) {
    super.didUpdateWidget(old);
    if (old.goals != widget.goals ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _source = null;
      _store = null;
      _courseCatalog = null;
      _catalog = null;
      _loaded = false;
      _error = null;
      _load();
      _listen();
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  /// Listens to the source [_load] resolved, inside its try. With none, [_load] has already
  /// reported why, so a source failure never throws out of the widget lifecycle.
  void _listen() {
    _live?.cancel();
    _live = null;
    final source = _source;
    if (source == null) return;
    _live = listenToGoals(source, () {
      if (mounted) _load();
    }, reason: 'on All goals');
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = _source ??= widget.goals ?? sharedGoalSource();
      final store = _store ??= widget.store ?? await sharedJpStore();
      final goals = await source.load();
      final mastery = await store.allMastery();
      if (mounted && load == _loads) {
        setState(() {
          _goals = goals;
          _mastery = mastery;
          _loaded = true;
        });
      }
      // A later load (a live goal change, or a screen that returned) took over: it loads the
      // core skills.
      if (!mounted || load != _loads) return;
      await _loadSkills(load, store, goals);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading All goals');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// Loads the core skills after the goals show: they need the catalog, which can take a while
  /// on a first load. If it fails, the goals still show without the core skills.
  ///
  /// The items of the learner's own ready sheets join the catalog (`withOwnSheetItems`), as on
  /// Home, so a Mastered own-sheet item with a hear card counts toward Listening on both. A
  /// failed lesson load adds none, and the course's core skills still show (`launchLessons`).
  Future<void> _loadSkills(int load, JpStore store, GoalSnapshot goals) async {
    try {
      final course =
          _courseCatalog ??= widget.catalog ?? await ItemCatalog.load();
      final lessons = await launchLessons();
      if (!mounted || load != _loads) return;
      setState(() => _mergedWords = mergedWordsOf(lessons));
      final catalog = _catalog = withOwnSheetItems(course, lessons);
      final skills = await loadCoreSkills(store, catalog, goals: goals);
      if (mounted && load == _loads) setState(() => _skills = skills);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the core skills on All goals');
    }
  }

  Future<void> _open(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GoalTreeWidget(
        goalId: goal.id,
        goals: _source,
        store: _store,
        catalog: _catalog,
      ),
    ));
    if (mounted) await _load();
  }

  /// Opens the big goal setup (big_goal_widget.dart, Task 24).
  Future<void> _setBig() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BigGoalWidget(goals: _source),
    ));
    if (mounted) await _load();
  }

  /// Opens the Study record, then reads the goals again: its Import can replace the record.
  Future<void> _openStudyRecord() async {
    await context.pushNamed(MasteryDebugWidget.routeName);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => QuietRoomNavFrame(
      current: QuietRoomTab.progress, child: _screen(context));

  Widget _screen(BuildContext context) {
    // A back arrow only when a screen sits below this one, as on the goal tree (operator
    // ruling, Checkpoint 2, 2026-12-10).
    final back = Navigator.canPop(context);
    if (!_loaded) {
      return QrStudyScaffold(
          showBack: back,
          child: qrLoadingOr(context, _error, 'Could not open your goals:'));
    }
    final t = QuietRoomTokens.of(context);
    final main = mainGoalOf(_goals.bigGoals);
    final others = [
      for (final b in _goals.bigGoals)
        if (b.id != main?.id) b
    ]..sort((a, b) {
        final byDue = a.dueDay.compareTo(b.dueDay);
        return byDue != 0 ? byDue : a.id.compareTo(b.id);
      });
    final skills = _skills;
    return QrStudyScaffold(
      showBack: back,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          const QrHeading(kQuestLogTitle, key: ValueKey('goals-title')),
          // Core skills come first, above the goal sections (board Progress, #641, PIN-4).
          if (skills != null) ...[
            _heading(t, 'Core skills'),
            CoreSkillBars(skills: skills),
          ],
          if (_goals.bigGoals.isEmpty) ...[
            const SizedBox(height: 12),
            Text(kNoGoalLine, style: qrText(t, size: 15, color: t.inkMuted)),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: QrSecondaryButton(
              key: const ValueKey('goal-set-big'),
              label: 'Set a big goal',
              onPressed: _setBig,
            ),
          ),
          if (main != null) ...[
            _heading(t, 'Main goal'),
            KeyedSubtree(
                key: const ValueKey('goal-main'), child: _row(t, main)),
          ],
          if (others.isNotEmpty) ...[
            _heading(t, main == null ? 'Your goals' : 'Other goals'),
            Column(
              key: const ValueKey('goal-others'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final b in others) _row(t, b)],
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: QrQuietLink(
              key: const ValueKey('goals-study-record'),
              label: 'Study record',
              onPressed: _openStudyRecord,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heading(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
      );

  Widget _row(QuietRoomTokens t, BigGoal goal) {
    final tree = goalTreeOf(goal, _goals.smallGoals, _mastery,
        mergedWords: _mergedWords);
    final status = goalStatusLabel(goal.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: ValueKey('goal-row-${goal.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(goal),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.surface,
            border: Border.all(color: t.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(goal.endState,
                  style: qrText(t,
                      size: 16, weight: FontWeight.w600, color: t.inkStrong)),
              const SizedBox(height: 4),
              Text(crownLine(tree),
                  style: qrText(t, size: 13, color: t.inkMuted)),
              if (status != null) ...[
                const SizedBox(height: 4),
                Text(status, style: qrText(t, size: 13, color: t.ink)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
