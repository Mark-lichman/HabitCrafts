// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The skill detail (plan 2026-11-30, Task 15; design update plan 2026-12-06, Task 8, the
// FFSkillDetail board; spec docs/learning-and-mastery-pathways.md, "Completion
// self-assessment" rules): one goal skill (small goal), opened from its branch on the goal tree
// (goal_tree_widget.dart) or from "Part of" on an item page.
//
// From the top: a back link to the goal's tree, the can-do, the key phrase, the milestone, how
// many items are past Learning ("2 of 3 grown", with [kGrownMeansLine] under it) and
// "N already yours" (items Mastered before the skill began, [alreadyYours]). Then the items in
// three sections with counts: Mastered, Waiting for a check and Learning ([skillItemPlaceOf], the
// item page's own split). The grammar points sit in their own Patterns section. Each row names its
// state, and a Learning row shows its W/S/H/P tick dots. A word whose kana another word of the
// skill shares shows its English beside it (item_label.dart; onboarding plan 2026-12-11, Task 5,
// #396). No row shows a date or a countdown. Tapping an item the catalog knows opens its item
// page. When every item has left Learning and the gate is open, "I did it" opens the completion
// self-assessment (self_assessment_widget.dart, Task 17). While an item is still in Learning, the
// screen says "I did it" opens later.
//
// "Practice them now" (design update plan 2026-12-06, Task 11) opens the item page's practice
// session ([PracticeSessionWidget], item_detail_widget.dart) over the skill's Learning items
// the catalog can ask. It is the session the lesson and topic pages open: the drills' due
// rule, no day record. It shows only while such an item is left.
//
// A word the lessons merged into another word reads that word's state everywhere on the screen
// (`goalItemState`, goal_model.dart, plan 2026-12-30-lesson-end-and-fixes, Task 2.1, #673), and
// "Practice them now" asks that word in its place. A tap on its row opens that word's item page.
// The catalog holds no item for a merged-away word of an uploaded sheet, so its row shows the
// label of the word it joined (Task 4.3). The merged words load after the states show
// (`loadMergedWords`, lesson_builder.dart), and the items of the learner's own ready sheets join
// the catalog with them (`withOwnSheetItems`).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget, openItemDetail;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart'
    show Clock, SystemClock;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show kLearningLabel, kMasteredLabel, kWaitingLabel;
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeBuilder;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/item_label.dart' show itemListLabel, sameKanaOf;
import '/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets, loadMergedWords, withOwnSheetItems;
import '/quiet_room/lessons/lesson_end_widget.dart' show stageName;
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet;
import '/quiet_room/progress_marks.dart' show FormatTickRow;
import '/quiet_room/quiet_room_controls.dart'
    show QrPrimaryButton, QrSecondaryButton;
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/learning_tree.dart' show ItemStage;
import 'goal_model.dart';
import 'goal_setup_widget.dart' show dayLabel;
import 'goal_source.dart';
import 'goal_tree_widget.dart' show GoalTreeWidget;
import 'self_assessment_widget.dart' show SelfAssessmentWidget, kNotReadyLine;

/// Shown when the skill the link names is not on the account.
const String kNoSkillLine = 'This skill is not on your goals.';

/// The section headings, from the FFSkillDetail board. Each shows with its count.
const String kSectionMastered = 'Mastered';
const String kSectionWaiting = 'Waiting for a check';
const String kSectionLearning = 'Learning';

/// The heading of the grammar points' section.
const String kPatternsHeading = 'Patterns';

/// The back link's words when the skill's goal is not on the account.
const String kBackToGoalLine = 'Back to the goal';

/// The button that practices the skill's Learning items (design update plan 2026-12-06, Task
/// 11).
const String kPracticeThemNow = 'Practice them now';

/// What "grown" means, under the count (plan 2026-12-30-lesson-end-and-fixes, Task 3.1, #672).
/// An item past Learning is at the bud stage or further, and [stageName] names that stage.
final String kGrownMeansLine =
    'Grown means ${stageName(ItemStage.bud)} or further.';

/// Where one item of a skill stands.
enum SkillItemState { mastered, waiting, learning }

/// The state of an item in [state], for the skill's gate and its "grown" count. No state yet,
/// or New, reads as learning.
SkillItemState skillItemStateOf(MasteryState? state) => switch (state?.status) {
      MasteryStatus.mastered => SkillItemState.mastered,
      MasteryStatus.waiting => SkillItemState.waiting,
      _ => SkillItemState.learning,
    };

/// The section an item in [state] shows in, split by [MasteryState.waitsForCheck], as the item
/// page's rule line is: an item that waits for a surprise check (a Mastered item after a miss
/// included) sits under Waiting for a check. It never moves an item in or out of Learning, so
/// the gate reads [skillItemStateOf] and agrees.
SkillItemState skillItemPlaceOf(MasteryState? state) =>
    state != null && state.waitsForCheck
        ? SkillItemState.waiting
        : skillItemStateOf(state);

/// How many of [skill]'s items were Mastered before the skill began: the ones already yours.
/// A word in [mergedWords] reads the word it joined ([goalItemState]).
int alreadyYours(SmallGoal skill, Map<String, MasteryState> mastery,
        {MergedWords mergedWords = const {}}) =>
    skill.itemIds
        .where((id) =>
            switch (goalItemState(id, mastery, mergedWords)?.masteredOn) {
              final int day => day < skill.startDay,
              null => false,
            })
        .length;

/// "N already yours".
String alreadyYoursLine(int n) => '$n already yours';

/// The words for [s]: the shared state labels in probe_widgets.dart, which the skill page and
/// the lists show. The item page's band shares kLearningLabel and kMasteredLabel and adds its
/// own Left Learning and In checks words (statusBandLine in tree/item_tree_widget.dart).
String skillItemLabel(SkillItemState s) => switch (s) {
      SkillItemState.mastered => kMasteredLabel,
      SkillItemState.waiting => kWaitingLabel,
      SkillItemState.learning => kLearningLabel,
    };

/// The skill detail screen.
class SkillDetailWidget extends StatefulWidget {
  const SkillDetailWidget({
    super.key,
    required this.skillId,
    this.goals,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.probeBuilder,
  });

  static String routeName = 'quietRoomSkill';
  static String routePath = '/quietRoomSkill';

  final String skillId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog. Without one, each item shows its id, except an item of the
  /// learner's own ready sheets once those load.
  final ItemCatalog? catalog;

  /// The clock "Practice them now" answers on.
  final Clock clock;

  /// Null lets "Practice them now" load the session's own probe builder.
  final SessionProbeBuilder? probeBuilder;

  @override
  State<SkillDetailWidget> createState() => _SkillDetailWidgetState();
}

class _SkillDetailWidgetState extends State<SkillDetailWidget> {
  JpStore? _store;

  /// The catalog the caller passed, or the shipped one. The goal tree and the self-assessment
  /// take it as it is.
  ItemCatalog? _course;

  /// [_course] with the items of the learner's own ready sheets, once they load.
  ItemCatalog? _catalog;
  SmallGoal? _skill;

  /// The big goal the skill serves, for the back link's words. Null if it is not on the account.
  BigGoal? _goal;
  GoalSource? _source;

  /// Every small goal on the account, for the skill's gate.
  List<SmallGoal> _all = const [];
  Map<String, MasteryState> _mastery = const {};

  /// The words the lessons merged into another word. None until they load.
  MergedWords _mergedWords = const {};
  bool _loaded = false;
  Object? _error;

  /// Bumped per load, so a load for a skill no longer shown is dropped.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SkillDetailWidget old) {
    super.didUpdateWidget(old);
    if (old.skillId != widget.skillId ||
        old.goals != widget.goals ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _store = null;
      _course = null;
      _catalog = null;
      _skill = null;
      _loaded = false;
      _error = null;
      _load();
    }
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = widget.goals ?? sharedGoalSource();
      final store = _store ??= widget.store ?? await sharedJpStore();
      final goals = await source.load();
      final mastery = await store.allMastery();
      final skill =
          goals.smallGoals.where((s) => s.id == widget.skillId).firstOrNull;
      final goal = skill == null
          ? null
          : goals.bigGoals.where((g) => g.id == skill.bigGoalId).firstOrNull;
      if (mounted && load == _loads) {
        setState(() {
          _course ??= widget.catalog;
          _catalog ??= _course;
          _skill = skill;
          _goal = goal;
          _source = source;
          _all = goals.smallGoals;
          _mastery = mastery;
          _loaded = true;
        });
      }
      if (skill != null && skill.itemIds.isNotEmpty) {
        await _loadCatalog(load);
        List<LessonSheet>? sheets;
        final merged = await loadMergedWords(
            () async => sheets = await courseLessonSheets());
        if (mounted && load == _loads) {
          setState(() {
            _mergedWords = merged;
            _addOwnSheets(sheets);
          });
        }
      }
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the skill detail of ${widget.skillId}');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// Loads the shipped catalog for the item names, after the states show. Until it loads, or
  /// if it fails, each item shows its id. The items of the learner's own ready sheets join
  /// later ([_addOwnSheets]), and then show their labels even with no shipped catalog.
  Future<void> _loadCatalog(int load) async {
    if (_course != null) return;
    try {
      final catalog = await ItemCatalog.load();
      if (mounted && load == _loads) {
        setState(() => _catalog = _course = catalog);
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the skill detail catalog');
    }
  }

  /// Adds the items of the learner's own ready sheets among [sheets] to the catalog, since the
  /// shipped catalog holds none of them. With no shipped catalog they stand alone. Null
  /// [sheets], as after a failed lesson load, changes nothing.
  void _addOwnSheets(List<LessonSheet>? sheets) {
    if (sheets == null) return;
    final all = withOwnSheetItems(_course ?? ItemCatalog.noCourse, sheets);
    if (all.items.isNotEmpty) _catalog = all;
  }

  /// The item that names the row of [id]: its own, or the one of the word it joined when the
  /// catalog holds none for a merged-away id. Null when the catalog holds neither.
  ItemDef? _itemOf(String id) =>
      _catalog?.byId(id) ?? _catalog?.byId(_mergedWords[id] ?? id);

  Future<void> _openSelfAssessment(SmallGoal skill) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SelfAssessmentWidget(
        skillId: skill.id,
        goals: _source,
        store: _store,
        catalog: _course,
      ),
    ));
    if (mounted) await _load();
  }

  /// The state of the skill's item [id] ([goalItemState]).
  MasteryState? _stateOf(String id) =>
      goalItemState(id, _mastery, _mergedWords);

  /// The skill's items in Learning that the catalog can ask, in the skill's order: the ones
  /// "Practice them now" opens. A merged-away word gives the word it joined, once, since only
  /// that word's answers move the skill. Empty until the catalog loads.
  List<ItemDef> _learningItems(SmallGoal skill) {
    final catalog = _catalog;
    if (catalog == null) return const [];
    return [
      for (final id in {for (final i in skill.itemIds) _mergedWords[i] ?? i})
        if (skillItemPlaceOf(_stateOf(id)) == SkillItemState.learning)
          if (catalog.byId(id) case final item?
              when item.scoredProbes.isNotEmpty)
            item
    ];
  }

  /// Opens the item page's practice session over [items] (Task 11), the same session the
  /// lesson and topic pages open. It writes each answer through the drills' due rule and
  /// never the day's record. The states read again when it closes.
  Future<void> _practice(List<ItemDef> items) async {
    final store = _store;
    final catalog = _catalog;
    if (store == null || catalog == null || items.isEmpty) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => QrStudyScaffold(
        child: PracticeSessionWidget(
          items: items,
          store: store,
          catalog: catalog,
          clock: widget.clock,
          probeBuilder: widget.probeBuilder,
        ),
      ),
    ));
    if (mounted) await _load();
  }

  /// Opens the item page of [itemId]. A merged-away word opens the word it joined, whose
  /// answers move the skill.
  Future<void> _openItem(String itemId) async {
    await openItemDetail(context, _mergedWords[itemId] ?? itemId,
        store: _store, catalog: _catalog);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open the skill:'));
    }
    final t = QuietRoomTokens.of(context);
    final skill = _skill;
    if (skill == null) {
      return QrStudyScaffold(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          child:
              Text(kNoSkillLine, style: qrText(t, size: 15, color: t.inkMuted)),
        ),
      );
    }
    bool left(String id) =>
        skillItemStateOf(_stateOf(id)) != SkillItemState.learning;
    final past = itemsPastLearning(skill, leftLearning: left);
    final status = skillStatus(skill, _all, leftLearning: left);
    // The grammar points go under Patterns. Every other item, one the catalog lacks included,
    // goes to the section of its place.
    final patterns = <String>[];
    final placed = {for (final s in SkillItemState.values) s: <String>[]};
    for (final id in skill.itemIds) {
      if (_catalog?.byId(id)?.kind == ItemKind.grammar) {
        patterns.add(id);
      } else {
        placed[skillItemPlaceOf(_stateOf(id))]!.add(id);
      }
    }
    final mine = alreadyYours(skill, _mastery, mergedWords: _mergedWords);
    final practice = _learningItems(skill);
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          _backLink(t, skill),
          const SizedBox(height: 8),
          Text(skill.canDo, style: qrTitle(t, size: 24)),
          if (skill.keyPhrase.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('「${skill.keyPhrase.trim()}」',
                key: const ValueKey('skill-key-phrase'),
                style: qrText(t,
                    size: 17, weight: FontWeight.w600, color: t.inkStrong)),
          ],
          if (skill.milestoneDay > 0) ...[
            const SizedBox(height: 6),
            Text('Milestone: ${dayLabel(skill.milestoneDay)}',
                key: const ValueKey('skill-milestone'),
                style: qrText(t, size: 14, color: t.ink)),
          ],
          const SizedBox(height: 6),
          Text('$past of ${skill.itemIds.length} grown',
              style: qrText(t, size: 14, color: t.inkMuted)),
          Text(kGrownMeansLine,
              key: const ValueKey('skill-grown-means'),
              style: qrText(t, size: 13, color: t.inkMuted)),
          if (mine > 0)
            Text(alreadyYoursLine(mine),
                key: const ValueKey('skill-already-yours'),
                style: qrText(t, size: 14, color: t.sage700)),
          // "I did it" opens only when nothing in the skill is in Learning (Task 17).
          if (status == SkillStatus.ready) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: QrPrimaryButton(
                key: const ValueKey('skill-i-did-it'),
                onPressed: () => _openSelfAssessment(skill),
                label: 'I did it',
              ),
            ),
          ] else if (status == SkillStatus.growing) ...[
            const SizedBox(height: 6),
            Text(kNotReadyLine,
                key: const ValueKey('skill-not-ready'),
                style: qrText(t, size: 13, color: t.inkMuted)),
          ],
          if (practice.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: QrSecondaryButton(
                key: const ValueKey('skill-practice-now'),
                onPressed: () => _practice(practice),
                label: kPracticeThemNow,
              ),
            ),
          ],
          const SizedBox(height: 16),
          _section(t, 'mastered', kSectionMastered,
              placed[SkillItemState.mastered]!),
          _section(
              t, 'waiting', kSectionWaiting, placed[SkillItemState.waiting]!),
          _section(t, 'learning', kSectionLearning,
              placed[SkillItemState.learning]!),
          if (patterns.isNotEmpty)
            _section(t, 'patterns', kPatternsHeading, patterns),
        ],
      ),
    );
  }

  /// The back link to the goal's tree. Under go_router it pops every pushed screen and goes to
  /// the tree's route, so it works when the skill detail is the only route (a reload or a
  /// direct link). With no router it opens the tree in place of this screen.
  Widget _backLink(QuietRoomTokens t, SmallGoal skill) {
    final goal = _goal;
    final words = goal == null || goal.endState.trim().isEmpty
        ? kBackToGoalLine
        : goal.endState.trim();
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        key: const ValueKey('skill-back-to-goal'),
        onTap: () => _backToGoal(skill),
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_left, size: 20, color: t.brand600),
              const SizedBox(width: 2),
              Flexible(
                child: Text(words,
                    style: qrText(t,
                        size: 14, weight: FontWeight.w600, color: t.brand600)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _backToGoal(SmallGoal skill) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      Navigator.of(context).popUntil((route) => route.settings is Page);
      router.goNamed(GoalTreeWidget.routeName,
          queryParameters: {'goal': skill.bigGoalId});
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => GoalTreeWidget(
        goalId: skill.bigGoalId,
        goals: _source,
        store: _store,
        catalog: _course,
      ),
    ));
  }

  /// One grouped section: its heading with its count, then a row per item.
  Widget _section(
      QuietRoomTokens t, String key, String heading, List<String> ids) {
    final sameKana = _sameKana;
    return Padding(
      key: ValueKey('skill-section-$key'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$heading · ${ids.length}',
              style: qrText(t,
                  size: 13, weight: FontWeight.w600, color: t.inkMuted)),
          const SizedBox(height: 2),
          for (final id in ids)
            _row(t, id, skillItemPlaceOf(_stateOf(id)), sameKana),
        ],
      ),
    );
  }

  /// The kana that two or more of the skill's words share, across every section (#396).
  Set<String> get _sameKana {
    final skill = _skill;
    if (skill == null) return const {};
    return sameKanaOf([
      for (final id in skill.itemIds)
        if (_itemOf(id) case final item?) item
    ]);
  }

  /// One item: its heading and its state. A merged-away word with no item of its own shows the
  /// heading of the word it joined ([_itemOf]), and keeps its own key. A word whose kana
  /// another of the skill's words shares shows its English beside it ([itemListLabel], #396).
  /// A Learning row adds the item's W/S/H/P tick dots, when the catalog knows its formats. No
  /// row shows a date.
  Widget _row(QuietRoomTokens t, String id, SkillItemState state,
      Set<String> sameKana) {
    final item = _itemOf(id);
    final s = _stateOf(id);
    return InkWell(
      key: ValueKey('skill-item-$id'),
      onTap: item == null ? null : () => _openItem(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                      item == null
                          ? id
                          : itemListLabel(item, sameKana: sameKana),
                      style: qrText(t, size: 15, color: t.inkStrong)),
                ),
                const SizedBox(width: 12),
                Text(skillItemLabel(state),
                    style: qrText(t,
                        size: 13,
                        color: state == SkillItemState.mastered
                            ? t.sage700
                            : state == SkillItemState.waiting
                                ? t.brand600
                                : t.inkMuted)),
              ],
            ),
            if (state == SkillItemState.learning && item != null) ...[
              const SizedBox(height: 6),
              FormatTickRow(ticks: {
                for (final f in AttemptFormat.values) f: s?.ticks(f) ?? 0
              }, formats: item.formats),
            ],
          ],
        ),
      ),
    );
  }
}
