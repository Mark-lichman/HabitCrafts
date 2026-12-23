// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The probe widgets (plan 2026-11-02, Task 19): one widget per probe kind, each asking one
// question about one mastery item and handing on one graded draft, a [DrillAnswer] (grade,
// template, hint level, revealed). The session runner writes the draft through an
// [AttemptRecorder]; a widget never writes to the store itself.
//
// | widget             | probe                         | check                               |
// |--------------------|-------------------------------|-------------------------------------|
// | [ChooseProbe]      | a grammar `choose` item, a particle's choose card | the picked option |
// | [TypedFillProbe]   | a `fill` item, a particle cloze | `checkTypedAnswer` on the caller's item map (accepted forms), hint behind a tap |
// | [WordRecallProbe]  | a word: spoken, typed or card | `PronunciationService` (Azure, by sound), `checkTypedAnswer`, or the learner after the reveal |
// | [ConjugationProbe] | a verb of a conjugation idea  | the learner after the reveal        |
// | [PairProbe]        | a pair, in either direction   | the learner after the reveal        |
// | [TableCellProbe]   | a cell of a table row         | the learner after the reveal        |
// | [SayCardProbe]     | the say card of any kind (`sayCard`) | `PronunciationService` (Azure), counted |
// | [SayItProbe]       | one form of a grammar example (Say-it) | `PronunciationService`     |
// | [HearProbe]        | a word's hear card (`hear`): audio only | the picked English meaning |
//
// The teach card ([TeachCard], plan 2026-11-30, Task 7) is no probe: it opens an item not on
// a studied lesson with the item on its own ([teachContentOf]: picture, meaning, Play, one
// example sentence, a pattern's grammar point) and a Speak button that never grades. It hands
// on no draft, so it earns nothing and is never a miss; its Continue lets the host ask a pick.
//
// Every grade comes from `gradeAnswer` (attempt.dart), so the rules hold the same on every
// screen (D17):
//   * 🚨 a hinted answer is hinted, never clear, and earns no credit (PIN-3);
//   * the hint ladder runs partial hint, then full answer (the word card's first hiragana,
//     a fill-in's grammar hint, then Show answer). The last rung logs any answer after it
//     wrong, but a hint or a reveal is help: it earns nothing and is never a miss (plan
//     2026-11-30, Task 8, `creditOf`), and the card says so ([kAnswerShownVerdict]);
//   * on a self-graded probe (conjugation, pair, table cell, word card) Got it or Knew it
//     after the reveal is clear and Missed it or Not yet is wrong (PIN-13); a hint taken
//     before the reveal makes Got it hinted. The word card's last rung is its reveal, so it
//     then offers Not yet alone (#389);
//   * unverified is never wrong before the revealing rung (after it, wrong, plan 2026-11-06,
//     ASK-3): a typed check that could not judge asks the learner, Got it is `self`; on the
//     Say-it track Missed it after an unverified check is unscored, as the speak drill grades
//     it (study_export.dart `sayItGrade`);
//   * 🚨 a counting spoken answer is scored only by Azure (`PronunciationService`, against the
//     hiragana, plan 2026-11-06 Task 5, PIN-2): correct is clear, close is hinted, and marked
//     `spokenClose` (PIN-10) only when no hint and no lesson
//     review came first (plan 2026-11-06, ASK-2), wrong is wrong, and an unverified check (no
//     connection, no microphone) is unscored at once, with no Got it or Missed it, so it can
//     never clear the spoken mode (D10). After the revealing rung an
//     unverified check is wrong, like Skip and a typed answer (plan 2026-11-06, ASK-3). See
//     [gradeSpokenAnswer]. The on-device transcript (`SpeechService.listenOnce`) stays on the
//     vocabulary practice screen, where its verdict never counts;
//   * an empty Check is no attempt.
//
// Each widget reports one answer and then locks, so a probe is never answered twice. A widget
// keeps that lock when it is rebuilt in place (none implements didUpdateWidget), so the session
// runner gives each presentation its own key, built from the entry index and the re-ask count,
// never from the item and probe ids alone: a re-asked item (Task 18, PIN-11) shares both ids
// with its first showing. The speech widgets carry a listen token: a listen or a check that
// lands after the widget has gone, or after Skip, is dropped, and leaving mid-listen cancels
// it. A listen that throws frees the controls and goes to reportCaught, the route the
// recorder's lost write takes (S4), so it is recorded as a handled error. While the
// microphone is open, Stop beside the listening bars ends the listen and the check scores
// what was heard (#423).
//
// A wrong answer the session holds never hides the answer (operator ruling 2026-11-05); a first
// wrong that earns a second try moves to a fresh card first (plan 2026-11-30, Task 8). A draft
// says whether the answer was already on screen (`DrillAnswer.answerShown`: a self-graded
// reveal, a compare, the ladder's last rung); the session shows a Not quite card that says
// the card comes back, under one Next (#390).
// After any other wrong (a typed or spoken miss, a wrong pick, Show answer) the widget shows the
// full answer, a fill-in as the whole sentence with the missing part filled in and marked,
// and the learner's own answer when there is one, and the session adds one Next. The Review
// session gives a first wrong (not revealed, answer not on screen) one more try on a fresh
// card before any answer shows (plan 2026-11-30, Task 8, Learning rule 5; session_widget.dart).
//
// Every widget shows the item's state pill: its ticks per format while Learning, then its
// checks while it waits, never a date ([ProbeStatePill], plan 2026-11-30, Task 10). The
// pill lists the formats in the one board order, `kBoardFormatOrder` (progress_marks.dart,
// #489), as the item page and the tree panel do.
//
// Type-it where the browser cannot record (plan 2026-11-19, Task 9, PIN-6; operator ruling
// 2026-11-21). The three spoken cards ([WordRecallProbe], [SayCardProbe], [SayItProbe]) score a
// recording through Azure, so they read `SpeechService.recordingSupport` ([_SpeechGate]), not
// the Web Speech probe. A browser that records but has no recognizer (Firefox) keeps Say it.
// Where it is not `works` they show the type-it form in place of Say it, and no answer goes out
// on a spoken probe:
//   * the word card keeps its typed form, and Skip goes on its `typed` probe;
//   * a say card's typed answer goes on the probe it twins ([sayCardTypedProbe]): when that
//     twin is a type-it card a `checkTypedAnswer` match is clear and anything else asks Got it
//     or Missed it (operator ruling 2026-11-21), else unscored, so typing never earns a see-it
//     or say-it clear;
//   * a Say-it sentence's typed answer is unscored, as Skip: the Say-it track never counts.
// Say it waits, disabled, until the browser has answered. The phone is always `works`.
//
// Look at the sheet (plan 2026-11-06, Task 2, D21; plan 2026-11-30, Task 8): the hosts (the
// Review session and Practice now) put a [ReviewLessonLink] under every unanswered card. It
// names the lesson, and the idea only where the title is not a card's answer, a conjugation
// or a table row in the catalog ([reviewLessonDetail]), and shows "Lesson reviewed" once
// opened. A probe never sees the look: the host passes each draft through
// [afterLessonReview], which marks it `lookedAtLesson`, help that earns nothing and is never a
// miss, wrong included. Show English stays free in write and say.
//
// Tap a word for its English (plan 2026-12-06, Task 15, #325): every card draws its question
// through [GlossedText] (word_gloss.dart). Under the host's `WordGlossScope` each course word
// in the sentence is tappable and shows its English in a small popup; the blank and the
// card's own answer stay plain. A probe never sees the tap either: the host marks the card
// and passes its draft through `afterWordGloss`, so a right answer after it is hinted.

import 'dart:async';

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lesson_catalog.dart' show coursePicture, wordPicture;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/progress_marks.dart' show kBoardFormatOrder;
import '/quiet_room/quiet_room_controls.dart' show QrSecondaryButton;
import '/quiet_room/report_caught.dart';
import '/quiet_room/word_gloss.dart' show GlossedText, WordGlossScope;
import '../quiet_room_grammar/jp_study_kit.dart';
import '../quiet_room_grammar/quiet_room_grammar_widget.dart' show itemHeading;
import '../quiet_room_practice/listening_bars.dart';
import '../quiet_room_practice/pronunciation_service.dart';
import '../quiet_room_practice/speech_service.dart'
    show SpeechService, SpeechSupport, typeItLine;
import 'attempt.dart';
import 'drill_recorder.dart' show DrillAnswer;
import 'item_catalog.dart';
import 'mastery_rule.dart';

// `fillBlank` lives with the catalog, which builds a say card's whole sentence with it.
export 'item_catalog.dart' show fillBlank;

/// The state word of a Waiting item: past Learning, waiting for a surprise check. No date.
const String kWaitingLabel = 'Waiting for a surprise check';

/// The state word of a Mastered item. A miss after Mastered keeps it.
const String kMasteredLabel = 'Mastered';

/// The state word of an item in Learning, and of a New one.
const String kLearningLabel = 'Learning';
const String kNewLabel = 'New';

/// The name of each format, as the labels show it (plan 2026-11-30, Task 10).
const Map<AttemptFormat, String> kFormatNames = {
  AttemptFormat.pick: 'Pick',
  AttemptFormat.hear: 'Hear',
  AttemptFormat.say: 'Say',
  AttemptFormat.write: 'Write',
};

/// One earned tick, and one tick still to earn.
const String kTickDone = '✓';
const String kTickOpen = '○';

/// Receives the one graded draft a probe widget hands on.
typedef ProbeAnswered = void Function(DrillAnswer answer);

/// The ticks of one format: an earned tick per credit, an open one per credit still needed.
String formatTicks(int have, int need) {
  final done = have < need ? have : need;
  return kTickDone * done + kTickOpen * (need - done);
}

/// The check count while an item waits for its surprise checks: "1 of 3 checks". It never
/// names a day: a check date is a surprise.
String checksLabel(int checks) =>
    '${checks < kChecksToMaster ? checks : kChecksToMaster} of $kChecksToMaster checks';

/// The state pill's text (plan 2026-11-30, Task 10). A New or Learning item shows its ticks
/// per format, one format at a time, for each of [formats] the item has, in
/// [kBoardFormatOrder] (#489): "Write ✓✓○ · Say ○○○ · Hear ✓○○ · Pick ✓". It shows no state
/// word, so the chip never clashes with the session's section line (operator ruling
/// 2026-11-05). A Waiting item shows
/// its checks. A Mastered item shows Mastered, with its checks while a miss after Mastered has
/// reset them. A cached old-rule Shaky item folds as Mastered (mastery_rule.dart), so it reads
/// as Mastered. No label ever shows a date.
String probeStateLabel(MasteryState s, {required Set<AttemptFormat> formats}) {
  switch (s.status) {
    case MasteryStatus.neu:
    case MasteryStatus.learning:
      final parts = [
        for (final f in kBoardFormatOrder)
          if (formats.contains(f))
            '${kFormatNames[f]} ${formatTicks(s.ticks(f), kFormatCreditsNeeded[f]!)}'
      ];
      if (parts.isEmpty) {
        return s.status == MasteryStatus.neu ? kNewLabel : kLearningLabel;
      }
      return parts.join(' · ');
    case MasteryStatus.waiting:
      return '$kWaitingLabel · ${checksLabel(s.checks)}';
    case MasteryStatus.mastered:
    case MasteryStatus.shaky:
      return s.checks >= kChecksToMaster
          ? kMasteredLabel
          : '$kMasteredLabel · ${checksLabel(s.checks)}';
  }
}

/// The plain state word of a mastery state: Mastered, waiting for a surprise check, Learning
/// or New. Never a date. The item page reads its band from statusBandLine
/// (tree/item_tree_widget.dart), not from here.
String itemStateLabel(MasteryState s) => switch (s.status) {
      MasteryStatus.mastered || MasteryStatus.shaky => kMasteredLabel,
      MasteryStatus.waiting => kWaitingLabel,
      MasteryStatus.learning => kLearningLabel,
      MasteryStatus.neu => kNewLabel,
    };

/// The item's state with its ticks or checks ([probeStateLabel]), shown at the top of every
/// probe and on every item list. [formats] are the formats the item has
/// (`ItemDefLike.formats`).
class ProbeStatePill extends StatelessWidget {
  const ProbeStatePill({super.key, required this.state, required this.formats});

  final MasteryState state;
  final Set<AttemptFormat> formats;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final (fill, ink) = switch (state.status) {
      MasteryStatus.neu => (t.surface, t.inkMuted),
      MasteryStatus.learning || MasteryStatus.waiting => (
          t.surfaceTinted,
          t.brand600
        ),
      // A cached old-rule Shaky item folds as Mastered.
      MasteryStatus.mastered || MasteryStatus.shaky => (t.sage100, t.sage700),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(probeStateLabel(state, formats: formats),
          style: qrText(t, size: 12.5, weight: FontWeight.w600, color: ink)),
    );
  }
}

/// The default hint ladder for a word, least revealing first; the last rung is the answer.
List<String> wordHintSteps(ProbeDef probe) => [
      if (probe.answer.isNotEmpty)
        'Starts with 「${probe.answer.characters.first}」',
      probe.answer,
    ];

/// The draft of one answer. [selfGraded] defaults to the probe's own flag; the Say-it probe
/// passes false, because the pronunciation score is a machine check (as the speak drill
/// writes it).
DrillAnswer _draft(ItemDef item, ProbeDef probe, Grade grade,
        {int hintLevel = 0,
        bool revealed = false,
        bool sayIt = false,
        bool answerShown = false,
        bool spokenClose = false,
        bool? selfGraded}) =>
    DrillAnswer(
      itemId: item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: selfGraded ?? probe.selfGraded,
      grade: grade,
      hintLevel: hintLevel,
      revealed: revealed,
      sayIt: sayIt,
      answerShown: answerShown,
      spokenClose: spokenClose,
    );

/// The grade of one counting spoken answer, from Azure's verdict (plan 2026-11-06, Task 5).
///
/// * correct is clear, or hinted after a hint (PIN-3);
/// * close is hinted, and [spokenClose] marks it when the close was the only help (PIN-10).
///   A close after a hint is an ordinary hinted answer;
/// * wrong is wrong;
/// * 🚨 unverified (no connection, no microphone, a failed sign-in) is unscored, never a
///   self-mark that could clear the spoken mode (PIN-2, D10);
/// * after the revealing rung or a reveal, every answer is wrong, unverified too: the reveal
///   rule runs before the unverified rule, as for Skip and a typed answer (ASK-3, operator
///   ruling 2026-11-06).
///
/// [hintLevel], [revealingHintLevel] and [revealed] are as `gradeAnswer` takes them.
({Grade grade, bool spokenClose}) gradeSpokenAnswer(
  Judgement verdict, {
  int hintLevel = 0,
  int? revealingHintLevel,
  bool revealed = false,
}) {
  final outcome = switch (verdict) {
    Judgement.correct => Outcome.right,
    Judgement.close => Outcome.close,
    Judgement.wrong => Outcome.wrong,
    Judgement.unverified => Outcome.none,
  };
  // Every verdict goes through gradeAnswer (D17). It applies the reveal rule before the
  // unverified rule, so an unverified check is unscored before the revealing rung and wrong
  // after it or after a reveal (plan 2026-11-06, ASK-3, supersedes D10 for the revealed case).
  final grade = gradeAnswer(
    outcome: outcome,
    selfGraded: false,
    hintLevel: hintLevel,
    revealingHintLevel: revealingHintLevel,
    revealed: revealed,
  );
  return (
    grade: grade,
    spokenClose:
        outcome == Outcome.close && grade == Grade.hinted && hintLevel == 0,
  );
}

/// The verdict line of a spoken close (PIN-10).
const String kSpokenCloseVerdict = 'Close. No credit this time.';

/// The line under a counting spoken answer Azure could not score (D10).
const String kSpokenUnscoredLine =
    'This could not be scored, so it does not count.';

/// The button that plays a say card's recording back (plan 2026-11-30, Task 9, Learning
/// rule 6). It shows once the card is answered and the check kept a recording.
const String kPlayRecordingLabel = 'Hear my recording';

/// The line an answered probe leaves behind.
String _verdictText(Grade g) => switch (g) {
      // The learner reads "Right"; the wire grade stays `clear` (#319).
      Grade.clear => 'Right.',
      Grade.hinted => 'Right with help. No credit this time.',
      Grade.wrong => 'Not quite.',
      // Never graded on this build: unknown is a later build's grade (D3).
      Grade.unscored || Grade.unknown => 'Not counted.',
      Grade.self => 'Marked as got it. No credit this time.',
    };

// --- shared pieces -------------------------------------------------------------

/// The pill, the prompt and the body, the way every probe lays them out.
class _ProbeFrame extends StatelessWidget {
  const _ProbeFrame({
    required this.item,
    required this.state,
    required this.children,
  });

  /// The item asked: the pill shows the ticks of its formats.
  final ItemDefLike item;
  final MasteryState state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(QuietRoomMetrics.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
                alignment: Alignment.centerLeft,
                child: ProbeStatePill(state: state, formats: item.formats)),
            const SizedBox(height: QuietRoomMetrics.space16),
            ...children,
          ],
        ),
      );
}

Widget _label(QuietRoomTokens t, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: qrText(t, size: 13, color: t.inkMuted)),
    );

/// The word joiner: no line break before or after it, and no width.
const String _kWordJoiner = '\u{2060}';

/// [text] with a word joiner between the marks of each blank (a run of ＿ or _), so the
/// blank never breaks across a line and reads as one blank (#393). The text reads as before.
/// Pure.
String keepBlankWhole(String text) => text.replaceAllMapped(
    RegExp(r'[＿_]{2,}'), (m) => m[0]!.split('').join(_kWordJoiner));

/// The card's question. Under a [WordGlossScope] each course word in it is tappable for its
/// English ([GlossedText], Task 15); with none it is plain text. Its blank stays whole
/// ([keepBlankWhole]).
Widget _prompt(QuietRoomTokens t, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlossedText(keepBlankWhole(text),
          style:
              qrText(t, size: 22, weight: FontWeight.w600, color: t.inkStrong)),
    );

/// The key of the light card an item picture sits in ([_itemPicture]).
const Key kItemPictureFrameKey = ValueKey('item-picture-frame');

/// An item picture from the course cache, in a framed light card (#393): a picture drawn
/// for a light page stays light in either theme, never on a black box. A picture that still
/// loads keeps its space but shows no frame. A picture that fails to load shows nothing,
/// frame and all.
Widget _itemPicture(QuietRoomTokens t, String file) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Image(
        image: coursePicture(file),
        height: 160,
        frameBuilder: (context, child, frame, sync) => frame == null
            ? const SizedBox(height: 160 + 2 * QuietRoomMetrics.space8)
            : Container(
                key: kItemPictureFrameKey,
                padding: const EdgeInsets.all(QuietRoomMetrics.space8),
                decoration: BoxDecoration(
                  color: const DaylightTokens().surface,
                  border: Border.all(color: t.border),
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusMd),
                ),
                child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(QuietRoomMetrics.radiusSm),
                    child: child),
              ),
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );

Widget _answerLine(QuietRoomTokens t, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text,
          style:
              qrText(t, size: 20, weight: FontWeight.w600, color: t.brand600)),
    );

/// The full answer: the prompt with the missing part filled in and marked.
Widget _fullAnswer(QuietRoomTokens t, String prompt, String answer) {
  final (before, filled, after) = fillBlank(prompt, answer);
  final base = qrText(t, size: 20, weight: FontWeight.w600, color: t.inkStrong);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text.rich(TextSpan(style: base, children: [
      TextSpan(text: before),
      TextSpan(
          text: filled,
          style: base.copyWith(
              color: t.brand600,
              decoration: TextDecoration.underline,
              decorationColor: t.brand600)),
      TextSpan(text: after),
    ])),
  );
}

Widget _quiet(QuietRoomTokens t, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(text, style: qrText(t, size: 13.5, color: t.inkMuted)),
    );

/// The verdict line after the learner asked for the answer (the hint ladder's last rung, or
/// Show answer on a machine-checked card): help, so no credit and no miss (plan 2026-11-30,
/// Task 8, Learning rule 4).
const String kAnswerShownVerdict = 'Answer shown. No credit, and not a miss.';

/// [shown] marks a wrong grade that only logs a reveal ([kAnswerShownVerdict]).
Widget _verdict(QuietRoomTokens t, Grade g,
        {bool spokenClose = false, bool shown = false}) =>
    Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
          spokenClose
              ? kSpokenCloseVerdict
              : shown && g == Grade.wrong
                  ? kAnswerShownVerdict
                  : _verdictText(g),
          style: qrText(t,
              size: 14,
              weight: FontWeight.w600,
              color: g == Grade.clear ? t.sage700 : t.inkMuted)),
    );

Widget _button(QuietRoomTokens t, String label, VoidCallback? onPressed,
        {bool primary = false}) =>
    SizedBox(
      height: QuietRoomMetrics.targetMin,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: primary ? t.brand600 : t.surface,
          side: BorderSide(color: primary ? t.brand600 : t.borderControl),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm)),
        ),
        child: Text(label,
            style: qrText(t,
                size: 14.5,
                weight: FontWeight.w600,
                color: primary ? t.onBrand : t.ink)),
      ),
    );

Widget _quietButton(QuietRoomTokens t, String label, VoidCallback? onPressed) =>
    TextButton(
      onPressed: onPressed,
      child: Text(label,
          style: qrText(t,
              size: 13.5, weight: FontWeight.w600, color: t.brand600)),
    );

/// Whether a spoken card may ask for speech (plan 2026-11-19, Task 9, PIN-6). The card records
/// and Azure scores it, so the gate is the browser's recording support, not Web Speech
/// (operator ruling 2026-11-21). Reads the service's answer at once, or asks the browser and
/// rebuilds when it answers.
mixin _SpeechGate<T extends StatefulWidget> on State<T> {
  SpeechService? get speechSeam;

  SpeechSupport? _support;

  /// True where the browser cannot record: the card shows the type-it form.
  bool get typeOnly => _support != null && _support != SpeechSupport.works;

  /// True once the browser has answered. Say it stays disabled until then.
  bool get speechKnown => _support != null;

  @override
  void initState() {
    super.initState();
    final speech = speechSeam ?? SpeechService.instance;
    _support = speech.recordingSupport;
    if (_support == null) {
      speech.checkRecordingSupport().then((s) {
        if (mounted) setState(() => _support = s);
      });
    }
  }
}

/// The probe a say card's typed answer goes on where the browser cannot record: the
/// probe it twins (`say.p2` twins `p2`), or a word's `typed` probe for its one say card.
/// Null when the item has neither.
ProbeDef? sayCardTypedProbe(ItemDef item, ProbeDef sayCard) {
  final key = transferKeyOf(sayCard.id);
  if (key != sayCard.id) {
    return item.probes.where((p) => p.id == key).firstOrNull;
  }
  return item.probes.where((p) => p.template == 'typed').firstOrNull;
}

/// The wrong mark on the left and the right mark on the right, as every drill places them.
Widget _marks(QuietRoomTokens t,
        {required String miss,
        required String got,
        required void Function(bool gotIt) onMark}) =>
    Row(children: [
      Expanded(child: _button(t, miss, () => onMark(false))),
      const SizedBox(width: 10),
      Expanded(child: _button(t, got, () => onMark(true), primary: true)),
    ]);

/// The hint ladder: least revealing first, one more rung per tap.
Widget _ladder(
    QuietRoomTokens t, List<String> steps, int level, VoidCallback? onMore) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < level && i < steps.length; i++) _quiet(t, steps[i]),
      if (level < steps.length)
        _quietButton(t, level == 0 ? 'Give me a hint' : 'More', onMore),
    ],
  );
}

// --- choose --------------------------------------------------------------------

/// A choice item: tap one of [options]. The right option is clear, any other is wrong. A
/// choice item has no hint button before the pick (the grammar screen's rule); its one hint
/// is a tap on a word of the sentence, which the host marks (`afterWordGloss`, Task 15). The
/// [english] sentence sits behind a free "Show English" tap, as on a fill-in card: a right
/// pick after it is still a clear (operator ruling, 2026-11-06). On the session's second try
/// after a wrong pick, that pick is marked and disabled (#391, [kRuledOutChoiceKey]).
class ChooseProbe extends StatefulWidget {
  const ChooseProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.options,
    required this.onAnswer,
    this.english,
    this.label = kChooseLabel,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final List<String> options;
  final ProbeAnswered onAnswer;

  /// The whole sentence in English. Seeing it changes no grade.
  final String? english;

  /// The instruction line above the prompt. The default suits a prompt with a blank; a
  /// prompt with no blank takes [kChooseAnswerLabel].
  final String label;

  @override
  State<ChooseProbe> createState() => _ChooseProbeState();
}

/// The instruction line of a choice card whose prompt has a blank ([ChooseProbe.label]).
const String kChooseLabel = 'Choose the missing part';

/// The instruction line of a choice card whose prompt has no blank: a pick try of the
/// learner's own sheet asks a word or a sentence whole.
const String kChooseAnswerLabel = 'Choose the answer';

/// The instruction line of a typed card whose prompt has a blank ([TypedFillProbe.label]).
const String kFillLabel = 'Fill in the missing part';

/// The instruction line of a typed card of the learner's own sheet, whose prompt may have
/// no blank.
const String kTypeAnswerLabel = 'Type the answer';

/// The answer field's hint on a typed card of the learner's own sheet
/// ([TypedFillProbe.placeholder]). A try there may hold an answer that is not hiragana, so
/// the hint names no script.
const String kTypeAnswerHint = 'Type the answer';

/// The key of the choice a second try rules out ([ChooseProbe]).
const Key kRuledOutChoiceKey = ValueKey('choose-ruled-out');

/// A choice card's first wrong pick, held for its second try (#391). The session asks a
/// first wrong once more on a fresh card for the same entry, built with the same item,
/// probe and state; that card takes the pick and rules it out. Any choice card takes and
/// clears it as it opens, so it never reaches a later card. The pick lives in memory only,
/// so a second try reopened after a relaunch rules nothing out.
({
  String itemId,
  String probeId,
  MasteryState state,
  String pick
})? _firstWrongPick;

class _ChooseProbeState extends State<ChooseProbe> {
  String? _picked;
  Grade? _grade;
  bool _englishShown = false;

  /// The first try's wrong pick on this card's second try: marked and disabled.
  String? _ruledOut;

  @override
  void initState() {
    super.initState();
    final miss = _firstWrongPick;
    _firstWrongPick = null;
    if (miss != null &&
        miss.itemId == widget.item.id &&
        miss.probeId == widget.probe.id &&
        miss.state == widget.state &&
        miss.pick != widget.probe.answer &&
        widget.options.contains(miss.pick)) {
      _ruledOut = miss.pick;
    }
  }

  void _pick(String option) {
    if (_picked != null || option == _ruledOut) return;
    final grade = gradeAnswer(
        outcome: option == widget.probe.answer ? Outcome.right : Outcome.wrong,
        selfGraded: false);
    setState(() {
      _picked = option;
      _grade = grade;
    });
    // A first try's wrong earns a second try. A second try that ruled a pick out holds
    // nothing; one reopened after a relaunch rules nothing out, so it holds its wrong like a
    // first try (the pick lives in memory only).
    if (grade == Grade.wrong && _ruledOut == null) {
      _firstWrongPick = (
        itemId: widget.item.id,
        probeId: widget.probe.id,
        state: widget.state,
        pick: option,
      );
    }
    widget.onAnswer(_draft(widget.item, widget.probe, grade));
  }

  /// The ruled-out choice: struck through, muted, and not tappable.
  Widget _ruledOutChoice(QuietRoomTokens t, String option) => SizedBox(
        key: kRuledOutChoiceKey,
        height: QuietRoomMetrics.targetMin,
        child: Semantics(
          label: '$option, already tried',
          excludeSemantics: true,
          child: OutlinedButton(
            onPressed: null,
            style: OutlinedButton.styleFrom(
              backgroundColor: t.canvasSunken,
              side: BorderSide(color: t.border),
              shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusSm)),
            ),
            child: Text(option,
                style: qrText(t,
                        size: 14.5, weight: FontWeight.w600, color: t.inkSubtle)
                    .copyWith(
                        decoration: TextDecoration.lineThrough,
                        decorationColor: t.inkSubtle)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      _label(t, widget.label),
      _prompt(t, widget.probe.text),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in widget.options)
          if (o == _ruledOut)
            _ruledOutChoice(t, o)
          else
            _button(t, o, _picked == null ? () => _pick(o) : null,
                primary: _picked != null && o == widget.probe.answer),
      ]),
      if (widget.english != null && _picked == null && !_englishShown)
        _quietButton(
            t, 'Show English', () => setState(() => _englishShown = true)),
      if (widget.english != null && _englishShown) _quiet(t, widget.english!),
      if (_grade != null) _verdict(t, _grade!),
      // A wrong pick: the answer was not on screen, so the full sentence shows.
      if (_grade == Grade.wrong) ...[
        _quiet(t, 'Your answer: ${_picked!}'),
        _fullAnswer(t, widget.probe.text, widget.probe.answer),
      ],
    ]);
  }
}

// --- typed fill ----------------------------------------------------------------

/// The key of a fill card's cue line ([TypedFillProbe.cue]).
const Key kFillCueKey = ValueKey('fill-card-cue');

/// The cue a grammar fill card shows free under "Fill in the missing part" (plan
/// 2026-12-06, Task 13): what the card practices, since a blank can take more than one
/// right answer (やすみ＿＿ takes ます as well as the target なんです). It is the point's
/// plain heading ([itemHeading]) and its [goal] from the catalog, "plain form (ふつう)＋
/// んです（explanation）: explain a reason". The cue never gives the answer away: a part that
/// holds any of [answers] (the answer and its accepted forms, spaces ignored) is dropped, so
/// めいし＋なら, which asks なら, shows its goal alone. Null when nothing is left, and for an
/// item that is not a grammar point (a particle cloze), which has no cue line. Pure.
String? fillCueOf(ItemDef item,
    {String? goal, Iterable<String> answers = const []}) {
  if (item.kind != ItemKind.grammar) return null;
  String squash(String s) => s.replaceAll(RegExp(r'\s'), '');
  final hidden = [
    for (final a in answers)
      if (squash(a).isNotEmpty) squash(a)
  ];
  bool safe(String? s) =>
      s != null &&
      s.trim().isNotEmpty &&
      !hidden.any((a) => squash(s).contains(a));
  final heading = itemHeading(item).trim();
  final what = goal?.trim();
  final headingOk = safe(heading), goalOk = safe(what);
  if (headingOk && goalOk) return '$heading: ${_lowerFirst(what!)}';
  if (headingOk) return heading;
  if (goalOk) return what;
  return null;
}

/// [s] with its first letter lower case, unless its first word is "I" or an acronym.
String _lowerFirst(String s) {
  final first = s.split(' ').first;
  if (first == 'I' || (first.length > 1 && first == first.toUpperCase())) {
    return s;
  }
  return s[0].toLowerCase() + s.substring(1);
}

/// A fill-in item or a particle cloze, typed on the Japanese keyboard and judged by
/// `checkTypedAnswer`. A grammar point's card shows its [cue] ([fillCueOf]) under the label,
/// free: it names the target, never the answer, so a right answer with it on screen is still
/// a clear. The [hint] names the rule, never the answer, and sits behind a
/// "Show grammar hint" tap: a right answer after it is hinted. The [english] sentence sits
/// behind "Show English" and is free: a right answer after it is still a clear (operator
/// ruling, 2026-11-05). "Show answer" is wrong and is recorded
/// as revealed. An answer the matcher cannot judge shows the answer and asks the learner: Got
/// it is self, Missed it is wrong. An empty Check is no attempt.
class TypedFillProbe extends StatefulWidget {
  const TypedFillProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    required this.checkItem,
    this.hint,
    this.english,
    this.cue,
    this.label = kFillLabel,
    this.placeholder = 'Type in hiragana',
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;
  final String? hint;

  /// The instruction line above the prompt. The default suits a prompt with a blank; a
  /// card of the learner's own sheet takes [kTypeAnswerLabel].
  final String label;

  /// The hint inside the empty answer field. The default suits a course card; a card of
  /// the learner's own sheet takes [kTypeAnswerHint].
  final String placeholder;

  /// The whole sentence in English. Seeing it changes no grade.
  final String? english;

  /// What the card practices ([fillCueOf]), shown from the start. Seeing it changes no
  /// grade. Null shows no cue line.
  final String? cue;

  /// The practice item `checkTypedAnswer` judges against, with its accepted forms and ruby
  /// twins. Required, because a [ProbeDef] carries no accepted forms and a catalog fill item
  /// may accept several (いったら and いけば): the runner passes the raw practice map, or
  /// the answer with the sentence's accepted forms for a particle cloze.
  final Map<String, dynamic> checkItem;

  @override
  State<TypedFillProbe> createState() => _TypedFillProbeState();
}

class _TypedFillProbeState extends State<TypedFillProbe> {
  final TextEditingController _typed = TextEditingController();
  bool _hintTaken = false;
  bool _englishShown = false;
  bool _selfCheck = false;
  bool _showAnswer = false;
  bool _empty = false;
  Grade? _grade;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  int get _hintLevel => _hintTaken ? 1 : 0;

  /// What the learner typed, shown beside the answer after a wrong.
  String? _given;

  /// The learner tapped Show answer: help, never a miss.
  bool _revealed = false;

  /// [answerShown] is true only after the compare: the answer was on screen before the mark.
  void _report(Grade grade,
      {bool revealed = false, bool answerShown = false, String? given}) {
    setState(() {
      _grade = grade;
      _given = given;
      _revealed = revealed;
      _showAnswer = true;
      _empty = false;
    });
    widget.onAnswer(_draft(widget.item, widget.probe, grade,
        hintLevel: _hintLevel, revealed: revealed, answerShown: answerShown));
  }

  void _check() {
    if (_grade != null || _selfCheck) return;
    final v = checkTypedAnswer(_typed.text, widget.checkItem);
    switch (v) {
      case TypedVerdict.empty:
        setState(() => _empty = true);
      case TypedVerdict.right:
        _report(gradeAnswer(
            outcome: Outcome.right, selfGraded: false, hintLevel: _hintLevel));
      case TypedVerdict.wrong:
        _report(
            gradeAnswer(
                outcome: Outcome.wrong,
                selfGraded: false,
                hintLevel: _hintLevel),
            given: _typed.text.trim());
      case TypedVerdict.selfCheck:
        setState(() {
          _selfCheck = true;
          _showAnswer = true;
          _empty = false;
        });
    }
  }

  void _mark(bool gotIt) => _report(
      gradeAnswer(
          outcome: gotIt ? Outcome.none : Outcome.wrong,
          selfGraded: false,
          hintLevel: _hintLevel,
          selfOverride: gotIt),
      answerShown: true);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final open = _grade == null && !_selfCheck;
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      _label(t, widget.label),
      if (widget.cue != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(widget.cue!,
              key: kFillCueKey,
              style:
                  qrText(t, size: 14, weight: FontWeight.w600, color: t.ink)),
        ),
      _prompt(t, widget.probe.text),
      TextField(
        controller: _typed,
        enabled: open,
        decoration: InputDecoration(hintText: widget.placeholder),
        onSubmitted: (_) => _check(),
      ),
      if (_empty) _quiet(t, 'Type an answer first.'),
      const SizedBox(height: 10),
      if (open)
        Row(children: [
          Expanded(child: _button(t, 'Check', _check, primary: true)),
          const SizedBox(width: 10),
          Expanded(
              child: _button(
                  t,
                  'Show answer',
                  () => _report(
                      gradeAnswer(
                          outcome: Outcome.wrong,
                          selfGraded: false,
                          hintLevel: _hintLevel,
                          revealed: true),
                      revealed: true))),
        ]),
      if (open &&
          ((widget.english != null && !_englishShown) ||
              (widget.hint != null && !_hintTaken)))
        Wrap(spacing: 4, children: [
          if (widget.english != null && !_englishShown)
            _quietButton(
                t, 'Show English', () => setState(() => _englishShown = true)),
          if (widget.hint != null && !_hintTaken)
            _quietButton(t, 'Show grammar hint',
                () => setState(() => _hintTaken = true)),
        ]),
      if (widget.english != null && _englishShown) _quiet(t, widget.english!),
      if (widget.hint != null && _hintTaken) _quiet(t, widget.hint!),
      if (_grade == Grade.wrong && (_given ?? '').isNotEmpty)
        _quiet(t, 'Your answer: ${_given!}'),
      if (_showAnswer) _fullAnswer(t, widget.probe.text, widget.probe.answer),
      if (_selfCheck && _grade == null) ...[
        _quiet(t, 'This could not be checked. Compare it with the answer.'),
        _marks(t, miss: 'Missed it', got: 'Got it', onMark: _mark),
      ],
      if (_grade != null) _verdict(t, _grade!, shown: _revealed),
    ]);
  }
}

// --- word recall ---------------------------------------------------------------

/// A word: the picture and the meaning, then the learner says the word, scored by sound
/// through [PronunciationService] against its hiragana, or types its reading. The hint ladder
/// runs least revealing first; its last rung is the answer, so any answer after it is wrong
/// (D17).
///
/// A spoken answer is written on the item's `spoken` probe and a typed one on its `typed`
/// probe. The spoken grade comes from [gradeSpokenAnswer] (PIN-2, PIN-10): a close is hinted
/// and marked, and an unverified check is unscored at once, with no self-mark (D10), or wrong
/// after the revealing rung (plan 2026-11-06, ASK-3). The on-device recognizer is never used
/// here: this card counts. A typed answer the matcher cannot judge shows what was typed and
/// asks the learner: Got it is self, Missed it is wrong. Skip is unscored, or wrong after the
/// revealing rung. The controls are disabled while the check runs, and one check runs at a
/// time.
///
/// Given the `card` probe, the widget asks card recall instead: think of the word, "Show me",
/// then Knew it (clear) or Not yet (wrong), self-graded (PIN-13); a hint before the reveal
/// makes Knew it hinted. Skip sits beside Show me before the reveal and is unscored (#388).
/// The ladder's last rung reveals the card: no Show me, no second answer line and no Knew
/// it, only Not yet, which logs the answer as shown (#389). A word with no hint steps has
/// no such rung.
///
/// Where the browser cannot record (plan 2026-11-19, Task 9, PIN-6) Say it is gone and
/// Skip goes on the `typed` probe, so no spoken attempt is logged.
class WordRecallProbe extends StatefulWidget {
  const WordRecallProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.pronunciation,
    required this.onAnswer,
    this.hintSteps,
    this.kanjiForms = const [],
    this.picture,
    this.speech,
  });

  /// Says whether the browser can record. Null uses [SpeechService.instance].
  final SpeechService? speech;

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;

  /// Scores the spoken answer by sound (Azure). The host owns it and disposes it.
  final PronunciationService pronunciation;
  final ProbeAnswered onAnswer;

  /// The ladder, least revealing first, the answer last. Null uses [wordHintSteps].
  final List<String>? hintSteps;

  /// The word's kanji spellings, for the typed check.
  final List<String> kanjiForms;

  /// The picture file, shown from the course cache; null shows none. See [wordPicture].
  final String? picture;

  @override
  State<WordRecallProbe> createState() => _WordRecallProbeState();
}

class _WordRecallProbeState extends State<WordRecallProbe>
    with _SpeechGate<WordRecallProbe> {
  @override
  SpeechService? get speechSeam => widget.speech;

  final TextEditingController _typed = TextEditingController();
  int _hintLevel = 0;
  bool _listening = false;
  bool _cardRevealed = false;

  /// Set by an empty Check; cleared by an answer or an unverified one (as [TypedFillProbe]).
  bool _empty = false;

  /// Bumped by Skip, an answer and dispose; a check holding an older token is dropped.
  int _token = 0;

  /// The typed answer the matcher could not judge, waiting for the learner's mark, and its
  /// probe. A spoken answer never waits: Azure scores it or it is unscored (D10).
  ProbeDef? _awaiting;
  String? _typedUnjudged;
  Grade? _grade;
  ProbeDef? _answeredOn;

  /// The answered spoken draft was a close (PIN-10).
  bool _spokenClose = false;

  /// The check ran and Azure could not score it, so the spoken draft went unscored (D10).
  bool _notScored = false;

  /// The learner's own typed answer on a wrong; null on any other grade.
  String? _given;

  bool get _card => widget.probe.template == 'card';

  List<String> get _steps => widget.hintSteps ?? wordHintSteps(widget.probe);

  /// The ladder's last rung is taken, so the answer is on screen. A word with no hint steps
  /// has no such rung: its Knew it after Show me still counts (#389).
  bool get _revealedByHint => _steps.isNotEmpty && _hintLevel >= _steps.length;

  /// The rung that shows the answer, as `gradeAnswer` takes it; null with no hint steps.
  int? get _revealingLevel => _steps.isEmpty ? null : _steps.length;

  ProbeDef _probeFor(String template) =>
      widget.item.probes.where((p) => p.template == template).firstOrNull ??
      widget.probe;

  @override
  void dispose() {
    _token++;
    if (_listening) unawaited(widget.pronunciation.cancel());
    _typed.dispose();
    super.dispose();
  }

  Grade _grade0(Outcome outcome, {bool selfOverride = false}) => gradeAnswer(
        outcome: outcome,
        selfGraded: false,
        hintLevel: _hintLevel,
        revealingHintLevel: _revealingLevel,
        revealed: _revealedByHint,
        selfOverride: selfOverride,
      );

  /// [given] is what the learner typed, shown beside the answer after a wrong. The answer was
  /// on screen before the answer when the card was revealed, a compare was waiting, or the
  /// ladder reached its last rung.
  void _report(ProbeDef probe, Grade grade,
      {bool? revealed, String? given, bool spokenClose = false}) {
    _token++;
    final answerShown = _cardRevealed || _awaiting != null || _revealedByHint;
    setState(() {
      _grade = grade;
      _answeredOn = probe;
      _given = given;
      _spokenClose = spokenClose;
      _awaiting = null;
      _empty = false;
    });
    widget.onAnswer(_draft(widget.item, probe, grade,
        hintLevel: _hintLevel,
        revealed: revealed ?? _revealedByHint,
        answerShown: answerShown,
        spokenClose: spokenClose));
  }

  /// Records the word and scores it by sound against its hiragana (PIN-2). Sign-in runs inside
  /// the service, after a recording, through the host's `ensureCaller` seam.
  Future<void> _say() async {
    if (_listening || _grade != null || _awaiting != null) return;
    if (!speechKnown || typeOnly) return;
    final token = ++_token;
    setState(() => _listening = true);
    try {
      final spoken = _probeFor('spoken');
      final r = await widget.pronunciation.check(spoken.answer);
      if (!mounted || token != _token) return;
      setState(() => _listening = false);
      final g = gradeSpokenAnswer(r.verdict,
          hintLevel: _hintLevel,
          revealingHintLevel: _revealingLevel,
          revealed: _revealedByHint);
      _notScored = g.grade == Grade.unscored;
      _report(spoken, g.grade, spokenClose: g.spokenClose);
    } catch (e, s) {
      // An error on a dropped future reaches no handler, so the check's failure goes the
      // recorder's way (S4). No draft is written.
      reportCaught(e, s,
          reason: 'while scoring ${widget.item.id} ${widget.probe.id}');
    } finally {
      // 🚨 A throw from the check would otherwise leave Say it, Check, Skip and the hint
      // disabled for good: one dead card until the learner leaves the session.
      if (mounted && token == _token && _listening) {
        setState(() => _listening = false);
      }
    }
  }

  void _check() {
    if (_listening || _grade != null || _awaiting != null) return;
    final typedProbe = _probeFor('typed');
    final v = checkTypedAnswer(_typed.text, {
      'answer': widget.probe.answer,
      'accepted': widget.kanjiForms,
    });
    switch (v) {
      case TypedVerdict.empty:
        setState(() => _empty = true);
      case TypedVerdict.right:
        _report(typedProbe, _grade0(Outcome.right));
      case TypedVerdict.wrong:
        _report(typedProbe, _grade0(Outcome.wrong), given: _typed.text.trim());
      case TypedVerdict.selfCheck:
        setState(() {
          _awaiting = typedProbe;
          _typedUnjudged = _typed.text;
          _empty = false;
        });
    }
  }

  void _mark(bool gotIt) => _report(_awaiting!,
      _grade0(gotIt ? Outcome.none : Outcome.wrong, selfOverride: gotIt));

  /// Skip goes on the spoken probe, or on the typed one where the browser cannot record,
  /// so a type-only card logs no spoken attempt.
  void _skip() {
    if (_listening || _grade != null) return;
    _report(_awaiting ?? _probeFor(typeOnly ? 'typed' : 'spoken'),
        _grade0(Outcome.none));
  }

  /// Skip on the card, before its reveal (#388): unscored on the card probe, so the
  /// session says it does not count and asks it again later in the part.
  void _cardSkip() {
    if (_listening || _grade != null || _cardRevealed || _revealedByHint) {
      return;
    }
    _report(widget.probe, _grade0(Outcome.none), revealed: false);
  }

  void _cardMark(bool knewIt) => _report(
      widget.probe,
      gradeAnswer(
        outcome: knewIt ? Outcome.right : Outcome.wrong,
        selfGraded: true,
        hintLevel: _hintLevel,
        revealingHintLevel: _revealingLevel,
        revealed: true,
      ),
      revealed: true);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final busy = _listening;
    final open = _grade == null && _awaiting == null;
    final children = <Widget>[
      if (widget.picture != null) _itemPicture(t, widget.picture!),
      _label(
          t,
          _card
              ? 'Think of the word, then check'
              : typeOnly
                  ? 'Type the word'
                  : 'Say or type the word'),
      _prompt(t, widget.probe.text),
      if (open && !_cardRevealed)
        _ladder(t, _steps, _hintLevel,
            busy ? null : () => setState(() => _hintLevel++))
      else
        for (var i = 0; i < _hintLevel && i < _steps.length; i++)
          _quiet(t, _steps[i]),
    ];
    if (_card) {
      // The ladder's last rung showed the answer: the card is revealed, so it offers no
      // second Show me, no second answer line and no Knew it, which could not count (#389).
      final revealed = _cardRevealed || _revealedByHint;
      children.addAll([
        // Skip moves on with no grade, as on the typed probe (#388).
        if (!revealed && _grade == null)
          Row(children: [
            Expanded(
                child: _button(t, 'Show me',
                    busy ? null : () => setState(() => _cardRevealed = true),
                    primary: true)),
            const SizedBox(width: 10),
            Expanded(child: _button(t, 'Skip', busy ? null : _cardSkip)),
          ]),
        if (_cardRevealed) _answerLine(t, widget.probe.answer),
        if (_cardRevealed && _grade == null)
          _marks(t, miss: 'Not yet', got: 'Knew it', onMark: _cardMark),
        if (_revealedByHint && !_cardRevealed && _grade == null)
          SizedBox(
              width: double.infinity,
              child: _button(t, 'Not yet', () => _cardMark(false))),
      ]);
    } else {
      children.addAll([
        if (open) ...[
          if (typeOnly)
            _quiet(t, typeItLine(_support)!)
          else ...[
            _button(t, _listening ? 'Listening' : 'Say it',
                busy || !speechKnown ? null : _say,
                primary: true),
            if (_listening) _bars(widget.pronunciation),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _typed,
            enabled: !busy,
            decoration: const InputDecoration(hintText: 'Type in hiragana'),
            onSubmitted: (_) => _check(),
          ),
          if (_empty) _quiet(t, 'Type an answer first.'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _button(t, 'Check', busy ? null : _check)),
            const SizedBox(width: 10),
            Expanded(child: _button(t, 'Skip', busy ? null : _skip)),
          ]),
        ],
        // Only a typed answer waits for a mark; a spoken one never does (D10).
        if (_awaiting != null) ...[
          _quiet(t,
              'You typed: ${_typedUnjudged ?? ''}. This could not be checked.'),
          _answerLine(t, widget.probe.answer),
          _marks(t, miss: 'Missed it', got: 'Got it', onMark: _mark),
        ],
        if (_grade == Grade.wrong && (_given ?? '').isNotEmpty)
          _quiet(t, 'Your answer: ${_given!}'),
        if (_notScored) _quiet(t, kSpokenUnscoredLine),
        if (_grade != null && _answeredOn != null)
          _answerLine(t, widget.probe.answer),
      ]);
    }
    if (_grade != null) {
      // The ladder's last rung showed the answer: help, never a miss, on the card too. A
      // card's own Show me is its design, so Not yet after it stays a plain wrong.
      children.add(_verdict(t, _grade!,
          spokenClose: _spokenClose, shown: _revealedByHint));
    }
    return _ProbeFrame(
        item: widget.item, state: widget.state, children: children);
  }
}

// --- self-graded reveals -------------------------------------------------------

/// Think of the answer, reveal it, grade it: Got it is clear and Missed it is wrong
/// (PIN-13). A hint taken before the reveal makes Got it hinted.
class _RevealProbe extends StatefulWidget {
  const _RevealProbe({
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    required this.instruction,
    this.hint,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;
  final String instruction;
  final String? hint;

  @override
  State<_RevealProbe> createState() => _RevealProbeState();
}

class _RevealProbeState extends State<_RevealProbe> {
  bool _hintTaken = false;
  bool _revealed = false;
  Grade? _grade;

  void _mark(bool gotIt) {
    if (_grade != null) return;
    final hintLevel = _hintTaken ? 1 : 0;
    final grade = gradeAnswer(
        outcome: gotIt ? Outcome.right : Outcome.wrong,
        selfGraded: true,
        hintLevel: hintLevel,
        revealed: true);
    setState(() => _grade = grade);
    // The mark comes after the reveal, so the answer is already on screen.
    widget.onAnswer(_draft(widget.item, widget.probe, grade,
        hintLevel: hintLevel, revealed: true, answerShown: true));
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      _label(t, widget.instruction),
      _prompt(t, widget.probe.text),
      if (widget.hint != null && !_hintTaken && !_revealed)
        _quietButton(t, 'Show hint', () => setState(() => _hintTaken = true)),
      if (widget.hint != null && _hintTaken) _quiet(t, widget.hint!),
      if (!_revealed)
        _button(t, 'Show answer', () => setState(() => _revealed = true),
            primary: true),
      if (_revealed) _answerLine(t, widget.probe.answer),
      if (_revealed && _grade == null)
        _marks(t, miss: 'Missed it', got: 'Got it', onMark: _mark),
      if (_grade != null) _verdict(t, _grade!),
    ]);
  }
}

/// The form key of a conjugation idea, from its id `conj.<form>.g<group>`.
String _conjugationForm(ItemDef item) {
  final parts = item.id.split('.');
  return parts.length >= 3 ? parts[1] : item.title;
}

/// The learner-facing names of the form keys, hiragana first: the drills screen's labels
/// (quiet_room_drills_widget.dart `_formLabels`) with "form" on each.
const _formLabels = {
  'masu': 'ます form',
  'te': 'て form',
  'ta': 'た form',
  'nai': 'ない form',
  'potential': 'potential form',
  'volitional': 'volitional form',
  'conditional': 'conditional (ば) form',
  'imperative': 'imperative form',
  'prohibitive': 'do not (な) form',
  'passive': 'passive form',
  'causative': 'causative form',
  'causative_passive': 'causative passive form',
};

/// The label a learner reads for a conjugation form key (`te`, `causative_passive`). A key
/// outside [_formLabels] reads as its words plus "form", never as the raw key.
String conjugationFormLabel(String form) =>
    _formLabels[form] ?? '${form.replaceAll('_', ' ')} form';

/// One verb of a conjugation idea: say its form to yourself, reveal, grade.
class ConjugationProbe extends StatelessWidget {
  const ConjugationProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    this.hint,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;
  final String? hint;

  @override
  Widget build(BuildContext context) => _RevealProbe(
        item: item,
        probe: probe,
        state: state,
        onAnswer: onAnswer,
        hint: hint,
        instruction: 'Give the ${conjugationFormLabel(_conjugationForm(item))}',
      );
}

/// One direction of a verb pair: shown one verb, recall its partner.
class PairProbe extends StatelessWidget {
  const PairProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    this.hint,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;
  final String? hint;

  @override
  Widget build(BuildContext context) => _RevealProbe(
        item: item,
        probe: probe,
        state: state,
        onAnswer: onAnswer,
        hint: hint,
        instruction: probe.template == kPairToIntransitive
            ? 'Give its intransitive partner'
            : 'Give its transitive partner',
      );
}

/// One cell of a reference table row: read the cell, reveal, grade.
class TableCellProbe extends StatelessWidget {
  const TableCellProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    this.hint,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;
  final String? hint;

  @override
  Widget build(BuildContext context) => _RevealProbe(
        item: item,
        probe: probe,
        state: state,
        onAnswer: onAnswer,
        hint: hint,
        instruction: 'Read it',
      );
}

// --- the say card (plan 2026-11-06, Task 6) -------------------------------------

/// The line a say card asks with (PIN-12): what to say, never the answer.
String sayCardInstruction(ItemDef item, ProbeDef probe) => switch (item.kind) {
      ItemKind.grammar || ItemKind.particle => 'Say the whole sentence',
      ItemKind.word => 'Say the word',
      ItemKind.conjugation =>
        'Say the ${conjugationFormLabel(_conjugationForm(item))}',
      ItemKind.pair => probe.id == sayCardId(kPairToIntransitive)
          ? 'Say its intransitive partner'
          : 'Say its transitive partner',
      ItemKind.tableRow => 'Say the reading',
    };

/// The scored say card every kind has ([kSayCardTemplate], D3, D18). The card shows the prompt
/// only, never the answer (PIN-12): a sentence's prompt and its [english], a word's picture
/// and meaning, a verb under the form's name, the other side of a pair, or a table cell's
/// number and counter. The learner says the answer, and [PronunciationService] scores it by
/// sound against the probe's hiragana (PIN-2). The grade comes from [gradeSpokenAnswer]:
/// correct is clear, close is hinted and marked `spokenClose` (PIN-10), wrong is wrong, and an
/// unverified check is unscored at once, with no Got it or Missed it (D10): a failed Azure
/// call, a failed sign-in or silence earns nothing and is never a miss, and the Review
/// session asks the item again in another format the same day (plan 2026-11-30, Task 9).
/// Skip is unscored. The answer shows only after a scored answer, so an unscored card that
/// comes back later in the section still hides it. Once answered, a check that kept a
/// recording offers [kPlayRecordingLabel], so the learner hears themselves (Learning rule 6).
/// The draft is never on the Say-it track: the host writes the session's source.
///
/// Where the browser cannot record (plan 2026-11-19, Task 9, PIN-6) the card shows the
/// type-it form instead, and its answer goes on [sayCardTypedProbe], never on the say card.
/// Where that probe is a type-it card, a match from `checkTypedAnswer` is clear. Any other
/// typed answer (a kana mismatch, or one the matcher cannot judge) asks Got it, self, or
/// Missed it, wrong (operator ruling 2026-11-21): the say card's answer is the whole sentence
/// without the twin's accepted forms, so a typo or an accepted form never resets the clears.
/// Where the probe is not a type-it card the answer is unscored. Skip is unscored on it.
class SayCardProbe extends StatefulWidget {
  const SayCardProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.pronunciation,
    required this.onAnswer,
    this.english,
    this.picture,
    this.speech,
  });

  /// Says whether the browser can record. Null uses [SpeechService.instance].
  final SpeechService? speech;

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;

  /// Scores the answer by sound (Azure). The host owns it and disposes it.
  final PronunciationService pronunciation;
  final ProbeAnswered onAnswer;

  /// The sentence's English, shown with its prompt; null shows none.
  final String? english;

  /// A word's picture file, shown from the course cache; null shows none. See [wordPicture].
  final String? picture;

  @override
  State<SayCardProbe> createState() => _SayCardProbeState();
}

class _SayCardProbeState extends State<SayCardProbe>
    with _SpeechGate<SayCardProbe> {
  @override
  SpeechService? get speechSeam => widget.speech;

  bool _checking = false;
  int _token = 0;
  Grade? _grade;
  bool _spokenClose = false;
  bool _notScored = false;

  /// The check kept a recording the learner can play back (Learning rule 6).
  bool _recorded = false;

  // The type-it form, where the browser cannot record.
  final TextEditingController _typed = TextEditingController();
  bool _empty = false;

  /// A typed answer the matcher did not match, waiting for Got it or Missed it.
  String? _typedUnjudged;

  /// True when [_typedUnjudged] is plain kana that differs from the answer, false when the
  /// matcher could not judge it at all (kanji, romaji).
  bool _typedMismatch = false;

  /// What the learner typed, once a typed answer went out.
  String? _given;

  @override
  void dispose() {
    _token++;
    if (_checking) unawaited(widget.pronunciation.cancel());
    _typed.dispose();
    super.dispose();
  }

  /// The type-it card the typed answer goes on, or null when there is none.
  ProbeDef? get _typedProbe {
    final p = sayCardTypedProbe(widget.item, widget.probe);
    return p != null && modeOfTemplate(p.template) == ProbeMode.typed
        ? p
        : null;
  }

  /// Writes a typed answer on the twin, never on the say card: graded where the twin is a
  /// type-it card, else unscored. [outcome] null is Skip.
  void _reportTyped(Outcome? outcome, {bool selfOverride = false}) {
    _token++;
    final typedProbe = _typedProbe;
    final target = typedProbe ??
        sayCardTypedProbe(widget.item, widget.probe) ??
        widget.probe;
    final grade = outcome == null || typedProbe == null
        ? Grade.unscored
        : gradeAnswer(
            outcome: outcome, selfGraded: false, selfOverride: selfOverride);
    final answerShown = _typedUnjudged != null;
    setState(() {
      _grade = grade;
      _given = outcome == null ? null : _typed.text.trim();
      _typedUnjudged = null;
      _empty = false;
    });
    widget.onAnswer(_draft(widget.item, target, grade,
        selfGraded: false, answerShown: answerShown));
  }

  /// Only a match is scored by the matcher (operator ruling 2026-11-21). The say card's answer
  /// is the whole sentence and carries none of the twin's accepted forms, so a kana mismatch
  /// (a typo, or a form the twin accepts) asks Got it or Missed it, as an unjudged answer does,
  /// and never writes wrong on the twin by itself. Where the twin is not a type-it card,
  /// neither mark scores, so a kana mismatch or an unjudged answer goes out unscored at once
  /// with the answer hidden, as an unscored card that comes back later must hide it.
  void _check() {
    if (_grade != null || _typedUnjudged != null) return;
    switch (checkTypedAnswer(_typed.text, {'answer': widget.probe.answer})) {
      case TypedVerdict.empty:
        setState(() => _empty = true);
      case TypedVerdict.right:
        _reportTyped(Outcome.right);
      case TypedVerdict.wrong || TypedVerdict.selfCheck
          when _typedProbe == null:
        _reportTyped(Outcome.wrong);
      case TypedVerdict.wrong:
        setState(() {
          _typedUnjudged = _typed.text;
          _typedMismatch = true;
          _empty = false;
        });
      case TypedVerdict.selfCheck:
        setState(() {
          _typedUnjudged = _typed.text;
          _typedMismatch = false;
          _empty = false;
        });
    }
  }

  void _mark(bool gotIt) =>
      _reportTyped(gotIt ? Outcome.none : Outcome.wrong, selfOverride: gotIt);

  void _report(Grade grade, {bool spokenClose = false}) {
    _token++;
    setState(() {
      _grade = grade;
      _spokenClose = spokenClose;
    });
    widget.onAnswer(_draft(widget.item, widget.probe, grade,
        selfGraded: false, spokenClose: spokenClose));
  }

  Future<void> _say() async {
    if (_checking || _grade != null) return;
    if (!speechKnown || typeOnly) return;
    final token = ++_token;
    setState(() => _checking = true);
    try {
      final r = await widget.pronunciation.check(widget.probe.answer);
      if (!mounted || token != _token) return;
      setState(() => _checking = false);
      final g = gradeSpokenAnswer(r.verdict);
      _notScored = g.grade == Grade.unscored;
      _recorded = widget.pronunciation.lastRecording != null;
      _report(g.grade, spokenClose: g.spokenClose);
    } catch (e, s) {
      // As the word card: the failure goes the recorder's way (S4), and no draft is written.
      reportCaught(e, s,
          reason: 'while scoring ${widget.item.id} ${widget.probe.id}');
    } finally {
      if (mounted && token == _token && _checking) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final g = _grade;
    final scored = g != null && g != Grade.unscored;
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      if (widget.picture != null) _itemPicture(t, widget.picture!),
      // Every sayCardInstruction branch starts with 'Say ', so the type-it form swaps that verb.
      _label(
          t,
          typeOnly
              ? sayCardInstruction(widget.item, widget.probe)
                  .replaceFirst('Say ', 'Type ')
              : sayCardInstruction(widget.item, widget.probe)),
      _prompt(t, widget.probe.text),
      if (widget.english != null) _quiet(t, widget.english!),
      if (typeOnly) ..._typeIt(t, g),
      if (g == null && !typeOnly)
        Row(children: [
          Expanded(
              child: _button(t, _checking ? 'Listening' : 'Say it',
                  _checking || !speechKnown ? null : _say,
                  primary: true)),
          const SizedBox(width: 10),
          Expanded(
              child: _button(
                  t, 'Skip', _checking ? null : () => _report(Grade.unscored))),
        ]),
      if (_checking) _bars(widget.pronunciation),
      if (_notScored) _quiet(t, kSpokenUnscoredLine),
      if (scored) _answerLine(t, widget.probe.answer),
      if (g != null) _verdict(t, g, spokenClose: _spokenClose),
      if (g != null && _recorded)
        _quietButton(t, kPlayRecordingLabel,
            () => unawaited(widget.pronunciation.playRecording())),
    ]);
  }

  /// The type-it form in place of Say it, and what was typed once it went out.
  List<Widget> _typeIt(QuietRoomTokens t, Grade? g) => [
        if (g == null && _typedUnjudged == null) ...[
          _quiet(t, typeItLine(_support)!),
          TextField(
            controller: _typed,
            decoration: const InputDecoration(hintText: 'Type in hiragana'),
            onSubmitted: (_) => _check(),
          ),
          if (_empty) _quiet(t, 'Type an answer first.'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _button(t, 'Check', _check, primary: true)),
            const SizedBox(width: 10),
            Expanded(child: _button(t, 'Skip', () => _reportTyped(null))),
          ]),
        ],
        if (_typedUnjudged != null) ...[
          _quiet(
              t,
              _typedMismatch
                  ? 'You typed: $_typedUnjudged. It differs from this answer. Compare them.'
                  : 'You typed: $_typedUnjudged. This could not be checked.'),
          _answerLine(t, widget.probe.answer),
          _marks(t, miss: 'Missed it', got: 'Got it', onMark: _mark),
        ],
        // The answer line below shows only after a scored answer, as after a spoken one, so
        // an unscored card that comes back later still hides it.
        if (g != null && (_given ?? '').isNotEmpty)
          _quiet(t, 'You typed: ${_given!}'),
      ];
}

// --- the spoken sentence (Say-it) ----------------------------------------------

/// A grammar example said aloud and scored by [PronunciationService], on the Say-it track: it
/// is written with `sayIt`, so it never counts toward Mastered (D4). Correct is clear,
/// close is hinted, wrong is wrong. An unverified check asks the learner: Got it is self,
/// Missed it is unscored, because unverified is never wrong. Skip is unscored.
///
/// [sentence] is the one form the learner says and the scorer hears. The catalog joins some
/// examples with ／ (いこう／たべよう／しよう／こよう), and the scorer takes one sentence, so the
/// caller passes one form, as the speak drill splits them. Null uses the probe's answer.
///
/// Where the browser cannot record (plan 2026-11-19, Task 9, PIN-6) the card shows the
/// type-it form: Check says whether the typed sentence matches, and the typed sentence goes
/// out unscored, as Skip, so it credits nothing.
class SayItProbe extends StatefulWidget {
  const SayItProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.pronunciation,
    required this.onAnswer,
    this.sentence,
    this.speech,
  });

  /// Says whether the browser can record. Null uses [SpeechService.instance].
  final SpeechService? speech;

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final PronunciationService pronunciation;
  final ProbeAnswered onAnswer;

  /// The one sentence shown and scored; null uses [ProbeDef.answer].
  final String? sentence;

  String get _sentence => sentence ?? probe.answer;

  @override
  State<SayItProbe> createState() => _SayItProbeState();
}

class _SayItProbeState extends State<SayItProbe> with _SpeechGate<SayItProbe> {
  @override
  SpeechService? get speechSeam => widget.speech;

  bool _checking = false;
  bool _unverified = false;
  int _token = 0;
  Grade? _grade;

  // The type-it form, where the browser cannot record.
  final TextEditingController _typed = TextEditingController();
  bool _empty = false;

  /// The typed check's verdict, shown once the unscored draft went out.
  TypedVerdict? _typedVerdict;

  @override
  void dispose() {
    _token++;
    if (_checking) unawaited(widget.pronunciation.cancel());
    _typed.dispose();
    super.dispose();
  }

  /// Checks the typed sentence and hands on an unscored draft: typing is not saying it.
  void _check() {
    if (_grade != null) return;
    final v = checkTypedAnswer(_typed.text, {'answer': widget._sentence});
    if (v == TypedVerdict.empty) {
      setState(() => _empty = true);
      return;
    }
    setState(() => _typedVerdict = v);
    _report(Grade.unscored);
  }

  void _report(Grade grade) {
    _token++;
    setState(() {
      _grade = grade;
      _unverified = false;
    });
    // The sentence said is on screen the whole time.
    widget.onAnswer(_draft(widget.item, widget.probe, grade,
        sayIt: true, selfGraded: false, answerShown: true));
  }

  Future<void> _say() async {
    if (_checking || _grade != null || _unverified) return;
    if (!speechKnown || typeOnly) return;
    final token = ++_token;
    setState(() => _checking = true);
    final r = await widget.pronunciation.check(widget._sentence);
    if (!mounted || token != _token) return;
    setState(() => _checking = false);
    switch (r.verdict) {
      case Judgement.correct:
        _report(gradeAnswer(outcome: Outcome.right, selfGraded: false));
      case Judgement.close:
        _report(gradeAnswer(outcome: Outcome.close, selfGraded: false));
      case Judgement.wrong:
        _report(gradeAnswer(outcome: Outcome.wrong, selfGraded: false));
      case Judgement.unverified:
        setState(() => _unverified = true);
    }
  }

  void _mark(bool gotIt) => _report(gradeAnswer(
      outcome: Outcome.none, selfGraded: false, selfOverride: gotIt));

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final open = _grade == null && !_unverified;
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      _label(t, typeOnly ? 'Type the sentence' : 'Say the sentence'),
      _prompt(t, widget.sentence ?? widget.probe.text),
      if (open && typeOnly) ...[
        _quiet(t, typeItLine(_support)!),
        TextField(
          controller: _typed,
          decoration: const InputDecoration(hintText: 'Type in hiragana'),
          onSubmitted: (_) => _check(),
        ),
        if (_empty) _quiet(t, 'Type an answer first.'),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _button(t, 'Check', _check, primary: true)),
          const SizedBox(width: 10),
          Expanded(child: _button(t, 'Skip', () => _report(Grade.unscored))),
        ]),
      ],
      if (_typedVerdict != null)
        _quiet(
            t,
            switch (_typedVerdict!) {
              TypedVerdict.right => 'Typed right.',
              TypedVerdict.wrong => 'Not quite. Compare it with the sentence.',
              _ => 'This could not be checked. Compare it with the sentence.',
            }),
      if (open && !typeOnly)
        Row(children: [
          Expanded(
              child: _button(t, _checking ? 'Listening' : 'Say it',
                  _checking || !speechKnown ? null : _say,
                  primary: true)),
          const SizedBox(width: 10),
          Expanded(
              child: _button(
                  t, 'Skip', _checking ? null : () => _report(Grade.unscored))),
        ]),
      if (_checking) _bars(widget.pronunciation),
      if (_unverified) ...[
        _quiet(t, 'This could not be scored. How did it go?'),
        _marks(t, miss: 'Missed it', got: 'Got it', onMark: _mark),
      ],
      if (_grade != null) _verdict(t, _grade!),
    ]);
  }
}

// --- teach card and hear card (plan 2026-11-30, Task 7) -----------------------------------------

/// Says Japanese text aloud; returns null on success or a message saying why not. The app
/// passes `SpeechService.instance.speak`; a test passes a fake.
typedef SpeakText = Future<String?> Function(String text);

/// The teach card's controls and lines.
const String kTeachLabel = 'New to you';
const String kTeachPlay = 'Play';
const String kTeachSpeak = 'Speak';
const String kTeachSpeakLine = 'Say it aloud. This card is never scored.';
const String kTeachContinue = 'Continue';

/// The hear card's controls.
const String kHearLabel = 'Listen, then choose the meaning';
const String kHearPlay = 'Play';

/// What a teach card shows (plan 2026-11-30, Task 7): the item, its picture (a word's), its
/// meaning, what Play says, one example sentence and, for a grammar pattern, its grammar
/// point (the form and what it means). A field the lesson data lacks is null and not shown.
class TeachContent {
  const TeachContent({
    required this.title,
    required this.audio,
    this.meaning,
    this.picture,
    this.exampleJp,
    this.exampleEn,
    this.grammarForm,
    this.grammarExplain,
  });

  /// The item: a word's hiragana, a pattern, a particle, a form, a pair or a table row.
  final String title;

  /// What Play says: the item, or for a pattern or a particle its example sentence.
  final String audio;
  final String? meaning;
  final String? picture;
  final String? exampleJp;
  final String? exampleEn;
  final String? grammarForm;
  final String? grammarExplain;
}

List<Map<String, dynamic>> _mapsOf(Object? list) => [
      for (final x in (list as List? ?? const []))
        if (x is Map) Map<String, dynamic>.from(x)
    ];

String? _textOf(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

/// The first example in [grammar] (a grammar example, then a particle example) with a
/// phrase that starts with [kana], so the sentence holds the word, not a longer word that
/// contains it by chance. A word of one hiragana gets none: too many phrases start with it.
(String, String?)? _wordExample(String kana, Map<String, dynamic> grammar) {
  if (kana.characters.length < 2) return null;
  bool holds(String jp) =>
      jp.split(RegExp(r'[\s　、。]+')).any((phrase) => phrase.startsWith(kana));
  for (final lesson in _mapsOf(grammar['grammar'])) {
    for (final point in _mapsOf(lesson['points'])) {
      for (final ex in _mapsOf(point['examples'])) {
        final jp = _textOf(ex['jp']);
        if (jp != null && holds(jp)) return (jp, _textOf(ex['en']));
      }
    }
  }
  for (final p in _mapsOf(grammar['particles'])) {
    final jp = _textOf(p['example']);
    if (jp != null && holds(jp)) return (jp, _textOf(p['example_en']));
  }
  return null;
}

/// The teach card of [item] over the decoded `jp_grammar.json` [grammar]. An empty
/// [grammar] still gives the item, its meaning where the catalog holds it, and what Play
/// says.
TeachContent teachContentOf(ItemDef item, Map<String, dynamic> grammar) {
  final first = item.scoredProbes.firstOrNull;
  switch (item.kind) {
    case ItemKind.word:
      final meaning =
          item.probes.where((p) => p.template == 'card').firstOrNull?.text;
      final ex = _wordExample(item.title, grammar);
      return TeachContent(
        title: item.title,
        audio: item.title,
        meaning: _textOf(meaning),
        picture: wordPicture(item.id),
        exampleJp: ex?.$1,
        exampleEn: ex?.$2,
      );
    case ItemKind.grammar:
      Map<String, dynamic>? point;
      for (final lesson in _mapsOf(grammar['grammar'])) {
        for (final p in _mapsOf(lesson['points'])) {
          if (p['id'] == item.id) point = p;
        }
      }
      final ex = _mapsOf(point?['examples']).firstOrNull;
      final jp = _textOf(ex?['jp']) ?? _textOf(point?['example']);
      return TeachContent(
        title: itemHeading(item),
        audio: jp ?? item.title,
        meaning: _textOf(point?['goal']),
        exampleJp: jp,
        exampleEn: _textOf(ex?['en']),
        grammarForm: _textOf(point?['form']),
        grammarExplain: _textOf(point?['explain']),
      );
    case ItemKind.particle:
      final p = _mapsOf(grammar['particles'])
          .where((x) => x['id'] == item.id)
          .firstOrNull;
      final jp = _textOf(p?['example']);
      return TeachContent(
        title: item.title,
        audio: jp ?? item.title,
        meaning: _textOf(p?['meaning']),
        exampleJp: jp,
        exampleEn: _textOf(p?['example_en']),
      );
    case ItemKind.conjugation:
      return TeachContent(
        title: conjugationFormLabel(_conjugationForm(item)),
        audio: first?.answer ?? item.title,
        exampleJp: first == null ? null : '${first.text} → ${first.answer}',
      );
    case ItemKind.pair:
      return TeachContent(
        title: item.title,
        audio: item.title.replaceAll(' / ', '、'),
        meaning: 'A verb pair: intransitive / transitive',
      );
    case ItemKind.tableRow:
      return TeachContent(
        title: item.title,
        audio: first?.answer ?? item.title,
        exampleJp: first == null ? null : '${first.text} → ${first.answer}',
      );
  }
}

/// The teach card (plan 2026-11-30, Task 7): the first card of an item not on a studied
/// lesson. It shows [content] on its own, with no question, and Play says it. Speak asks the
/// learner to say it aloud and never grades. The card has no answer to hand on: it earns
/// nothing and is never a miss. Continue hands on to the host once, which then asks a pick.
class TeachCard extends StatefulWidget {
  const TeachCard({
    super.key,
    required this.item,
    required this.content,
    required this.onDone,
    this.speak,
  });

  final ItemDef item;
  final TeachContent content;
  final VoidCallback onDone;

  /// Says the audio; null uses `SpeechService.instance.speak`.
  final SpeakText? speak;

  @override
  State<TeachCard> createState() => _TeachCardState();
}

class _TeachCardState extends State<TeachCard> {
  bool _spoke = false;
  bool _done = false;
  String? _audioError;

  Future<void> _play() async {
    final speak = widget.speak ?? SpeechService.instance.speak;
    final err = await speak(widget.content.audio.replaceAll('／', '、'));
    if (mounted) setState(() => _audioError = err);
  }

  void _continue() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final c = widget.content;
    return Padding(
      padding: const EdgeInsets.all(QuietRoomMetrics.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _label(t, kTeachLabel),
          if (c.picture != null) _itemPicture(t, c.picture!),
          _prompt(t, c.title),
          if (c.meaning != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(c.meaning!, style: qrText(t, size: 17, color: t.ink)),
            ),
          if (c.grammarForm != null || c.grammarExplain != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.grammarForm != null)
                    Text(c.grammarForm!,
                        style: qrText(t,
                            size: 15,
                            weight: FontWeight.w600,
                            color: t.inkStrong)),
                  if (c.grammarExplain != null)
                    Text(c.grammarExplain!,
                        style: qrText(t, size: 14.5, color: t.ink)),
                ],
              ),
            ),
          if (c.exampleJp != null) ...[
            Text(c.exampleJp!, style: qrText(t, size: 16, color: t.inkStrong)),
            if (c.exampleEn != null) _quiet(t, c.exampleEn!),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 8, children: [
            _button(t, kTeachPlay, _play),
            _button(t, kTeachSpeak, () => setState(() => _spoke = true)),
          ]),
          if (_spoke) _quiet(t, kTeachSpeakLine),
          if (_audioError != null) _quiet(t, _audioError!),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _button(t, kTeachContinue, _continue, primary: true),
          ),
        ],
      ),
    );
  }
}

/// The hear card ([kHearTemplate], plan 2026-11-30, Task 7): Play says the word, and the
/// learner picks its meaning from the probe's English options. 🚨 The card shows no
/// Japanese text, before or after the answer: the probe's `text` is only what Play says. The
/// right meaning is clear and any other is wrong; after a wrong the card shows the pick and
/// the right meaning, in English.
class HearProbe extends StatefulWidget {
  const HearProbe({
    super.key,
    required this.item,
    required this.probe,
    required this.state,
    required this.onAnswer,
    this.speak,
  });

  final ItemDef item;
  final ProbeDef probe;
  final MasteryState state;
  final ProbeAnswered onAnswer;

  /// Says the word; null uses `SpeechService.instance.speak`.
  final SpeakText? speak;

  @override
  State<HearProbe> createState() => _HearProbeState();
}

class _HearProbeState extends State<HearProbe> {
  String? _picked;
  Grade? _grade;
  String? _audioError;

  Future<void> _play() async {
    final speak = widget.speak ?? SpeechService.instance.speak;
    final err = await speak(widget.probe.text);
    if (mounted) setState(() => _audioError = err);
  }

  void _pick(String option) {
    if (_picked != null) return;
    final grade = gradeAnswer(
        outcome: option == widget.probe.answer ? Outcome.right : Outcome.wrong,
        selfGraded: false);
    setState(() {
      _picked = option;
      _grade = grade;
    });
    widget.onAnswer(_draft(widget.item, widget.probe, grade));
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return _ProbeFrame(item: widget.item, state: widget.state, children: [
      _label(t, kHearLabel),
      _button(t, kHearPlay, _play, primary: _picked == null),
      if (_audioError != null) _quiet(t, _audioError!),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in widget.probe.options)
          _button(t, o, _picked == null ? () => _pick(o) : null,
              primary: _picked != null && o == widget.probe.answer),
      ]),
      if (_grade != null) _verdict(t, _grade!),
      if (_grade == Grade.wrong) ...[
        _quiet(t, 'Your answer: ${_picked!}'),
        _quiet(t, 'It means: ${widget.probe.answer}'),
      ],
    ]);
  }
}

// --- Look at the sheet (plan 2026-11-06, Task 2, D21; plan 2026-11-30, Task 8) -------------

/// The quiet link on every unanswered card in the Review session and in Practice now. It
/// opens the item's lesson sheet with the item marked; Back returns to the same card.
const String kReviewTheLesson = 'Look at the sheet';

/// The mark a card carries once its lesson was opened before the answer.
const String kLessonReviewed = 'Lesson reviewed';

/// The lesson a card's link names: its [lessonLabel] for an item a course lesson teaches (第N課,
/// or "Starter lesson K" for a starter lesson), else the title of
/// the screen the kind opens on, as the drills screen shows it; an untaught particle opens
/// its topic page, whose title is the topic's own, so its link says Particles. The name is
/// never the item's title, which may be the card's answer.
String reviewLessonName(ItemDef item) {
  final lesson = item.lesson;
  return switch (item.kind) {
    ItemKind.conjugation => 'Conjugation',
    ItemKind.pair => 'Verb pairs',
    ItemKind.tableRow => 'Numbers and counters',
    ItemKind.particle when lesson == null => 'Particles',
    ItemKind.grammar when lesson == null => 'Grammar',
    ItemKind.word when lesson == null => 'Words',
    _ => lessonLabel(lesson!),
  };
}

/// Whether [item]'s title spells one of its cards' answers: a word's reading, a particle or a
/// pair's two verbs. Checked against the item's own probes, so the catalog decides, not the
/// kind. A grammar point never reaches this check: [reviewLessonDetail] names its lesson alone.
bool reviewLessonTitleIsAnAnswer(ItemDef item) => item.probes
    .any((p) => p.answer.isNotEmpty && item.title.contains(p.answer));

/// The line under the link: the lesson, and the idea for a conjugation or a table row,
/// "Conjugation · te, group 1". The line is on screen before the answer and costs nothing
/// (PIN-5 charges the review, not the link), so it drops the idea when the title spells a
/// card's answer: "第30課" for a word. A grammar point shows its lesson alone, "第27課",
/// because many patterns hold a practice answer in a form no substring check catches
/// (ASK-1, operator-ruled 2026-11-06).
String reviewLessonDetail(ItemDef item) {
  final name = reviewLessonName(item);
  if (item.kind == ItemKind.grammar) return name;
  return reviewLessonTitleIsAnAnswer(item) ? name : '$name · ${item.title}';
}

/// The draft [d] after "Look at the sheet" before the answer (plan 2026-11-30, Task 8,
/// Learning rule 4): every grade is marked [DrillAnswer.lookedAtLesson], which is help, so the
/// answer earns nothing and is never a miss (`creditOf`): a wrong after the look is no miss.
/// A clear is written hinted, so its card says "Right with a hint" rather than Clear; the hint
/// level stays the ladder's own, because the look is its own mark, not a hint rung. A spoken
/// close loses its close mark: the look was help too. Every other field is kept. The host
/// applies it in its answer handler; a look after the answer never reaches it.
DrillAnswer afterLessonReview(DrillAnswer d) => DrillAnswer(
      itemId: d.itemId,
      probeId: d.probeId,
      template: d.template,
      grade: d.grade == Grade.clear ? Grade.hinted : d.grade,
      production: d.production,
      selfGraded: d.selfGraded,
      hintLevel: d.hintLevel,
      revealed: d.revealed,
      sayIt: d.sayIt,
      answerShown: d.answerShown,
      atUtc: d.atUtc,
      lookedAtLesson: true,
    );

/// "Look at the sheet" over the lesson name ([reviewLessonDetail]), quiet under the card, and
/// the "Lesson reviewed" mark once [reviewed]. The tap opens the lesson; the host owns the
/// navigation.
class ReviewLessonLink extends StatelessWidget {
  const ReviewLessonLink({
    super.key,
    required this.item,
    required this.onTap,
    this.reviewed = false,
  });

  final ItemDef item;
  final VoidCallback onTap;
  final bool reviewed;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: QuietRoomMetrics.space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(kReviewTheLesson,
                        style: qrText(t,
                            size: 14,
                            weight: FontWeight.w600,
                            color: t.brand600)),
                    Text(reviewLessonDetail(item),
                        style: qrText(t, size: 13, color: t.inkMuted)),
                  ],
                ),
              ),
            ),
          ),
          if (reviewed)
            Text(kLessonReviewed,
                style: qrText(t,
                    size: 13, weight: FontWeight.w600, color: t.inkMuted)),
        ],
      ),
    );
  }
}

/// The listening animation while a spoken card listens (#180): the speaking drill's
/// [ListeningBars], fed by the service's live sound level. It stays flat while Azure scores.
/// Beside it, Stop shows while the microphone is open (#423): it ends the listen at once and
/// the card's check scores what was heard, so a noisy room never holds the card to the cap.
Widget _bars(PronunciationService pronunciation) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        Expanded(child: ListeningBars(level: pronunciation.level)),
        ValueListenableBuilder<bool>(
          valueListenable: pronunciation.listening,
          builder: (context, open, _) => open
              ? Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: QrSecondaryButton(
                      label: 'Stop',
                      onPressed: () =>
                          unawaited(pronunciation.stopListening())),
                )
              : const SizedBox.shrink(),
        ),
      ]),
    );
