// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The item page (plan 2026-11-02, Task 24, End state 9). One mastery item, read from its own
// attempts only (PIN-1):
//   * under a word's kana, its kanji form when it has one and its English, read from the
//     word's JpWord by item id (item_label.dart; onboarding plan 2026-12-11, Task 5, #396), so
//     two words with one kana read apart. A words file that fails to load leaves out the kanji
//     and takes the English from the word's own card. A play button beside the heading says
//     the item's Japanese title, or a table row's row text alone ([itemSpokenText]); a text
//     with no Japanese, such as a conjugation's form key, draws none (board LTItem, plan
//     2026-12-16-sheet-upload-and-extraction, Task 11, #494);
//   * the status band: the stage chip ([StageChip], the D21 stage name and icon) and the band
//     line ([statusBandLine]), "Learning, 7 of 10 ticks". The chip, the band and the tree all
//     read one [ItemGrowth], so they name one stage (#487);
//   * the rule line under the band: in Learning (and for a seed) the tick rule with the ticks
//     to go ([tickRuleLine]); while the item
//     waits for a surprise check (`MasteryState.waitsForCheck`) [kNextCheckLine]; once
//     Mastered with all its checks, "You know <word> for good." No line names a review day or
//     a check day. An item with no schedule and no seed says it is not in the daily practice
//     yet ([kNotQueuedLine]);
//   * the item's tree from board LTItem as redrawn under D21 ([ItemTreeWidget]): Mastered at
//     the top, Check 1 to 3 with their windows (a Mastered item after a miss draws the checks
//     its band counts), Left Learning, the format pills with their
//     dots in `kBoardFormatOrder` (#489) and an "i" beside them that opens what the dots mean
//     (progress_dots_info.dart; onboarding plan 2026-12-11, Task 16, #321), and the seed with
//     its lesson and the day it was met;
//   * "Part of: <skill>" for each open skill the item is a tool of ([openSkillsOf]), read from
//     the loaded goals, each a link to that skill's detail. A skill that lists only a word the
//     lessons merged into this one counts too (`loadMergedWords`, lesson_builder.dart, #673).
//     A goal load that fails is reported and shows no such line;
//   * "no production probe yet" where the item has no production probe (A8), and "one question
//     kind only" where its scored probes share one template (PIN-15), from [itemNotesOf];
//   * the "Discuss with Mari" toggle (discuss_list_widget.dart, PIN-6), which sets or clears
//     the item's Discuss mark and writes nothing else;
//   * Practice now, a one-item [PracticeSessionWidget];
//   * what remains (Still to do): for an item in Learning, the right answers still needed in
//     each format it has, each on its own day, then the 3 surprise checks; for an item that waits, the right
//     surprise checks left, with no date; for a Mastered item with all its checks, nothing;
//   * the Say-it counts on a grammar point, which never count toward Mastered (D4); on a word,
//     the practice screen's listens sit under their own heading, "Practice listens, not
//     counted", so they never read as the counting Say the word card (plan 2026-11-06, ASK-4);
//   * the attempt history, newest first: date, grade (a wrong reads Missed, ASK-9), hint level,
//     probe (a lesson answer reads in a lesson or lesson repeat), and whether the answer
//     counted: a tick, a right surprise check, or Mastered ([countedProgressOf]). A right
//     answer in a format already full adds no tick, so it reads not counted (#486).
//
// [itemDetailOf] is the pure read the page shows; the state is `masteryFromAttempts` over the
// item's attempts in canonical replay order ([canonicalAttempts]), never the lesson number.
//
// [PracticeSessionWidget] asks each of its items once through the session's probe builder and
// writes the answers through an [AttemptRecorder], so the due rule is the drills' (D23, PIN-14):
// an item whose due day has arrived is answered as a `review`; any other item, a New one
// included, as `early`, where a clear, a hinted or a self answer changes nothing and a wrong
// counts (due tomorrow, the count reset). It never writes the day's `DayRecord`, so practice
// never moves today's session. Practice keeps the ASK-9 no-card rule (operator ruling
// 2026-11-05): a wrong shows no result card. It does not take the session's Not quite card
// (#390), because practice asks each item once and nothing comes back to announce. When the
// answer was already on screen (`DrillAnswer.answerShown`), practice moves straight on; else
// the probe stays, showing the answer, under one Next. The topic page (Task 23) runs it over a
// topic's items. Every unanswered card carries "Look at the sheet" under the session's rule
// (plan 2026-11-06, Task 2; plan 2026-11-30, Task 8): an answer after a look is written
// `lookedAtLesson`, help that earns nothing and is never a miss, and a clear after it is
// written hinted. Practice asks each item once, so it gives no second try and no return. Every
// card also carries the Discuss toggle, as the Review session's cards do; a mark leaves the
// grade as it was (PIN-6).
// A spoken answer scores through Azure as in the Review session (plan 2026-11-06, Task 5,
// PIN-2): practice hands one [PronunciationService] to the probe builder, built with
// `PronunciationService.counting()` and disposed with it when none is injected.
// An item that is not due is asked with the rotate marker (plan 2026-11-06, Task 9, ASK-5):
// its scored cards in turn by attempts so far, so two early answers show two different cards.
// A due item keeps the session's pick (`nextProbe`, D19, D11). The marker is set in `_show`
// with the attempt count, so a held card keeps the marker it was asked with.
//
// A right answer's card shows the right-answer moment (right_answer.dart, #319): the cheer, a
// +1 line when the answer counted ([countedProgressOf] over the state before and after, the
// read History uses, so a right answer in a full format shows no +1, #486),
// and on early practice that it counts later, with no day. It names no next review (#324): a
// learning item shows no dates. History rows read a clear as Right.
//
// [openItemDetail] opens the page from any list (the study record page's rows, Topics, a topic
// page, the Discuss with Mari list).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart' show MergedWords, SmallGoal;
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/skill_detail_widget.dart' show SkillDetailWidget;
import '/quiet_room/item_label.dart';
import '/quiet_room/lesson_catalog.dart' show JpWord, LessonCatalog;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/progress_dots_info.dart' show ProgressDotsInfoButton;
import '/quiet_room/progress_marks.dart' show inBoardOrder;
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/item_tree_widget.dart';
import '/quiet_room/tree/learning_tree.dart'
    show ItemGrowth, ItemStage, itemGrowthOf;
import '../quiet_room_grammar/jp_study_kit.dart';
import '../quiet_room_grammar/quiet_room_grammar_widget.dart' show itemHeading;
import '../quiet_room_practice/pronunciation_service.dart';
import '../quiet_room_practice/speech_service.dart' show SpeechService;
import 'attempt.dart';
import 'discuss_list_widget.dart' show DiscussToggle;
import 'drill_recorder.dart';
import 'fsrs.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'mastery_rule.dart';
import 'probe_widgets.dart';
import 'review_page.dart' show QrLoudButton, qrLoadingOr;
import 'right_answer.dart';
import 'scheduler.dart';
import 'session_widget.dart';

/// The loud action of the page.
const String kPracticeNow = 'Practice now';

/// The line on an item with no production probe (A8).
const String kNoProductionProbeLine = 'No production probe yet.';

/// The line on an item whose scored probes share one template (PIN-15). It drops only the
/// second-kind clause: the transfer clause (different verbs or cells) still binds and shows
/// under Still to do.
const String kOneTemplateLine =
    'One question kind only, so no second kind is needed.';

/// The line of an item with no schedule and no seed. It promises no arrival: daily practice
/// takes new items only from the unfinished lessons added in the recent window
/// (daily_choosing.dart, plan 2026-12-16-lessons-and-learning-tree, D10), whether a goal
/// uses the item or not. A foundation item sits on no lesson and passes that filter
/// (operator ruling 2026-12-17). The home lesson card is the way in for a lesson item: a
/// lesson's first answer adds it, and so does marking its sheet studied. A foundation item
/// arrives once any lesson is ticked, or through a goal that uses it.
const String kNotQueuedLine =
    'Not in your daily practice yet. It joins once you start its lesson or mark '
    'it studied.';

/// The rule line under the status band while the item waits for a surprise check. No day.
const String kNextCheckLine = 'The next comes on a day you do not know.';

/// The rule line under the status band in Learning, with the ticks still [toGo] across the
/// formats.
String tickRuleLine(int toGo) =>
    'One tick a day per format, only when you answer without help. $toGo to go.';

/// The ticks [item] still needs to leave Learning, summed over the formats it has.
int ticksToGo(ItemDefLike item, MasteryState state) => [
      for (final f in formatsShort(item, state))
        kFormatCreditsNeeded[f]! - state.ticks(f),
    ].fold(0, (a, b) => a + b);

/// What the play button says for [item], or null when the text it would say holds no
/// Japanese (a conjugation's form key, or a table row such as '1'), so the page draws no
/// button. A table row's title is '<table title>: <row>' (item_catalog.dart, _tableRows), so
/// a table row says its row text alone and never its English table title. A '／' between two
/// forms is read as a pause, as the grammar page's speakers read it.
String? itemSpokenText(ItemDef item) {
  final text =
      item.kind == ItemKind.tableRow ? _tableRowText(item.title) : item.title;
  return kJapaneseText.hasMatch(text) ? text.replaceAll('／', '、') : null;
}

/// The row text of a table row title, the part after its first ': '.
String _tableRowText(String title) {
  final at = title.indexOf(': ');
  return at < 0 ? title : title.substring(at + 2);
}

/// The open skills (`GoalSnapshot.openSmallGoals`) that hold [itemId] as a tool, nearest end
/// day first. A locked, done or paused skill is not open, so it is left out. A skill that
/// lists a merged-away id in [mergedWords] holds the word it joined too, and still holds the
/// merged-away id. Pure.
List<SmallGoal> openSkillsOf(String itemId, GoalSnapshot goals,
        {MergedWords mergedWords = const {}}) =>
    [
      for (final s in goals.openSmallGoals())
        if (s.itemIds.any((i) => i == itemId || mergedWords[i] == itemId)) s
    ];

/// The history of an item never answered.
const String kNoAnswersLine = 'No answers yet.';

/// What remains of a Mastered item.
const String kMasteredRemains =
    'Nothing. It still comes back to keep it sharp.';

/// What follows Learning, under the format lines of what remains. No date.
const String kThenChecksLine =
    'then $kChecksToMaster right surprise checks, on days the app picks';

/// Under the Say-it counts, on a grammar point only.
const String kSayItNeverCounts = 'Saying it never counts toward mastered.';

/// The heading over a word's practice-screen listens (`Source.sayIt`), which never count
/// (ASK-4, operator ruling 2026-11-06).
const String kPracticeListensHeading = 'Practice listens, not counted';

/// One row of the attempt history.
class HistoryRow {
  const HistoryRow({required this.attempt, required this.counted});

  final Attempt attempt;

  /// Whether the answer added a tick (a Learning credit) or a right surprise check, or made
  /// the item Mastered. A right answer in a format already full adds no tick (#486).
  final bool counted;
}

/// What one answer moved that counts on the item page, from the fold's states [before] and
/// [after] it ([answerProgressOf]): a right surprise check, or a tick in a format still short
/// of its need. The fold still keeps a credit in a format already full, but that answer adds
/// no tick the learner sees, so it reads null here (#486). Pure.
AnswerProgress? countedProgressOf(MasteryState before, MasteryState after) {
  final p = answerProgressOf(before, after);
  if (p == null || !p.isTick) return p;
  return p.have > kFormatCreditsNeeded[p.format]! ? null : p;
}

/// What the item page shows, read from the item's own attempts.
class ItemDetail {
  const ItemDetail({
    required this.item,
    required this.state,
    required this.dueDay,
    required this.seenClear,
    required this.remaining,
    required this.sayItTries,
    required this.sayItClear,
    required this.history,
    this.metDay,
  });

  final ItemDef item;

  /// The local day of the answer that first moved the item off its seed; null while it is
  /// not met. The seed's line names it.
  final int? metDay;
  final MasteryState state;

  /// The FSRS due day, else the seeded due day; null for neither. The page never shows it:
  /// it only tells whether the item is in the daily practice yet.
  final int? dueDay;

  /// The ids of the scored probes with a clear answer. The page no longer shows it (the
  /// FFItemPath board has no "Seen clear").
  final Set<String> seenClear;
  final List<String> remaining;
  final int sayItTries;
  final int sayItClear;

  /// Newest first.
  final List<HistoryRow> history;
}

String _n(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// The surprise checks [state] still needs, with no date.
String _checksLeftLine(MasteryState state) {
  final left = kChecksToMaster - state.checks;
  return '${_n(left < 1 ? 1 : left, 'more right surprise check')}, on days the app picks';
}

/// The line of one format still short in Learning: "2 more right answers in say, each on its
/// own day".
String formatLeftLine(AttemptFormat format, int left) =>
    '${_n(left, 'more right answer')} in ${kFormatNames[format]!.toLowerCase()}'
    '${left > 1 ? ', each on its own day' : ''}';

/// What [item] still needs, given its [state] (plan 2026-11-30, Task 10). Pure. No line names
/// a date: a check date is a surprise.
List<String> remainingFor(ItemDef item, MasteryState state) {
  switch (state.status) {
    case MasteryStatus.mastered:
      // A miss after Mastered keeps the label and resets the checks, so it waits for them
      // again.
      return state.waitsForCheck
          ? [_checksLeftLine(state)]
          : const [kMasteredRemains];
    case MasteryStatus.waiting:
      return [_checksLeftLine(state)];
    case MasteryStatus.neu:
    case MasteryStatus.learning:
      // The one format order every list on the page keeps (#489).
      final short = inBoardOrder(formatsShort(item, state));
      if (short.isEmpty) return const [];
      return [
        for (final f in short)
          formatLeftLine(f, kFormatCreditsNeeded[f]! - state.ticks(f)),
        kThenChecksLine,
      ];
  }
}

/// The notes under the tree: [kNoProductionProbeLine] where [item] has no
/// production probe (A8) and [kOneTemplateLine] where its scored probes share one template
/// (PIN-15). Every shipped kind has a say card (plan 2026-11-06, Task 6), so neither shows on
/// the shipped catalog today. Pure.
List<String> itemNotesOf(ItemDefLike item) => [
      if (!item.hasProductionProbe) kNoProductionProbeLine,
      if (item.templateCount == 1) kOneTemplateLine,
    ];

/// The item page's read of [item] from its [attempts] (PIN-1). Pure.
///
/// [attempts] may come in any order: the store returns row order, which after a sync is not
/// time order. The fold and the history use the canonical replay order ([canonicalAttempts]),
/// so two devices that hold the same attempts show the same state and the same history.
ItemDetail itemDetailOf(ItemDef item, List<Attempt> attempts, {int? dueDay}) {
  final scored = {for (final p in item.scoredProbes) p.id};
  var state = MasteryState.initial(item.id);
  final rows = <HistoryRow>[];
  final seen = <String>{};
  var tries = 0, sayClear = 0;
  int? metDay;
  for (final a in canonicalAttempts(attempts)) {
    if (a.itemId != item.id) continue;
    final next = masteryAfter(state, a, item);
    // What the answer moved, less a tick in a full format (#486).
    final counted = countedProgressOf(state, next) != null ||
        (next.status == MasteryStatus.mastered &&
            state.status != MasteryStatus.mastered);
    rows.add(HistoryRow(attempt: a, counted: counted));
    if (metDay == null &&
        state.status == MasteryStatus.neu &&
        next.status != MasteryStatus.neu) {
      metDay = a.localDay;
    }
    state = next;
    // A later build's grade, source or template (D3) shows in the history but adds to no
    // count, as it moves no mastery state (#259).
    if (a.hasUnknownValue) continue;
    if (a.source == Source.sayIt) {
      if (a.grade != Grade.unscored) tries++;
      if (a.grade == Grade.clear) sayClear++;
    } else if (a.grade == Grade.clear && scored.contains(a.probeId)) {
      seen.add(a.probeId);
    }
  }
  return ItemDetail(
    item: item,
    state: state,
    dueDay: dueDay,
    seenClear: seen,
    remaining: remainingFor(item, state),
    sayItTries: tries,
    sayItClear: sayClear,
    history: rows.reversed.toList(),
    metDay: metDay,
  );
}

/// What a history row shows for an answer of a lesson's first run (`Source.lesson`).
const String kHistoryInALesson = 'in a lesson';

/// What a history row shows for an answer of a repeated lesson (`Source.lessonRepeat`).
const String kHistoryLessonRepeat = 'lesson repeat';

/// What a history row names as the place of the answer [a] on [item]. A lesson answer logs
/// its try key as the probe id (`pickMeaning:w1:0`), which no probe of the item has, so the
/// row names the lesson run. Every other source names its probe with [probeLabel].
String historyProbeLabel(ItemDef item, Attempt a) => switch (a.source) {
      Source.lesson => kHistoryInALesson,
      Source.lessonRepeat => kHistoryLessonRepeat,
      Source.review ||
      Source.keepSharp ||
      Source.early ||
      Source.sayIt ||
      Source.unknown =>
        probeLabel(item, a.probeId),
    };

/// The learner-facing name of a probe: the question kind for a word; for another kind its
/// text, prefixed 'Say: ' on a say card or 'Choose: ' on a particle's choose card, and
/// joined to the answer by an arrow on a pair direction.
String probeLabel(ItemDef item, String probeId) {
  ProbeDef? probe;
  for (final p in item.probes) {
    if (p.id == probeId) probe = p;
  }
  if (probe == null) return probeId;
  return switch (probe.template) {
    'card' => 'Recall card',
    'spoken' => 'Say the word',
    'typed' => 'Type the reading',
    kSayCardTemplate when item.kind == ItemKind.word =>
      'Say it from the picture',
    kSayCardTemplate => 'Say: ${probe.text}',
    kPairToTransitive => '${probe.text} → ${probe.answer}',
    kPairToIntransitive => '${probe.text} → ${probe.answer}',
    // A particle's choose card shares its cloze's text, so it names its kind.
    'choose' when probe.id == kParticleChooseId => 'Choose: ${probe.text}',
    _ => probe.text.isEmpty ? probe.id : probe.text,
  };
}

String gradeLabel(Grade g) => switch (g) {
      // The learner reads "Right"; the wire value stays `clear` (#319).
      Grade.clear => 'Right',
      Grade.hinted => 'With a hint',
      Grade.wrong => 'Missed',
      Grade.unscored => 'Not scored',
      Grade.self => 'Marked as got it',
      // A grade a later build writes (plan 2026-11-30, D3): it changes nothing here.
      Grade.unknown => 'Not scored',
    };

/// Opens the item page over [itemId] from any list, and completes when it closes.
Future<void> openItemDetail(BuildContext context, String itemId,
    {JpStore? store,
    ItemCatalog? catalog,
    Clock clock = const SystemClock(),
    SessionProbeBuilder? probeBuilder,
    GoalSource? goals}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ItemDetailWidget(
      itemId: itemId,
      store: store,
      catalog: catalog,
      clock: clock,
      probeBuilder: probeBuilder,
      goals: goals,
    ),
  ));
}

class ItemDetailWidget extends StatefulWidget {
  const ItemDetailWidget({
    super.key,
    required this.itemId,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.probeBuilder,
    this.goals,
    this.speak,
  });

  static String routeName = 'quietRoomItem';
  static String routePath = '/quietRoomItem';

  final String itemId;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;
  final Clock clock;

  /// Null loads the session's [standardProbeBuilder] for Practice now.
  final SessionProbeBuilder? probeBuilder;

  /// The goals the "Part of" lines read. Null reads the app's goal source
  /// ([sharedGoalSource]).
  final GoalSource? goals;

  /// Says the item for the play button; null uses `SpeechService.instance.speak`.
  final SpeakText? speak;

  @override
  State<ItemDetailWidget> createState() => _ItemDetailWidgetState();
}

class _ItemDetailWidgetState extends State<ItemDetailWidget> {
  JpStore? _store;
  ItemCatalog? _catalog;
  ItemDetail? _detail;
  Object? _error;

  /// The course word of a word item, for its kanji form and its English; null for any other
  /// item, or when the words file did not load.
  JpWord? _word;

  /// The goal source the open skills were read from, handed on to a skill's detail.
  GoalSource? _source;

  /// The open skills that hold the item ([openSkillsOf]); empty until the goals load, or when
  /// they fail to.
  List<SmallGoal> _skills = const [];

  /// The words the lessons merged into another word. None until they load. They cover the
  /// whole account, so they stay when the page moves to another item.
  MergedWords _mergedWords = const {};

  /// Bumped per load, so a load for an item no longer shown is dropped.
  int _loads = 0;

  /// Why the play button could not say the item; null when it could.
  String? _voiceError;

  /// Says the item's title through the speech path, and shows why not when it fails. A
  /// result that lands after the route moved to another item is dropped, so it never shows
  /// under that item's heading.
  Future<void> _say(String text) async {
    if (text.isEmpty) return;
    final itemId = widget.itemId;
    final speak = widget.speak ?? SpeechService.instance.speak;
    final error = await speak(text);
    if (mounted && itemId == widget.itemId) {
      setState(() => _voiceError = error);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    LessonCatalog.changes.addListener(_courseChanged);
  }

  @override
  void dispose() {
    LessonCatalog.changes.removeListener(_courseChanged);
    super.dispose();
  }

  /// A new course upload while the page is open (plan 2026-12-09-starter-tree, Task 1): the
  /// page reads the item from the new course. A catalog passed in stays. If the new course
  /// drops the item, the page shows the error, never the old item.
  void _courseChanged() {
    if (widget.catalog != null) return;
    _catalog = null;
    _error = null;
    _load();
  }

  /// A route that reuses this page for another item reads that item, never shows the old one.
  @override
  void didUpdateWidget(ItemDetailWidget old) {
    super.didUpdateWidget(old);
    if (old.itemId != widget.itemId ||
        old.store != widget.store ||
        old.catalog != widget.catalog ||
        old.goals != widget.goals) {
      _store = null;
      _catalog = null;
      _detail = null;
      _word = null;
      _error = null;
      _skills = const [];
      _voiceError = null;
      _load();
    }
  }

  Future<void> _load() async {
    final load = ++_loads;
    // Best effort: the goals only add the "Part of" lines, so their load never holds or
    // fails the page.
    unawaited(_loadSkills(load));
    // Best effort too: the word only adds its kanji form, so its load never holds the page.
    unawaited(_loadWord(load));
    // The catalog has no such item: a shown old copy of it must go.
    var missing = false;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final catalog = _catalog ??= widget.catalog ?? await ItemCatalog.load();
      final item = catalog.byId(widget.itemId);
      if (item == null) {
        missing = true;
        throw StateError('no item ${widget.itemId} in the catalog');
      }
      final attempts = await store.attempts(itemId: item.id);
      final due = (await store.srs(item.id))?.dueDay ??
          (await store.item(item.id))?.seedDueDay;
      if (mounted && load == _loads) {
        setState(() => _detail = itemDetailOf(item, attempts, dueDay: due));
      }
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the item page of ${widget.itemId}');
      if (mounted && load == _loads) {
        setState(() {
          _error = e;
          if (missing) _detail = null;
        });
      }
    }
  }

  /// Reads the course word whose item id is the page's, for its kanji form and its English.
  /// Best effort: a words file that fails to load is reported and leaves no kanji line, and
  /// the English comes from the word's own card.
  Future<void> _loadWord(int load) async {
    final itemId = widget.itemId;
    try {
      final word = (await ItemWords.load()).byItemId(itemId);
      if (mounted && load == _loads) setState(() => _word = word);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the word of the item $itemId');
      if (mounted && load == _loads) setState(() => _word = null);
    }
  }

  /// Reads the open skills that hold the item from the goals (no model change). A failure is
  /// reported and leaves no "Part of" line. The merged words load after the first lines show.
  /// A reload keeps the last merged words until the new ones load, so a line they give stays
  /// while the load runs. A failed load of them gives none ([loadMergedWords]).
  Future<void> _loadSkills(int load) async {
    try {
      final source = widget.goals ?? sharedGoalSource();
      final goals = await source.load();
      if (mounted && load == _loads) {
        setState(() {
          _source = source;
          _skills =
              openSkillsOf(widget.itemId, goals, mergedWords: _mergedWords);
        });
      }
      if (goals.openSmallGoals().isEmpty) return;
      final merged = await loadMergedWords();
      if (mounted && load == _loads) {
        setState(() {
          _mergedWords = merged;
          _skills = openSkillsOf(widget.itemId, goals, mergedWords: merged);
        });
      }
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the goals of the item page of '
              '${widget.itemId}');
      if (mounted && load == _loads) setState(() => _skills = const []);
    }
  }

  Future<void> _openSkill(SmallGoal skill) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SkillDetailWidget(
        skillId: skill.id,
        goals: _source,
        store: _store,
        catalog: _catalog,
      ),
    ));
    if (mounted) await _load();
  }

  Future<void> _practice() async {
    final d = _detail;
    if (d == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => QrStudyScaffold(
        child: PracticeSessionWidget(
          items: [d.item],
          store: _store!,
          catalog: _catalog!,
          clock: widget.clock,
          probeBuilder: widget.probeBuilder,
        ),
      ),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    if (d == null) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open the item:'));
    }
    final t = QuietRoomTokens.of(context);
    final item = d.item;
    final hasSayIt = item.probes.any((p) => p.template == kSayItTemplate);
    // A word read from another course than the catalog's is no match for this item.
    final word =
        item.kind == ItemKind.word && _word?.kana == item.title ? _word : null;
    final kanji = itemKanji(word);
    final meaning = itemMeaning(item, word: word);
    // One growth feeds the chip, the band and the tree, so they name one stage (#487).
    final growth = itemGrowthOf(item.id, d.state, item.formats);
    final spoken = itemSpokenText(item);
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          Row(children: [
            Flexible(
                child: Text(itemHeading(item), style: qrTitle(t, size: 28))),
            if (spoken != null) ...[
              const SizedBox(width: 6),
              IconButton(
                key: const ValueKey('item-play'),
                tooltip: 'Play',
                onPressed: () => _say(spoken),
                icon: Icon(Icons.volume_up_outlined, color: t.brand600),
              ),
            ],
          ]),
          if (_voiceError != null)
            Text(_voiceError!,
                key: const ValueKey('item-voice-error'),
                style: qrText(t, size: 13, color: t.clay600)),
          if (kanji != null) ...[
            const SizedBox(height: 2),
            Text(kanji,
                key: const ValueKey('item-kanji'),
                style: qrText(t, size: 18, color: t.inkStrong)),
          ],
          if (meaning != null) ...[
            const SizedBox(height: 2),
            Text(meaning,
                key: const ValueKey('item-meaning'),
                style: qrText(t, size: 15, color: t.ink)),
          ],
          if (item.lesson != null) ...[
            const SizedBox(height: 4),
            Text(lessonLabel(item.lesson!),
                style: qrText(t, size: 13, color: t.inkMuted)),
          ],
          const SizedBox(height: 12),
          _band(t, d, growth),
          const SizedBox(height: 8),
          ..._ruleLine(t, d),
          // The item's tree from board LTItem (D21): Mastered at the top, the checks with
          // their windows, Left Learning, the format pills and the seed.
          _heading(t, kItemTreeHeading),
          ItemTreeWidget(
            growth: growth,
            // The state the band reads, so the checks agree after a miss (#487).
            state: d.state,
            lesson: item.lesson == null ? null : lessonLabel(item.lesson!),
            metOn: d.metDay == null ? null : dateOfDay(d.metDay!),
            // The "i" beside the dots says what they mean (onboarding plan Task 16, #321).
            pillsTrailing: const ProgressDotsInfoButton(),
          ),
          // No date: an item in the queue shows no day, and one not yet in it says so.
          if (!d.state.waitsForCheck && d.dueDay == null) ...[
            const SizedBox(height: 8),
            Text(kNotQueuedLine, style: qrText(t, size: 14, color: t.ink)),
          ],
          for (final s in _skills) _partOf(t, s),
          for (final note in itemNotesOf(item)) _note(t, note),
          // Keyed per load, so a return from practice reads a mark changed there.
          DiscussToggle(
              key: ValueKey('discuss-${item.id}-$_loads'),
              itemId: item.id,
              store: _store,
              clock: widget.clock),
          const SizedBox(height: 12),
          QrLoudButton(label: kPracticeNow, onPressed: _practice),
          _heading(t, 'Still to do'),
          for (final line in d.remaining) _line(t, line),
          // A word's practice listens never read as its counting Say the word card (plan
          // 2026-11-06, ASK-4).
          if (item.kind == ItemKind.word && d.sayItTries > 0) ...[
            _heading(t, kPracticeListensHeading),
            _line(t,
                '${_n(d.sayItTries, 'try', 'tries')} · ${d.sayItClear} clear'),
          ],
          if (item.kind == ItemKind.grammar &&
              (hasSayIt || d.sayItTries > 0)) ...[
            _heading(t,
                'Say it: ${_n(d.sayItTries, 'try', 'tries')} · ${d.sayItClear} clear'),
            _line(t, kSayItNeverCounts),
          ],
          _heading(t, 'History'),
          if (d.history.isEmpty) _line(t, kNoAnswersLine),
          for (final r in d.history) _historyRow(t, item, r),
        ],
      ),
    );
  }

  /// The status band (board LTItem): the stage chip and the band line, both read from
  /// [growth] (#487).
  Widget _band(QuietRoomTokens t, ItemDetail d, ItemGrowth growth) => Container(
        key: const ValueKey('item-status-band'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: growth.stage == ItemStage.seed ? t.canvasSunken : t.sage100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          StageChip(
              key: const ValueKey('item-stage-chip'), stage: growth.stage),
          const SizedBox(width: 10),
          Expanded(
            child: Text(statusBandLine(growth, state: d.state),
                key: const ValueKey('item-state'),
                style: qrText(t,
                    size: 15, weight: FontWeight.w600, color: t.inkStrong)),
          ),
        ]),
      );

  /// The rule line under the band. No line names a date or a countdown.
  List<Widget> _ruleLine(QuietRoomTokens t, ItemDetail d) {
    final s = d.state;
    final item = d.item;
    final String line;
    if (s.waitsForCheck) {
      line = kNextCheckLine;
    } else if (s.status == MasteryStatus.mastered) {
      line = masteredForGoodLine(itemHeading(item));
    } else {
      line = tickRuleLine(ticksToGo(item, s));
    }
    return [
      Text(line,
          key: const ValueKey('item-path-line'),
          style: qrText(t, size: 14, color: t.ink)),
    ];
  }

  /// "Part of: <skill>", a link to the skill's detail.
  Widget _partOf(QuietRoomTokens t, SmallGoal skill) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => _openSkill(skill),
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Text('Part of: ${skill.canDo}',
                    style: qrText(t,
                        size: 14, weight: FontWeight.w600, color: t.brand600)),
              ),
            ),
          ),
        ),
      );

  Widget _note(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: qrText(t, size: 13.5, color: t.inkMuted)),
      );

  Widget _heading(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 6),
        child: Text(text,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkStrong)),
      );

  Widget _line(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(text, style: qrText(t, size: 13.5, color: t.ink)),
      );

  Widget _historyRow(QuietRoomTokens t, ItemDef item, HistoryRow r) {
    final a = r.attempt;
    final what = [
      // A spoken close is hinted with no hint taken (PIN-10), so it reads Close, as on its
      // verdict card.
      a.spokenClose ? 'Close' : gradeLabel(a.grade),
      if (a.hintLevel > 0) 'hint ${a.hintLevel}',
      if (a.lookedAtLesson) 'looked at the sheet',
      if (a.source == Source.early) 'early',
      if (a.source == Source.sayIt) 'say it',
      historyProbeLabel(item, a),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 92,
          child: Text(DateFormat('EEE d MMM').format(dateOfDay(a.localDay)),
              style: qrText(t, size: 12.5, color: t.inkMuted)),
        ),
        Expanded(
            child: Text(what, style: qrText(t, size: 13, color: t.inkStrong))),
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Text(r.counted ? 'counted' : 'not counted',
              style: qrText(t,
                  size: 12.5, color: r.counted ? t.sage700 : t.inkMuted)),
        ),
      ]),
    );
  }
}

/// `held`: a wrong whose answer was not on screen; the probe stays, showing it, under Next.
enum _PracticePhase { loading, asking, saving, verdict, held, end }

/// Asks each of [items] once, in order, as practice outside the day's session (D23, PIN-14):
/// a due item is answered as a review, any other as early practice. See the file comment.
class PracticeSessionWidget extends StatefulWidget {
  const PracticeSessionWidget({
    super.key,
    required this.items,
    required this.store,
    required this.catalog,
    this.clock = const SystemClock(),
    this.probeBuilder,
    this.scheduler = const FsrsScheduler(),
    this.onClose,
    this.openLesson,
    this.pronunciation,
  });

  final List<ItemDef> items;
  final JpStore store;
  final ItemCatalog catalog;
  final Clock clock;

  /// Null loads [standardProbeBuilder] over the shipped grammar, or over an empty map for an
  /// account with no course (`JpGrammarData.loadOrNoCourse`).
  final SessionProbeBuilder? probeBuilder;
  final Scheduler scheduler;

  /// Called by Done; null pops the route.
  final VoidCallback? onClose;

  /// Opens a card's lesson for "Look at the sheet"; null uses `lessonOpenerFor`.
  final LessonOpener? openLesson;

  /// Scores the spoken answers of [standardProbeBuilder] (PIN-2). The caller owns an injected
  /// one. Null builds `PronunciationService.counting()` when practice loads its own builder,
  /// and practice disposes it.
  final PronunciationService? pronunciation;

  @override
  State<PracticeSessionWidget> createState() => _PracticeSessionWidgetState();
}

class _PracticeSessionWidgetState extends State<PracticeSessionWidget> {
  late final AttemptRecorder _recorder;
  late final List<ItemDef> _items;
  SessionProbeBuilder? _builder;

  /// The service this practice built for itself, disposed with it; null when injected.
  PronunciationService? _ownPronunciation;
  _PracticePhase _phase = _PracticePhase.loading;
  int _index = 0;
  int _presentation = 0;
  MasteryState? _state;
  int _answered = 0;

  /// The rotate marker of the card on screen: the item is not due, so this is early practice
  /// (plan 2026-11-06, ASK-5). The due rule is the recorder's (D23).
  bool _rotate = false;

  /// The presentation whose lesson was opened before its answer: its draft is help
  /// (`afterLessonReview`), so it earns nothing and is never a miss.
  int? _reviewedPresentation;

  // The verdict on screen. A spoken close is `_written.spokenClose` (PIN-10).
  Attempt? _written;
  bool _lost = false;
  bool _justMastered = false;

  /// What the answer on screen moved: a tick or a right surprise check (#319); null for none.
  AnswerProgress? _progress;

  /// The item answered on screen, for the Mastered line that names it.
  ItemDef? _answeredItem;

  /// The next review day of the item on screen when it was asked. An early right answer reads
  /// only whether there is one, to say it counts later; it never shows the day (#324).
  int? _due;

  /// The probe held on screen after a wrong.
  ItemDef? _heldItem;

  @override
  void initState() {
    super.initState();
    _items = [
      for (final i in widget.items)
        if (i.scoredProbes.isNotEmpty) i
    ];
    _recorder = AttemptRecorder(
      store: () async => widget.store,
      items: () async => widget.catalog.byId,
      scheduler: widget.scheduler,
      clock: widget.clock,
      sessionId:
          'practice-${widget.clock.now().toUtc().microsecondsSinceEpoch}',
    );
    _start();
  }

  Future<void> _start() async {
    // An account with only its own sheets has no course grammar: its cards build over an
    // empty grammar map, as a sheet item's probes need none.
    final grammar = widget.probeBuilder == null
        ? await JpGrammarData.loadOrNoCourse() ?? const <String, dynamic>{}
        : null;
    if (!mounted) return;
    _builder = widget.probeBuilder ??
        standardProbeBuilder(
            grammar: grammar!,
            pronunciation: widget.pronunciation ??
                (_ownPronunciation = PronunciationService.counting()));
    await _show();
  }

  @override
  void dispose() {
    // Only a service this practice built is its to free; its dispose cancels a check still
    // running and releases the recorder.
    final own = _ownPronunciation;
    if (own != null) unawaited(own.dispose());
    super.dispose();
  }

  Future<void> _show() async {
    if (_index >= _items.length) {
      if (mounted) setState(() => _phase = _PracticePhase.end);
      return;
    }
    final item = _items[_index];
    final state =
        await widget.store.mastery(item.id) ?? MasteryState.initial(item.id);
    final answered = (await widget.store.attempts(itemId: item.id)).length;
    // The recorder's due rule (D23): the schedule's due day, else the seed's.
    final due = (await widget.store.srs(item.id))?.dueDay ??
        (await widget.store.item(item.id))?.seedDueDay;
    final early = due == null || due > localDay(widget.clock.now());
    if (!mounted) return;
    setState(() {
      _state = state;
      _answered = answered;
      _due = due;
      _rotate = early;
      _presentation++;
      _phase = _PracticePhase.asking;
    });
  }

  /// Opens the lesson of the card on screen and marks the card reviewed before the push, as
  /// the Review session does. The card stays mounted underneath. If the opener fails, no
  /// lesson was seen, so the mark goes back to what it was.
  Future<void> _reviewLesson(LessonOpener open, ItemDef item) async {
    if (_phase != _PracticePhase.asking) return;
    final before = _reviewedPresentation;
    setState(() => _reviewedPresentation = _presentation);
    try {
      await open(context, item);
    } catch (e, s) {
      if (mounted) setState(() => _reviewedPresentation = before);
      reportCaught(e, s, reason: 'while opening the lesson of ${item.id}');
    }
  }

  Future<void> _onAnswer(DrillAnswer answer) async {
    if (_phase != _PracticePhase.asking) return;
    // A look at the sheet before the answer is help: no credit, never a miss.
    final d = _reviewedPresentation == _presentation
        ? afterLessonReview(answer)
        : answer;
    final item = _items[_index];
    final before = _state ?? MasteryState.initial(item.id);
    setState(() => _phase = _PracticePhase.saving);
    final written = await _recorder.record(d);
    final after = written == null ? null : await widget.store.mastery(item.id);
    if (!mounted) return;
    // A saved wrong shows no card (ASK-9): straight on when the answer was already on
    // screen, else the probe stays with the answer under one Next.
    final wrong = written != null && written.grade == Grade.wrong;
    final moveOn = wrong && d.answerShown;
    final hold = wrong && !d.answerShown;
    setState(() {
      _written = written;
      _lost = written == null;
      _justMastered = after != null &&
          after.status == MasteryStatus.mastered &&
          before.status != MasteryStatus.mastered;
      // The read History uses, so the card and the History row agree (#486).
      _progress = after == null ? null : countedProgressOf(before, after);
      _answeredItem = item;
      _heldItem = hold ? item : null;
      _index++;
      _phase = moveOn
          ? _PracticePhase.loading
          : hold
              ? _PracticePhase.held
              : _PracticePhase.verdict;
    });
    if (moveOn) await _show();
  }

  void _next() {
    if (_phase != _PracticePhase.verdict && _phase != _PracticePhase.held) {
      return;
    }
    setState(() => _phase = _PracticePhase.loading);
    _show();
  }

  void _close() {
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
    } else {
      // With no screen below (a direct load), go to the start screen `/` (#266).
      popOrGo(context, '/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final Widget body = switch (_phase) {
      _PracticePhase.loading =>
        const Center(child: CircularProgressIndicator.adaptive()),
      _PracticePhase.asking || _PracticePhase.saving => _asking(context, t),
      _PracticePhase.held => _asking(context, t, held: true),
      _PracticePhase.verdict => _verdictCard(t),
      _PracticePhase.end => _card(t, [
          _title(t, 'Practice done'),
          _action(t, 'Done', _close, primary: true),
        ]),
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.all(QuietRoomMetrics.space16),
      child: body,
    );
  }

  /// The item's probe. [held] keeps the answered probe on screen, in the same place in the
  /// tree so it keeps its state (the answer it shows), and adds one Next under it. `_index`
  /// already moved past a held item (`_onAnswer`), so the header counts the held item at
  /// `_index`, the asked one at `_index + 1`.
  Widget _asking(BuildContext context, QuietRoomTokens t, {bool held = false}) {
    final item = held ? _heldItem! : _items[_index];
    final position = held ? _index : _index + 1;
    final open = held || _phase != _PracticePhase.asking
        ? null
        : lessonOpenerFor(context, item, widget.openLesson,
            catalog: widget.catalog);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
            _items.length == 1
                ? 'Practice'
                : 'Practice · $position of ${_items.length}',
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
        const SizedBox(height: QuietRoomMetrics.space8),
        KeyedSubtree(
          key: ValueKey('practice-probe-$_presentation'),
          child: _builder!(
            context,
            SessionProbeRequest(
              item: item,
              state: _state ?? MasteryState.initial(item.id),
              answered: _answered,
              rotate: _rotate,
              onAnswer: _onAnswer,
            ),
          ),
        ),
        if (open != null)
          ReviewLessonLink(
            item: item,
            reviewed: _reviewedPresentation == _presentation,
            onTap: () => _reviewLesson(open, item),
          ),
        // Keyed: the lesson link above leaves the card on the held phase, and an unkeyed
        // toggle would be rebuilt by position and read the store again.
        DiscussToggle(
            key: ValueKey('discuss-${item.id}'),
            itemId: item.id,
            store: widget.store,
            clock: widget.clock),
        if (held) _action(t, 'Next', _next, primary: true),
      ],
    );
  }

  Widget _card(QuietRoomTokens t, List<Widget> children) => Container(
        padding: const EdgeInsets.all(QuietRoomMetrics.space24),
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      );

  Widget _title(QuietRoomTokens t, String text, {Color? color}) => Padding(
        padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
        child: Text(text,
            style: qrText(t,
                size: 22,
                weight: FontWeight.w600,
                color: color ?? t.inkStrong)),
      );

  Widget _line(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
        child: Text(text, style: qrText(t, size: 15, color: t.ink)),
      );

  Widget _action(QuietRoomTokens t, String label, VoidCallback onPressed,
          {bool primary = false}) =>
      Padding(
        padding: const EdgeInsets.only(top: QuietRoomMetrics.space8),
        child: SizedBox(
          height: QuietRoomMetrics.targetMin,
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: primary ? t.brand600 : t.surface,
              side: BorderSide(color: primary ? t.brand600 : t.borderControl),
              shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusSm)),
            ),
            child: Text(label,
                style: qrText(t,
                    size: 15,
                    weight: FontWeight.w600,
                    color: primary ? t.onBrand : t.ink)),
          ),
        ),
      );

  Widget _verdictCard(QuietRoomTokens t) {
    final last = _index >= _items.length;
    final List<Widget> lines;
    final w = _written;
    if (_lost || w == null) {
      lines = [_title(t, kAnswerNotSaved)];
    } else if (_justMastered) {
      final progress = _progress;
      final item = _answeredItem;
      lines = [
        const RightAnswerBadge(),
        _title(t, 'Mastered', color: t.sage700),
        if (item != null) _line(t, masteredForGoodLine(itemHeading(item))),
        if (progress != null) ProgressGainLine(progress: progress),
        _line(t, 'It still comes back to keep it sharp.'),
      ];
    } else {
      final early = w.source == Source.early;
      final progress = _progress;
      lines = switch (w.grade) {
        // Early practice moves nothing, so it says it counts later, with no day (#319, #324).
        Grade.clear => [
            const RightAnswerBadge(),
            _title(t, kRightTitle, color: t.sage700),
            if (early) _line(t, earlyCountsLine(_due)),
            // No "Next review in N days.": a learning item shows no dates (#324).
            if (!early && progress != null)
              ProgressGainLine(progress: progress),
          ],
        // A spoken close took no hint, so only a real help reads the hint line.
        Grade.hinted => [
            _title(t, w.spokenClose ? 'Close' : 'Right with a hint'),
            _line(
                t,
                helpedRightLine(
                    lookedAtLesson: w.lookedAtLesson,
                    spokenClose: w.spokenClose)),
          ],
        Grade.self => [
            _title(t, 'Marked as got it'),
            _line(t, 'No credit this time.'),
          ],
        // Never shown: a saved wrong moves on or holds its probe (`_onAnswer`, ASK-9).
        Grade.wrong => [_title(t, 'Missed')],
        // Never shown: this build never grades an answer unknown (D3).
        Grade.unscored || Grade.unknown => [
            _title(t, 'Not counted'),
            _line(t, 'Nothing was scored.'),
          ],
      };
    }
    return _card(t, [
      ...lines,
      if (last)
        _action(t, 'Done', _close, primary: true)
      else
        _action(t, 'Next', _next, primary: true),
    ]);
  }
}
