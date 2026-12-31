// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Review session (plan 2026-11-02, Task 18). [SessionWidget] walks one local day's
// [DayPlan] one entry per screen, under a line naming the part of the daily practice and the
// position in it ("Practice · 3 of 5", plan 2026-11-30, Task 6). The number is the card's
// ([SectionNumbers], #390): a card takes the next number of its part the first time it shows
// and keeps it when it comes back, and the total counts the part's different items, so a
// re-ask or a skip never grows it and two different cards never share a number. Each entry
// shows a probe widget (probe_widgets.dart); the probe hands on a
// graded draft, and the session writes it through `JpStore.recordAnswer` at answer time, then
// shows the verdict card:
//
// | grade                  | card                                                   |
// |------------------------|--------------------------------------------------------|
// | clear, the item's third right surprise check | Mastered                              |
// | clear                  | 正解! Nice., a +1 when it moved the item, no review date (#324) |
// | hinted                 | Right with a hint, no tick (PIN-3); a spoken close shows Close, no credit (PIN-10) |
// | self                   | Marked as got it, no credit (PIN-3)                    |
// | wrong                  | Not quite and where it comes back, only when the answer was on screen (#390), see below |
// | unscored               | Not counted; the entry moves to the end of its section |
//
// An unscored say card (a failed Azure call, a failed sign-in, silence) moves in another
// format (`formatsAfterUnscoredSay`, plan 2026-11-30, Task 9), so the item comes back the
// same day in a format that can be scored.
//
// A right answer pops a check in, taps a light haptic and plays a soft chime, and shows a +1
// line when the answer earned a tick toward Learning or a right surprise check toward Mastered
// (right_answer.dart, #319). What moved is `countedProgressOf` (item_detail_widget.dart) over
// the item's mastery before the answer and the state the store wrote, the rule the item
// page's History and Practice now read. A right answer that moved nothing (a second tick in a
// format on one day, a due answer before its check window, a tick in a format already full,
// #486) shows the cheer with no +1, on the card and in the tree panel's newest gains.
//
// A say card's verdict card offers [kPlayRecordingLabel] when its check kept a recording, so
// the learner hears themselves (plan 2026-11-30, Task 9, Learning rule 6).
//
// A first wrong whose answer was not on screen and not asked for (a
// typed wrong, a wrong pick, a spoken wrong: [earnsSecondTry]) gets one more try (plan
// 2026-11-30, Task 8, Learning rule 5): the wrong is written, the item's return is queued,
// and the same entry is asked again on a fresh card under [kOneMoreTry], answer hidden. The
// line has its own row on every card, empty until a second try, so it never moves the probe
// down (#391). The
// second try is written not due, so it is never a surprise check; a right one is hinted
// ([afterSecondTry], [kSecondTryRight]) and earns nothing. When the answer was already on
// screen (a self-graded Not yet or Missed it, the ladder's last rung,
// `DrillAnswer.answerShown`), the session shows a Not quite card under one Next (#390). After
// a second wrong, or Show answer, the probe stays with the full answer and the session adds
// one Next. Either way the item returns at the end of the section it was answered in, at most
// [kMaxReturns] times a session (`DayPlan.afterWrong`), and the wrong schedules it Again for
// another day: the card, or the line over the held probe's Next, says [kComesBackLine] while
// a return is queued, else [kComesBackAnotherDayLine], as a skip's card does. A hint or a
// reveal is help: it earns nothing and is never a miss (`creditOf`).
//
// Look at the sheet (plan 2026-11-06, Task 2, D21; plan 2026-11-30, Task 8): every unanswered
// card shows a quiet [ReviewLessonLink] naming the lesson ([reviewLessonDetail]), never the
// card's answer. It pushes the item kind's lesson target ([openLessonTarget], D20) with the
// item marked; Back returns to the same card, unanswered, marked "Lesson reviewed".
// [lessonTargetOf] names each kind's target. A particle that a Mari lesson teaches opens that
// lesson's sheet lesson page ([courseSheetLessonId], plan 2026-12-19-navigation-and-journeys,
// Task 6), since the numbered lesson page is gone.
// `_onAnswer` passes the draft of a reviewed card through `afterLessonReview`, which marks it
// `lookedAtLesson`: help, so it earns nothing and is never a miss, a wrong included. A clear is
// written hinted and a spoken close loses its close mark. A second try keeps the mark of a
// look taken before the first wrong.
// An answered or held card has no link, so a review after the answer changes nothing.
// Opening a lesson writes no attempt. With no router and no injected opener the card shows
// no link. [PracticeSessionWidget] (item_detail_widget.dart) follows the same rule.
//
// Tap a word for its English (plan 2026-12-06, Task 15, #325): the probe sits under a
// `WordGlossScope` over the catalog's words (word_gloss.dart), so each course word of the
// card's sentence shows its English in a small popup. The card's own answers stay plain
// (`glossHiddenOf`), and so does the blank. A tap before the answer marks the card, and
// `_onAnswer` passes its draft through `afterWordGloss`: a clear is written hinted, in every
// format, so it earns no tick and the card says "Right with a hint". A second try keeps the
// mark of a tap taken before the first wrong.
//
// Teach cards and hear cards (plan 2026-11-30, Task 7): a New entry marked `teach` (an item
// not on a studied lesson) opens with its teach card ([standardTeachBuilder], `TeachCard` in
// probe_widgets.dart), the item on its own with no question. The card writes nothing, so it
// earns nothing and is never a miss; its Continue asks the same entry's pick. An item is
// taught once a session: a re-ask, or the entry moved back after an unscored pick, asks with
// no teach card. Every card asks the formats its entry names ([SessionProbeRequest.formats],
// [nextProbe]): a New pick, a surprise check's format, extra practice's formats not earned
// today. A word's hear card ([HearProbe]) plays the word and shows no Japanese text.
//
// Discuss with Mari (plan 2026-11-06, Task 4, PIN-6): every card, asked or held, carries a
// quiet [DiscussToggle] (discuss_list_widget.dart) that sets or clears the item's Discuss
// mark. A mark is no answer: it writes no attempt and leaves the card's grade as it was.
//
// Spoken answers (plan 2026-11-06, Task 5, PIN-2): the session hands one [PronunciationService]
// to [standardProbeBuilder], so a word's spoken answer is scored by Azure against its
// hiragana, never by the on-device recognizer. With none injected the session builds
// `PronunciationService.counting()` (sign-in through `ensureCaller`) and disposes it. A spoken
// close is written hinted with `Attempt.spokenClose`
// (PIN-10); an unverified check is written unscored, with no self-mark (D10), or wrong after
// the revealing hint rung (plan 2026-11-06, ASK-3).
//
// New cards (plan 2026-11-06, Task 6): every kind's say card ([SayCardProbe]) scores through
// the same service, and its draft is written with the entry's source, never `Source.sayIt`; a
// particle's choose card offers the options the catalog built. The next card is mode-aware
// ([nextProbe], D19): the first scored probe whose mode has no counting clear yet, then the
// scored probes in turn.
//
// Sentence rotation (plan 2026-11-06, Task 9, D11, PIN-4): within the mode [nextProbe] picks,
// or across all the scored probes once every mode has a clear, a grammar point, a particle
// and every other kind with a transfer clause takes a sentence with no clear yet first, and
// moves off a sentence once its clears fall on [kMoveOnClearDays] different days. A re-ask
// after a wrong is asked with the rotate marker (plan 2026-11-06, ASK-5): the scored probes
// in turn by attempts so far, so it shows another card. The marker is captured in `_next`
// beside the attempt count, never read from `_entry` on the held card, because `_onAnswer`
// has already moved `_index` to the next entry.
//
// The attempt copies the entry's `wasDue` (plan_builder.dart): every planned entry is due, and a
// re-ask is not, so a re-ask is never a surprise check. A second try is not due either: the
// session writes it not due, and `_askAgain` stores its entry not due with the second-try mark
// (`QueueEntry.secondTry`), so a relaunch or an unscored move re-asks it as the second try,
// not due. The source is the entry's (review); a Say-it
// draft is written as `sayIt`.
//
// The budget (PIN-5, PIN-11): the running estimate is the sum of the per-kind estimates of the
// entries answered so far (the plan's own prices, A2); a second try charges its entry once,
// on its own answer. A wrong is re-asked through `DayPlan.afterWrong`, as the last entry of
// its section. When the estimate reaches
// the 15-minute target with entries left, the soft stop offers Stop and Keep going. The session
// ends before an entry that would pass the 20-minute ceiling: what is left stays due, and the
// next plan picks it up tomorrow. Nothing runs past the ceiling except the catch-up block, and
// only on a tap.
//
// After every answer the day's `DayRecord` gets the plan (with its re-asks) and the position,
// so a relaunch resumes where the session stopped (relaunch.dart); a position above 0 also
// makes the day a session day for the days missed (ASK-5). The end marks the record completed.
// An extra practice (`DayPlan.extra`, opened from the home's Extra practice card, plan
// 2026-11-30, Task 11) writes its answers but no `DayRecord`: the day's record keeps the
// daily practice, its position and its completion.
//
// A resume carries the budget on, never restarts it (PIN-5): the running estimate is rebuilt
// from the stored plan's entries before the position plus each entry skipped once, which
// `afterUnscored` moved past the position (the same entries the live estimate summed), so the
// soft stop and the ceiling fall where they would have without the relaunch. A catch-up block
// found in the stored plan was taken: its ceiling lift and its end come back too, over the
// entries the tap inserted (a re-ask of a block item is not one). The end card's counts come
// from the day's review-session attempts in the store, a wrong with help counted with help and
// never as missed (`_count`), and a skip or a failed score in its own "not counted" part,
// shown only when there is one, so the parts add up to the total (#392). The mastered-today
// list comes from the
// mastery states dated today, so a resume shows the day, not the sitting. An offer whose
// entries are already in the plan was taken, so it never shows twice.
//
// Every card button leaves its card before its action runs (`_tap`), so a double tap inside
// one store write runs the action once: a second Catch up never ends the block unasked, and a
// second Next at the target never skips the soft stop.
//
// The end card follows the MTMoments board (design update plan 2026-12-06, Task 11). It leads
// with the goal line, the main goal's first open skill with its items past Learning and what
// is to go ("I can talk about food · 31 of 40 · 9 to go", [goalLineOf]). Then come "Words +N
// today" (words first Mastered today, by the Big tree Words rule), the count waiting for a
// surprise check, the items mastered today, and one level-up line when Listening or
// Conversation crossed a level today ([sessionMomentsOf]). The day's counts follow. It shows
// no date, no session dots (D6, no streaks anywhere), and up to three offers, each only on a tap:
//   * One more (10): the next ten planned entries, while the ceiling leaves room;
//   * Catch up: 10 more: the plan's catch-up block past the ceiling, only when the plan's
//     `catchUpOffer` holds and the session reached the ceiling or finished the plan (PIN-12);
//   * 4 more new: the plan's stretch, only when `stretchOffer` holds, every entry (re-asks
//     included) is answered, and the ceiling leaves room for it (PIN-6).
//
// The live tree panel (plan 2026-12-16-lessons-and-learning-tree, Task 9, D12, PIN-12): the
// session sits in a `SessionLayout` (lib/quiet_room/tree/session_layout.dart), beside the
// panel at `kWideLayoutBreakpoint` and wider, else under a tree button that opens it as a
// sheet. The panel lists the plan's items with their stage and leaves (learning_tree.dart),
// marks the card on screen and the format [nextProbe] picks for it as "now", and shows the
// newest gains. Each saved answer grows its item from the state the store wrote. Practice
// spans many lessons, so its panel shows no lesson pill.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart'
    show MergedWords, PointKind, SkillStatus, pointsAcrossGoals;
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/goal_tree_widget.dart'
    show SkillBranch, goalTreeOf, mainGoalOf;
import '/quiet_room/item_label.dart' show itemListLabel, sameKanaOf;
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/learning_tree.dart' show itemGrowthOf;
import '/quiet_room/tree/session_layout.dart' show SessionLayout;
import '/quiet_room/tree/tree_panel_widget.dart';
import '/quiet_room/word_gloss.dart';
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/lessons/lesson_session_page.dart' show kLessonParam;
import '/quiet_room/lessons/sheet_lesson_page.dart' show SheetLessonPage;
import '../quiet_room_grammar/jp_study_kit.dart';
import '../quiet_room_grammar/quiet_room_drills_widget.dart'
    show JpDrill, QuietRoomDrillsWidget;
import '../quiet_room_grammar/quiet_room_grammar_widget.dart'
    show QuietRoomGrammarWidget, itemHeading;
import '../quiet_room_lesson/quiet_room_lesson_widget.dart'
    show QuietRoomLessonWidget;
import '../quiet_room_practice/pronunciation_service.dart';
import 'attempt.dart';
import 'core_skills.dart'
    show
        LevelStep,
        SkillLevel,
        countsToWords,
        kConversationLevels,
        kListeningLevels,
        levelLine,
        levelOf;
import 'discuss_list_widget.dart' show DiscussToggle;
import 'item_detail_widget.dart' show countedProgressOf;
import 'drill_recorder.dart' show DrillAnswer, kAnswerNotSaved;
import 'fsrs.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'local_day.dart';
import 'mastery_rule.dart';
import 'plan_builder.dart';
import '/quiet_room/lesson_catalog.dart' show wordPicture;
import 'probe_widgets.dart';
import 'right_answer.dart';
import 'scheduler.dart';
import 'topic_page_widget.dart' show TopicPageWidget;

/// Entries one tap of "One more" adds, inside the ceiling.
const int kOneMoreBlock = 10;

/// The prefix of a session id the session makes for itself. A resume counts the day's
/// attempts under this prefix on the end card.
const String kReviewSessionPrefix = 'review-';

/// The line under Mastered: the third right surprise check made it (plan 2026-11-30, Task 3).
const String kMasteredLine =
    'Three surprise checks over time. It still comes back to keep it sharp.';

/// The learner-facing name of a part of the daily practice (plan 2026-11-30, Task 6). Keep
/// holds the surprise checks, but its name never says so: a check is a surprise.
String sectionLabel(PlanSection s) => switch (s) {
      PlanSection.newItems => 'New',
      PlanSection.practice => 'Practice',
      PlanSection.keep => 'Keep',
    };

/// The place numbers of a session's cards, part by part (#390). A card takes the next number
/// of its part the first time it shows, and keeps it when it comes back (a re-ask after a
/// wrong, an entry a skip moved). A part's total counts its different items, so a return
/// never grows it, and two different cards never share a number.
class SectionNumbers {
  SectionNumbers();

  /// The numbers of a session resumed at [index] of [plan]: the cards before [index] in order,
  /// then each entry a skip moved past it, because a moved entry was already shown.
  factory SectionNumbers.resumed(DayPlan plan, int index) {
    final n = SectionNumbers();
    final entries = plan.entries;
    for (var i = 0; i < entries.length && i < index; i++) {
      n.numberOf(entries[i]);
    }
    for (var i = index; i < entries.length; i++) {
      if (entries[i].requeued) n.numberOf(entries[i]);
    }
    return n;
  }

  final Map<String, int> _numbers = {};
  final Map<PlanSection, int> _taken = {};

  /// The number of [e]'s card in its part: its own once given, else the part's next.
  int numberOf(QueueEntry e) => _numbers.putIfAbsent(
      '${e.section.name}/${e.itemId}',
      () => _taken[e.section] = (_taken[e.section] ?? 0) + 1);

  /// The line above the entry at [index]: its part and its place in it, "Practice · 3 of 5".
  String line(DayPlan plan, int index) {
    final entry = plan.entries[index];
    final items = {
      for (final e in plan.entries)
        if (e.section == entry.section) e.itemId
    };
    return '${sectionLabel(entry.section)} · ${numberOf(entry)} of ${items.length}';
  }
}

/// The line above the entry at [index] of [plan], numbered as a session resumed there
/// ([SectionNumbers.resumed]): "Practice · 3 of 5".
String sectionPosition(DayPlan plan, int index) =>
    SectionNumbers.resumed(plan, index).line(plan, index);

/// The line under a miss or a skip whose item returns later in the part (#390).
const String kComesBackLine = 'It comes back later in this part.';

/// The line under a miss whose item has used its returns this session: the wrong schedules it
/// for another day.
const String kComesBackAnotherDayLine = 'It comes back another day.';

/// The times one item returns later in the same session after a wrong (Learning rule 5,
/// plan 2026-11-30, Task 8): `DayPlan.afterWrong` adds no re-ask past this many.
const int kMaxReturns = 2;

/// The line over the fresh card of a second try, before any answer shows.
const String kOneMoreTry = 'Not quite. One more try.';

/// The verdict title of a right second try: no credit, and the item still returns.
const String kSecondTryRight = 'Right on the second try';

/// The draft [d] of a second try (plan 2026-11-30, Task 8): a right answer is written hinted,
/// as `gradeAnswer` grades a second try, so it earns nothing; a spoken close loses its mark.
/// Every other grade comes back unchanged.
DrillAnswer afterSecondTry(DrillAnswer d) {
  if (d.grade != Grade.clear && !d.spokenClose) return d;
  return DrillAnswer(
    itemId: d.itemId,
    probeId: d.probeId,
    template: d.template,
    grade: Grade.hinted,
    production: d.production,
    selfGraded: d.selfGraded,
    hintLevel: d.hintLevel,
    revealed: d.revealed,
    sayIt: d.sayIt,
    answerShown: d.answerShown,
    atUtc: d.atUtc,
    lookedAtLesson: d.lookedAtLesson,
  );
}

/// Whether a wrong [d] gets one more try on a fresh card: the answer was not on screen and
/// the learner did not ask for it (Learning rule 5: one more try before the answer shows).
bool earnsSecondTry(DrillAnswer d) =>
    d.grade == Grade.wrong && !d.answerShown && !d.revealed;

/// What a probe needs to ask one entry.
class SessionProbeRequest {
  const SessionProbeRequest({
    required this.item,
    required this.state,
    required this.answered,
    required this.onAnswer,
    this.rotate = false,
    this.formats = const [],
  });

  final ItemDef item;

  /// The item's mastery state before this answer, for the pill.
  final MasteryState state;

  /// The item's attempts so far, so a builder can rotate its probes.
  final int answered;

  /// Whether the card rotates through the item's scored probes by [answered] instead of the
  /// D19 pick ([nextProbe], plan 2026-11-06, ASK-5): early practice, and a same-day re-ask
  /// after a wrong. A due review leaves it false.
  final bool rotate;

  /// The formats the entry names (`QueueEntry.formats`, plan 2026-11-30, Task 7): a New pick,
  /// a surprise check's format, or extra practice's formats not earned today. Empty asks any.
  final List<AttemptFormat> formats;

  final ProbeAnswered onAnswer;
}

/// Builds the probe for one entry. The session keys the result per presentation.
typedef SessionProbeBuilder = Widget Function(
    BuildContext context, SessionProbeRequest request);

/// What the teach card of one entry needs (plan 2026-11-30, Task 7).
class SessionTeachRequest {
  const SessionTeachRequest({required this.item, required this.onDone});

  final ItemDef item;

  /// Ends the teach card; the session then asks the entry's pick. The card writes nothing.
  final VoidCallback onDone;
}

/// Builds the teach card of one entry. The session keys the result per presentation.
typedef SessionTeachBuilder = Widget Function(
    BuildContext context, SessionTeachRequest request);

/// The app's teach cards: a [TeachCard] over [teachContentOf] the decoded `jp_grammar.json`
/// [grammar], whose Play says through [speak] (null uses `SpeechService.instance.speak`).
SessionTeachBuilder standardTeachBuilder({
  Map<String, dynamic> grammar = const {},
  SpeakText? speak,
}) =>
    (context, r) => TeachCard(
        item: r.item,
        content: teachContentOf(r.item, grammar),
        speak: speak,
        onDone: r.onDone);

/// Opens the lesson of [item] from a card (plan 2026-11-06, Task 2) and completes on Back.
typedef LessonOpener = Future<void> Function(
    BuildContext context, ItemDef item);

/// Where "Review the lesson" on a card over an item goes: a route name and its query (D20).
typedef LessonTarget = ({String routeName, Map<String, String> query});

/// The id of the first sheet lesson of the course's 第[lesson]課, such as `L02.1` for 2: the
/// course sheet of a lesson number is `L` and the number in two digits (`lesson_builder.dart`),
/// and its lessons count from 1. Pure.
String courseSheetLessonId(int lesson) =>
    'L${lesson.toString().padLeft(2, '0')}.1';

/// True when the course has a sheet lesson for 第[lesson]課: [catalog] holds a course grammar
/// point or word of that number, so the course sheet of it has items (`buildCourseSheets`).
/// Pure.
bool courseHasSheetLesson(ItemCatalog catalog, int lesson) =>
    catalog.items.any((i) =>
        i.sheetId == null &&
        i.lesson == lesson &&
        (i.kind == ItemKind.grammar || i.kind == ItemKind.word));

/// The lesson screen of [item], opened at the item (D20, PIN-5). Pure.
///
/// | kind        | screen                                  | query                          |
/// |-------------|-----------------------------------------|--------------------------------|
/// | grammar     | the grammar screen                      | `point`, `from`                |
/// | word        | the word cards                          | `word`, `from`                 |
/// | conjugation | the conjugation drill                   | `mode`, `form`, `from`         |
/// | pair        | the pairs drill                         | `mode`, `pair`, `from`         |
/// | tableRow    | the reference drill                     | `mode`, `table`, `row`, `from` |
/// | particle    | its Mari lesson's sheet lesson page     | `lesson` ([courseSheetLessonId]) |
/// |             | else its topic page                     | `particle`, `from`             |
///
/// A particle opens its Mari lesson's sheet lesson page only where [catalog] shows the course
/// has a sheet lesson of that number ([courseHasSheetLesson]). A particle taught by no lesson,
/// or by one the course has no sheet for, opens its topic page, which shows the particle on
/// top. `from=card` shows the "Back to practice" bar on each screen that has one. The sheet
/// lesson page has none (plan 2026-12-19-navigation-and-journeys, Task 6).
LessonTarget lessonTargetOf(ItemDef item, {required ItemCatalog catalog}) {
  const from = {'from': kFromCard};
  final id = item.id;
  switch (item.kind) {
    case ItemKind.grammar:
      return (
        routeName: QuietRoomGrammarWidget.routeName,
        query: {'point': id, ...from}
      );
    case ItemKind.word:
      return (
        routeName: QuietRoomLessonWidget.routeName,
        query: {'word': id, ...from}
      );
    case ItemKind.conjugation:
      // `conj.<form>.g<group>`; a form name holds no dot.
      final form = id.split('.')[1];
      return (
        routeName: QuietRoomDrillsWidget.routeName,
        query: {'mode': JpDrill.conjugation.name, 'form': form, ...from}
      );
    case ItemKind.pair:
      return (
        routeName: QuietRoomDrillsWidget.routeName,
        query: {'mode': JpDrill.pairs.name, 'pair': id, ...from}
      );
    case ItemKind.tableRow:
      // `ref.<table>.<row>`; a table id holds no dot, a row may.
      final rest = id.substring('ref.'.length);
      final dot = rest.indexOf('.');
      return (
        routeName: QuietRoomDrillsWidget.routeName,
        query: {
          'mode': JpDrill.reference.name,
          'table': rest.substring(0, dot),
          'row': rest.substring(dot + 1),
          ...from
        }
      );
    case ItemKind.particle:
      final lesson = item.lesson;
      return lesson != null && courseHasSheetLesson(catalog, lesson)
          ? (
              routeName: SheetLessonPage.routeName,
              query: {kLessonParam: courseSheetLessonId(lesson)}
            )
          : (
              routeName: TopicPageWidget.routeName,
              query: {'particle': id, ...from}
            );
  }
}

/// The app's [LessonOpener] over [catalog]: pushes the item kind's lesson target
/// ([lessonTargetOf], D20) under the app's router. The card's route stays mounted underneath,
/// so Back returns to the same card in the same state (A2). One catalog always gets the same
/// opener, so a rebuild hands the card an equal one.
LessonOpener openLessonTarget(ItemCatalog catalog) =>
    _lessonOpeners[catalog] ??= (BuildContext context, ItemDef item) async {
      final target = lessonTargetOf(item, catalog: catalog);
      await context.pushNamed(target.routeName, queryParameters: target.query);
    };

final Expando<LessonOpener> _lessonOpeners = Expando('lesson openers');

/// The opener a card's "Look at the sheet" uses for [item]: [injected], else
/// [openLessonTarget] over [catalog] under the app's router, else null, and the card shows no
/// link (never a dead one). An item of the learner's own sheet ([ItemDef.sheetId]) gets no
/// [openLessonTarget]: its id is minted from the sheet id, so no course screen holds it.
LessonOpener? lessonOpenerFor(
        BuildContext context, ItemDef item, LessonOpener? injected,
        {required ItemCatalog catalog}) =>
    injected ??
    (item.sheetId == null && GoRouter.maybeOf(context) != null
        ? openLessonTarget(catalog)
        : null);

/// The different days a sentence's clears fall on before the session moves off it (plan
/// 2026-11-06, D11).
const int kMoveOnClearDays = 2;

/// The probe the next card asks of [item] (plan 2026-11-06, D19, D11).
///
/// With [rotate] (early practice, or a same-day re-ask after a wrong: plan 2026-11-06,
/// ASK-5), the scored probes in turn by [answered], the item's attempts so far.
///
/// Otherwise the mode comes first: the probes of the first mode (`modeOfTemplate`, D18) with
/// no counting clear in [state] yet, so a needed mode shows before the clears run out; once
/// every mode has one, all the scored probes. Then, for a kind with a transfer clause
/// (`transferProbesNeeded`), the sentence rule (D11): the first of those probes whose
/// sentence (`transferKeyOf`) has no clear yet; else the ones whose sentence has clears on
/// fewer than [kMoveOnClearDays] days, in turn by [answered]; else all of them in turn. A kind
/// with no transfer clause takes the first probe of the needed mode, else the scored probes in
/// turn. A probe whose template has no mode (a word's hear card, plan 2026-11-30, Task 7)
/// needs its format instead: it is needed while its format has no counting clear, so the hear
/// card shows before the turns too. Throws a [StateError] for an item with no scored probe,
/// which a host never asks.
///
/// With [formats] (the entry's, plan 2026-11-30, Task 7), all of the above runs over the
/// scored probes in those formats only: a New entry's pick, a surprise check's format, or
/// extra practice's formats not earned today. When the item has no probe in them, the pick
/// runs over all its scored probes.
ProbeDef nextProbe(ItemDef item, MasteryState state, int answered,
    {bool rotate = false, List<AttemptFormat> formats = const []}) {
  final all = item.scoredProbes.toList();
  if (all.isEmpty) {
    throw StateError('${item.id} has no scored probe to ask');
  }
  final named = [
    for (final p in all)
      if (formats.contains(p.format)) p
  ];
  final probes = named.isEmpty ? all : named;
  if (rotate) return probes[answered % probes.length];
  final cleared = {for (final c in state.credits) modeOfTemplate(c.template)};
  final credited = {for (final c in state.credits) c.format};
  // What a probe needs: its mode, or for a probe with no mode (the hear card) its format.
  Object? needOf(ProbeDef p) => modeOfTemplate(p.template) ?? p.format;
  Object? needed;
  for (final p in probes) {
    final need = needOf(p);
    if (need != null && !cleared.contains(need) && !credited.contains(need)) {
      needed = need;
      break;
    }
  }
  final pool = needed == null
      ? probes
      : [
          for (final p in probes)
            if (needOf(p) == needed) p
        ];
  if (transferProbesNeeded(item) == 0) {
    return needed == null ? probes[answered % probes.length] : pool.first;
  }
  final days = <String, Set<int>>{};
  for (final c in state.credits) {
    (days[transferKeyOf(c.probeId)] ??= {}).add(c.day);
  }
  for (final p in pool) {
    if (!days.containsKey(transferKeyOf(p.id))) return p;
  }
  final open = [
    for (final p in pool)
      if ((days[transferKeyOf(p.id)]?.length ?? 0) < kMoveOnClearDays) p
  ];
  final from = open.isEmpty ? pool : open;
  return from[answered % from.length];
}

/// The probe widgets the app uses: one per item kind, on the probe [nextProbe] picks, and the
/// say card ([SayCardProbe]) for any kind's `sayCard` probe. [grammar] is the decoded
/// `jp_grammar.json`, for a grammar item's options, accepted forms, hint and English, and a
/// particle's meaning, accepted forms and English. [pronunciation] scores every counting
/// spoken answer by sound (Azure, PIN-2); the host owns it and disposes it. A word's hear
/// card ([HearProbe], plan 2026-11-30, Task 7) plays through [speak]; null uses
/// `SpeechService.instance.speak`.
SessionProbeBuilder standardProbeBuilder({
  required Map<String, dynamic> grammar,
  required PronunciationService pronunciation,
  SpeakText? speak,
}) {
  final practice = <String, List<Map<String, dynamic>>>{};
  final goals = <String, String?>{};
  for (final lesson in (grammar['grammar'] as List? ?? const [])) {
    for (final point in ((lesson as Map)['points'] as List? ?? const [])) {
      final p = Map<String, dynamic>.from(point as Map);
      goals[p['id'] as String] = p['goal'] as String?;
      practice[p['id'] as String] = [
        for (final x in (p['practice'] as List? ?? const []))
          Map<String, dynamic>.from(x as Map)
      ];
    }
  }
  final particles = <String, Map<String, dynamic>>{
    for (final x in (grammar['particles'] as List? ?? const []))
      ((x as Map)['id'] as String): Map<String, dynamic>.from(x)
  };

  /// The drafted `sentences` row a particle probe asks (`cloze.1` reads sentence 1, plan
  /// 2026-11-06 Task 9), or null for the first cloze and its twins, whose row is the
  /// particle's `cloze`.
  Map? particleSentence(ItemDef item, ProbeDef probe) {
    final id = transferKeyOf(probe.id);
    const prefix = '$kParticleClozeId.';
    final at = id.startsWith(prefix)
        ? int.tryParse(id.substring(prefix.length))
        : null;
    final sentences = particles[item.id]?['sentences'] as List? ?? const [];
    return at != null && at < sentences.length ? sentences[at] as Map : null;
  }

  /// The English of the particle sentence a probe asks: a drafted sentence's own, else the
  /// particle's example.
  String? particleEnglish(ItemDef item, ProbeDef probe) =>
      particleSentence(item, probe)?['english'] as String? ??
      particles[item.id]?['example_en'] as String?;

  /// The accepted forms of the particle sentence a probe asks (けれども and けど beside
  /// けれど): a drafted sentence's own, else the particle's `cloze` ones. A typed accepted
  /// form is right, never a wrong that wipes the clears (jp_study_kit rule).
  List<String> particleAccepted(ItemDef item, ProbeDef probe) {
    final row =
        particleSentence(item, probe) ?? particles[item.id]?['cloze'] as Map?;
    return (row?['accepted'] as List? ?? const []).cast<String>();
  }

  /// The practice row of a grammar probe, or of the probe a say card twins (`say.p2` reads
  /// row 2).
  Map<String, dynamic>? practiceRow(ItemDef item, ProbeDef probe) {
    final id = transferKeyOf(probe.id);
    final at = id.startsWith('p') ? int.tryParse(id.substring(1)) : null;
    final rows = practice[item.id] ?? const [];
    return at != null && at < rows.length ? rows[at] : null;
  }

  return (context, r) {
    final item = r.item;
    final probe = nextProbe(item, r.state, r.answered,
        rotate: r.rotate, formats: r.formats);
    if (probe.template == kHearTemplate) {
      return HearProbe(
          item: item,
          probe: probe,
          state: r.state,
          speak: speak,
          onAnswer: r.onAnswer);
    }
    if (probe.template == kSayCardTemplate) {
      return SayCardProbe(
          item: item,
          probe: probe,
          state: r.state,
          pronunciation: pronunciation,
          english: switch (item.kind) {
            ItemKind.grammar => practiceRow(item, probe)?['en'] as String?,
            ItemKind.particle => particleEnglish(item, probe),
            _ => null,
          },
          picture: item.kind == ItemKind.word ? wordPicture(item.id) : null,
          onAnswer: r.onAnswer);
    }
    // An item of the learner's own sheet has no course data: its probes are its lesson
    // tries, which carry their choices and answers (ownSheetItems, lesson_builder.dart).
    // A try may prompt with a bare word or a whole sentence, so the instruction line
    // names no missing part.
    if (item.sheetId != null) {
      if (probe.options.isNotEmpty) {
        return ChooseProbe(
            item: item,
            probe: probe,
            state: r.state,
            options: probe.options,
            label: kChooseAnswerLabel,
            onAnswer: r.onAnswer);
      }
      return TypedFillProbe(
          item: item,
          probe: probe,
          state: r.state,
          checkItem: {'answer': probe.answer, 'accepted': probe.accepted},
          label: kTypeAnswerLabel,
          placeholder: kTypeAnswerHint,
          onAnswer: r.onAnswer);
    }
    switch (item.kind) {
      case ItemKind.grammar:
        final raw = practiceRow(item, probe);
        final options = (raw?['options'] as List?)?.cast<String>();
        if (probe.template == 'choose' && options != null) {
          return ChooseProbe(
              item: item,
              probe: probe,
              state: r.state,
              options: options,
              english: raw?['en'] as String?,
              onAnswer: r.onAnswer);
        }
        return TypedFillProbe(
            item: item,
            probe: probe,
            state: r.state,
            checkItem: raw ?? {'answer': probe.answer},
            hint: raw?['hint'] as String?,
            english: raw?['en'] as String?,
            // What the card practices, free (plan 2026-12-06, Task 13): the blank can take
            // more than one right answer, and the cue never holds any accepted one.
            cue: fillCueOf(item, goal: goals[item.id], answers: [
              probe.answer,
              ...((raw?['accepted'] as List?) ?? const []).cast<String>(),
              ...[
                raw?['answer_ruby'] as String?,
                ...((raw?['accepted_ruby'] as List?) ?? const [])
                    .cast<String>(),
              ].whereType<String>().map(rubySurface),
            ]),
            onAnswer: r.onAnswer);
      case ItemKind.particle:
        final particle = particles[item.id];
        final meaning = particle?['meaning'] as String?;
        if (probe.template == 'choose' && probe.options.isNotEmpty) {
          return ChooseProbe(
              item: item,
              probe: probe,
              state: r.state,
              options: probe.options,
              english: particle?['example_en'] as String?,
              onAnswer: r.onAnswer);
        }
        return TypedFillProbe(
            item: item,
            probe: probe,
            state: r.state,
            checkItem: {
              'answer': probe.answer,
              'accepted': particleAccepted(item, probe),
            },
            hint: meaning == null ? null : 'The missing part means: $meaning',
            english: particleEnglish(item, probe),
            onAnswer: r.onAnswer);
      case ItemKind.word:
        return WordRecallProbe(
            item: item,
            probe: probe,
            state: r.state,
            pronunciation: pronunciation,
            picture: wordPicture(item.id),
            onAnswer: r.onAnswer);
      case ItemKind.conjugation:
        return ConjugationProbe(
            item: item, probe: probe, state: r.state, onAnswer: r.onAnswer);
      case ItemKind.pair:
        return PairProbe(
            item: item, probe: probe, state: r.state, onAnswer: r.onAnswer);
      case ItemKind.tableRow:
        return TableCellProbe(
            item: item, probe: probe, state: r.state, onAnswer: r.onAnswer);
    }
  };
}

/// Why the session ended.
enum SessionEnd { finished, stopped, ceiling }

/// What the end card shows above the day's counts (design update plan 2026-12-06, Task 11,
/// board MTMoments). Read from the goals and the mastery states at the end. Writes nothing.
class SessionMoments {
  const SessionMoments(
      {this.goalLine, this.wordsToday = 0, this.waiting = 0, this.levelUp});

  /// Nothing to show: before the end, or with nothing loaded.
  static const SessionMoments none = SessionMoments();

  /// "I can talk about food · 31 of 40 · 9 to go" ([goalLineOf]), or null with no open skill
  /// on the main goal.
  final String? goalLine;

  /// The words first Mastered today, counted by the Big tree Words rule ([countsToWords],
  /// core_skills.dart): the Words points of the day.
  final int wordsToday;

  /// Every item that waits for a surprise check now.
  final int waiting;

  /// One "Level up: …" line ([levelUpLine]), or null when no core skill crossed a level today.
  final String? levelUp;
}

/// "Words +3 today".
String wordsTodayLine(int n) => 'Words +$n today';

/// "12 waiting for a surprise check". No date: a check is a surprise.
String waitingLine(int n) => '$n waiting for a surprise check';

/// "Level up: Listening 3 / 10: short phrases".
String levelUpLine(String skill, SkillLevel level) =>
    'Level up: ${levelLine(skill, level)}';

/// The skill name in a goal line: the can-do with its closing period trimmed. A can-do is a
/// full sentence, and the model has no short skill name (PIN-5).
String skillNameOf(String canDo) {
  final s = canDo.trim();
  return s.endsWith('.') ? s.substring(0, s.length - 1).trimRight() : s;
}

/// The goal line of [b]: "I can talk about food · 31 of 40 · 9 to go", its items past
/// Learning out of all of them, as the tree's bar counts. A skill with nothing to go reads
/// "ready": it waits for "I did it".
String goalLineOf(SkillBranch b) {
  final toGo = b.total - b.past;
  return '${skillNameOf(b.skill.canDo)} · ${b.past} of ${b.total} · '
      '${toGo > 0 ? '$toGo to go' : 'ready'}';
}

/// The moments of a session that ended on [day], over [catalog], the mastery states [mastery]
/// and the learner's [goals]. Pure.
///
/// The goal line reads the main goal ([mainGoalOf]) and its first skill in gate order
/// (inGateOrder, goal_tree_widget.dart) that is open (growing or ready) and holds items. A
/// skill waits behind the skill its gate names, also when it ends first. The level-up line compares each level skill,
/// Listening then Conversation, before [day] and with it, and names the first that crossed a
/// level: one line, never two. [mergedWords] are the words the lessons merged into another,
/// which the goal line counts with that word (`goalItemState`, goal_model.dart).
SessionMoments sessionMomentsOf({
  required int day,
  required ItemCatalog catalog,
  required Map<String, MasteryState> mastery,
  GoalSnapshot goals = GoalSnapshot.empty,
  MergedWords mergedWords = const {},
}) {
  String? goalLine;
  final main = mainGoalOf(goals.bigGoals);
  if (main != null) {
    final open = goalTreeOf(main, goals.smallGoals, mastery,
            mergedWords: mergedWords)
        .branches
        .where((b) =>
            b.total > 0 &&
            (b.status == SkillStatus.growing || b.status == SkillStatus.ready))
        .firstOrNull;
    if (open != null) goalLine = goalLineOf(open);
  }

  var wordsToday = 0, heardBefore = 0, heardNow = 0, waiting = 0;
  for (final s in mastery.values) {
    if (s.waitsForCheck) waiting++;
    final on = s.masteredOn;
    if (on == null || on > day) continue;
    final item = catalog.byId(s.itemId);
    if (item == null) continue;
    if (on == day && countsToWords(item)) wordsToday++;
    if (item.formats.contains(AttemptFormat.hear)) {
      heardNow++;
      if (on < day) heardBefore++;
    }
  }
  final masteredOn = {
    for (final s in mastery.values)
      if (s.masteredOn case final d?) s.itemId: d
  };
  final canDoDays = [
    for (final p in pointsAcrossGoals(goals.bigGoals, goals.smallGoals,
        masteredOn: masteredOn))
      if (p.kind == PointKind.canDo && p.day <= day) p.day
  ];
  String? crossed(String skill, int before, int now, List<LevelStep> ladder) {
    final after = levelOf(now, ladder);
    return after.level > levelOf(before, ladder).level
        ? levelUpLine(skill, after)
        : null;
  }

  final levelUp =
      crossed('Listening', heardBefore, heardNow, kListeningLevels) ??
          crossed('Conversation', canDoDays.where((d) => d < day).length,
              canDoDays.length, kConversationLevels);
  return SessionMoments(
    goalLine: goalLine,
    wordsToday: wordsToday,
    waiting: waiting,
    levelUp: levelUp,
  );
}

/// `held`: a wrong whose answer was not on screen; the probe stays, showing it, under Next.
/// `teach`: the teach card before a New entry's pick (plan 2026-11-30, Task 7).
enum _Phase { loading, teach, asking, saving, verdict, held, softStop, end }

/// The Review session over one day's [plan].
class SessionWidget extends StatefulWidget {
  const SessionWidget({
    super.key,
    required this.plan,
    required this.store,
    required this.clock,
    required this.catalog,
    this.position = 0,
    this.probeBuilder,
    this.scheduler = const FsrsScheduler(),
    this.sessionId,
    this.onClose,
    this.openLesson,
    this.pronunciation,
    this.teachBuilder,
    this.speak,
    this.goals,
  });

  final DayPlan plan;
  final JpStore store;
  final Clock clock;
  final ItemCatalog catalog;

  /// The entry to start on: the stored `DayRecord.position` on a resume. The budget spent
  /// before it is rebuilt from the plan (`_spentBefore`): the entries before it plus each
  /// entry a skip moved past it.
  final int position;

  /// Null loads [standardProbeBuilder] over the shipped grammar, or over an empty one for an
  /// account with no course (`JpGrammarData.loadOrNoCourse`).
  final SessionProbeBuilder? probeBuilder;
  final Scheduler scheduler;

  /// Null makes an id under [kReviewSessionPrefix]. An id outside the prefix is left out of
  /// a resume's end-card counts.
  final String? sessionId;

  /// Called by the end card's Done; null pops the route.
  final VoidCallback? onClose;

  /// Opens a card's lesson for "Look at the sheet"; null uses [lessonOpenerFor].
  final LessonOpener? openLesson;

  /// Scores the spoken answers of [standardProbeBuilder] (PIN-2). The caller owns an injected
  /// one. Null builds `PronunciationService.counting()` when the session loads its own
  /// builder, and the session disposes it.
  final PronunciationService? pronunciation;

  /// Builds the teach card of a `teach` entry (plan 2026-11-30, Task 7). Null uses
  /// [standardTeachBuilder], over the shipped grammar when the session loads its own probe
  /// builder, or over an empty one for an account with no course
  /// (`JpGrammarData.loadOrNoCourse`).
  final SessionTeachBuilder? teachBuilder;

  /// Says the teach card's audio and the session's own hear cards; null uses
  /// `SpeechService.instance.speak`.
  final SpeakText? speak;

  /// The learner's goals, for the end card's goal line and level-up line (Task 11). Null reads
  /// the app's goal source ([SharedGoalSource]). A load that fails is reported, and the end
  /// card shows no goal line.
  final GoalSource? goals;

  @override
  State<SessionWidget> createState() => _SessionWidgetState();
}

class _SessionWidgetState extends State<SessionWidget> {
  late DayPlan _plan;
  late int _index;

  /// The place number of each card shown, so a card asked again keeps its first (#390).
  late final SectionNumbers _numbers;
  late final String _sessionId;
  SessionProbeBuilder? _builder;
  SessionTeachBuilder? _teachBuilder;

  /// The items whose teach card this session showed: a teach card opens an item once, so an
  /// entry moved back after an unscored pick asks its pick again with no second teach card.
  final Set<String> _taught = {};

  /// The service this session built for itself, disposed with it; null when injected.
  PronunciationService? _ownPronunciation;

  _Phase _phase = _Phase.loading;

  /// The estimated seconds answered so far (PIN-5).
  int _spent = 0;

  /// Seconds the catch-up block lifts the ceiling by, once taken (PIN-12).
  int _lift = 0;
  bool _softStopSeen = false;
  bool _completed = false;

  /// One more (10) ends again at this index.
  int? _stopAt;
  SessionEnd? _end;

  // The entry on screen.
  MasteryState? _state;
  int _answered = 0;

  /// The rotate marker of the card on screen (plan 2026-11-06, ASK-5): a re-ask after a
  /// wrong. Set in `_next` with `_answered`, so a held card keeps the marker it was asked with.
  bool _rotate = false;

  /// The formats of the card on screen (`QueueEntry.formats`, plan 2026-11-30, Task 7). Set
  /// in `_next` beside `_rotate`, so a held card is rebuilt on the probe it was asked with.
  List<AttemptFormat> _formats = const [];
  int _presentation = 0;
  DateTime? _shownAt;

  /// The presentation whose lesson was opened before its answer: its draft is help
  /// (`afterLessonReview`), so it earns nothing and is never a miss.
  int? _reviewedPresentation;

  /// The presentation on which a word of the sentence was tapped for its English before the
  /// answer (Task 15): its draft is hinted (`afterWordGloss`), so a right answer earns no tick.
  int? _glossedPresentation;

  /// The course words a card's sentence is looked up in, built once per catalog.
  WordGlossary? _glossary;
  ItemCatalog? _glossaryOf;

  WordGlossary get _words {
    if (_glossary == null || !identical(_glossaryOf, widget.catalog)) {
      _glossary = WordGlossary.fromCatalog(widget.catalog);
      _glossaryOf = widget.catalog;
    }
    return _glossary!;
  }

  /// A tap on a word of the card on screen, before its answer: the card is hinted.
  void _onGloss() {
    if (_phase != _Phase.asking) return;
    _glossedPresentation = _presentation;
  }

  /// The card on screen is the second try after a wrong (Learning rule 5): its right answer
  /// is hinted (`afterSecondTry`), it is written not due, and its wrong adds no re-ask.
  bool _secondTry = false;

  // The verdict on screen.
  Grade? _grade;

  /// The answer on screen was a spoken close (PIN-10).
  bool _spokenClose = false;

  /// The answer on screen came after a look at the sheet: help, so its line says so.
  bool _lookedAtLesson = false;

  /// The answer on screen was said aloud and its recording kept, so the verdict card offers
  /// to play it back (plan 2026-11-30, Task 9, Learning rule 6).
  bool _playable = false;

  /// The item answered on screen returns later in this part: the plan holds an entry of it
  /// after the next one asked. A miss or a skip card says so, or says another day (#390).
  bool _comesBack = false;
  bool _lost = false;
  bool _justMastered = false;

  /// What the answer on screen moved: a tick or a right surprise check (#319); null for none,
  /// and null for a credit in a format already full (#486).
  AnswerProgress? _progress;

  /// The heading of the item answered on screen, for the Mastered line that names it.
  String? _answeredHeading;

  // The probe held on screen after a wrong, and its section line from before the re-ask.
  ItemDef? _heldItem;
  String? _heldLine;

  // The day's counts.
  final Map<Grade, int> _counts = {};

  /// The items mastered today, by id, and the items in the order found. Two items may share
  /// a kana (a word listed twice, PIN-16), so the end card lists each item, labeled by
  /// [_masteredLabels].
  final Set<String> _masteredIds = {};
  final List<ItemDef> _masteredToday = [];

  /// The end card's goal line, Words, waiting count and level-up line, read at each end.
  SessionMoments _moments = SessionMoments.none;

  /// The kana that two or more words of this session share (PIN-18). It reads the plan's
  /// entries and the entries One more and Catch up can add, so a word is labeled the same
  /// before and after its partner joins.
  late final Set<String> _sameKana = sameKanaOf(_sessionItems);

  /// The items of the plan's entries and of the entries One more and Catch up can add.
  late final List<ItemDef> _sessionItems = [
    for (final id in {
      for (final e in widget.plan.entries) e.itemId,
      for (final e in widget.plan.stretchEntries) e.itemId,
      for (final e in widget.plan.catchUpEntries) e.itemId,
    })
      if (widget.catalog.byId(id) case final item?) item,
  ];

  /// [item]'s label in a list of this session's items: its heading, with its meaning when
  /// another word of the session has its kana ([itemListLabel]).
  String _listLabel(ItemDef item) => itemListLabel(item, sameKana: _sameKana);

  /// The end card's Mastered today labels. An item mastered earlier today may sit outside
  /// this plan (a lesson item), so the shared kana read the session's items and every
  /// mastered item: two listed words with one kana each carry their meaning (PIN-18).
  List<String> _masteredLabels() {
    final sameKana = sameKanaOf([..._sessionItems, ..._masteredToday]);
    return [
      for (final item in _masteredToday) itemListLabel(item, sameKana: sameKana)
    ];
  }

  /// The live tree panel's data (Task 9): the plan's items, seeds until `_loadTree` reads
  /// their states.
  late final TreePanelController _tree = TreePanelController(TreePanelData(
    items: [
      for (final id in {for (final e in widget.plan.entries) e.itemId})
        if (widget.catalog.byId(id) case final item?) _panelItem(item, null),
    ],
  ));

  TreePanelItem _panelItem(ItemDef item, MasteryState? state) => TreePanelItem(
      label: _listLabel(item),
      growth: itemGrowthOf(item.id, state, item.formats));

  @override
  void dispose() {
    // Only a service this session built is its to free; its dispose cancels a check still
    // running and releases the recorder.
    final own = _ownPronunciation;
    if (own != null) unawaited(own.dispose());
    _tree.dispose();
    super.dispose();
  }

  QueueEntry get _entry => _plan.entries[_index];
  int get _ceiling => _plan.ceilingSeconds + _lift;

  @override
  void initState() {
    super.initState();
    _plan = widget.plan;
    _index = widget.position.clamp(0, _plan.entries.length);
    _numbers = SectionNumbers.resumed(_plan, _index);
    _spent = _spentBefore(_plan.entries.take(_index), _plan.entries);
    _resumeCatchUp();
    _sessionId = widget.sessionId ??
        '$kReviewSessionPrefix${_plan.day}-${widget.clock.now().toUtc().microsecondsSinceEpoch}';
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
                (_ownPronunciation = PronunciationService.counting()),
            speak: widget.speak);
    _teachBuilder = widget.teachBuilder ??
        standardTeachBuilder(grammar: grammar ?? const {}, speak: widget.speak);
    await _loadDayTally();
    await _loadTree();
    if (!mounted) return;
    await _next();
  }

  /// Grows the panel's items from the states in the store. A read that fails is reported and
  /// leaves them as seeds: the panel only draws, so the session goes on.
  Future<void> _loadTree() async {
    try {
      final mastery = await widget.store.allMastery();
      if (!mounted) return;
      _tree.grow({
        for (final i in _tree.value.items)
          if (widget.catalog.byId(i.itemId) case final item?)
            i.itemId: itemGrowthOf(item.id, mastery[item.id], item.formats),
      });
    } catch (e, s) {
      reportCaught(e, s, reason: 'while reading the tree panel states');
    }
  }

  /// The format of the card [nextProbe] picks for [item], for the panel's "now" leaf. Null
  /// when it picks none.
  AttemptFormat? _nowFormat(ItemDef item, MasteryState state, int answered) {
    try {
      return nextProbe(item, state, answered,
              rotate: _entry.reask, formats: _entry.formats)
          .format;
    } on StateError {
      return null;
    }
  }

  /// Whether the entry can be asked: the catalog knows the item and it has a scored probe.
  bool _askable(QueueEntry e) {
    final item = widget.catalog.byId(e.itemId);
    return item != null && item.scoredProbes.isNotEmpty;
  }

  int _sumCost(Iterable<QueueEntry> entries) =>
      entries.fold(0, (sum, e) => sum + e.costSeconds);

  /// The estimate as the live session summed it over the entries [answered] (those before a
  /// position): every askable one, plus the skip of each `requeued` entry among [candidates].
  /// `requeued` is set on the skipped entry itself and never inherited (`afterWrong` clears
  /// it on a re-ask copy), so every requeued entry, a re-ask included, was answered one more
  /// time than its place says: a skip that `afterUnscored` moved past the position adds its
  /// cost once here, and one moved to a place before the position adds it twice, as the live
  /// session did.
  int _spentBefore(
          Iterable<QueueEntry> answered, Iterable<QueueEntry> candidates) =>
      _sumCost(answered.where(_askable)) +
      _sumCost(candidates.where((e) => e.requeued && _askable(e)));

  /// The entries of [more] not already in the plan.
  List<QueueEntry> _unplanned(List<QueueEntry> more) {
    final planned = {for (final e in _plan.entries) e.itemId};
    return [
      for (final e in more)
        if (!planned.contains(e.itemId)) e
    ];
  }

  /// Whether any entry of [more] is in the plan: an offer taken.
  bool _anyPlanned(List<QueueEntry> more) =>
      more.length != _unplanned(more).length;

  /// A catch-up block in the stored plan was taken (PIN-12): the ceiling lift and the block's
  /// end come back as `_catchUp` set them, from the entries before the block. The block is
  /// the entries the tap inserted: a re-ask of a block item shares its id and is not one. The
  /// skips counted into the spend before the tap leave out every entry with a block id: a
  /// block item, or its re-ask, was first asked after the tap, so its skip came after it too.
  void _resumeCatchUp() {
    final ids = {for (final e in _plan.catchUpEntries) e.itemId};
    bool inBlock(QueueEntry e) => ids.contains(e.itemId) && !e.reask;
    final entries = _plan.entries;
    final first = entries.indexWhere(inBlock);
    if (first < 0) return;
    final block = entries.where(inBlock).toList();
    final before = _spentBefore(
        entries.take(first), entries.where((e) => !ids.contains(e.itemId)));
    _liftCeiling(spent: before, block: block);
    _stopAt = first + block.length;
  }

  /// Moves the ceiling by the block's cost, from where the session stands.
  void _liftCeiling({required int spent, required List<QueueEntry> block}) {
    final from = spent > _ceiling ? spent : _ceiling;
    _lift = from - _plan.ceilingSeconds + _sumCost(block);
  }

  /// The end card's day: the day's answers written under [kReviewSessionPrefix], and the
  /// items whose mastery is dated today. Empty on a first start.
  Future<void> _loadDayTally() async {
    final day = _plan.day;
    for (final a in await widget.store.attempts()) {
      if (a.localDay != day) continue;
      if (!a.sessionId.startsWith(kReviewSessionPrefix)) continue;
      _count(a);
    }
    for (final m in (await widget.store.allMastery()).values) {
      if (m.masteredOn != day) continue;
      final item = widget.catalog.byId(m.itemId);
      if (item != null) _noteMastered(item);
    }
  }

  /// Counts [a] for the end card: a wrong with help ([Attempt.usedHelp]) counts with help,
  /// because help is never a miss (Learning rule 4).
  void _count(Attempt a) {
    final bucket =
        a.grade == Grade.wrong && a.usedHelp ? Grade.hinted : a.grade;
    _counts[bucket] = (_counts[bucket] ?? 0) + 1;
  }

  /// Lists [item] on the end card once, by id.
  void _noteMastered(ItemDef item) {
    if (_masteredIds.add(item.id)) _masteredToday.add(item);
  }

  /// Shows the entry at [_index], the soft stop, or the end.
  Future<void> _next() async {
    final entries = _plan.entries;
    if (_index >= entries.length) return _finish(SessionEnd.finished);
    if (_stopAt != null && _index >= _stopAt!) {
      return _finish(SessionEnd.stopped);
    }
    if (_spent + entries[_index].costSeconds > _ceiling) {
      return _finish(SessionEnd.ceiling);
    }
    if (!_softStopSeen && _spent >= _plan.targetSeconds) {
      _softStopSeen = true;
      setState(() => _phase = _Phase.softStop);
      return;
    }
    if (!_askable(_entry)) {
      // An id this catalog no longer knows: nothing to ask, so it stays due.
      _index++;
      return _next();
    }
    final item = widget.catalog.byId(_entry.itemId)!;
    final state =
        await widget.store.mastery(item.id) ?? MasteryState.initial(item.id);
    final answered = (await widget.store.attempts(itemId: item.id)).length;
    if (!mounted) return;
    // A teach entry opens with its teach card, once per item in a session; a re-ask never
    // carries the mark (`DayPlan.afterWrong`).
    final teach = _entry.teach && !_entry.reask && !_taught.contains(item.id);
    // The service serves every card, so a Skip here must not offer the last card's WAV.
    _pronunciation?.forgetRecording();
    // An entry One more or Catch up added joins the panel.
    _tree
      ..addItem(_panelItem(item, state))
      ..setNow(item.id, _nowFormat(item, state, answered));
    setState(() {
      _state = state;
      _answered = answered;
      _rotate = _entry.reask;
      _formats = _entry.formats;
      _presentation++;
      _shownAt = widget.clock.now();
      _grade = null;
      // The stored mark, so a relaunch or an unscored move keeps the second try.
      _secondTry = _entry.secondTry;
      _phase = teach ? _Phase.teach : _Phase.asking;
    });
  }

  /// Ends the teach card and asks the entry's pick, as a fresh presentation timed from now.
  /// Writes nothing: the teach card earns nothing (plan 2026-11-30, Task 7).
  void _endTeach() {
    if (_phase != _Phase.teach) return;
    setState(() {
      _taught.add(_entry.itemId);
      _presentation++;
      _shownAt = widget.clock.now();
      _phase = _Phase.asking;
    });
  }

  /// Opens the lesson of the card on screen and marks the card reviewed before the push, so
  /// the mark holds whatever the lesson screen does. The card stays mounted underneath. If
  /// the opener fails, no lesson was seen, so the mark goes back to what it was.
  Future<void> _reviewLesson(LessonOpener open, ItemDef item) async {
    if (_phase != _Phase.asking) return;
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
    if (_phase != _Phase.asking) return;
    // A look at the sheet before the answer is help: no credit, never a miss.
    final reviewed = _reviewedPresentation == _presentation
        ? afterLessonReview(answer)
        : answer;
    // A tap on a word for its English is a hint: a right answer after it earns no tick.
    final looked = _glossedPresentation == _presentation
        ? afterWordGloss(reviewed)
        : reviewed;
    final secondTry = _secondTry;
    final d = secondTry ? afterSecondTry(looked) : looked;
    final entry = _entry;
    final item = widget.catalog.byId(entry.itemId)!;
    final before = _state ?? MasteryState.initial(item.id);
    // A first wrong whose answer is not on screen gets one more try; the card goes at once,
    // so the answer the probe now shows never stays up while the write lands.
    final retry = !secondTry && earnsSecondTry(d);
    setState(() => _phase = retry ? _Phase.loading : _Phase.saving);
    final now = widget.clock.now();
    final shown = _shownAt ?? now;
    final attempt = Attempt(
      itemId: item.id,
      probeId: d.probeId,
      template: d.template,
      production: d.production,
      selfGraded: d.selfGraded,
      atUtc: now.toUtc(),
      localDay: localDay(now),
      grade: d.grade,
      rating: fsrsRatingFor(d.grade),
      hintLevel: d.hintLevel,
      revealed: d.revealed,
      // A second try is a same-card re-ask: never due, so never a surprise check.
      wasDue: entry.wasDue && !secondTry,
      source: d.sayIt ? Source.sayIt : entry.source,
      durationMs: now.difference(shown).inMilliseconds.clamp(0, 1 << 31),
      sessionId: _sessionId,
      spokenClose: d.spokenClose,
      lookedAtLesson: d.lookedAtLesson,
    );
    AnswerOutcome? outcome;
    try {
      outcome = await widget.store.recordAnswer(
        attempt,
        item: item,
        scheduler: widget.scheduler,
      );
    } catch (e, s) {
      reportCaught(e, s, reason: 'while logging the answer on ${item.id}');
    }

    final grade = d.grade;
    // A spoken answer on a say card (not a typed fallback, which goes on its twin).
    final spoken = formatOfTemplate(d.template) == AttemptFormat.say;
    _growTree(item, before, outcome?.mastery);
    if (retry && outcome != null) return _askAgain(attempt);
    final line = _numbers.line(_plan, _index);
    var next = _plan;
    var nextIndex = _index + 1;
    if (outcome != null) {
      if (grade == Grade.wrong) {
        // The first wrong of a second try already queued its return.
        if (!secondTry) {
          next = _plan.afterWrong(_index, maxReturns: kMaxReturns);
        }
      } else if (grade == Grade.unscored) {
        // A say card Azure could not score comes back in another format (plan 2026-11-30,
        // Task 9); every other unscored answer comes back as it was.
        next = _plan.afterUnscored(_index,
            formats: spoken ? formatsAfterUnscoredSay(item, entry) : null);
        // A moved entry leaves the next one at this index.
        if (!identical(next, _plan)) nextIndex = _index;
      }
      _count(attempt);
    }
    final mastery = outcome?.mastery;
    final justMastered = mastery != null &&
        mastery.status == MasteryStatus.mastered &&
        before.status != MasteryStatus.mastered;
    if (justMastered) _noteMastered(item);
    _spent += entry.costSeconds;
    _plan = next;
    await _saveDay(nextIndex);
    if (!mounted) return;
    // A saved wrong whose answer was already on screen shows the miss card, which says the
    // card comes back as a skip's card does (#390). Any other saved wrong keeps its probe on
    // screen with the answer under one Next (operator ruling 2026-11-05).
    final wrong = grade == Grade.wrong && outcome != null;
    final hold = wrong && !d.answerShown;
    final comesBack =
        next.entries.skip(nextIndex).any((e) => e.itemId == item.id);
    setState(() {
      _grade = grade;
      _spokenClose = d.spokenClose;
      _lookedAtLesson = d.lookedAtLesson;
      _playable = spoken && _pronunciation?.lastRecording != null;
      _comesBack = comesBack;
      _lost = outcome == null;
      _justMastered = justMastered;
      _progress = mastery == null ? null : countedProgressOf(before, mastery);
      _answeredHeading = itemHeading(item);
      _index = nextIndex;
      _heldItem = hold ? item : null;
      _heldLine = hold ? line : null;
      _phase = hold ? _Phase.held : _Phase.verdict;
    });
  }

  /// Grows [item] on the panel from the state the store wrote, [after], and adds the gain
  /// when the answer moved one ([countedProgressOf]: a credit in a format already full adds
  /// no gain, #486). Nothing grows when the write failed.
  void _growTree(ItemDef item, MasteryState before, MasteryState? after) {
    if (after == null || !mounted) return;
    _tree.grow({item.id: itemGrowthOf(item.id, after, item.formats)});
    final progress = countedProgressOf(before, after);
    if (progress != null) {
      _tree.addGain(TreePanelGain(label: _listLabel(item), progress: progress));
    }
  }

  /// After a first wrong [a] that was saved (Learning rule 5): the item's return goes to the
  /// end of its part (`afterWrong`, at most [kMaxReturns] a session), and the same entry is
  /// asked once more on a fresh card under [kOneMoreTry], with the answer still hidden. The
  /// card keeps the state, attempt count, rotate marker and formats it was asked with, so the
  /// builder picks the same probe, and a look at the sheet or a tap on a word before the
  /// wrong carries over. The
  /// day record keeps this entry's position, and the budget is charged once, on the second
  /// try's answer, as a resume rebuilds it. The stored entry turns not due and carries the
  /// second-try mark (`DayPlan.asSecondTry`), so a relaunch or an unscored move never asks the
  /// check twice and asks the entry as its second try again.
  Future<void> _askAgain(Attempt a) async {
    _count(a);
    _plan =
        _plan.afterWrong(_index, maxReturns: kMaxReturns).asSecondTry(_index);
    await _saveDay(_index);
    if (!mounted) return;
    final looked = _reviewedPresentation == _presentation;
    final glossed = _glossedPresentation == _presentation;
    // A second try's Skip must not offer the first try's WAV.
    _pronunciation?.forgetRecording();
    setState(() {
      _presentation++;
      if (looked) _reviewedPresentation = _presentation;
      if (glossed) _glossedPresentation = _presentation;
      _shownAt = widget.clock.now();
      _secondTry = true;
      _phase = _Phase.asking;
    });
  }

  Future<void> _saveDay(int position, {bool completed = false}) async {
    _completed = _completed || completed;
    // Extra practice is not daily practice: the day's record keeps the plan it holds.
    if (_plan.extra) return;
    try {
      await widget.store.putDay(DayRecord(
          day: _plan.day,
          plan: _plan.encode(),
          position: position,
          completed: _completed));
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving the day ${_plan.day}');
    }
  }

  Future<void> _finish(SessionEnd end) async {
    await _saveDay(_index, completed: true);
    if (!mounted) return;
    // The card shows at once. The moments wait on a goal read that can be slow on a poor
    // network, so they fill in when it returns. The merged words wait on the ready sheets,
    // so the goal line counts them once those load.
    setState(() {
      _end = end;
      _stopAt = null;
      _moments = SessionMoments.none;
      _phase = _Phase.end;
    });
    final momentsOf = await _loadMoments();
    if (!mounted || _phase != _Phase.end) return;
    final moments = momentsOf(const {});
    setState(() => _moments = moments);
    // Only the goal line reads the merged words.
    if (moments.goalLine == null) return;
    final merged = await loadMergedWords();
    if (merged.isEmpty || !mounted || _phase != _Phase.end) return;
    setState(() => _moments = momentsOf(merged));
  }

  /// The end card's moments ([sessionMomentsOf]) over the goals and the mastery states now,
  /// given the merged words. A goal load that fails is reported and read as no goals, so the
  /// card shows no goal line. A mastery read that fails is reported and shows no moments.
  /// Neither stops the end.
  Future<SessionMoments Function(MergedWords mergedWords)>
      _loadMoments() async {
    final Map<String, MasteryState> mastery;
    try {
      mastery = await widget.store.allMastery();
    } catch (e, s) {
      reportCaught(e, s, reason: "while reading the session end's moments");
      return (_) => SessionMoments.none;
    }
    var goals = GoalSnapshot.empty;
    try {
      goals = await (widget.goals ?? const SharedGoalSource()).load();
    } catch (e, s) {
      reportCaught(e, s, reason: "while loading the goals of the session end");
    }
    final loaded = goals;
    return (mergedWords) => sessionMomentsOf(
        day: _plan.day,
        catalog: widget.catalog,
        mastery: mastery,
        goals: loaded,
        mergedWords: mergedWords);
  }

  /// Runs [go] for a tap on the card of [from], after leaving that card for loading. A tap
  /// while the card is up but its first tap still runs (a double tap inside one store
  /// write) finds the phase gone and does nothing, so no action runs twice. `_onAnswer`
  /// holds the same rule for the probe (asking to saving).
  void _tap(_Phase from, void Function() go) {
    if (_phase != from) return;
    setState(() => _phase = _Phase.loading);
    go();
  }

  void _keepGoing(_Phase from) => _tap(from, _next);

  void _stop() => _tap(_Phase.softStop, () => _finish(SessionEnd.stopped));

  /// The planned entries left after the end, and whether the ceiling leaves room for one.
  bool get _oneMoreFits =>
      _index < _plan.entries.length &&
      _spent + _plan.entries[_index].costSeconds <= _ceiling;

  bool get _catchUpOffered =>
      _plan.catchUpOffer &&
      _plan.catchUpEntries.isNotEmpty &&
      !_anyPlanned(_plan.catchUpEntries) &&
      (_end == SessionEnd.ceiling || _end == SessionEnd.finished);

  bool get _stretchOffered =>
      _plan.stretchOffer &&
      _plan.stretchEntries.isNotEmpty &&
      !_anyPlanned(_plan.stretchEntries) &&
      _index >= _plan.entries.length &&
      _spent + _sumCost(_plan.stretchEntries) <= _ceiling;

  void _oneMore() => _tap(_Phase.end, () {
        _stopAt = _index + kOneMoreBlock;
        _next();
      });

  /// Puts [more] next, skipping items already planned, and runs them. With [only], the
  /// session ends again after them. Called from a `_tap`, so the phase is already loading.
  Future<void> _insert(List<QueueEntry> more, {bool only = false}) async {
    final add = _unplanned(more);
    _plan = DayPlan.fromJson({
      ..._plan.toJson(),
      'entries': [
        for (final e in _plan.entries.take(_index)) e.toJson(),
        for (final e in add) e.toJson(),
        for (final e in _plan.entries.skip(_index)) e.toJson(),
      ],
    });
    _stopAt = only ? _index + add.length : null;
    await _saveDay(_index);
    if (!mounted) return;
    await _next();
  }

  /// The opt-in block past the ceiling (PIN-12): the ceiling moves by the cost of the entries
  /// the block adds, from where the session stands, and the session ends again after them.
  void _catchUp() => _tap(_Phase.end, () {
        final block = _unplanned(_plan.catchUpEntries);
        _liftCeiling(spent: _spent, block: block);
        _insert(block, only: true);
      });

  /// The "4 more new" stretch (PIN-6), inside the ceiling.
  void _stretch() => _tap(_Phase.end, () => _insert(_plan.stretchEntries));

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
      _Phase.loading =>
        const Center(child: CircularProgressIndicator.adaptive()),
      _Phase.teach => _teaching(context, t),
      _Phase.asking || _Phase.saving => _asking(context, t),
      _Phase.held => _asking(context, t, held: true),
      _Phase.verdict => _verdictCard(t),
      _Phase.softStop => _softStopCard(t),
      _Phase.end => _endCard(t),
    };
    // A question sits at the top, under the back arrow, so it and its answer field stay
    // in reach when the keyboard opens (#138). The cards between questions stay centered.
    // The teach card sits there too: the pick that follows takes its place.
    final asking = _phase == _Phase.teach ||
        _phase == _Phase.asking ||
        _phase == _Phase.saving ||
        _phase == _Phase.held;
    return ColoredBox(
      color: t.canvas,
      child: SafeArea(
        child: SessionLayout(
          panel: _tree,
          session: Align(
            alignment: asking ? Alignment.topCenter : Alignment.center,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(QuietRoomMetrics.space16),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The entry's teach card under its section line, on its own: no lesson link, no Discuss
  /// mark, no answer.
  Widget _teaching(BuildContext context, QuietRoomTokens t) {
    final item = widget.catalog.byId(_entry.itemId)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_numbers.line(_plan, _index),
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
        const SizedBox(height: QuietRoomMetrics.space8),
        KeyedSubtree(
          key: ValueKey('session-teach-$_presentation'),
          child: _teachBuilder!(
              context, SessionTeachRequest(item: item, onDone: _endTeach)),
        ),
      ],
    );
  }

  /// The entry's probe under its section line. [held] keeps the answered probe on screen,
  /// in the same place in the tree so it keeps its state (the answer it shows), and adds one
  /// Next under it.
  Widget _asking(BuildContext context, QuietRoomTokens t, {bool held = false}) {
    final item = held ? _heldItem! : widget.catalog.byId(_entry.itemId)!;
    final open = held || _phase != _Phase.asking
        ? null
        : lessonOpenerFor(context, item, widget.openLesson,
            catalog: widget.catalog);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(held ? _heldLine! : _numbers.line(_plan, _index),
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
        // The second try's line has its own row on every card, empty until it shows, so it
        // never moves the probe or its choices down under the learner's thumb (#391).
        Padding(
          padding: const EdgeInsets.only(top: QuietRoomMetrics.space8),
          child: Text(_secondTry && !held ? kOneMoreTry : '',
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.inkStrong)),
        ),
        const SizedBox(height: QuietRoomMetrics.space8),
        KeyedSubtree(
          key: ValueKey('session-probe-$_presentation'),
          // Each course word of the card's sentence is tappable for its English (Task 15);
          // the card's own answers stay plain.
          child: WordGlossScope(
            glossary: _words,
            hidden: glossHiddenOf(item),
            onGloss: _onGloss,
            child: _builder!(
              context,
              SessionProbeRequest(
                item: item,
                state: _state ?? MasteryState.initial(item.id),
                answered: _answered,
                rotate: _rotate,
                formats: _formats,
                onAnswer: _onAnswer,
              ),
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
        if (held) ...[
          Padding(
            padding: const EdgeInsets.only(top: QuietRoomMetrics.space8),
            child: _line(t, _comesBackLine),
          ),
          _action(t, 'Next', () => _keepGoing(_Phase.held), primary: true),
        ],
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
    final grade = _grade!;
    final List<Widget> lines;
    if (_lost) {
      lines = [_title(t, kAnswerNotSaved), _line(t, 'It stays in the queue.')];
    } else if (_justMastered) {
      final progress = _progress;
      final heading = _answeredHeading;
      lines = [
        const RightAnswerBadge(),
        _title(t, 'Mastered', color: t.sage700),
        if (heading != null) _line(t, masteredForGoodLine(heading)),
        if (progress != null) ProgressGainLine(progress: progress),
        _line(t, kMasteredLine),
      ];
    } else {
      final progress = _progress;
      lines = switch (grade) {
        Grade.clear => [
            const RightAnswerBadge(),
            _title(t, kRightTitle, color: t.sage700),
            // No "Next review in N days.": a learning item shows no dates (#324).
            if (progress != null) ProgressGainLine(progress: progress),
          ],
        // The line says why it earned no tick: a hint, a look at the sheet, or neither.
        Grade.hinted => [
            _title(
                t,
                _secondTry
                    ? kSecondTryRight
                    : _spokenClose
                        ? 'Close'
                        : 'Right with a hint'),
            _line(
                t,
                helpedRightLine(
                    lookedAtLesson: _lookedAtLesson,
                    spokenClose: _spokenClose,
                    secondTry: _secondTry)),
          ],
        Grade.self => [
            _title(t, 'Marked as got it'),
            _line(t, 'No credit this time.'),
          ],
        // A saved wrong whose answer was already on screen (#390); any other asks again or
        // holds its probe (`_onAnswer`).
        Grade.wrong => [
            _title(t, 'Not quite'),
            _line(t, _comesBackLine),
          ],
        // Unknown is a later build's grade, never one this build gives (D3).
        Grade.unscored || Grade.unknown => [
            _title(t, 'Not counted'),
            _line(t, _comesBackLine),
          ],
      };
    }
    final pron = _pronunciation;
    return _card(t, [
      ...lines,
      if (_playable && pron != null)
        _action(t, kPlayRecordingLabel, () => unawaited(pron.playRecording())),
      _action(t, 'Next', () => _keepGoing(_Phase.verdict), primary: true),
    ]);
  }

  /// Where the item answered on screen comes back: later in this part, or another day once it
  /// has used its returns (or a skip already moved it once).
  String get _comesBackLine =>
      _comesBack ? kComesBackLine : kComesBackAnotherDayLine;

  /// The service that scored the spoken answers: the injected one, else the session's own.
  PronunciationService? get _pronunciation =>
      widget.pronunciation ?? _ownPronunciation;

  Widget _softStopCard(QuietRoomTokens t) => _card(t, [
        _title(t, 'About ${_plan.targetSeconds ~/ 60} minutes'),
        _line(t, 'That is today\'s target. You can stop here, or keep going.'),
        _action(t, 'Stop', _stop),
        _action(t, 'Keep going', () => _keepGoing(_Phase.softStop),
            primary: true),
      ]);

  Widget _endCard(QuietRoomTokens t) {
    final answered = _counts.values.fold<int>(0, (s, n) => s + n);
    // The learner reads "right"; the wire grade stays `clear` (#319).
    final clear = _counts[Grade.clear] ?? 0;
    final hinted = (_counts[Grade.hinted] ?? 0) + (_counts[Grade.self] ?? 0);
    final wrong = _counts[Grade.wrong] ?? 0;
    // A skip or a failed score is answered but neither right, help nor a miss: its own part,
    // so the parts add up to the total (#392).
    final notCounted =
        (_counts[Grade.unscored] ?? 0) + (_counts[Grade.unknown] ?? 0);
    final left = _plan.entries.length - _index;
    final m = _moments;
    return _card(t, [
      // The card leads with the goal line (board MTMoments).
      if (m.goalLine case final goal?)
        Padding(
          key: const ValueKey('session-goal-line'),
          padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
          child: Text(goal,
              style: qrText(t,
                  size: 14, weight: FontWeight.w600, color: t.brand600)),
        ),
      _title(
          t,
          _end == SessionEnd.ceiling
              ? "That is today's ${_plan.ceilingSeconds ~/ 60} minutes"
              : 'Done for today'),
      if (_end == SessionEnd.ceiling && left > 0)
        _line(t, 'The rest is due tomorrow.'),
      if (m.wordsToday > 0)
        Padding(
          key: const ValueKey('session-words-today'),
          padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
          child: Text(wordsTodayLine(m.wordsToday),
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.sage700)),
        ),
      if (m.waiting > 0) _line(t, waitingLine(m.waiting)),
      if (_masteredToday.isNotEmpty) ...[
        _line(t, 'Mastered today'),
        for (final title in _masteredLabels()) _line(t, title),
      ],
      if (m.levelUp case final up?)
        Padding(
          key: const ValueKey('session-level-up'),
          padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
          child: Text(up,
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.sage700)),
        ),
      _line(
          t,
          '$answered answered · $clear right · $hinted with help · $wrong missed'
          '${notCounted > 0 ? ' · $notCounted not counted' : ''}'),
      if (_oneMoreFits) _action(t, 'One more (10)', _oneMore),
      if (_catchUpOffered) _action(t, 'Catch up: 10 more', _catchUp),
      if (_stretchOffered) _action(t, '4 more new', _stretch),
      _action(t, 'Done', _close, primary: true),
    ]);
  }
}
