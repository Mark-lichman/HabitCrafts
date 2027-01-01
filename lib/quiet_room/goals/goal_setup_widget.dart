// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Setting a small goal (plan 2026-11-30, Task 16, End state 17; design update plan 2026-12-06,
// Task 10, the FFGoalSet board; spec docs/learning-and-mastery-pathways.md, "Good goals"). The
// learner sets one in under 2 minutes: tap a recommended goal, change what they like, tap Next
// to the summary card, tap Save.
//
// The setup runs in four steps ([kGoalSetupSteps]), each tagged with the goal checks it answers
// ([kGoalSetupStepTags], goal_checks.dart), then a summary card. A step bar opens any step.
//
// Step 1, pick the can-do (C2), first lists 2 to 4 recommended small goals
// ([recommendSmallGoals]) and "Write my own". A recommendation is one lesson sheet: its words or
// grammar are the tools, with a can-do, a key phrase, 3 success questions, an end date 2 weeks
// out and a milestone on the end date already filled in. Each shows "N of its M already yours":
// its tools Mastered before today ([alreadyYoursOf]). A sheet whose every item has left Learning,
// or sits in an open goal, is not recommended. A word the lessons merged into another reads that
// word's state here (`goalItemState`, goal_model.dart), and an open goal that lists either word
// of such a pair covers both ([coveredByOpenGoals]). Once picked, step 1 holds the tools (the
// tools list shows before the can-do), the can-do and the key phrase.
//
// Step 2, why (C1), shows the big goal's why in the borrowed-why banner. A small goal has no why
// of its own (spec: "Borrowed from the big goal"), so nothing here is saved on the small goal.
//
// Step 3, done looks like (C3), holds 3 yes or no "Did I" questions. The device drafts them from
// the can-do ([draftSuccessQuestions]) and drafts them again as the can-do changes, until the
// learner edits one. "Do it again" keeps the done skill's own questions.
//
// Step 4, plan (C4 to C7), holds the end date (2 to 6 weeks), the milestone date and a suggested
// if-then drafted from the can-do and key phrase ([suggestIfThen]). The if-then is optional: one
// tap uses the suggestion, one tap skips it. "Have an exam?" takes the exam date as the end date
// and the milestone (D11).
//
// Each step shows its rule checks: C2 on step 1, C4, C5 and C7 on step 4. The summary card shows
// the whole goal and every check, and holds Save. Only a fail, an empty field or no tools stops
// the save. C4 shows its line of pace math, and a warning when the open goals need more new
// items a day than the daily limit. The AI checks run on save only when their flag is on
// (D13). An AI fail stops that save only: Save stays open, and the next save runs them again.
// The setup adds no goal field (PIN-8): the drafted questions and if-then save in the fields a
// small goal already has.
//
// The goal serves the big goal the route names, else the main goal (the active goal due
// first). With no active big goal the screen says so, and offers "Set a big goal"
// (big_goal_widget.dart, Task 24): a small goal always serves a big goal.
// "Do it again" after "I did it" (self_assessment_widget.dart, Task 17) opens step 1 filled from
// the done skill ([SmallGoalDraft.again]); "Level up" opens the recommendations.
// A save goes to the signed-in account's goal store (goal_store.dart), then the screen closes.
//
// The setup wears the shared Quiet Room controls (quiet_room_controls.dart, plan 2026-12-09,
// Task 5): Next and Save are primary buttons, Back, "Write my own" and the date buttons are
// secondary buttons, the if-then choices are quiet links, and the exam and milestone dates open
// the Quiet Room day picker ([showQrDayPicker]), not the stock date picker.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/core_skills.dart'
    show onGrammarSheet, onWordSheet;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/components/pages/quiet_room_mastery/studied.dart';
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lesson_label.dart';
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'big_goal_widget.dart';
import 'goal_checks.dart';
import 'goal_model.dart';
import 'goal_source.dart';
import 'goal_store.dart';
import 'goal_tree_widget.dart';

/// Shown when the account has no active big goal for a small goal to serve.
const String kNoBigGoalLine =
    'Set a big goal first. A small goal serves a big goal.';

/// The button that opens a blank small goal.
const String kWriteMyOwn = 'Write my own';

/// Shown once the goal is saved.
const String kGoalSavedLine = 'Saved. It is on your goal tree.';

/// The success questions a new small goal starts with. Each is a yes or no "Did I…?" about a
/// real event: one asks about the real world, one about doing it without English. The learner
/// can change each.
const List<String> kDefaultSuccessQuestions = [
  'Did I say my key phrase in Japanese, outside the app?',
  'Did I understand the reply?',
  'Did I get through it with at most a couple of English words?',
];

/// At most this many recommended small goals.
const int kMaxRecommendations = 4;

/// The four steps of the setup, in order (the FFGoalSet board).
const List<String> kGoalSetupSteps = [
  'Pick the can-do',
  'Why',
  'Done looks like',
  'Plan',
];

/// The goal checks each step answers, by its C-tag (goal_checks.dart), one list per step.
const List<List<String>> kGoalSetupStepTags = [
  ['C2'],
  ['C1'],
  ['C3'],
  ['C4', 'C5', 'C6', 'C7'],
];

/// The step after the four: the summary card that holds Save.
const int kGoalSummaryStep = 4;

/// Under the big goal's why on step 2.
const String kBorrowedWhyLine =
    'Borrowed from your big goal. A small goal shares its why.';

/// The action of a can-do written "I can …": "order tea" from "I can order tea.". Null for any
/// other can-do.
String? canDoAction(String canDo) {
  final m = RegExp(r'^\s*I can\s+(.*?)[\s.!?]*$', caseSensitive: false)
      .firstMatch(canDo);
  final act = m?.group(1)?.trim();
  return act == null || act.isEmpty ? null : act;
}

/// The 3 "Did I" success questions drafted on the device from [canDo] (D8). One asks about the
/// real world, one about the key phrase and the reply, one about English. A can-do not written
/// "I can …" keeps [kDefaultSuccessQuestions]. Pure.
List<String> draftSuccessQuestions(String canDo) {
  final act = canDoAction(canDo);
  if (act == null) return kDefaultSuccessQuestions;
  return [
    'Did I $act, outside the app?',
    'Did I say my key phrase and understand the reply?',
    kDefaultSuccessQuestions.last,
  ];
}

/// The if-then suggested on the plan step, drafted on the device from [canDo] and [keyPhrase]
/// (D8). Pure.
IfThen suggestIfThen(String canDo, String keyPhrase) {
  final act = canDoAction(canDo);
  final phrase = keyPhrase.trim();
  return IfThen(
    cue: act == null
        ? 'I freeze when the chance comes'
        : 'I freeze when I get the chance to $act',
    action: phrase.isEmpty ? 'say one word I know first' : 'say $phrase first',
  );
}

/// How many of [ids] were Mastered before [today]: the tools already yours. A goal saved today
/// starts today, so this matches skill detail's [alreadyYours] (Mastered before startDay). A
/// word in [mergedWords] reads the word it joined ([goalItemState]). Pure.
int alreadyYoursOf(
        Iterable<String> ids, Map<String, MasteryState> mastery, int today,
        {MergedWords mergedWords = const {}}) =>
    ids
        .where((id) =>
            switch (goalItemState(id, mastery, mergedWords)?.masteredOn) {
              final int day => day < today,
              null => false,
            })
        .length;

/// "N of its M already yours", on a recommendation.
String alreadyYoursOfLine(int n, int m) => '$n of its $m already yours';

/// The kind of a lesson sheet.
enum SheetKind { words, grammar }

/// One lesson sheet and its items: the tools of a recommended small goal.
class SheetTools {
  const SheetTools(
      {required this.kind, required this.lesson, required this.items});

  final SheetKind kind;
  final int lesson;
  final List<ItemDef> items;

  /// A stable key: "words-3".
  String get key => '${kind.name}-$lesson';

  /// "Lesson 3 words" for a course lesson, "Starter lesson 1 words" for starter lesson -19
  /// (#417).
  String get label => kind == SheetKind.words
      ? '${goalLessonName(lesson, capital: true)} words'
      : '${goalLessonName(lesson, capital: true)} grammar';

  List<String> get itemIds => [for (final i in items) i.id];
}

/// How a goal line names [lesson]: "lesson 3" ("Lesson 3" with [capital]) for a course lesson,
/// the starter label from [lessonLabel] below 1, so lesson -19 reads "Starter lesson 1" (#417).
String goalLessonName(int lesson, {bool capital = false}) => lesson >= 1
    ? '${capital ? 'Lesson' : 'lesson'} $lesson'
    : lessonLabel(lesson);

/// Every word sheet, then every grammar sheet, each by lesson number. Pure.
List<SheetTools> sheetsOf(ItemCatalog catalog) {
  final words = <int, List<ItemDef>>{};
  final grammar = <int, List<ItemDef>>{};
  for (final i in catalog.items) {
    final lesson = i.lesson;
    if (lesson == null) continue;
    if (onWordSheet(i)) {
      (words[lesson] ??= []).add(i);
    } else if (onGrammarSheet(i)) {
      (grammar[lesson] ??= []).add(i);
    }
  }
  List<SheetTools> of(SheetKind kind, Map<int, List<ItemDef>> byLesson) => [
        for (final l in byLesson.keys.toList()..sort())
          SheetTools(kind: kind, lesson: l, items: byLesson[l]!),
      ];
  return [...of(SheetKind.words, words), ...of(SheetKind.grammar, grammar)];
}

const Object _keep = Object();

/// A small goal being set. The text fields live in the screen's controllers while it shows.
class SmallGoalDraft {
  const SmallGoalDraft({
    required this.canDo,
    required this.toolIds,
    required this.keyPhrase,
    required this.successQuestions,
    required this.endDay,
    this.milestoneDay,
    this.examDay,
    this.ifThen,
    this.source,
  });

  /// A blank goal ending 2 weeks after [today], with the starter success questions.
  factory SmallGoalDraft.blank(int today) => SmallGoalDraft(
        canDo: '',
        toolIds: const [],
        keyPhrase: '',
        successQuestions: kDefaultSuccessQuestions,
        endDay: today + kSmallGoalMinDays,
      );

  /// The recommendation for [sheet], seen on [today]: its items as tools, ending in 2 weeks,
  /// the milestone on the end date, the success questions drafted from its can-do.
  factory SmallGoalDraft.fromSheet(SheetTools sheet, int today) {
    final end = today + kSmallGoalMinDays;
    final titles = [for (final i in sheet.items) i.title];
    final canDo = sheet.kind == SheetKind.words
        ? 'I can use the words of ${goalLessonName(sheet.lesson)} in a short talk.'
        : 'I can use ${titles.take(2).join(' and ')} in a short talk.';
    return SmallGoalDraft(
      canDo: canDo,
      toolIds: sheet.itemIds,
      keyPhrase: titles.isEmpty ? '' : titles.first,
      successQuestions: draftSuccessQuestions(canDo),
      endDay: end,
      milestoneDay: end,
      source: sheet.label,
    );
  }

  /// [skill] once more, from [today] ("Do it again", self_assessment_widget.dart, Task 17): the
  /// same can-do, tools, key phrase, success questions and if-then, over the same span (2 to 6
  /// weeks), the milestone on the end date.
  factory SmallGoalDraft.again(SmallGoal skill, int today) {
    final span = (skill.endDay - skill.startDay)
        .clamp(kSmallGoalMinDays, kSmallGoalMaxDays);
    final end = today + span;
    return SmallGoalDraft(
      canDo: skill.canDo,
      toolIds: skill.itemIds,
      keyPhrase: skill.keyPhrase,
      successQuestions: skill.successQuestions.length == kSuccessQuestionCount
          ? skill.successQuestions
          : kDefaultSuccessQuestions,
      endDay: end,
      milestoneDay: end,
      ifThen: skill.ifThen,
    );
  }

  final String canDo;
  final List<String> toolIds;
  final String keyPhrase;
  final List<String> successQuestions;
  final int endDay;

  /// The dated real-world step (C5). Null until the learner picks it.
  final int? milestoneDay;

  /// The exam date, when the goal is for an exam. It is the end date (D11).
  final int? examDay;
  final IfThen? ifThen;

  /// The sheet a recommendation came from.
  final String? source;

  /// Every field a save needs is filled: the tools, the can-do, the key phrase, 3 success
  /// questions and the milestone. A goal's words and grammar sit under it as its tools.
  bool get complete =>
      toolIds.isNotEmpty &&
      canDo.trim().isNotEmpty &&
      keyPhrase.trim().isNotEmpty &&
      successQuestions.length == kSuccessQuestionCount &&
      successQuestions.every((q) => q.trim().isNotEmpty) &&
      milestoneDay != null;

  SmallGoalDraft copyWith({
    String? canDo,
    List<String>? toolIds,
    String? keyPhrase,
    List<String>? successQuestions,
    int? endDay,
    Object? milestoneDay = _keep,
    Object? examDay = _keep,
    Object? ifThen = _keep,
  }) =>
      SmallGoalDraft(
        canDo: canDo ?? this.canDo,
        toolIds: toolIds ?? this.toolIds,
        keyPhrase: keyPhrase ?? this.keyPhrase,
        successQuestions: successQuestions ?? this.successQuestions,
        endDay: endDay ?? this.endDay,
        milestoneDay: identical(milestoneDay, _keep)
            ? this.milestoneDay
            : milestoneDay as int?,
        examDay: identical(examDay, _keep) ? this.examDay : examDay as int?,
        ifThen: identical(ifThen, _keep) ? this.ifThen : ifThen as IfThen?,
        source: source,
      );

  /// This goal for an exam on [examDay]: the exam date is the end date and the milestone (D11).
  SmallGoalDraft withExam(int examDay) =>
      copyWith(examDay: examDay, endDay: examDay, milestoneDay: examDay);

  /// This goal ending [weeks] weeks after [today], not for an exam. A milestone after the new
  /// end date moves to it.
  SmallGoalDraft withWeeks(int weeks, int today) {
    final end = today + weeks * 7;
    final m = milestoneDay;
    return copyWith(
        examDay: null,
        endDay: end,
        milestoneDay: m != null && m > end ? end : m);
  }
}

/// Up to [max] recommended small goals, seen on [today]: one per lesson sheet that still has an
/// item not past Learning ([leftLearning], read through [goalItemState]) and not in an open
/// goal ([inOpenGoals], built by [coveredByOpenGoals]). Word and grammar sheets take turns, each
/// by lesson number. Pure.
List<SmallGoalDraft> recommendSmallGoals({
  required ItemCatalog catalog,
  required int today,
  required bool Function(String itemId) leftLearning,
  Set<String> inOpenGoals = const {},
  int max = kMaxRecommendations,
}) {
  bool open(SheetTools s) =>
      s.items.any((i) => !leftLearning(i.id) && !inOpenGoals.contains(i.id));
  final sheets = sheetsOf(catalog).where(open).toList();
  final words = sheets.where((s) => s.kind == SheetKind.words).toList();
  final grammar = sheets.where((s) => s.kind == SheetKind.grammar).toList();
  final picked = <SheetTools>[];
  for (var i = 0;
      picked.length < max && (i < words.length || i < grammar.length);
      i++) {
    if (i < words.length) picked.add(words[i]);
    if (picked.length < max && i < grammar.length) picked.add(grammar[i]);
  }
  return [for (final s in picked) SmallGoalDraft.fromSheet(s, today)];
}

/// The item ids an open goal covers, given the ids the open goals list ([goalIds]). A goal
/// that lists either word of a pair in [mergedWords] covers both: daily practice gives the
/// goal place of a merged-away id to the word it joined (`buildPlan`, plan_builder.dart), and
/// no lesson teaches the merged-away id. With no pair this is [goalIds]. Pure.
Set<String> coveredByOpenGoals(Iterable<String> goalIds,
    {MergedWords mergedWords = const {}}) {
  final places = {for (final g in goalIds) mergedWords[g] ?? g};
  return {
    ...places,
    for (final e in mergedWords.entries)
      if (places.contains(e.value)) e.key,
  };
}

/// The core skills a goal with [toolIds] builds: Words for a word, Grammar for any other item,
/// and Conversation for its can-do.
Set<CoreSkill> rootsOf(List<String> toolIds, ItemCatalog? catalog) => {
      for (final id in toolIds)
        if (catalog?.byId(id)?.kind case final kind?)
          kind == ItemKind.word ? CoreSkill.words : CoreSkill.grammar,
      CoreSkill.conversation,
    };

/// The small goal [draft] makes, with [id], serving [big], set on [today]. The draft must be
/// [SmallGoalDraft.complete].
SmallGoal buildSmallGoal(
  SmallGoalDraft draft, {
  required String id,
  required BigGoal big,
  required int today,
  ItemCatalog? catalog,
}) {
  final tools = draft.toolIds.toSet().toList();
  return SmallGoal(
    id: id,
    bigGoalId: big.id,
    canDo: draft.canDo.trim(),
    itemIds: tools,
    roots: rootsOf(tools, catalog),
    startDay: today,
    endDay: draft.endDay,
    milestoneDay: draft.milestoneDay ?? draft.endDay,
    keyPhrase: draft.keyPhrase.trim(),
    successQuestions: [for (final q in draft.successQuestions) q.trim()],
    ifThen: draft.ifThen,
  );
}

/// The local day of the calendar date of [d].
int dayOfDate(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(kLocalDayEpoch).inDays;

/// A day as the learner reads it: "Sat, Dec 12".
String dayLabel(int day) => DateFormat('EEE, MMM d').format(dateOfDay(day));

/// Saves a small goal to the account.
typedef SmallGoalSaver = Future<void> Function(SmallGoal goal);

/// The small goal setup screen.
class GoalSetupWidget extends StatefulWidget {
  const GoalSetupWidget({
    super.key,
    this.bigGoalId,
    this.againSkillId,
    this.goals,
    this.store,
    this.catalog,
    this.save,
    this.clock = const SystemClock(),
    this.newId,
    this.aiChecker,
    this.aiChecksOn = kAiGoalChecksOn,
  });

  static String routeName = 'quietRoomGoalSetup';
  static String routePath = '/quietRoomGoalSetup';

  /// The big goal the small goal serves. Null or empty takes the main goal.
  final String? bigGoalId;

  /// A small goal to set once more ("Do it again"). The form opens filled from it
  /// ([SmallGoalDraft.again]). Null or a skill not on the account opens the recommendations.
  final String? againSkillId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;

  /// Null saves to the account's goal store.
  final SmallGoalSaver? save;
  final Clock clock;

  /// Makes the new goal's id. Null uses the clock.
  final String Function()? newId;

  /// The AI checks (C1, C3, C6). They run only when [aiChecksOn] (D13).
  final AiGoalChecker? aiChecker;
  final bool aiChecksOn;

  @override
  State<GoalSetupWidget> createState() => _GoalSetupWidgetState();
}

class _GoalSetupWidgetState extends State<GoalSetupWidget> {
  bool _loaded = false;
  Object? _error;
  GoalSource? _source;
  BigGoal? _big;
  GoalSnapshot _goals = GoalSnapshot.empty;
  ItemCatalog? _catalog;
  Map<String, MasteryState> _mastery = const {};

  /// The words the lessons merged into another word (#673). None until they load, after the
  /// screen shows.
  MergedWords _mergedWords = const {};
  Set<String> _met = const {};
  List<SheetTools> _sheets = const [];
  List<SmallGoalDraft> _recs = const [];

  SmallGoalDraft? _draft;

  /// The open step: 0 to 3, or [kGoalSummaryStep].
  int _step = 0;

  /// The learner edited a success question, so a can-do change no longer drafts them again.
  bool _questionsEdited = false;
  bool _ifThenOpen = false;
  bool _saving = false;
  bool _saved = false;
  Object? _saveError;
  List<GoalCheck> _ai = const [];

  final _canDo = TextEditingController();
  final _keyPhrase = TextEditingController();
  final _questions = [
    for (var i = 0; i < kSuccessQuestionCount; i++) TextEditingController()
  ];
  final _ifCue = TextEditingController();
  final _ifAction = TextEditingController();

  int _loads = 0;

  int get _today => widget.clock.today();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GoalSetupWidget old) {
    super.didUpdateWidget(old);
    if (old.bigGoalId != widget.bigGoalId ||
        old.againSkillId != widget.againSkillId ||
        old.goals != widget.goals ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _loaded = false;
      _error = null;
      _draft = null;
      _load();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _canDo,
      _keyPhrase,
      ..._questions,
      _ifCue,
      _ifAction,
    ]) {
      c.dispose();
    }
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
      final studied = await studiedLessons(store);
      final catalog = widget.catalog ?? await ItemCatalog.load();
      final met = metItems(catalog.items, studied);
      final today = _today;
      if (mounted && load == _loads) {
        setState(() {
          _source = source;
          _big = big;
          _goals = goals;
          _catalog = catalog;
          _mastery = mastery;
          _met = met;
          _sheets = sheetsOf(catalog);
          _recs = _recommend(catalog, today);
          _loaded = true;
        });
        final againId = widget.againSkillId;
        final again = againId == null || againId.isEmpty
            ? null
            : goals.smallGoals.where((s) => s.id == againId).firstOrNull;
        if (again != null) {
          _start(SmallGoalDraft.again(again, today), ownQuestions: true);
        }
      }
      final merged = await loadMergedWords();
      if (mounted && load == _loads) {
        setState(() {
          _mergedWords = merged;
          _recs = _recommend(catalog, today);
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the small goal setup');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  List<SmallGoalDraft> _recommend(ItemCatalog catalog, int today) =>
      recommendSmallGoals(
        catalog: catalog,
        today: today,
        leftLearning: _left,
        inOpenGoals:
            coveredByOpenGoals(_goals.goalItemIds(), mergedWords: _mergedWords),
      );

  bool _left(String id) => leftLearningIn(_mastery, _mergedWords)(id);

  /// Met on a studied lesson, or seen in a lesson already.
  bool _known(String id) {
    if (_met.contains(id)) return true;
    final s = goalItemState(id, _mastery, _mergedWords);
    return s != null && s.status != MasteryStatus.neu;
  }

  /// Opens step 1 with [draft]. [ownQuestions] keeps its success questions as the learner's
  /// own, so a can-do change does not draft them again ("Do it again").
  void _start(SmallGoalDraft draft, {bool ownQuestions = false}) {
    _canDo.text = draft.canDo;
    _keyPhrase.text = draft.keyPhrase;
    _setQuestions(draft.successQuestions);
    _ifCue.text = draft.ifThen?.cue ?? '';
    _ifAction.text = draft.ifThen?.action ?? '';
    setState(() {
      _draft = draft;
      _step = 0;
      _questionsEdited = ownQuestions;
      _ifThenOpen = draft.ifThen != null;
      _ai = const [];
      _saveError = null;
    });
  }

  void _setQuestions(List<String> questions) {
    for (var i = 0; i < kSuccessQuestionCount; i++) {
      _questions[i].text = i < questions.length ? questions[i] : '';
    }
  }

  /// The can-do changed: draft the success questions from it again, unless the learner edited
  /// one.
  void _canDoChanged() {
    if (!_questionsEdited) _setQuestions(draftSuccessQuestions(_canDo.text));
    setState(() {});
  }

  void _goTo(int step) => setState(() => _step = step);

  /// Opens the if-then filled with the suggestion. A field the learner already filled stays.
  void _useIfThen() {
    final s = suggestIfThen(_canDo.text, _keyPhrase.text);
    if (_ifCue.text.trim().isEmpty) _ifCue.text = s.cue;
    if (_ifAction.text.trim().isEmpty) _ifAction.text = s.action;
    setState(() => _ifThenOpen = true);
  }

  /// The draft with the text the learner typed.
  SmallGoalDraft get _current {
    final cue = _ifCue.text.trim();
    final action = _ifAction.text.trim();
    return _draft!.copyWith(
      canDo: _canDo.text,
      keyPhrase: _keyPhrase.text,
      successQuestions: [for (final q in _questions) q.text],
      ifThen: _ifThenOpen && cue.isNotEmpty && action.isNotEmpty
          ? IfThen(cue: cue, action: action)
          : null,
    );
  }

  List<GoalCheck> _checks(SmallGoalDraft d) => smallGoalRuleChecks(
        canDo: d.canDo,
        toolIds: d.toolIds,
        known: _known,
        leftLearning: _left,
        today: _today,
        endDay: d.endDay,
        milestoneDay: d.milestoneDay,
        big: _big,
      );

  /// The open goals' new items a day with [d] added. A tool [d] shares with an open goal
  /// counts once, and so does a word the lessons merged into another.
  String? _warning(SmallGoalDraft d) =>
      overLimitWarning(newPerDayNeeded(_goals.openSmallGoals(),
          known: _known,
          today: _today,
          draft: (toolIds: d.toolIds, endDay: d.endDay),
          mergedWords: _mergedWords));

  Future<void> _pickMilestone() async {
    final d = _current;
    final today = _today;
    final last = d.endDay < today ? today : d.endDay;
    final initial = (d.milestoneDay ?? last).clamp(today, last);
    final picked = await showQrDayPicker(
      context,
      initial: initial,
      first: today,
      last: last,
      today: today,
      title: 'Milestone day',
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _current.copyWith(milestoneDay: picked));
  }

  Future<void> _pickExam() async {
    final d = _current;
    final today = _today;
    final first = today + 1;
    final last = today + 366;
    final picked = await showQrDayPicker(
      context,
      initial: (d.examDay ?? d.endDay).clamp(first, last),
      first: first,
      last: last,
      today: today,
      title: 'Exam day',
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _current.withExam(picked));
  }

  void _toggleSheet(SheetTools sheet, bool on) {
    final d = _current;
    final ids = sheet.itemIds.toSet();
    final tools = on
        ? [
            ...d.toolIds,
            for (final id in sheet.itemIds)
              if (!d.toolIds.contains(id)) id
          ]
        : [
            for (final id in d.toolIds)
              if (!ids.contains(id)) id
          ];
    setState(() => _draft = d.copyWith(toolIds: tools));
  }

  Future<void> _defaultSave(SmallGoal goal) async {
    final source = _source;
    final store = source is GoalStore ? source : sharedGoalSource();
    if (store is! GoalStore) {
      throw StateError('Sign in to save a goal.');
    }
    await store.saveSmallGoal(goal);
  }

  Future<void> _save() async {
    final big = _big;
    if (big == null || _saving) return;
    final draft = _current;
    final goal = buildSmallGoal(
      draft,
      id: widget.newId?.call() ??
          'small-${widget.clock.now().microsecondsSinceEpoch}',
      big: big,
      today: _today,
      catalog: _catalog,
    );
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final ai = await aiGoalChecks(goal, big,
          checker: widget.aiChecker, on: widget.aiChecksOn);
      if (!mounted) return;
      if (ai.isNotEmpty) setState(() => _ai = ai);
      if (anyFailed(ai)) {
        setState(() => _saving = false);
        return;
      }
      await (widget.save ?? _defaultSave)(goal);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      // With no screen below, return to the tree of the goal the small goal joined (Task 23).
      popOrGo(
          context,
          Uri(path: GoalTreeWidget.routePath, queryParameters: {'goal': big.id})
              .toString());
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving a small goal');
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
    }
  }

  /// Opens the big goal setup (big_goal_widget.dart, Task 24), then loads again so a new big
  /// goal takes the small goal.
  Future<void> _setBig() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BigGoalWidget(goals: _source, clock: widget.clock),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open goal setup:'));
    }
    final t = QuietRoomTokens.of(context);
    final big = _big;
    if (big == null) {
      final id = widget.bigGoalId;
      final none = id == null || id.isEmpty;
      return QrStudyScaffold(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(none ? kNoBigGoalLine : kGoalMissingLine,
                  style: qrText(t, size: 15, color: t.inkMuted)),
              if (none) ...[
                const SizedBox(height: 12),
                QrSecondaryButton(
                  key: const ValueKey('goal-set-big'),
                  label: 'Set a big goal',
                  onPressed: _setBig,
                ),
              ],
            ],
          ),
        ),
      );
    }
    final draft = _draft;
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: draft == null ? _choose(t, big) : _steps(t, big),
      ),
    );
  }

  Widget _serves(QuietRoomTokens t, BigGoal big) => Padding(
        key: const ValueKey('goal-serves'),
        padding: const EdgeInsets.only(top: 6),
        child: Text('Serves: ${big.endState}',
            style: qrText(t, size: 14, color: t.inkMuted)),
      );

  Widget _heading(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
      );

  /// "Step N of 4", the step's name and its C-tags.
  Widget _stepHeader(QuietRoomTokens t, int step) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Step ${step + 1} of ${kGoalSetupSteps.length}',
              style: qrText(t,
                  size: 13, weight: FontWeight.w600, color: t.inkMuted)),
          const SizedBox(height: 4),
          Text(kGoalSetupSteps[step], style: qrTitle(t, size: 26)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final id in kGoalSetupStepTags[step])
              Container(
                key: ValueKey('goal-tag-$id'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border.all(color: t.border),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('$id ${checkName(id)}',
                    style: qrText(t,
                        size: 12, weight: FontWeight.w600, color: t.ink)),
              ),
          ]),
        ],
      );

  /// One segment per step, filled up to the open step. A tap opens that step.
  Widget _stepBar(QuietRoomTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          for (var i = 0; i < kGoalSetupSteps.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                label: 'Step ${i + 1}: ${kGoalSetupSteps[i]}',
                child: InkWell(
                  key: ValueKey('goal-step-$i'),
                  onTap: () => _goTo(i),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= _step ? t.sage600 : t.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );

  List<Widget> _choose(QuietRoomTokens t, BigGoal big) => [
        _stepHeader(t, 0),
        _serves(t, big),
        _heading(t, 'Recommended for you'),
        if (_recs.isEmpty)
          Text('Every sheet is grown or in a goal already.',
              style: qrText(t, size: 14, color: t.inkMuted)),
        for (final (i, r) in _recs.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              key: ValueKey('goal-rec-$i'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _start(r),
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
                    Text(r.canDo,
                        style: qrText(t,
                            size: 15,
                            weight: FontWeight.w600,
                            color: t.inkStrong)),
                    const SizedBox(height: 4),
                    Text(
                        alreadyYoursOfLine(
                            alreadyYoursOf(r.toolIds, _mastery, _today,
                                mergedWords: _mergedWords),
                            r.toolIds.length),
                        key: ValueKey('goal-rec-yours-$i'),
                        style: qrText(t,
                            size: 13,
                            weight: FontWeight.w600,
                            color: t.sage700)),
                    const SizedBox(height: 2),
                    Text('${r.source}. Ends ${dayLabel(r.endDay)}.',
                        style: qrText(t, size: 13, color: t.inkMuted)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: QrSecondaryButton(
            key: const ValueKey('goal-own'),
            label: kWriteMyOwn,
            onPressed: () => _start(SmallGoalDraft.blank(_today)),
          ),
        ),
      ];

  Widget _field(TextEditingController c, String key, String label,
          {String? hint, VoidCallback? onChanged}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: c,
          onChanged: (_) => (onChanged ?? () => setState(() {}))(),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  /// The check lines of [checks], only those in [only] when it is given.
  List<Widget> _checkLines(QuietRoomTokens t, List<GoalCheck> checks,
          {List<String>? only}) =>
      [
        for (final c in checks)
          if (only == null || only.contains(c.id))
            Padding(
              key: ValueKey('goal-check-${c.id}'),
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '${checkName(c.id)}: ${outcomeWord(c.outcome)}. ${c.message}',
                  style: qrText(t,
                      size: 14,
                      color: c.outcome == CheckOutcome.fail
                          ? t.clay600
                          : c.outcome == CheckOutcome.ask
                              ? t.amber700
                              : t.ink)),
            ),
      ];

  /// Back, and Next (or "See the summary" from the plan step).
  Widget _nav() => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Row(children: [
          if (_step > 0)
            QrSecondaryButton(
              key: const ValueKey('goal-back'),
              label: 'Back',
              onPressed: () => _goTo(_step - 1),
            ),
          const Spacer(),
          if (_step < kGoalSummaryStep)
            QrPrimaryButton(
              key: const ValueKey('goal-next'),
              label: _step == kGoalSummaryStep - 1 ? 'See the summary' : 'Next',
              onPressed: () => _goTo(_step + 1),
            ),
        ]),
      );

  /// The open step of the draft, under the step bar, or the summary card.
  List<Widget> _steps(QuietRoomTokens t, BigGoal big) {
    final d = _current;
    final catalog = _catalog;
    final checks = [..._checks(d), ..._ai];
    final tools = [
      for (final id in d.toolIds) catalog?.byId(id)?.title ?? id,
    ];
    final step = _step;
    return [
      _stepBar(t),
      if (step < kGoalSummaryStep)
        _stepHeader(t, step)
      else
        Text('Your small goal', style: qrTitle(t, size: 26)),
      _serves(t, big),
      ...switch (step) {
        0 => _canDoStep(t, d, tools),
        1 => _whyStep(t, big),
        2 => _doneStep(t),
        3 => _planStep(t, d),
        _ => _summary(t, big, d, tools),
      },
      if (step < kGoalSummaryStep) ...[
        const SizedBox(height: 8),
        ..._checkLines(t, checks, only: kGoalSetupStepTags[step]),
        if (step == kGoalSummaryStep - 1) ..._warningLine(t, d),
      ],
      _nav(),
    ];
  }

  /// Step 1: the tools, the can-do and the key phrase.
  List<Widget> _canDoStep(
          QuietRoomTokens t, SmallGoalDraft d, List<String> tools) =>
      [
        // The tools list shows before the can-do (spec "Good goals" rules).
        _heading(t, 'Tools'),
        Text(
            tools.isEmpty
                ? 'No tools yet. Add a sheet below.'
                : tools.join('  '),
            key: const ValueKey('goal-tools'),
            style: qrText(t, size: 15, color: t.inkStrong)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in _sheets)
            FilterChip(
              key: ValueKey('goal-sheet-${s.key}'),
              label: Text(s.label),
              selected: s.itemIds.every(d.toolIds.contains),
              onSelected: (on) => _toggleSheet(s, on),
            ),
        ]),
        _heading(t, 'What you will be able to do'),
        _field(_canDo, 'goal-can-do', 'Can-do',
            hint: 'I can talk about food with Takako-san.',
            onChanged: _canDoChanged),
        _heading(t, 'Key phrase'),
        _field(_keyPhrase, 'goal-key-phrase', 'The line you plan to say'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, title) in tools.take(4).indexed)
            ActionChip(
              key: ValueKey('goal-phrase-$i'),
              label: Text(title),
              onPressed: () => setState(() => _keyPhrase.text = title),
            ),
        ]),
      ];

  /// Step 2: the big goal's why, in the borrowed-why banner.
  List<Widget> _whyStep(QuietRoomTokens t, BigGoal big) => [
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('goal-why-banner'),
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.goldSurface,
            border: Border.all(color: t.gold300),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your why',
                  style: qrText(t,
                      size: 13, weight: FontWeight.w600, color: t.gold700)),
              const SizedBox(height: 4),
              Text(big.why, style: qrText(t, size: 16, color: t.inkStrong)),
              const SizedBox(height: 6),
              Text(kBorrowedWhyLine,
                  style: qrText(t, size: 13, color: t.inkMuted)),
            ],
          ),
        ),
      ];

  /// Step 3: the 3 "Did I" questions, drafted from the can-do and editable.
  List<Widget> _doneStep(QuietRoomTokens t) => [
        const SizedBox(height: 10),
        Text(
            'Three yes or no questions you answer in "I did it". They are '
            'drafted from your can-do. Change any of them.',
            style: qrText(t, size: 14, color: t.inkMuted)),
        const SizedBox(height: 12),
        for (var i = 0; i < kSuccessQuestionCount; i++)
          _field(_questions[i], 'goal-question-$i', 'Question ${i + 1}',
              onChanged: () => setState(() => _questionsEdited = true)),
      ];

  /// Step 4: the end date, the milestone and the suggested if-then.
  List<Widget> _planStep(QuietRoomTokens t, SmallGoalDraft d) {
    final today = _today;
    final suggested = suggestIfThen(_canDo.text, _keyPhrase.text);
    return [
      _heading(t, 'End date'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var w = kSmallGoalMinDays ~/ 7; w <= kSmallGoalMaxDays ~/ 7; w++)
          ChoiceChip(
            key: ValueKey('goal-weeks-$w'),
            label: Text('$w weeks'),
            selected: d.examDay == null && d.endDay == today + w * 7,
            onSelected: (_) => setState(() => _draft = d.withWeeks(w, today)),
          ),
      ]),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: QrSecondaryButton(
          key: const ValueKey('goal-exam'),
          label: d.examDay == null
              ? 'Have an exam? Pick the exam date'
              : 'Change the exam date',
          onPressed: _pickExam,
        ),
      ),
      const SizedBox(height: 6),
      Text(
          d.examDay == null
              ? 'Ends ${dayLabel(d.endDay)}.'
              : 'Exam on ${dayLabel(d.endDay)}. It is the end date.',
          key: const ValueKey('goal-end'),
          style: qrText(t, size: 14, color: t.ink)),
      _heading(t, 'Milestone: the day you use it for real'),
      Align(
        alignment: Alignment.centerLeft,
        child: QrSecondaryButton(
          key: const ValueKey('goal-milestone'),
          label: d.milestoneDay == null
              ? 'Pick the day'
              : dayLabel(d.milestoneDay!),
          onPressed: _pickMilestone,
        ),
      ),
      _heading(t, 'If-then (optional)'),
      if (!_ifThenOpen) ...[
        Text('Suggested: ${suggested.sentence}',
            key: const ValueKey('goal-if-then-suggested'),
            style: qrText(t, size: 14, color: t.ink)),
        Align(
          alignment: Alignment.centerLeft,
          child: QrQuietLink(
            key: const ValueKey('goal-if-then'),
            label: 'Use this if-then',
            onPressed: _useIfThen,
          ),
        ),
      ] else ...[
        _field(_ifCue, 'goal-if', 'If', hint: 'I am too tired after work'),
        _field(_ifAction, 'goal-then', 'Then I will',
            hint: 'do the lesson at lunch'),
        Align(
          alignment: Alignment.centerLeft,
          child: QrQuietLink(
            key: const ValueKey('goal-if-then-skip'),
            label: 'Skip the if-then',
            onPressed: () => setState(() => _ifThenOpen = false),
          ),
        ),
      ],
    ];
  }

  /// The pace warning, when the open goals need more new items a day than the daily limit.
  List<Widget> _warningLine(QuietRoomTokens t, SmallGoalDraft d) => [
        if (_warning(d) case final warning?)
          Text(warning,
              key: const ValueKey('goal-pace-warning'),
              style: qrText(t, size: 14, color: t.amber700)),
      ];

  /// One labeled line of the summary card.
  Widget _summaryRow(QuietRoomTokens t, String label, List<String> values) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: qrText(t,
                    size: 12, weight: FontWeight.w600, color: t.inkMuted)),
            const SizedBox(height: 2),
            for (final v in values)
              Text(v, style: qrText(t, size: 15, color: t.inkStrong)),
          ],
        ),
      );

  /// The summary card: the whole goal, every check, and Save.
  List<Widget> _summary(
      QuietRoomTokens t, BigGoal big, SmallGoalDraft d, List<String> tools) {
    final checks = [..._checks(d), ..._ai];
    // Only a rule check gates Save. The AI results stay on show, but they describe the draft
    // at the last save, and _save runs the AI checks again on the edited draft.
    final ready = d.complete && !anyFailed(_checks(d)) && !_saving && !_saved;
    final ifThen = d.ifThen;
    return [
      const SizedBox(height: 14),
      Container(
        key: const ValueKey('goal-summary'),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(d.canDo.trim().isEmpty ? 'No can-do yet' : d.canDo.trim(),
                style: qrTitle(t, size: 20)),
            _summaryRow(t, 'Why, from the big goal', [big.why]),
            _summaryRow(t, 'Tools: ${tools.length}',
                [tools.isEmpty ? 'No tools yet' : tools.join('  ')]),
            _summaryRow(t, 'Key phrase', [d.keyPhrase.trim()]),
            _summaryRow(t, 'Done looks like', [
              for (final q in d.successQuestions) q.trim(),
            ]),
            _summaryRow(t, 'Plan', [
              d.examDay == null
                  ? 'Ends ${dayLabel(d.endDay)}.'
                  : 'Exam on ${dayLabel(d.endDay)}. It is the end date.',
              d.milestoneDay == null
                  ? 'Milestone: not picked yet'
                  : 'Milestone: ${dayLabel(d.milestoneDay!)}',
              ifThen == null ? 'No if-then' : ifThen.sentence,
            ]),
          ],
        ),
      ),
      _heading(t, 'Checks'),
      ..._checkLines(t, checks),
      ..._warningLine(t, d),
      if (!d.complete)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              'Add the tools, and fill in the can-do, the key phrase, all 3 '
              'questions and the milestone.',
              style: qrText(t, size: 13, color: t.inkMuted)),
        ),
      const SizedBox(height: 12),
      QrPrimaryButton(
        key: const ValueKey('goal-save'),
        label: _saving ? 'Saving…' : 'Save',
        onPressed: ready ? _save : null,
      ),
      if (_saved)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(kGoalSavedLine,
              style: qrText(t, size: 14, color: t.sage600)),
        ),
      if (_saveError != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Could not save the goal: $_saveError',
              style: qrText(t, size: 14, color: t.clay600)),
        ),
    ];
  }
}
