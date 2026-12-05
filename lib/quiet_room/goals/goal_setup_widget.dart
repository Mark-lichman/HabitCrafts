// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Setting a small goal (plan 2026-11-30, Task 16, End state 17; spec
// docs/learning-and-mastery-pathways.md, "Good goals"). The learner sets one in under 2
// minutes: tap a recommended goal, change what they like, tap Save.
//
// Step 1 lists 2 to 4 recommended small goals ([recommendSmallGoals]) and "Write my own". A
// recommendation is one lesson sheet: its words or grammar are the tools, with a can-do, a key
// phrase, 3 success questions, an end date 2 weeks out and a milestone on the end date already
// filled in. A sheet whose every item has left Learning, or sits in an open goal, is not
// recommended.
//
// Step 2 is the goal itself, in this order: the big goal it serves, the tools (the tools list
// shows before the can-do), the can-do, the key phrase, 3 yes or no success questions, the end
// date (2 to 6 weeks), the milestone date, and an optional if-then. "Have an exam?" takes the exam
// date as the end date and the milestone (D11). Under the form, the rule checks C2, C4, C5 and
// C7 (goal_checks.dart) say pass, ask or fail. Only a fail, an empty field or no tools stops
// the save. C4 shows its line of pace math, and a warning when the open goals need more new
// items a day than the daily limit. The AI checks run on save only when their flag is on
// (D13). An AI fail stops that save only: Save stays open, and the next save runs them again.
//
// The goal serves the big goal the route names, else the main goal (the active goal due
// first). With no active big goal the screen says so, and offers "Set a big goal"
// (big_goal_widget.dart, Task 24): a small goal always serves a big goal.
// "Do it again" after "I did it" (self_assessment_widget.dart, Task 17) opens step 2 filled from
// the done skill ([SmallGoalDraft.again]); "Level up" opens step 1.
// A save goes to the signed-in account's goal store (goal_store.dart), then the screen closes.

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

  String get label => kind == SheetKind.words
      ? 'Lesson $lesson words'
      : 'Lesson $lesson grammar';

  List<String> get itemIds => [for (final i in items) i.id];
}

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
  /// the milestone on the end date.
  factory SmallGoalDraft.fromSheet(SheetTools sheet, int today) {
    final end = today + kSmallGoalMinDays;
    final titles = [for (final i in sheet.items) i.title];
    return SmallGoalDraft(
      canDo: sheet.kind == SheetKind.words
          ? 'I can use the words of lesson ${sheet.lesson} in a short talk.'
          : 'I can use ${titles.take(2).join(' and ')} in a short talk.',
      toolIds: sheet.itemIds,
      keyPhrase: titles.isEmpty ? '' : titles.first,
      successQuestions: kDefaultSuccessQuestions,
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
/// item not past Learning ([leftLearning]) and not in an open goal ([inOpenGoals]). Word and
/// grammar sheets take turns, each by lesson number. Pure.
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
  Set<String> _met = const {};
  List<SheetTools> _sheets = const [];
  List<SmallGoalDraft> _recs = const [];

  SmallGoalDraft? _draft;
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
          _recs = recommendSmallGoals(
            catalog: catalog,
            today: today,
            leftLearning: _left,
            inOpenGoals: goals.goalItemIds().toSet(),
          );
          _loaded = true;
        });
        final againId = widget.againSkillId;
        final again = againId == null || againId.isEmpty
            ? null
            : goals.smallGoals.where((s) => s.id == againId).firstOrNull;
        if (again != null) _start(SmallGoalDraft.again(again, today));
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the small goal setup');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  bool _left(String id) => leftLearning(_mastery[id]);

  /// Met on a studied lesson, or seen in a lesson already.
  bool _known(String id) {
    if (_met.contains(id)) return true;
    final s = _mastery[id];
    return s != null && s.status != MasteryStatus.neu;
  }

  void _start(SmallGoalDraft draft) {
    _canDo.text = draft.canDo;
    _keyPhrase.text = draft.keyPhrase;
    for (var i = 0; i < kSuccessQuestionCount; i++) {
      _questions[i].text =
          i < draft.successQuestions.length ? draft.successQuestions[i] : '';
    }
    _ifCue.text = draft.ifThen?.cue ?? '';
    _ifAction.text = draft.ifThen?.action ?? '';
    setState(() {
      _draft = draft;
      _ifThenOpen = draft.ifThen != null;
      _ai = const [];
      _saveError = null;
    });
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
  /// counts once.
  String? _warning(SmallGoalDraft d) =>
      overLimitWarning(newPerDayNeeded(_goals.openSmallGoals(),
          known: _known,
          today: _today,
          draft: (toolIds: d.toolIds, endDay: d.endDay)));

  Future<void> _pickMilestone() async {
    final d = _current;
    final today = _today;
    final last = d.endDay < today ? today : d.endDay;
    final initial = (d.milestoneDay ?? last).clamp(today, last);
    final picked = await showDatePicker(
      context: context,
      initialDate: dateOfDay(initial),
      firstDate: dateOfDay(today),
      lastDate: dateOfDay(last),
      currentDate: dateOfDay(today),
      helpText: 'Milestone day',
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _current.copyWith(milestoneDay: dayOfDate(picked)));
  }

  Future<void> _pickExam() async {
    final d = _current;
    final today = _today;
    final first = today + 1;
    final last = today + 366;
    final picked = await showDatePicker(
      context: context,
      initialDate: dateOfDay((d.examDay ?? d.endDay).clamp(first, last)),
      firstDate: dateOfDay(first),
      lastDate: dateOfDay(last),
      currentDate: dateOfDay(today),
      helpText: 'Exam day',
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _current.withExam(dayOfDate(picked)));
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
      popOrGo(context, GoalTreeWidget.routePath);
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
                OutlinedButton(
                  key: const ValueKey('goal-set-big'),
                  onPressed: _setBig,
                  child: const Text('Set a big goal'),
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
        children: draft == null ? _choose(t, big) : _form(t, big),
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

  List<Widget> _choose(QuietRoomTokens t, BigGoal big) => [
        Text('Set a small goal', style: qrTitle(t, size: 26)),
        _serves(t, big),
        _heading(t, 'Recommended for you'),
        if (_recs.isEmpty)
          Text('Every sheet is past Learning or in a goal already.',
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
                        '${r.source}. ${r.toolIds.length} tools. '
                        'Ends ${dayLabel(r.endDay)}.',
                        style: qrText(t, size: 13, color: t.inkMuted)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        OutlinedButton(
          key: const ValueKey('goal-own'),
          onPressed: () => _start(SmallGoalDraft.blank(_today)),
          child: const Text(kWriteMyOwn),
        ),
      ];

  Widget _field(TextEditingController c, String key, String label,
          {String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: c,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  List<Widget> _form(QuietRoomTokens t, BigGoal big) {
    final d = _current;
    final today = _today;
    final catalog = _catalog;
    final checks = [..._checks(d), ..._ai];
    final warning = _warning(d);
    final tools = [
      for (final id in d.toolIds) catalog?.byId(id)?.title ?? id,
    ];
    // Only a rule check gates Save. The AI results stay on show, but they describe the draft
    // at the last save, and _save runs the AI checks again on the edited draft.
    final ready = d.complete && !anyFailed(_checks(d)) && !_saving && !_saved;
    return [
      Text('Your small goal', style: qrTitle(t, size: 26)),
      _serves(t, big),
      // The tools list shows before the can-do (spec "Good goals" rules).
      _heading(t, 'Tools'),
      Text(
          tools.isEmpty ? 'No tools yet. Add a sheet below.' : tools.join('  '),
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
          hint: 'I can talk about food with Takako-san.'),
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
      _heading(t, 'Success questions (yes or no)'),
      for (var i = 0; i < kSuccessQuestionCount; i++)
        _field(_questions[i], 'goal-question-$i', 'Question ${i + 1}'),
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
        child: OutlinedButton(
          key: const ValueKey('goal-exam'),
          onPressed: _pickExam,
          child: Text(d.examDay == null
              ? 'Have an exam? Pick the exam date'
              : 'Change the exam date'),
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
        child: OutlinedButton(
          key: const ValueKey('goal-milestone'),
          onPressed: _pickMilestone,
          child: Text(d.milestoneDay == null
              ? 'Pick the day'
              : dayLabel(d.milestoneDay!)),
        ),
      ),
      _heading(t, 'If-then (optional)'),
      if (!_ifThenOpen)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('goal-if-then'),
            onPressed: () => setState(() => _ifThenOpen = true),
            child: const Text('Add an if-then'),
          ),
        )
      else ...[
        _field(_ifCue, 'goal-if', 'If', hint: 'I am too tired after work'),
        _field(_ifAction, 'goal-then', 'Then I will',
            hint: 'do the lesson at lunch'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('goal-if-then-skip'),
            onPressed: () => setState(() => _ifThenOpen = false),
            child: const Text('Skip the if-then'),
          ),
        ),
      ],
      _heading(t, 'Checks'),
      for (final c in checks)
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
      if (warning != null)
        Text(warning,
            key: const ValueKey('goal-pace-warning'),
            style: qrText(t, size: 14, color: t.amber700)),
      if (!d.complete)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              'Add the tools, and fill in the can-do, the key phrase, all 3 '
              'questions and the milestone.',
              style: qrText(t, size: 13, color: t.inkMuted)),
        ),
      const SizedBox(height: 12),
      FilledButton(
        key: const ValueKey('goal-save'),
        onPressed: ready ? _save : null,
        child: Text(_saving ? 'Saving…' : 'Save'),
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
