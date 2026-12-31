// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// "I did it" and then-and-now (plan 2026-11-30, Task 17, End state 19; spec
// docs/learning-and-mastery-pathways.md, "Completion self-assessment").
//
// "I did it" ([SelfAssessmentWidget]) is the completion self-assessment of one goal skill (small
// goal). It opens only when nothing in the skill is in Learning ([selfAssessmentOpens]): an item
// the learner has not met yet is still in Learning. A skill that stays shut says why
// ([notReadyLines]): items still in Learning, a gate skill not done, or already done.
//
// It runs as four pages, after the FFAssess board (design update plan 2026-12-06, Task 9). Every
// answer is one tap, with no required free text, and "Back" keeps the answers:
//   1. the learner's own questions, the 3 success questions, "Yes" or "Not yet";
//   2. "How much help did you need?" and "How much English did you use?", each None, A little or
//      A lot;
//   3. "How did it feel?" one word, from [kFeelingStarters] or one the learner adds with
//      [kAddYourOwn]. A word added once is offered again on every later assessment
//      ([feelingChoices]). The page's button saves.
//   4. the celebration, below.
// Saving writes the assessment and marks the skill done on today's local day. Then the
// celebration page shows:
//   * the event, the can-do turned to the learner, then the key phrase and the feeling, quoted
//     ([celebrationLines]);
//   * the +1 lines, each with its skill colour dot ([plusOneLines]), as the FFAssess board lists
//     them (design update plan Task 12, Phase 2 ruling, 2026-12-09): a Words and a Grammar line
//     counted from the skill's items and their Mastered state, and in a listening skill a
//     Listening line as well, as the tree's `addsOf` counts them (onboarding plan Task 24,
//     ruling 6A), with "The rest count the day each is Mastered" ([kRestCountLine]) under a line
//     with items still to come, then 1 Conversation point ([kConversationPointLine]) with its "you
//     said" tag ([kYouSaidTag]). An item counts on the day it reaches Mastered and the can-do on
//     the learner's word, as `pointsForGoal` (goal_model.dart) scores them. The item kinds come
//     from the catalog: with none known, only the Conversation line shows;
//   * what the skill unlocks, the skills that open next ([unlocksOf]), with a "See the branch"
//     link ([kSeeTheBranch]) to the tree. Nothing to unlock shows neither;
//   * the units of the big goal so far and still waiting ([unitsOf]);
//   * "Do it again" and "Level up" after a "Not yet" or "A lot" of help ([offersRetry]). Neither
//     answer blocks completion. "Level up" shows after any assessment;
//   * last, [kBackToTheQuest], which opens the big goal's tree.
// No confetti and no streak.
//
// How much English is a trend on the big goal ([englishTrend]), drawn there as a small chart
// (big_goal_widget.dart), never a gate: nothing reads it to allow or stop a step.
//
// Then-and-now ([ThenAndNowWidget]) follows when the whole big goal is marked complete
// (big_goal_widget.dart). For each small goal it sets what the learner set out to do beside what
// stands now. It is reflection, not a test: no score and no pass mark.
//
// Both screens read a word the lessons merged into another word by that word's state
// (`goalItemState`, goal_model.dart, plan 2026-12-30-lesson-end-and-fixes, Task 2.1, #673). The
// merged words load after the screen shows (`loadMergedWords`, lesson_builder.dart).
//
// Saves go to the signed-in account's goal store (goal_store.dart).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/progress_marks.dart' show SkillDot;
import '/quiet_room/quiet_room_controls.dart'
    show QrPrimaryButton, QrQuietLink, QrSecondaryButton;
import '/quiet_room/report_caught.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart' show GoalSetupWidget, dayLabel;
import 'goal_source.dart';
import 'goal_store.dart';
import 'goal_tree_widget.dart'
    show
        GoalTreeWidget,
        SkillBranch,
        coreSkillName,
        gateLine,
        itemCoresOf,
        kGoalMissingLine,
        leftLearningIn;
import 'skill_detail_widget.dart' show kNoSkillLine;

/// Shown on a skill that still has an item in Learning.
const String kNotReadyLine =
    '"I did it" opens when every item of this skill has left Learning.';

/// Shown on a skill the learner already marked done.
const String kAlreadyDoneLine = 'You already did this one.';

/// The help question.
const String kHelpQuestion = 'How much help did you need?';

/// The English question.
const String kEnglishQuestion = 'How much English did you use?';

/// The feeling question.
const String kFeelingQuestion = 'How did it feel? Pick one word.';

/// The feeling words every learner starts with, from the FFAssess board. The learner can add
/// their own with [kAddYourOwn].
const List<String> kFeelingStarters = [
  'Nervous',
  'Fun',
  'Proud',
  'Hard',
  'Easy',
  'Surprised',
  'Close to her',
];

/// The chip that opens the box for a feeling word of the learner's own.
const String kAddYourOwn = '+ Add your own';

/// The last button of the celebration.
const String kBackToTheQuest = 'Back to the quest';

/// How many pages "I did it" has, the celebration included.
const int kIDidItPages = 4;

/// The point the can-do adds.
const String kConversationPointLine = '+1 Conversation';

/// The tag on a self-reported point.
const String kYouSaidTag = 'you said';

/// Under a Words, Grammar or Listening line with items not Mastered yet, in the FFAssess
/// board's words.
const String kRestCountLine = 'The rest count the day each is Mastered.';

/// The link from what a done skill unlocks to the tree.
const String kSeeTheBranch = 'See the branch';

/// Offered after a "Not yet" or "A lot" of help.
const String kDoItAgain = 'Do it again';

/// Offered after every assessment.
const String kLevelUp = 'Level up';

/// The then-and-now screen's title.
const String kThenAndNowTitle = 'Then and now';

/// Shown when then-and-now has no goal to show.
const String kNoCompleteGoalLine = 'No goal to look back on yet.';

/// Whether "I did it" opens for [skill] among [all]: the skill is not done, its gate is open,
/// and every item has left Learning in [mastery]. A word in [mergedWords] reads the word it
/// joined ([goalItemState]), here and in each function below. Pure.
bool selfAssessmentOpens(SmallGoal skill, Iterable<SmallGoal> all,
        Map<String, MasteryState> mastery,
        {MergedWords mergedWords = const {}}) =>
    skillStatus(skill, all,
        leftLearning: leftLearningIn(mastery, mergedWords)) ==
    SkillStatus.ready;

/// How many of [skill]'s items are still in Learning in [mastery].
int stillLearning(SmallGoal skill, Map<String, MasteryState> mastery,
        {MergedWords mergedWords = const {}}) =>
    skill.itemIds.length -
    itemsPastLearning(skill,
        leftLearning: leftLearningIn(mastery, mergedWords));

/// "1 item is still in Learning." or "3 items are still in Learning."
String stillLearningLine(int n) =>
    n == 1 ? '1 item is still in Learning.' : '$n items are still in Learning.';

/// Why "I did it" stays shut for [skill] among [all], first line first. Each status gives its
/// own reason. Empty when the screen opens. Pure.
///   * growing: [kNotReadyLine], then how many items are still in Learning.
///   * locked: the open gate, in the tree's words ([gateLine]). Its items do not matter yet.
///   * done: [kAlreadyDoneLine].
List<String> notReadyLines(
    SmallGoal skill, Iterable<SmallGoal> all, Map<String, MasteryState> mastery,
    {MergedWords mergedWords = const {}}) {
  final left = leftLearningIn(mastery, mergedWords);
  final status = skillStatus(skill, all, leftLearning: left);
  switch (status) {
    case SkillStatus.ready:
      return const [];
    case SkillStatus.growing:
      return [
        kNotReadyLine,
        stillLearningLine(
            stillLearning(skill, mastery, mergedWords: mergedWords)),
      ];
    case SkillStatus.locked:
      final byId = {for (final s in all) s.id: s};
      return [
        gateLine(SkillBranch(
          skill: skill,
          status: status,
          past: itemsPastLearning(skill, leftLearning: left),
          gate: [for (final id in openGates(skill, all)) byId[id]?.canDo ?? id],
        )),
      ];
    case SkillStatus.done:
      return const [kAlreadyDoneLine];
  }
}

/// Whether the screen offers "Do it again": a "Not yet" answer or "A lot" of help.
bool offersRetry(SelfAssessment a) =>
    a.answers.contains(SuccessAnswer.notYet) || a.help == HelpLevel.aLot;

/// The feeling words to offer: [kFeelingStarters], then each word the learner added in [past],
/// once, in the order first used. A word matches a word already offered in any case, so a
/// "proud" saved before the starters were capitalised is not offered beside "Proud". Pure.
List<String> feelingChoices(Iterable<SelfAssessment> past) {
  final own = <String>[];
  final seen = {for (final w in kFeelingStarters) w.toLowerCase()};
  final sorted = past.toList()..sort((a, b) => a.day.compareTo(b.day));
  for (final a in sorted) {
    final w = a.feeling.trim();
    if (w.isEmpty || !seen.add(w.toLowerCase())) continue;
    own.add(w);
  }
  return [...kFeelingStarters, ...own];
}

/// [canDo] turned to the learner: "I can tell her what I like." reads "You can tell her what
/// you like now."
String youCanLine(String canDo) {
  var text = canDo.trim();
  while (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  final swapped = text.split(' ').map((w) => switch (w) {
        'I' => 'you',
        'my' => 'your',
        'me' => 'you',
        'myself' => 'yourself',
        _ => w,
      });
  var line = swapped.join(' ');
  if (line.startsWith('you ')) line = 'Y${line.substring(1)}';
  if (!line.startsWith('You ')) return 'You did it: $line.';
  return '$line now.';
}

/// The short lines after the can-do, one picked per skill and day, so it does not read the
/// same each time.
const List<String> _celebrationTurns = [
  'Real words, to a real person.',
  'That was you, out loud, in Japanese.',
  'Out in the world, not on a card.',
  'Somebody heard you say it.',
];

/// "How it felt: “Close to her”."
String feelingLine(String feeling) => 'How it felt: “${feeling.trim()}”.';

/// The celebration of [skill] done on [day]: the event (the can-do turned to the learner), a
/// short turn, the key phrase, quoted, and the [feeling], quoted, when given. Pure.
List<String> celebrationLines(SmallGoal skill, int day, {String? feeling}) {
  final pick = (skill.id.codeUnits.fold<int>(day, (a, c) => a + c)).abs() %
      _celebrationTurns.length;
  return [
    youCanLine(skill.canDo),
    _celebrationTurns[pick],
    if (skill.keyPhrase.trim().isNotEmpty) '“${skill.keyPhrase.trim()}”',
    if (feeling != null && feeling.trim().isNotEmpty) feelingLine(feeling),
  ];
}

/// One +1 line of the celebration: the core skill the points count for, its words, and a
/// [note] under it, or null.
typedef PlusOneLine = ({
  CoreSkill skill,
  String label,
  bool youSaid,
  String? note
});

/// "2 to go. The rest count the day each is Mastered."
String restLine(int toGo) => '$toGo to go. $kRestCountLine';

/// The +1 lines the done [skill] adds, from the points rules (`pointsForGoal`, goal_model.dart).
/// They follow the tree's `addsOf` exactly (operator ruling 6A, 2026-12-13, Task 24), in
/// [CoreSkill] order:
///   * a Words, a Grammar and a Listening line, each when an item counts toward it
///     (`itemCoresOf`): Words for a word, Grammar for any other kind ([kindOf]), and in a
///     listening skill Listening as well for every item. "+N" counts the items Mastered (in
///     [mastery]) on or after [since], the big goal's start day. An item Mastered before
///     [since] was already the learner's and counts for none. An item not Mastered yet adds the
///     [restLine] note. An item with no known kind adds nothing;
///   * 1 Conversation point for the can-do, on the learner's word.
/// Pure.
List<PlusOneLine> plusOneLines(SmallGoal skill,
    {ItemKind? Function(String itemId)? kindOf,
    Map<String, MasteryState> mastery = const {},
    MergedWords mergedWords = const {},
    int? since}) {
  final kinds = <CoreSkill>{};
  final counted = <CoreSkill, int>{};
  final toGo = <CoreSkill, int>{};
  if (kindOf != null) {
    for (final id in skill.itemIds.toSet()) {
      final kind = kindOf(id);
      if (kind == null) continue;
      final day = goalItemState(id, mastery, mergedWords)?.masteredOn;
      for (final core in itemCoresOf(skill, kind)) {
        kinds.add(core);
        if (day == null) {
          toGo[core] = (toGo[core] ?? 0) + 1;
        } else if (since == null || day >= since) {
          counted[core] = (counted[core] ?? 0) + 1;
        }
      }
    }
  }
  return [
    for (final core in CoreSkill.values)
      if (core != CoreSkill.conversation && kinds.contains(core))
        (
          skill: core,
          label: '+${counted[core] ?? 0} ${coreSkillName(core)}',
          youSaid: false,
          note: (toGo[core] ?? 0) > 0 ? restLine(toGo[core]!) : null,
        ),
    (
      skill: CoreSkill.conversation,
      label: kConversationPointLine,
      youSaid: true,
      note: null,
    ),
  ];
}

/// The skills that open once [done] is done: each skill among [all] not done yet whose gate
/// names [done] and has no other gate still open. End day first (ties by id). [done] counts as
/// done even when [all] holds an older copy of it. Pure.
List<SmallGoal> unlocksOf(SmallGoal done, Iterable<SmallGoal> all) {
  final marked = done.isDone ? done : done.copyWith(doneDay: done.startDay);
  final after = [
    for (final s in all) s.id == done.id ? marked : s,
    if (!all.any((s) => s.id == done.id)) marked,
  ];
  return [
    for (final s in after)
      if (s.id != done.id &&
          !s.isDone &&
          s.gate.contains(done.id) &&
          openGates(s, after).isEmpty)
        s
  ]..sort((a, b) {
      final byEnd = a.endDay.compareTo(b.endDay);
      return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
    });
}

/// "Unlocks: I can chat. · I can plan a trip."
String unlocksLine(List<SmallGoal> unlocks) =>
    'Unlocks: ${unlocks.map((s) => s.canDo.trim()).join(' · ')}';

/// The units of [big]: points so far (items Mastered since it began, and can-dos done) and
/// items still waiting for Mastered. Each id a skill lists is one unit, as on the tree's bar.
/// Pure.
({int soFar, int waiting}) unitsOf(BigGoal big, Iterable<SmallGoal> smallGoals,
    Map<String, MasteryState> mastery,
    {MergedWords mergedWords = const {}}) {
  final masteredOn = {
    for (final s in smallGoals)
      for (final id in s.itemIds)
        if (goalItemState(id, mastery, mergedWords)?.masteredOn case final day?)
          id: day
  };
  return (
    soFar: pointsForGoal(big, smallGoals, masteredOn: masteredOn).length,
    waiting: waitingUnits(big, smallGoals, masteredOn: masteredOn).length,
  );
}

/// "2 units so far on this goal. 1 still waiting."
String unitsLine(({int soFar, int waiting}) u) =>
    '${u.soFar} ${u.soFar == 1 ? 'unit' : 'units'} so far on this goal. '
    '${u.waiting} still waiting.';

/// The help answer's words.
String helpLabel(HelpLevel h) => switch (h) {
      HelpLevel.none => 'None',
      HelpLevel.aLittle => 'A little',
      HelpLevel.aLot => 'A lot',
      HelpLevel.unknown => '',
    };

/// The English answer's words.
String englishLabel(EnglishLevel e) => switch (e) {
      EnglishLevel.none => 'None',
      EnglishLevel.aLittle => 'A little',
      EnglishLevel.aLot => 'A lot',
      EnglishLevel.unknown => '',
    };

/// How much English, across the assessments of [big]'s small goals, oldest first. An answer a
/// later build wrote is left out. A trend to look at, never a gate. Pure.
List<EnglishLevel> englishTrend(BigGoal big, Iterable<SmallGoal> smallGoals,
    Iterable<SelfAssessment> assessments) {
  final mine = {
    for (final s in smallGoals)
      if (s.bigGoalId == big.id) s.id
  };
  final rows = [
    for (final a in assessments)
      if (mine.contains(a.smallGoalId) && a.english != EnglishLevel.unknown) a
  ]..sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0 ? byDay : a.smallGoalId.compareTo(b.smallGoalId);
    });
  return [for (final a in rows) a.english];
}

/// "How much English, oldest first: A lot, A little, None.", or null with no answers yet.
String? englishTrendLine(List<EnglishLevel> trend) => trend.isEmpty
    ? null
    : 'How much English, oldest first: '
        '${trend.map(englishLabel).join(', ')}.';

/// The goal store [source] writes to: [source] itself, else the signed-in account's. Null when
/// no account is signed in.
GoalStore? writableGoalStore(GoalSource? source) {
  if (source is GoalStore) return source;
  final shared = sharedGoalSource();
  return shared is GoalStore ? shared : null;
}

/// Every self-assessment [source] holds: none unless it is a goal store. The shared default
/// ([SharedGoalSource]) reads the signed-in account's goal store.
Future<List<SelfAssessment>> assessmentsOf(GoalSource? source) async {
  final resolved = source is SharedGoalSource ? sharedGoalSource() : source;
  if (resolved is! GoalStore) return const [];
  return resolved.assessments();
}

/// The "I did it" screen of one goal skill.
class SelfAssessmentWidget extends StatefulWidget {
  const SelfAssessmentWidget({
    super.key,
    required this.skillId,
    this.goals,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
  });

  static String routeName = 'quietRoomIDidIt';
  static String routePath = '/quietRoomIDidIt';

  final String skillId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Handed to the small goal setup that "Do it again" and "Level up" open. It also names the
  /// item kinds for the celebration's Words, Grammar and Listening lines. Null loads the shipped
  /// catalog in the setup, and here after the save.
  final ItemCatalog? catalog;
  final Clock clock;

  @override
  State<SelfAssessmentWidget> createState() => _SelfAssessmentWidgetState();
}

class _SelfAssessmentWidgetState extends State<SelfAssessmentWidget> {
  bool _loaded = false;
  Object? _error;
  GoalSource? _source;
  JpStore? _store;
  GoalSnapshot _goals = GoalSnapshot.empty;
  Map<String, MasteryState> _mastery = const {};

  /// The words the lessons merged into another word. None until they load.
  MergedWords _mergedWords = const {};
  SmallGoal? _skill;
  List<String> _feelings = kFeelingStarters;

  List<SuccessAnswer?> _answers = const [];
  HelpLevel? _help;
  EnglishLevel? _english;
  String? _feeling;
  final _own = TextEditingController();

  /// The page of the questions on show, 0 to 2. The celebration shows once [_done] is set.
  int _page = 0;

  /// Whether the box for a word of the learner's own is open.
  bool _addingOwn = false;

  bool _saving = false;
  Object? _saveError;

  /// The saved assessment, once the skill is done.
  SelfAssessment? _done;

  /// The item kinds for the Words, Grammar and Listening lines: [SelfAssessmentWidget.catalog],
  /// else the shipped catalog, loaded once the celebration shows. Null until then, or if it fails.
  ItemCatalog? _catalog;

  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SelfAssessmentWidget old) {
    super.didUpdateWidget(old);
    if (old.skillId != widget.skillId ||
        old.goals != widget.goals ||
        old.store != widget.store) {
      _loaded = false;
      _error = null;
      _done = null;
      _page = 0;
      _help = null;
      _english = null;
      _feeling = null;
      _addingOwn = false;
      _load();
    }
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = widget.goals ?? sharedGoalSource();
      final store = widget.store ?? await sharedJpStore();
      final goals = await source.load();
      final mastery = await store.allMastery();
      final past = await assessmentsOf(source);
      final skill =
          goals.smallGoals.where((s) => s.id == widget.skillId).firstOrNull;
      if (mounted && load == _loads) {
        setState(() {
          _source = source;
          _store = store;
          _goals = goals;
          _mastery = mastery;
          _skill = skill;
          _catalog = widget.catalog;
          _feelings = feelingChoices(past);
          _answers = List.filled(
              skill?.successQuestions.length ?? kSuccessQuestionCount, null);
          _loaded = true;
        });
      }
      if (skill != null && skill.itemIds.isNotEmpty) {
        final merged = await loadMergedWords();
        if (mounted && load == _loads) setState(() => _mergedWords = merged);
      }
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading "I did it" for ${widget.skillId}');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  bool get _questionsAnswered => _answers.every((a) => a != null);

  bool get _helpAndEnglishAnswered => _help != null && _english != null;

  bool get _complete =>
      _questionsAnswered &&
      _helpAndEnglishAnswered &&
      (_feeling?.trim().isNotEmpty ?? false);

  void _addOwn() {
    final word = _own.text.trim();
    if (word.isEmpty) return;
    setState(() {
      final same = _feelings
          .where((w) => w.toLowerCase() == word.toLowerCase())
          .firstOrNull;
      if (same == null) _feelings = [..._feelings, word];
      _feeling = same ?? word;
      _own.clear();
      _addingOwn = false;
    });
  }

  /// Opens the big goal's tree. Under the app's router it pops the screens pushed over the
  /// router's page and goes to the tree's route; without a router it replaces this screen.
  void _backToQuest(SmallGoal skill) {
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    if (router != null) {
      navigator.popUntil((route) => route.settings is Page);
      router.go(Uri(
          path: GoalTreeWidget.routePath,
          queryParameters: {'goal': skill.bigGoalId}).toString());
      return;
    }
    navigator.pushReplacement(MaterialPageRoute<void>(
      builder: (_) => GoalTreeWidget(
        goalId: skill.bigGoalId,
        goals: _source,
        store: _store,
        catalog: widget.catalog,
      ),
    ));
  }

  Future<void> _submit() async {
    final skill = _skill;
    if (skill == null || !_complete || _saving) return;
    final today = widget.clock.today();
    final assessment = SelfAssessment(
      smallGoalId: skill.id,
      day: today,
      answers: [for (final a in _answers) a!],
      help: _help!,
      english: _english!,
      feeling: _feeling!.trim(),
    );
    final done = skill.copyWith(doneDay: today);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final load = _loads;
    try {
      final store = writableGoalStore(_source);
      if (store == null) throw StateError('Sign in to save.');
      await store.saveAssessment(assessment);
      await store.saveSmallGoal(done);
      if (!mounted || load != _loads) return;
      final smalls = [
        for (final s in _goals.smallGoals) s.id == done.id ? done : s
      ];
      setState(() {
        _saving = false;
        _skill = done;
        _goals = GoalSnapshot(bigGoals: _goals.bigGoals, smallGoals: smalls);
        _done = assessment;
      });
      if (_catalog == null && done.itemIds.isNotEmpty) await _loadCatalog(load);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving "I did it"');
      if (mounted && load == _loads) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
    }
  }

  /// Loads the shipped catalog for the Words, Grammar and Listening lines, after the celebration
  /// shows. Until it loads, or if it fails, only the Conversation line shows.
  Future<void> _loadCatalog(int load) async {
    try {
      final catalog = await ItemCatalog.load();
      if (mounted && load == _loads) setState(() => _catalog = catalog);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the "I did it" catalog');
    }
  }

  Future<void> _openSetup({required bool again}) async {
    final skill = _skill;
    if (skill == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GoalSetupWidget(
        bigGoalId: skill.bigGoalId,
        againSkillId: again ? skill.id : null,
        goals: _source,
        store: _store,
        catalog: widget.catalog,
        clock: widget.clock,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open "I did it":'));
    }
    final t = QuietRoomTokens.of(context);
    final skill = _skill;
    final List<Widget> children;
    if (skill == null) {
      children = [
        Text(kNoSkillLine, style: qrText(t, size: 15, color: t.inkMuted)),
      ];
    } else if (_done case final done?) {
      children = _doneView(t, skill, done);
    } else if (notReadyLines(skill, _goals.smallGoals, _mastery,
            mergedWords: _mergedWords)
        case final why when why.isNotEmpty) {
      children = [
        Text(skill.canDo, style: qrTitle(t, size: 24)),
        const SizedBox(height: 10),
        Text(why.first, style: qrText(t, size: 15, color: t.ink)),
        for (final line in why.skip(1)) ...[
          const SizedBox(height: 4),
          Text(line, style: qrText(t, size: 14, color: t.inkMuted)),
        ],
      ];
    } else {
      children = _form(t, skill);
    }
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: children,
      ),
    );
  }

  Widget _heading(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text,
            style: qrText(t,
                size: 15, weight: FontWeight.w600, color: t.inkStrong)),
      );

  Widget _chip<T>(String key, String label, T value, T? selected,
          void Function(T) pick) =>
      ChoiceChip(
        key: ValueKey(key),
        label: Text(label),
        selected: selected == value,
        onSelected: (_) => setState(() => pick(value)),
      );

  /// The page marker: one dot per page, the page on show filled. Its semantics label reads
  /// "Page 2 of 4".
  Widget _pageDots(QuietRoomTokens t, int page) => Semantics(
        container: true,
        label: 'Page ${page + 1} of $kIDidItPages',
        child: ExcludeSemantics(
          child: Row(children: [
            for (var i = 0; i < kIDidItPages; i++)
              Container(
                width: i == page ? 18 : 6,
                height: 6,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: i == page ? t.inkStrong : t.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ]),
        ),
      );

  /// "Back" to the page before, unless [back] is false, and the page's [forward] button.
  Widget _pageButtons(QuietRoomTokens t,
          {required Widget forward, bool back = true}) =>
      Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Row(children: [
          if (back)
            QrSecondaryButton(
              key: const ValueKey('ia-back'),
              onPressed: () => setState(() => _page--),
              label: 'Back',
            ),
          const Spacer(),
          forward,
        ]),
      );

  Widget _next(bool ready) => QrPrimaryButton(
        key: const ValueKey('ia-next'),
        onPressed: ready ? () => setState(() => _page++) : null,
        label: 'Next',
      );

  /// The question page on show: [_page] 0, 1 or 2.
  List<Widget> _form(QuietRoomTokens t, SmallGoal skill) => [
        _pageDots(t, _page),
        const SizedBox(height: 14),
        Text('I did it', style: qrTitle(t, size: 26)),
        const SizedBox(height: 6),
        Text(skill.canDo, style: qrText(t, size: 15, color: t.inkMuted)),
        ...switch (_page) {
          0 => _questionsPage(t, skill),
          1 => _helpPage(t),
          _ => _feelingPage(t),
        },
      ];

  /// Page 1: the learner's own questions.
  List<Widget> _questionsPage(QuietRoomTokens t, SmallGoal skill) => [
        for (var i = 0; i < skill.successQuestions.length; i++) ...[
          _heading(t, skill.successQuestions[i]),
          Wrap(spacing: 8, children: [
            _chip('ia-q$i-yes', 'Yes', SuccessAnswer.yes, _answers[i],
                (v) => _answers[i] = v),
            _chip('ia-q$i-notYet', 'Not yet', SuccessAnswer.notYet, _answers[i],
                (v) => _answers[i] = v),
          ]),
        ],
        _pageButtons(t, back: false, forward: _next(_questionsAnswered)),
      ];

  /// Page 2: help and English.
  List<Widget> _helpPage(QuietRoomTokens t) => [
        _heading(t, kHelpQuestion),
        Wrap(spacing: 8, children: [
          for (final h in [HelpLevel.none, HelpLevel.aLittle, HelpLevel.aLot])
            _chip(
                'ia-help-${h.name}', helpLabel(h), h, _help, (v) => _help = v),
        ]),
        _heading(t, kEnglishQuestion),
        Wrap(spacing: 8, children: [
          for (final e in [
            EnglishLevel.none,
            EnglishLevel.aLittle,
            EnglishLevel.aLot
          ])
            _chip('ia-english-${e.name}', englishLabel(e), e, _english,
                (v) => _english = v),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              'A little means 1 or 2 English words, then back to '
              'Japanese.',
              style: qrText(t, size: 13, color: t.inkMuted)),
        ),
        _pageButtons(t, forward: _next(_helpAndEnglishAnswered)),
      ];

  /// Page 3: the feeling word. Its button saves.
  List<Widget> _feelingPage(QuietRoomTokens t) => [
        _heading(t, kFeelingQuestion),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in _feelings)
            _chip('ia-feeling-$w', w, w, _feeling, (v) => _feeling = v),
          if (!_addingOwn)
            ActionChip(
              key: const ValueKey('ia-add-own'),
              label: const Text(kAddYourOwn),
              onPressed: () => setState(() => _addingOwn = true),
            ),
        ]),
        if (_addingOwn) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('ia-feeling-own'),
                controller: _own,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _addOwn(),
                decoration: const InputDecoration(
                  labelText: 'Your own word',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            QrSecondaryButton(
              key: const ValueKey('ia-feeling-add'),
              onPressed: _own.text.trim().isEmpty ? null : _addOwn,
              label: 'Add',
            ),
          ]),
        ],
        _pageButtons(t,
            forward: QrPrimaryButton(
              key: const ValueKey('ia-submit'),
              onPressed: _complete && !_saving ? _submit : null,
              label: _saving ? 'Saving…' : 'Finish',
            )),
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Could not save: $_saveError',
                style: qrText(t, size: 14, color: t.clay600)),
          ),
      ];

  /// One +1 line: the skill's colour dot, the points, for a self-reported point the "you said"
  /// tag, and the line's note under it.
  Widget _plusOne(QuietRoomTokens t, PlusOneLine line) => Padding(
        key: ValueKey('ia-point-${line.skill.name}'),
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _plusOneRow(t, line),
            if (line.note case final note?)
              Padding(
                padding: const EdgeInsets.only(left: 18, top: 2),
                child: Text(note,
                    key: ValueKey('ia-rest-${line.skill.name}'),
                    style: qrText(t, size: 13, color: t.inkMuted)),
              ),
          ],
        ),
      );

  Widget _plusOneRow(QuietRoomTokens t, PlusOneLine line) => Row(children: [
        SkillDot(skill: line.skill, size: 10),
        const SizedBox(width: 8),
        Text(line.label,
            key: line.skill == CoreSkill.conversation
                ? const ValueKey('ia-point')
                : null,
            style: qrText(t,
                size: 15, weight: FontWeight.w600, color: t.inkStrong)),
        if (line.youSaid) ...[
          const SizedBox(width: 8),
          Container(
            key: const ValueKey('ia-you-said'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(kYouSaidTag,
                style: qrText(t, size: 12, color: t.inkMuted)),
          ),
        ],
      ]);

  /// What the done [skill] unlocks, with the "See the branch" link to the tree. Empty when it
  /// unlocks nothing.
  List<Widget> _unlocks(QuietRoomTokens t, SmallGoal skill) {
    final next = unlocksOf(skill, _goals.smallGoals);
    if (next.isEmpty) return const [];
    return [
      const SizedBox(height: 14),
      Text(unlocksLine(next),
          key: const ValueKey('ia-unlocks'),
          style: qrText(t, size: 15, weight: FontWeight.w600, color: t.ink)),
      Align(
        alignment: Alignment.centerLeft,
        child: QrQuietLink(
          key: const ValueKey('ia-see-branch'),
          onPressed: () => _backToQuest(skill),
          label: kSeeTheBranch,
        ),
      ),
    ];
  }

  /// Page 4: the celebration.
  List<Widget> _doneView(
      QuietRoomTokens t, SmallGoal skill, SelfAssessment done) {
    final lines = celebrationLines(skill, done.day, feeling: done.feeling);
    final retry = offersRetry(done);
    final catalog = _catalog;
    final big =
        _goals.bigGoals.where((b) => b.id == skill.bigGoalId).firstOrNull;
    final units = big == null
        ? null
        : unitsOf(big, _goals.smallGoals, _mastery, mergedWords: _mergedWords);
    final points = plusOneLines(skill,
        kindOf: catalog == null ? null : (id) => catalog.byId(id)?.kind,
        mastery: _mastery,
        mergedWords: _mergedWords,
        since: big?.startDay);
    return [
      _pageDots(t, kIDidItPages - 1),
      const SizedBox(height: 14),
      Text(lines.first,
          key: const ValueKey('ia-celebration'), style: qrTitle(t, size: 24)),
      for (final line in lines.skip(1))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(line, style: qrText(t, size: 17, color: t.inkStrong)),
        ),
      const SizedBox(height: 12),
      for (final line in points) _plusOne(t, line),
      if (units != null) ...[
        const SizedBox(height: 8),
        Text(unitsLine(units),
            key: const ValueKey('ia-units'),
            style: qrText(t, size: 14, color: t.ink)),
      ],
      ..._unlocks(t, skill),
      const SizedBox(height: 20),
      if (retry)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
              'It still counts. You can do it again, or level up to the next '
              'goal.',
              style: qrText(t, size: 14, color: t.inkMuted)),
        ),
      Wrap(spacing: 10, runSpacing: 10, children: [
        if (retry)
          QrSecondaryButton(
            key: const ValueKey('ia-again'),
            onPressed: () => _openSetup(again: true),
            label: kDoItAgain,
          ),
        QrSecondaryButton(
          key: const ValueKey('ia-level-up'),
          onPressed: () => _openSetup(again: false),
          label: kLevelUp,
        ),
      ]),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        child: QrPrimaryButton(
          key: const ValueKey('ia-back-to-quest'),
          onPressed: () => _backToQuest(skill),
          label: kBackToTheQuest,
        ),
      ),
    ];
  }
}

/// One small goal, then and now.
class ThenAndNow {
  const ThenAndNow({
    required this.skill,
    required this.past,
    required this.mastered,
    this.last,
  });

  final SmallGoal skill;

  /// Its items past Learning now.
  final int past;

  /// Its items Mastered now.
  final int mastered;

  /// The learner's latest "I did it", or null.
  final SelfAssessment? last;

  int get total => skill.itemIds.length;
}

/// Then and now on each small goal of [big], end day first (ties by id). Pure.
List<ThenAndNow> thenAndNowOf(
  BigGoal big,
  Iterable<SmallGoal> smallGoals,
  Map<String, MasteryState> mastery,
  Iterable<SelfAssessment> assessments, {
  MergedWords mergedWords = const {},
}) {
  final left = leftLearningIn(mastery, mergedWords);
  final skills = [
    for (final s in smallGoals)
      if (s.bigGoalId == big.id) s
  ]..sort((a, b) {
      final byEnd = a.endDay.compareTo(b.endDay);
      return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
    });
  return [
    for (final s in skills)
      ThenAndNow(
        skill: s,
        past: itemsPastLearning(s, leftLearning: left),
        mastered: s.itemIds
            .where((id) =>
                goalItemState(id, mastery, mergedWords)?.status ==
                MasteryStatus.mastered)
            .length,
        last: assessments
            .where((a) => a.smallGoalId == s.id)
            .fold<SelfAssessment?>(null,
                (best, a) => best == null || a.day >= best.day ? a : best),
      ),
  ];
}

/// "Then: set on Sat, Dec 12, with 3 items to learn."
String thenLine(ThenAndNow r) =>
    'Then: set on ${dayLabel(r.skill.startDay)}, with ${r.total} '
    '${r.total == 1 ? 'item' : 'items'} to learn.';

/// "Now: 2 of 3 past Learning, 1 Mastered."
String nowLine(ThenAndNow r) =>
    'Now: ${r.past} of ${r.total} past Learning, ${r.mastered} Mastered.';

/// Then-and-now on a big goal: a look back, never a test.
class ThenAndNowWidget extends StatefulWidget {
  const ThenAndNowWidget({super.key, this.goalId, this.goals, this.store});

  static String routeName = 'quietRoomThenAndNow';
  static String routePath = '/quietRoomThenAndNow';

  /// The big goal to look back on. Null or empty shows [kNoCompleteGoalLine].
  final String? goalId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  @override
  State<ThenAndNowWidget> createState() => _ThenAndNowWidgetState();
}

class _ThenAndNowWidgetState extends State<ThenAndNowWidget> {
  bool _loaded = false;
  Object? _error;
  BigGoal? _goal;
  List<ThenAndNow> _rows = const [];
  List<EnglishLevel> _trend = const [];
  int _loads = 0;

  bool get _named => widget.goalId != null && widget.goalId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ThenAndNowWidget old) {
    super.didUpdateWidget(old);
    if (old.goalId != widget.goalId ||
        old.goals != widget.goals ||
        old.store != widget.store) {
      _loaded = false;
      _error = null;
      _load();
    }
  }

  Future<void> _load() async {
    final load = ++_loads;
    if (!_named) {
      // Called from initState or didUpdateWidget, so the next build shows it.
      _loaded = true;
      return;
    }
    try {
      final source = widget.goals ?? sharedGoalSource();
      final goals = await source.load();
      final goal =
          goals.bigGoals.where((b) => b.id == widget.goalId).firstOrNull;
      var rowsOf = (MergedWords mergedWords) => const <ThenAndNow>[];
      var trend = const <EnglishLevel>[];
      if (goal != null) {
        final store = widget.store ?? await sharedJpStore();
        final mastery = await store.allMastery();
        final assessments = await assessmentsOf(source);
        rowsOf = (mergedWords) => thenAndNowOf(
            goal, goals.smallGoals, mastery, assessments,
            mergedWords: mergedWords);
        trend = englishTrend(goal, goals.smallGoals, assessments);
      }
      if (mounted && load == _loads) {
        setState(() {
          _goal = goal;
          _rows = rowsOf(const {});
          _trend = trend;
          _loaded = true;
        });
      }
      if (goal != null) {
        final merged = await loadMergedWords();
        if (mounted && load == _loads) setState(() => _rows = rowsOf(merged));
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading then and now');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open then and now:'));
    }
    final t = QuietRoomTokens.of(context);
    final goal = _goal;
    if (goal == null) {
      return QrStudyScaffold(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          child: Text(_named ? kGoalMissingLine : kNoCompleteGoalLine,
              style: qrText(t, size: 15, color: t.inkMuted)),
        ),
      );
    }
    final trend = englishTrendLine(_trend);
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          Text(kThenAndNowTitle, style: qrTitle(t, size: 26)),
          const SizedBox(height: 6),
          Text(goal.endState, style: qrText(t, size: 15, color: t.inkStrong)),
          const SizedBox(height: 6),
          Text(
              'A look back for you, not a test. What can you do now that you '
              'could not do then?',
              style: qrText(t, size: 14, color: t.inkMuted)),
          if (trend != null) ...[
            const SizedBox(height: 10),
            Text(trend,
                key: const ValueKey('then-now-english'),
                style: qrText(t, size: 14, color: t.ink)),
          ],
          const SizedBox(height: 12),
          for (final r in _rows)
            Padding(
              key: ValueKey('then-now-${r.skill.id}'),
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.skill.canDo,
                      style: qrText(t,
                          size: 15,
                          weight: FontWeight.w600,
                          color: t.inkStrong)),
                  const SizedBox(height: 4),
                  Text(thenLine(r),
                      style: qrText(t, size: 14, color: t.inkMuted)),
                  Text(nowLine(r), style: qrText(t, size: 14, color: t.ink)),
                  if (r.last case final last?)
                    Text(
                        'You said: ${last.feeling}. English: '
                        '${englishLabel(last.english)}.',
                        style: qrText(t, size: 14, color: t.ink)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
