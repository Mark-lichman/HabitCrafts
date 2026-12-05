// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The skill detail (plan 2026-11-30, Task 15; spec docs/learning-and-mastery-pathways.md,
// "Completion self-assessment" rules): one goal skill (small goal), opened from its branch on
// the goal tree (goal_tree_widget.dart). It shows the can-do, how many of its items are past
// Learning, and each item as Mastered, waiting for a surprise check, or learning
// ([skillItemStateOf]). An item with no state yet, or a New one, reads as learning, as on the
// tree. No check date is shown. Tapping an item the catalog knows opens its item page.
// When every item has left Learning and the gate is open, "I did it" opens the completion
// self-assessment (self_assessment_widget.dart, Task 17). While an item is still in Learning,
// the screen says "I did it" opens later.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show openItemDetail;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show kLearningLabel, kMasteredLabel, kWaitingLabel;
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/report_caught.dart';
import 'account_goals.dart';
import 'goal_model.dart';
import 'goal_source.dart';
import 'self_assessment_widget.dart' show SelfAssessmentWidget, kNotReadyLine;

/// Shown when the skill the link names is not on the account.
const String kNoSkillLine = 'This skill is not on your goals.';

/// Where one item of a skill stands.
enum SkillItemState { mastered, waiting, learning }

/// The state of an item in [state]. A cached old-rule Shaky item reads as Mastered. No state
/// yet, or New, reads as learning.
SkillItemState skillItemStateOf(MasteryState? state) => switch (state?.status) {
      MasteryStatus.mastered || MasteryStatus.shaky => SkillItemState.mastered,
      MasteryStatus.waiting => SkillItemState.waiting,
      _ => SkillItemState.learning,
    };

/// The words for [s]: the item page's own state words.
String skillItemLabel(SkillItemState s) => switch (s) {
      SkillItemState.mastered => kMasteredLabel,
      SkillItemState.waiting => kWaitingLabel,
      SkillItemState.learning => kLearningLabel,
    };

/// The skill detail screen.
class SkillDetailWidget extends StatefulWidget {
  const SkillDetailWidget(
      {super.key, required this.skillId, this.goals, this.store, this.catalog});

  static String routeName = 'quietRoomSkill';
  static String routePath = '/quietRoomSkill';

  final String skillId;

  /// Null reads the signed-in account's goals ([accountGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog. Without one, each item shows its id.
  final ItemCatalog? catalog;

  @override
  State<SkillDetailWidget> createState() => _SkillDetailWidgetState();
}

class _SkillDetailWidgetState extends State<SkillDetailWidget> {
  JpStore? _store;
  ItemCatalog? _catalog;
  SmallGoal? _skill;
  GoalSource? _source;

  /// Every small goal on the account, for the skill's gate.
  List<SmallGoal> _all = const [];
  Map<String, MasteryState> _mastery = const {};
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
      final source = widget.goals ?? accountGoalSource();
      final store = _store ??= widget.store ?? await sharedJpStore();
      final goals = await source.load();
      final mastery = await store.allMastery();
      final skill =
          goals.smallGoals.where((s) => s.id == widget.skillId).firstOrNull;
      if (mounted && load == _loads) {
        setState(() {
          _catalog ??= widget.catalog;
          _skill = skill;
          _source = source;
          _all = goals.smallGoals;
          _mastery = mastery;
          _loaded = true;
        });
      }
      if (skill != null && skill.itemIds.isNotEmpty) await _loadCatalog(load);
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the skill detail of ${widget.skillId}');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// Loads the shipped catalog for the item names, after the states show. Until it loads, or
  /// if it fails, each item shows its id.
  Future<void> _loadCatalog(int load) async {
    if (_catalog != null) return;
    try {
      final catalog = await ItemCatalog.load();
      if (mounted && load == _loads) setState(() => _catalog = catalog);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the skill detail catalog');
    }
  }

  Future<void> _openSelfAssessment(SmallGoal skill) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SelfAssessmentWidget(
        skillId: skill.id,
        goals: _source,
        store: _store,
        catalog: _catalog,
      ),
    ));
    if (mounted) await _load();
  }

  Future<void> _openItem(String itemId) async {
    await openItemDetail(context, itemId, store: _store, catalog: _catalog);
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
    final states = [
      for (final id in skill.itemIds) skillItemStateOf(_mastery[id])
    ];
    final past = states.where((s) => s != SkillItemState.learning).length;
    final status = skillStatus(skill, _all,
        leftLearning: (id) =>
            skillItemStateOf(_mastery[id]) != SkillItemState.learning);
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          Text(skill.canDo, style: qrTitle(t, size: 24)),
          const SizedBox(height: 6),
          Text('$past of ${skill.itemIds.length} past Learning',
              style: qrText(t, size: 14, color: t.inkMuted)),
          // "I did it" opens only when nothing in the skill is in Learning (Task 17).
          if (status == SkillStatus.ready) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: const ValueKey('skill-i-did-it'),
                onPressed: () => _openSelfAssessment(skill),
                child: const Text('I did it'),
              ),
            ),
          ] else if (status == SkillStatus.growing) ...[
            const SizedBox(height: 6),
            Text(kNotReadyLine,
                key: const ValueKey('skill-not-ready'),
                style: qrText(t, size: 13, color: t.inkMuted)),
          ],
          const SizedBox(height: 12),
          for (var i = 0; i < skill.itemIds.length; i++)
            _row(t, skill.itemIds[i], states[i]),
        ],
      ),
    );
  }

  Widget _row(QuietRoomTokens t, String id, SkillItemState state) {
    final item = _catalog?.byId(id);
    return InkWell(
      key: ValueKey('skill-item-$id'),
      onTap: item == null ? null : () => _openItem(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(item == null ? id : itemHeading(item),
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
      ),
    );
  }
}
