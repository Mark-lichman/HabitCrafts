// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The starter tree screen (plan 2026-12-09 starter tree, Task 8, End state 2, D2, O3). One big
// goal, at `/quietRoomStarterTree?goal=<id>`, in two steps:
//   * Step 1 picks one of the four templates ([StarterTemplate], starter_tree.dart).
//   * Step 2 shows the tree the starter tree module proposes ([starterTree]) as the quest tree
//     draws it: a trunk, a branch per skill and the roots. Each branch shows its can-do, its
//     tools, its key phrase, its days and its gate ("Opens after: …"), with an Edit and a Remove
//     control. A tool word whose kana another tool of the tree shares shows its English beside
//     it (item_label.dart; onboarding plan 2026-12-11, Task 5, #396). A gated skill is dashed,
//     as a locked skill is on the quest tree. Edit changes the can-do and the key phrase, and
//     the success questions are drafted again from the new can-do. Remove drops the skill,
//     drops it from the gates of later skills, and moves the later skills up to close the gap
//     (onboarding plan 2026-12-11, Task 12, #397): the screen records the removed key and
//     proposes the tree again without it ([proposeStarterTree]'s removed keys), so a skill the
//     due day left out can now fit. [removeStarterSkill] removes a skill from a laid-out tree.
//   * When the big goal's due day left skills out, step 2 says how many ([starterLeftOutLine])
//     and offers the due day that keeps every kept skill ([proposeStarterTree]). Taking it
//     proposes the tree again by that day with the learner's Removes and Edits re-applied by
//     key ([applyStarterEdits], Task 25, ruling 3A). Save then saves the big goal with it first
//     (#397).
// Nothing saves until the learner taps Save. Save writes every kept skill, with its gate, in one
// batch ([GoalStore.saveSmallGoals]). Each skill becomes a small goal through the small goal
// setup's own builder ([buildSmallGoal], goal_setup_widget.dart), with its start day, its roots
// and its gate as small goal ids ([starterSmallGoals]). Then the screen closes onto the goal's
// tree.
//
// A skill that waits on something the course lacks (the kanji skill of a Read a book tree, O2)
// saves with one more gate id, [kKanjiItemsGate], that names no skill. A gate id that names no
// skill stays shut (goal_model.dart, `openGates`), so the skill stays locked with "Opens after:
// …, kanji items" until a later build gives the course kanji items. An older build reads it the
// same way.
//
// The pace is the big goal's days a week of practice ([BigGoal.practiceDaysPerWeek], Task 6), or
// [kDefaultPracticeDaysPerWeek] for a goal saved before it. An item has left Learning as the quest
// tree reads it ([leftLearning], goal_tree_widget.dart). On a goal that already has skills, the
// tree leaves out each proposed skill whose tools all sit in the goal's open skills
// ([openSkillsOfGoal], Tasks 10 and 14), so a second tree shows no repeat. A kept skill that waited
// on a left-out one waits on the open skills that hold its tools and on the left-out skill's own
// gate (#382). It saves the open skills' small goal ids in its gate unchanged, and a kept skill
// of that own gate as its new small goal id ([starterSmallGoals]). A Read a book tree adds no
// kanji skill when an open skill already waits on [kKanjiItemsGate].
//
// The quest tree (goal_tree_widget.dart) opens this screen from "Build a starter tree". It wears
// the shared Quiet Room controls (quiet_room_controls.dart, Task 5).

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/item_label.dart' show itemListLabel, sameKanaOf;
import '/quiet_room/progress_marks.dart' show MarkDot, MarkKind;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'goal_checks.dart' show kDefaultPracticeDaysPerWeek;
import 'goal_model.dart';
import 'goal_setup_widget.dart'
    show SmallGoalDraft, buildSmallGoal, dayLabel, draftSuccessQuestions;
import 'goal_source.dart';
import 'goal_store.dart';
import 'goal_tree_widget.dart';
import 'starter_tree.dart';

/// The quest tree's link to this screen.
const String kBuildStarterTreeLine = 'Build a starter tree';

/// Step 1's line.
const String kStarterPickLine = 'Pick the shape of your tree.';

/// Shown when the goal the link names is not an active goal on the account.
const String kStarterNoGoalLine = 'No active goal to build a tree for.';

/// Shown on step 2 when the template proposes no skill: the goal's open skills cover every
/// skill, the learner knows its items already, or the due day is too near.
const String kStarterEmptyLine =
    'This shape has nothing left to add: your skills cover it, you know it already, '
    'or the due day is too near.';

/// What each template builds, under its name on step 1.
String starterTemplateLine(StarterTemplate t) => switch (t) {
      StarterTemplate.talkWithAPerson =>
        'Topics and a repair skill first, then a story, then advice.',
      StarterTemplate.readABook =>
        'Kana reading, then the words and grammar of each lesson in order.',
      StarterTemplate.passAnExam =>
        'The grammar and words of lessons ${kExamLessons.$1} to '
            '${kExamLessons.$2} in order, and a listening skill.',
      StarterTemplate.everydayTalk =>
        'The words of lessons ${kEverydayLessons.$1} to ${kEverydayLessons.$2}, '
            'each said out loud.',
    };

/// Step 2's line when [big]'s due day left [n] skills out (#397).
String starterLeftOutLine(int n, int dueDay) =>
    'The due day, ${dayLabel(dueDay)}, leaves out ${n == 1 ? '1 skill' : '$n skills'}.';

/// The offer of the due day that keeps every skill (#397).
String starterLaterDueLine(int dueDay) =>
    'Move the due day to ${dayLabel(dueDay)}';

/// Step 2's line once the learner took the later due day: Save saves it to the big goal.
String starterMovedDueLine(int dueDay) =>
    'Save moves the due day to ${dayLabel(dueDay)}.';

/// [skills] without the skill [key], and without [key] in any gate. The later skills move up
/// to close the gap (#397): from [today], in tree order, each starts when the one before it
/// ends and its gates end, as [starterTree] laid them out, and keeps its span. A gate on an
/// open skill ([openEnds], id to end day) holds it to the day after that skill ends. A gate
/// neither names holds it to its own start day. No skill moves later. Pure.
List<StarterSkill> removeStarterSkill(
  List<StarterSkill> skills,
  String key, {
  required int today,
  Map<String, int> openEnds = const {},
}) {
  final out = <StarterSkill>[];
  final endOf = <String, int>{};
  var cursor = today;
  for (final s in skills) {
    if (s.key == key) continue;
    final gate = [
      for (final g in s.gate)
        if (g != key) g
    ];
    final beside = s.waitsFor != null;
    var start = beside ? today : cursor;
    for (final g in gate) {
      final ready = endOf[g] ??
          switch (openEnds[g]) { final e? => e + 1, null => s.startDay };
      if (ready > start) start = ready;
    }
    if (start > s.startDay) start = s.startDay;
    final shift = start - s.startDay;
    final d = s.draft;
    final moved = _with(s,
        gate: gate,
        startDay: start,
        draft: shift == 0
            ? d
            : d.copyWith(
                endDay: d.endDay + shift,
                milestoneDay:
                    d.milestoneDay == null ? null : d.milestoneDay! + shift,
                examDay: d.examDay == null ? null : d.examDay! + shift,
              ));
    out.add(moved);
    endOf[s.key] = moved.draft.endDay;
    if (!beside) cursor = moved.draft.endDay;
  }
  return out;
}

/// [s] with a new [gate], [draft] or [startDay].
StarterSkill _with(StarterSkill s,
        {List<String>? gate, SmallGoalDraft? draft, int? startDay}) =>
    StarterSkill(
      key: s.key,
      draft: draft ?? s.draft,
      startDay: startDay ?? s.startDay,
      roots: s.roots,
      gate: gate ?? s.gate,
      waitsFor: s.waitsFor,
    );

/// [s] with the learner's [canDo] and [keyPhrase]. The success questions are drafted again from
/// the new can-do. Pure.
StarterSkill editStarterSkill(StarterSkill s,
    {required String canDo, required String keyPhrase}) {
  final d = s.draft;
  return _with(s,
      draft: SmallGoalDraft(
        canDo: canDo.trim(),
        toolIds: d.toolIds,
        keyPhrase: keyPhrase.trim(),
        successQuestions: draftSuccessQuestions(canDo.trim()),
        endDay: d.endDay,
        milestoneDay: d.milestoneDay,
        examDay: d.examDay,
        ifThen: d.ifThen,
        source: d.source,
      ));
}

/// The learner's edit of one skill on the review screen ([editStarterSkill]).
typedef StarterEdit = ({String canDo, String keyPhrase});

/// [skills] with each edit of [edits] applied to the skill of its key ([editStarterSkill]). An
/// edit whose key no skill has is dropped (Task 25, ruling 3A). Pure.
List<StarterSkill> applyStarterEdits(
        List<StarterSkill> skills, Map<String, StarterEdit> edits) =>
    [
      for (final s in skills)
        if (edits[s.key] case final e?)
          editStarterSkill(s, canDo: e.canDo, keyPhrase: e.keyPhrase)
        else
          s
    ];

/// The small goals [skills] save as, serving [big]. [idOf] names each one. A gate names the
/// small goal ids of kept skills, passes a gate id in [openIds] (an existing small goal of the
/// goal) through unchanged, and drops any other key. A waiting skill adds [kKanjiItemsGate].
/// Each keeps its start day and roots. Pure.
List<SmallGoal> starterSmallGoals(
  List<StarterSkill> skills, {
  required BigGoal big,
  required String Function(StarterSkill skill) idOf,
  ItemCatalog? catalog,
  Set<String> openIds = const {},
}) {
  final ids = {for (final s in skills) s.key: idOf(s)};
  return [
    for (final s in skills)
      () {
        final g = buildSmallGoal(s.draft,
            id: ids[s.key]!, big: big, today: s.startDay, catalog: catalog);
        return SmallGoal(
          id: g.id,
          bigGoalId: g.bigGoalId,
          canDo: g.canDo,
          itemIds: g.itemIds,
          gate: [
            for (final k in s.gate)
              if (ids[k] ?? (openIds.contains(k) ? k : null) case final id?) id,
            if (s.waitsFor != null) kKanjiItemsGate,
          ],
          roots: s.roots,
          startDay: g.startDay,
          endDay: g.endDay,
          milestoneDay: g.milestoneDay,
          keyPhrase: g.keyPhrase,
          successQuestions: g.successQuestions,
          ifThen: g.ifThen,
        );
      }(),
  ];
}

/// [big]'s open skills in [smallGoals]: active and not done, locked or not. [starterTree] reads
/// them as its openSkills, so a second tree on a goal with skills proposes no repeat. Pure.
List<SmallGoal> openSkillsOfGoal(BigGoal big, Iterable<SmallGoal> smallGoals) =>
    [
      for (final s in smallGoals)
        if (s.bigGoalId == big.id && s.status == GoalStatus.active && !s.isDone)
          s,
    ];

/// The tools of [big]'s open skills ([openSkillsOfGoal]). A proposed skill whose tools all sit here
/// is left out. Pure.
Set<String> coveredToolsOf(BigGoal big, Iterable<SmallGoal> smallGoals) => {
      for (final s in openSkillsOfGoal(big, smallGoals)) ...s.itemIds,
    };

/// Saves the small goals of a starter tree, all at once.
typedef SmallGoalsSaver = Future<void> Function(List<SmallGoal> goals);

/// Saves a big goal whose due day the starter tree moved (#397).
typedef BigGoalSaver = Future<void> Function(BigGoal goal);

/// The starter tree screen.
class StarterTreeWidget extends StatefulWidget {
  const StarterTreeWidget({
    super.key,
    this.bigGoalId,
    this.goals,
    this.store,
    this.catalog,
    this.save,
    this.saveBig,
    this.clock = const SystemClock(),
    this.newId,
  });

  static String routeName = 'quietRoomStarterTree';
  static String routePath = '/quietRoomStarterTree';

  /// The big goal the tree serves. Null or empty takes the main goal.
  final String? bigGoalId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;

  /// Null saves to the account's goal store in one batch.
  final SmallGoalsSaver? save;

  /// Saves the big goal when the learner took a later due day. Null saves to the account's
  /// goal store.
  final BigGoalSaver? saveBig;
  final Clock clock;

  /// Makes each new small goal's id. Null uses the clock.
  final String Function()? newId;

  @override
  State<StarterTreeWidget> createState() => _StarterTreeWidgetState();
}

class _StarterTreeWidgetState extends State<StarterTreeWidget> {
  bool _loaded = false;
  Object? _error;
  GoalSource? _source;
  BigGoal? _big;
  ItemCatalog? _catalog;
  Map<String, MasteryState> _mastery = const {};

  /// The goal's open skills, locked or not ([openSkillsOfGoal]). A proposed skill they cover whole
  /// is left out, and a later skill waits on them and on the left-out skill's own gate (#382).
  List<SmallGoal> _open = const [];

  /// The template picked on step 1. Null shows step 1.
  StarterTemplate? _template;

  /// The proposed skills the learner keeps, in tree order.
  List<StarterSkill> _skills = const [];

  /// How many skills the due day left out of the proposal, and the due day that keeps them all
  /// (#397).
  int _leftOut = 0;
  int? _dueDayForAll;

  /// The later due day the learner took, or null to keep the big goal's. Save saves it.
  int? _movedDueDay;

  /// The skill keys the learner removed, and the can-do and key phrase of each skill they
  /// edited, by key. A new proposal of the same template re-applies both (Task 25, ruling 3A).
  final Set<String> _removed = {};
  final Map<String, StarterEdit> _edits = {};

  /// The key of the skill being edited, or null.
  String? _editing;
  final _canDo = TextEditingController();
  final _keyPhrase = TextEditingController();

  bool _saving = false;
  Object? _saveError;
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StarterTreeWidget old) {
    super.didUpdateWidget(old);
    if (old.bigGoalId != widget.bigGoalId ||
        old.goals != widget.goals ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _loaded = false;
      _error = null;
      _template = null;
      _skills = const [];
      _leftOut = 0;
      _dueDayForAll = null;
      _movedDueDay = null;
      _removed.clear();
      _edits.clear();
      _editing = null;
      _load();
    }
  }

  @override
  void dispose() {
    _canDo.dispose();
    _keyPhrase.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = widget.goals ?? sharedGoalSource();
      final goals = await source.load();
      final id = widget.bigGoalId;
      final big = id == null || id.isEmpty
          ? mainGoalOf(goals.bigGoals)
          : goals.bigGoals
              .where((b) => b.id == id && b.status == GoalStatus.active)
              .firstOrNull;
      if (big == null) {
        if (mounted && load == _loads) {
          setState(() {
            _source = source;
            _big = null;
            _loaded = true;
          });
        }
        return;
      }
      final store = widget.store ?? await sharedJpStore();
      final mastery = await store.allMastery();
      final catalog = widget.catalog ?? await ItemCatalog.load();
      final open = openSkillsOfGoal(big, goals.smallGoals);
      if (mounted && load == _loads) {
        setState(() {
          _source = source;
          _big = big;
          _open = open;
          _mastery = mastery;
          _catalog = catalog;
          _loaded = true;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the starter tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// The big goal the tree is proposed for: the goal, with the later due day once taken.
  BigGoal? get _target {
    final big = _big;
    final moved = _movedDueDay;
    return big == null || moved == null ? big : big.copyWith(dueDay: moved);
  }

  /// Picks [template] on step 1: a fresh tree, with no Remove or Edit of an earlier pick.
  void _pick(StarterTemplate template) {
    _removed.clear();
    _edits.clear();
    _template = template;
    _propose();
  }

  /// Proposes the picked template's tree by the target due day, leaves out each removed key,
  /// and re-applies each edit by key ([applyStarterEdits], Task 25, ruling 3A). The left-out
  /// count and the offered later due day then count only the skills on screen.
  void _propose() {
    final big = _target;
    final catalog = _catalog;
    final template = _template;
    if (big == null || catalog == null || template == null) return;
    setState(() {
      _saveError = null;
      final proposal = proposeStarterTree(
        big: big,
        template: template,
        catalog: catalog,
        today: widget.clock.today(),
        practiceDaysPerWeek:
            big.practiceDaysPerWeek ?? kDefaultPracticeDaysPerWeek,
        leftLearning: (id) => leftLearning(_mastery[id]),
        openSkills: _open,
        removed: _removed,
      );
      _skills = applyStarterEdits(proposal.skills, _edits);
      // An open editor stays open while its skill is still on screen.
      if (!_skills.any((s) => s.key == _editing)) _editing = null;
      _leftOut = proposal.leftOut;
      _dueDayForAll = proposal.dueDayForAll;
    });
  }

  /// Takes the due day that keeps every kept skill and proposes the tree again by it (#397). The
  /// learner's Removes and Edits carry over (Task 25, ruling 3A).
  void _takeLaterDueDay() {
    final later = _dueDayForAll;
    if (_template == null || later == null) return;
    _movedDueDay = later;
    _propose();
  }

  /// Records the Remove by key and proposes the tree again without it, so the later skills move
  /// up to close the gap and a skill the due day left out can now fit.
  void _remove(String key) {
    _removed.add(key);
    _propose();
  }

  void _edit(StarterSkill s) {
    _canDo.text = s.draft.canDo;
    _keyPhrase.text = s.draft.keyPhrase;
    setState(() => _editing = s.key);
  }

  void _editDone() {
    final key = _editing;
    if (key == null) return;
    setState(() {
      _edits[key] = (canDo: _canDo.text, keyPhrase: _keyPhrase.text);
      _skills = applyStarterEdits(_skills, {key: _edits[key]!});
      _editing = null;
    });
  }

  Future<void> _defaultSave(List<SmallGoal> goals) async {
    final source = _source;
    final store = source is GoalStore ? source : sharedGoalSource();
    if (store is! GoalStore) {
      throw StateError('Sign in to save a goal.');
    }
    await store.saveSmallGoals(goals);
  }

  Future<void> _defaultSaveBig(BigGoal goal) async {
    final source = _source;
    final store = source is GoalStore ? source : sharedGoalSource();
    if (store is! GoalStore) {
      throw StateError('Sign in to save a goal.');
    }
    await store.saveBigGoal(goal);
  }

  Future<void> _save() async {
    final big = _target;
    if (big == null || _saving || _skills.isEmpty || _editing != null) return;
    final moved = _movedDueDay != null;
    final stamp = widget.clock.now().microsecondsSinceEpoch;
    var n = 0;
    final goals = starterSmallGoals(
      _skills,
      big: big,
      idOf: (_) => widget.newId?.call() ?? 'small-$stamp-${n++}',
      catalog: _catalog,
      openIds: {for (final s in _open) s.id},
    );
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      // The later due day lands first, so no saved skill ends past the goal's due day.
      if (moved) await (widget.saveBig ?? _defaultSaveBig)(big);
      await (widget.save ?? _defaultSave)(goals);
      if (!mounted) return;
      setState(() => _saving = false);
      popOrGo(
          context,
          Uri(path: GoalTreeWidget.routePath, queryParameters: {'goal': big.id})
              .toString());
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving a starter tree');
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child:
              qrLoadingOr(context, _error, 'Could not open the starter tree:'));
    }
    final t = QuietRoomTokens.of(context);
    final big = _big;
    if (big == null) {
      return QrStudyScaffold(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          child: Text(kStarterNoGoalLine,
              style: qrText(t, size: 15, color: t.inkMuted)),
        ),
      );
    }
    final template = _template;
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          QrHeading(big.endState, size: 24),
          const SizedBox(height: 4),
          Text(kBuildStarterTreeLine,
              style: qrText(t, size: 13, color: t.inkMuted)),
          const SizedBox(height: 16),
          if (template == null) ..._step1(t) else ..._step2(t, template),
        ],
      ),
    );
  }

  List<Widget> _step1(QuietRoomTokens t) => [
        Text(kStarterPickLine, style: qrText(t, size: 15, color: t.inkStrong)),
        const SizedBox(height: 12),
        for (final tpl in StarterTemplate.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                QrSecondaryButton(
                  key: ValueKey('starter-template-${tpl.id}'),
                  label: tpl.label,
                  onPressed: () => _pick(tpl),
                ),
                const SizedBox(height: 4),
                Text(starterTemplateLine(tpl),
                    style: qrText(t, size: 13, color: t.inkMuted)),
              ],
            ),
          ),
      ];

  List<Widget> _step2(QuietRoomTokens t, StarterTemplate template) {
    final roots = {for (final s in _skills) ...s.roots};
    final n = _skills.length;
    return [
      Text(template.label,
          style:
              qrText(t, size: 15, weight: FontWeight.w600, color: t.inkStrong)),
      Align(
        alignment: Alignment.centerLeft,
        child: QrQuietLink(
          key: const ValueKey('starter-repick'),
          label: 'Pick another shape',
          onPressed: _saving
              ? null
              : () => setState(() {
                    // A later due day, a Remove or an Edit made for one shape does not
                    // carry to the next.
                    _template = null;
                    _editing = null;
                    _movedDueDay = null;
                    _removed.clear();
                    _edits.clear();
                    _leftOut = 0;
                    _dueDayForAll = null;
                  }),
        ),
      ),
      const SizedBox(height: 8),
      if (_movedDueDay case final moved?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(starterMovedDueLine(moved),
              key: const ValueKey('starter-moved-due'),
              style: qrText(t, size: 13, color: t.ink)),
        ),
      if (_leftOut > 0 && _target != null) ...[
        Text(starterLeftOutLine(_leftOut, _target!.dueDay),
            key: const ValueKey('starter-left-out'),
            style: qrText(t, size: 13, color: t.ink)),
        if (_dueDayForAll case final later?)
          Align(
            alignment: Alignment.centerLeft,
            child: QrQuietLink(
              key: const ValueKey('starter-later-due'),
              label: starterLaterDueLine(later),
              onPressed: _saving ? null : _takeLaterDueDay,
            ),
          ),
        const SizedBox(height: 8),
      ],
      if (_skills.isEmpty)
        Text(kStarterEmptyLine, style: qrText(t, size: 15, color: t.inkMuted))
      else
        // The trunk runs past every branch to the roots, as on the quest tree.
        Stack(children: [
          Positioned(
            left: 14,
            top: 0,
            bottom: 0,
            child: Container(
                key: const ValueKey('starter-trunk'),
                width: 4,
                color: t.brand300),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                for (final s in _skills) _branch(t, s),
                _roots(t, [
                  for (final r in CoreSkill.values)
                    if (roots.contains(r)) r
                ]),
              ],
            ),
          ),
        ]),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: QrPrimaryButton(
          key: const ValueKey('starter-save'),
          label: n == 1 ? 'Save 1 skill' : 'Save $n skills',
          onPressed: n == 0 || _saving || _editing != null ? null : _save,
        ),
      ),
      if (_saveError != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Could not save the tree: $_saveError',
              style: qrText(t, size: 13, color: t.ink)),
        ),
    ];
  }

  /// A skill's tools, by name. A word whose kana another tool of the tree shares shows its
  /// English beside it ([itemListLabel], #396).
  String _tools(StarterSkill s) {
    final catalog = _catalog;
    final sameKana = catalog == null
        ? const <String>{}
        : sameKanaOf([
            for (final k in _skills)
              for (final id in k.draft.toolIds)
                if (catalog.byId(id) case final item?) item
          ]);
    return [
      for (final id in s.draft.toolIds)
        if (catalog?.byId(id) case final item?)
          sameKana.contains(item.title)
              ? itemListLabel(item, sameKana: sameKana)
              : item.title
        else
          id
    ].join(', ');
  }

  Widget _branch(QuietRoomTokens t, StarterSkill s) {
    final byKey = {for (final k in _skills) k.key: k.draft.canDo};
    final openById = {for (final o in _open) o.id: o.canDo};
    final gated = s.gate.isNotEmpty || s.waitsFor != null;
    final editing = _editing == s.key;
    final small = qrText(t, size: 13, color: t.inkMuted);
    final body = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Semantics(
                label: gated ? 'Locked' : 'Opens first',
                child: ExcludeSemantics(
                  child: gated
                      ? MarkDot(
                          kind: MarkKind.dashed,
                          color: t.borderControl,
                          size: 20)
                      : MarkDot(
                          kind: MarkKind.ring, color: t.sage600, size: 20),
                )),
            const SizedBox(width: 8),
            Expanded(
              child: Text(s.draft.canDo,
                  style: qrText(t,
                      size: 15,
                      weight: FontWeight.w600,
                      color: gated ? t.inkMuted : t.inkStrong)),
            ),
          ]),
          const SizedBox(height: 6),
          if (s.draft.toolIds.isNotEmpty)
            Text('Tools: ${_tools(s)}', style: small),
          Text('Key phrase: ${s.draft.keyPhrase}', style: small),
          Text('${dayLabel(s.startDay)} to ${dayLabel(s.draft.endDay)}',
              style: small),
          if (s.gate.isNotEmpty)
            Text(
                'Opens after: ${[
                  for (final k in s.gate) byKey[k] ?? openById[k] ?? k
                ].join(', ')}',
                style: qrText(t, size: 13, color: t.ink)),
          if (s.waitsFor case final why?)
            Text(why, style: qrText(t, size: 13, color: t.ink)),
          if (editing) ..._editor(t) else _controls(s),
        ],
      ),
    );
    final card = gated
        ? CustomPaint(
            key: ValueKey('starter-card-${s.key}'),
            painter: DashedBorderPainter(color: t.borderControl),
            child: body)
        : DecoratedBox(
            key: ValueKey('starter-card-${s.key}'),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: body);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        // The branch leaves the trunk.
        Container(width: 14, height: 3, color: t.brand300),
        Expanded(child: card),
      ]),
    );
  }

  Widget _controls(StarterSkill s) => Wrap(spacing: 12, children: [
        QrQuietLink(
          key: ValueKey('starter-edit-${s.key}'),
          label: 'Edit',
          onPressed: _saving || _editing != null ? null : () => _edit(s),
        ),
        QrQuietLink(
          key: ValueKey('starter-remove-${s.key}'),
          label: 'Remove',
          onPressed: _saving ? null : () => _remove(s.key),
        ),
      ]);

  List<Widget> _editor(QuietRoomTokens t) {
    final ok =
        _canDo.text.trim().isNotEmpty && _keyPhrase.text.trim().isNotEmpty;
    return [
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('starter-edit-cando'),
        controller: _canDo,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Can-do'),
        style: qrText(t, size: 15, color: t.inkStrong),
      ),
      TextField(
        key: const ValueKey('starter-edit-phrase'),
        controller: _keyPhrase,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Key phrase'),
        style: qrText(t, size: 15, color: t.inkStrong),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 12, children: [
        QrPrimaryButton(
          key: const ValueKey('starter-edit-done'),
          label: 'Done',
          onPressed: ok ? _editDone : null,
        ),
        QrSecondaryButton(
          key: const ValueKey('starter-edit-cancel'),
          label: 'Cancel',
          onPressed: () => setState(() => _editing = null),
        ),
      ]),
    ];
  }

  Widget _roots(QuietRoomTokens t, List<CoreSkill> roots) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Container(width: 14, height: 3, color: t.brand300),
          Expanded(
            child: Container(
              key: const ValueKey('starter-roots'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.surfaceTinted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Roots', style: qrText(t, size: 13, color: t.inkMuted)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    for (final r in roots)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(coreSkillName(r),
                            style: qrText(t, size: 13, color: t.ink)),
                      ),
                  ]),
                ],
              ),
            ),
          ),
        ]),
      );
}
