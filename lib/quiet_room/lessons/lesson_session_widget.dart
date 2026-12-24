// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The lesson session: one run of a lesson's tries (plan 2026-12-16-lessons-and-learning-tree,
// Task 8, D3, D4, D7, D9, D17, PIN-3, PIN-7).
//
// * The tries run in the lesson's order (lesson_builder.dart): new card, pick the meaning,
//   hear and pick, build with tiles, fill the key, say it, pick the marked cell, role-play,
//   the rule card, and pick the reading and pick the correction (contract v2, plan
//   2026-12-16-sheet-upload-and-extraction, Task 15, D13), each with its own heading and no
//   voice. No avatars, no match pairs, no odd one out (PIN-7).
// * After each answer the answer sheet shows right or wrong, the right answer and the gain:
//   the fold's step that counts (`countedProgressOf`, item_detail_widget.dart), or a line
//   that says why nothing grew (lesson_tries.dart, [LessonGain]). A right answer in a format
//   already full adds no tick, as on the item page and the daily practice (#486).
// * The rule card is one tap away on every try (rule_card.dart). Opening it before an answer
//   voids that try's tick: the answer logs as help (`Attempt.lookedAtLesson`), which earns
//   nothing and is never a miss. A right answer after it logs hinted, as
//   `afterLessonReview` writes a look at the sheet. A rule opened while an answer is
//   being written changes nothing. A later lesson of a split pattern reads that pattern's
//   rule card from the sheet's lesson that holds it (`ruleCardsOf`, #568).
// * Check on an empty fill-the-key field logs nothing and asks for an answer.
// * A wrong answer returns once in the misses round at the end (`withMissesRound`).
// * After an answer, each picture shows its word and meaning, so look-alike pictures teach
//   the difference (D9).
// * Each picture choice is a button for a screen reader. Before the answer its label names
//   only its place ("Picture 1 of 4"), so the label gives no answer away. After the answer
//   it adds the word and meaning the picture shows (plan 2026-12-16-sheet-upload-and-
//   extraction, Task 9, #484).
// * After an answer, the answer sheet and Next scroll into view, so a small phone shows them
//   without a manual scroll. With reduced motion the scroll jumps (Task 9, #485, PIN-11).
// * Each card shows the quiet "Discuss with Mari" toggle for its item ([DiscussToggle]), as
//   the practice cards do (plan 2026-12-19-navigation-and-journeys, Task 7). A mark logs no
//   attempt.
// * Each voice carries its role label (D17), and plays through the existing speech path.
// * A say try and a You role-play line are self-graded: Got it logs `Grade.self`, as the say
//   card does, so it earns no Say tick. This plan scores no speech in a lesson.
// * A first run logs every answer as `Source.lesson`, and its end writes the `lesson_done`
//   event (PIN-4). A lesson some device already finished is a repeat: its answers log as
//   `Source.lessonRepeat`, which changes nothing, and it writes no second `lesson_done`.
//
// The first run ends when its last answerable try is answered, the misses round included
// (pathways rule 4, D4). That answer writes lesson_done, so a learner who leaves from its
// answer sheet, or from a rule card that follows it, has finished (operator ruling
// 2026-12-18). Finish then waits for that write and writes no second event. A run with no
// answerable try writes lesson_done on the Finish tap.
//
// A write that fails is reported (S4) and the sheet says the answer was not saved
// (`kAnswerNotSaved`). The tree panel (Task 9) and the lesson end (Task 10) read the run
// through [LessonSessionWidget.onTry], [LessonSessionWidget.onAnswered] and
// [LessonSessionWidget.onFinished].

import 'dart:async';

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '../../components/pages/quiet_room_grammar/jp_study_kit.dart'
    show qrText;
import '../../components/pages/quiet_room_mastery/attempt.dart';
import '../../components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussToggle;
import '../../components/pages/quiet_room_mastery/drill_recorder.dart'
    show kAnswerNotSaved;
import '../../components/pages/quiet_room_mastery/fsrs.dart';
import '../../components/pages/quiet_room_mastery/item_detail_widget.dart'
    show countedProgressOf;
import '../../components/pages/quiet_room_mastery/jp_store.dart';
import '../../components/pages/quiet_room_mastery/local_day.dart';
import '../../components/pages/quiet_room_mastery/mastery_rule.dart';
import '../../components/pages/quiet_room_mastery/probe_widgets.dart'
    show SpeakText;
import '../../components/pages/quiet_room_mastery/right_answer.dart'
    show ProgressGainLine;
import '../../components/pages/quiet_room_mastery/scheduler.dart';
import '../../components/pages/quiet_room_practice/speech_service.dart'
    show SpeechService;
import '../lesson_catalog.dart' show coursePicture;
import '../report_caught.dart';
import 'lesson_builder.dart' show withMissesRound;
import 'lesson_model.dart';
import 'lesson_tries.dart';
import 'rule_card.dart';

/// Builds the picture of a course file, such as `L02_00.webp`.
typedef LessonPictureBuilder = Widget Function(
    BuildContext context, String file);

/// The answer sheet's heading after a right answer.
const String kLessonRight = 'Right';

/// The answer sheet's heading after a wrong answer.
const String kLessonWrong = 'Not quite';

/// The label of the misses round.
const String kMissesRound = 'Misses round';

/// The line of the try before the misses round starts.
const String kMissesRoundStarts = 'Now the ones you missed, once more.';

/// The line under an empty fill-the-key field after Check. The typed probes show the same
/// words (probe_widgets.dart).
const String kTypeAnswerFirst = 'Type an answer first.';

/// The heading of a pick the reading try (contract v2, D13).
const String kPickReadingHeading = 'Pick the reading.';

/// The heading of a pick the correction try (contract v2, D13).
const String kPickCorrectionHeading = 'Pick the right sentence.';

/// The line of a lesson whose start could not be read.
const String kLessonNotStarted = 'This lesson could not start.';

/// The line of a first run whose end did not reach the study record.
const String kLessonEndNotSaved = 'The end of this lesson was not saved.';

/// The key of pool tile [i]. A tile whose text an earlier tile shares adds its occurrence
/// number, so equal tiles in one sentence never share a key. The first occurrence keeps the
/// bare `tile <text>` key.
String poolTileKey(List<String> tiles, int i) {
  final n = tiles.take(i).where((x) => x == tiles[i]).length;
  return n == 0 ? 'tile ${tiles[i]}' : 'tile ${tiles[i]} #$n';
}

/// One answered try, as the session hands it to [LessonSessionWidget.onAnswered].
class LessonAnswered {
  const LessonAnswered({
    required this.lessonTry,
    required this.right,
    required this.gain,
    required this.attempt,
  });

  final LessonTry lessonTry;
  final bool right;
  final LessonGain gain;

  /// The attempt as logged; null when the write failed.
  final Attempt? attempt;
}

/// One finished run, as the session hands it to [LessonSessionWidget.onFinished].
class LessonRun {
  const LessonRun({
    required this.lesson,
    required this.repeat,
    required this.answers,
    required this.doneSaved,
  });

  final Lesson lesson;

  /// Whether the run was a repeat.
  final bool repeat;

  /// Every answer of the run, in order, the misses round included.
  final List<LessonAnswered> answers;

  /// Whether the `lesson_done` event reached the record. Always false for a repeat, which
  /// writes none.
  final bool doneSaved;
}

/// One run of [lesson]'s tries.
class LessonSessionWidget extends StatefulWidget {
  const LessonSessionWidget({
    super.key,
    required this.lesson,
    required this.store,
    required this.lookup,
    required this.clock,
    this.sheet,
    this.scheduler = const FsrsScheduler(),
    this.speak,
    this.picture,
    this.sessionId,
    this.onTry,
    this.onAnswered,
    this.onFinished,
  });

  final Lesson lesson;
  final JpStore store;

  /// The catalog's items, for the fold. An item it does not know keeps no mastery state, and
  /// its gain is read off its credits.
  final ItemLookup lookup;
  final Clock clock;

  /// The lesson's sheet, so a choice picture from another lesson of the sheet shows its word,
  /// and a later lesson of a split pattern shows that pattern's rule card.
  final LessonSheet? sheet;
  final Scheduler scheduler;

  /// Says Japanese text; null uses `SpeechService.instance.speak`.
  final SpeakText? speak;

  /// Builds a course picture; null reads it from the account's course ([coursePicture]).
  final LessonPictureBuilder? picture;

  /// Null makes an id from the lesson and the start time.
  final String? sessionId;

  /// Called when a try comes on screen.
  final ValueChanged<LessonTry>? onTry;

  /// Called after each answer reaches the record or fails to.
  final ValueChanged<LessonAnswered>? onAnswered;

  /// Called once, when the learner taps Finish past the run's last try and the
  /// lesson_done write has ended. A learner who leaves before Finish gets no call, though
  /// the lesson is already done once its last answerable try is answered. Null shows the
  /// session's own end line.
  final ValueChanged<LessonRun>? onFinished;

  @override
  State<LessonSessionWidget> createState() => _LessonSessionWidgetState();
}

class _LessonSessionWidgetState extends State<LessonSessionWidget> {
  late final String _sessionId = widget.sessionId ??
      'lesson-${widget.lesson.id}-${widget.clock.now().toUtc().microsecondsSinceEpoch}';
  late final Map<String, LessonItem> _pictures = picturesOf([
    for (final l in widget.sheet?.lessons ?? const <Lesson>[]) ...l.items,
    ...widget.lesson.items,
  ]);

  final TextEditingController _typed = TextEditingController();

  /// The answer sheet and Next, which scroll into view after an answer (#485).
  final GlobalKey _afterAnswer = GlobalKey();

  /// Null while the session reads whether the lesson is a repeat.
  bool? _repeat;
  bool _startFailed = false;

  late List<LessonTry> _run = widget.lesson.tries;
  int _index = 0;
  bool _missesAdded = false;
  final List<LessonTry> _missed = [];
  final List<LessonAnswered> _answers = [];

  // The state of the try on screen.
  bool _ruleOpened = false;
  bool _revealed = false;
  bool _saving = false;
  String? _picked;
  final List<int> _built = [];
  LessonAnswered? _answered;
  bool _lost = false;
  String? _voiceError;

  /// Whether Check was tapped on an empty fill-the-key field.
  bool _empty = false;

  bool _done = false;
  bool _doneSaved = false;

  /// The lesson_done write of a first run, once started. Null until then.
  Future<bool>? _doneWrite;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final done = await widget.store.lessonsDone();
      if (!mounted) return;
      setState(() => _repeat = done.contains(widget.lesson.id));
      _announce();
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while reading whether ${widget.lesson.id} is a repeat');
      if (mounted) setState(() => _startFailed = true);
    }
  }

  LessonTry? get _current => _index < _run.length ? _run[_index] : null;

  void _announce() {
    final t = _current;
    if (t != null) widget.onTry?.call(t);
  }

  // --- answering ----------------------------------------------------------------

  Future<void> _answer(String given) =>
      _record(isRightAnswer(_current!, given), given: given);

  /// Checks the typed answer. An empty field logs nothing: a mis-tap is not a miss.
  Future<void> _checkTyped() async {
    if (_typed.text.trim().isEmpty) {
      setState(() => _empty = true);
      return;
    }
    await _answer(_typed.text);
  }

  Future<void> _record(bool right, {String? given}) async {
    final t = _current;
    if (t == null || _saving || _answered != null || _repeat == null) return;
    // Read once before the first await: a rule opened during the write must not void
    // the tick this answer already earned.
    final ruleOpened = _ruleOpened;
    setState(() {
      _saving = true;
      _picked = given;
    });
    final repeat = _repeat!;
    final format = t.format!;
    final store = widget.store;
    final at = widget.clock.now();
    final day = localDay(at);
    final selfGraded = isSelfGraded(t);
    // Got it on a say try is the learner's own word, as on the say card: self, which earns
    // no tick, since no speech is scored in a lesson. A right answer after the rule card is
    // hinted, as afterLessonReview writes it.
    final grade = !right
        ? Grade.wrong
        : selfGraded
            ? Grade.self
            : (ruleOpened ? Grade.hinted : Grade.clear);
    final item = widget.lookup(t.itemId);
    Attempt? logged;
    AnswerProgress? progress;
    try {
      final due = (await store.srs(t.itemId))?.dueDay ??
          (await store.item(t.itemId))?.seedDueDay;
      final before = item == null
          ? null
          : await store.mastery(t.itemId) ?? MasteryState.initial(t.itemId);
      final creditsBefore = item == null
          ? formatCredits(
                  t.itemId, await store.attempts(itemId: t.itemId))[format] ??
              0
          : 0;
      final outcome = await store.recordAnswer(
        Attempt(
          itemId: t.itemId,
          probeId: t.key,
          template: templateOf(t)!,
          production: isProduction(t),
          selfGraded: selfGraded,
          atUtc: at.toUtc(),
          localDay: day,
          grade: grade,
          rating: fsrsRatingFor(grade),
          // A self-graded say try shows its answer before the grade, by design.
          revealed: selfGraded,
          wasDue: due != null && due <= day,
          source: lessonSourceOf(repeat: repeat),
          sessionId: _sessionId,
          lookedAtLesson: ruleOpened,
        ),
        item: item,
        scheduler: widget.scheduler,
      );
      logged = outcome.attempt;
      if (before != null) {
        final after = outcome.mastery;
        progress = after == null ? null : countedProgressOf(before, after);
      } else {
        final creditsAfter = formatCredits(
                t.itemId, await store.attempts(itemId: t.itemId))[format] ??
            0;
        progress = creditProgress(format, creditsBefore, creditsAfter);
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while logging the lesson answer on ${t.key}');
    }
    final answered = LessonAnswered(
      lessonTry: t,
      right: right,
      attempt: logged,
      gain: lessonGainOf(
        progress: progress,
        right: right,
        repeat: repeat,
        ruleOpened: ruleOpened,
        round: t.round,
      ),
    );
    if (!right && t.round == TryRound.first) _missed.add(t);
    _answers.add(answered);
    // The run's last answer, the misses round included, ends a first run: lesson_done is
    // written now, so a learner who leaves from this answer sheet, or from a rule card
    // after it, has still finished. The write runs on when the session is gone, and Finish
    // waits for it.
    if (!repeat && _isLastTry) _doneWrite ??= _writeDone();
    widget.onAnswered?.call(answered);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _answered = answered;
      _lost = logged == null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _showAfterAnswer());
  }

  /// Scrolls the answer sheet and Next into view. Reduced motion jumps, with no animation.
  void _showAfterAnswer() {
    final target = _afterAnswer.currentContext;
    if (!mounted || target == null) return;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    unawaited(Scrollable.ensureVisible(
      target,
      duration: still ? Duration.zero : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    ));
  }

  Future<void> _next() async {
    if (_saving) return;
    var index = _index + 1;
    if (index >= _run.length && !_missesAdded && _missed.isNotEmpty) {
      _run = withMissesRound(widget.lesson.tries, _missed);
      _missesAdded = true;
      index = widget.lesson.tries.length;
    }
    setState(() {
      _index = index;
      _ruleOpened = false;
      _revealed = false;
      _picked = null;
      _built.clear();
      _answered = null;
      _lost = false;
      _voiceError = null;
      _empty = false;
      _typed.clear();
    });
    if (_index < _run.length) {
      _announce();
      return;
    }
    await _finish();
  }

  /// Whether the try on screen is the run's last answerable try: past it comes no
  /// answerable try and no misses round. Only rule cards or new cards may follow it.
  bool get _isLastTry =>
      !_run.skip(_index + 1).any((t) => t.answerable) &&
      (_missesAdded || _missed.isEmpty);

  /// Whether the try on screen is the run's last: past it comes no try and no misses round.
  /// Its button reads Finish.
  bool get _isLastIndex =>
      _index == _run.length - 1 && (_missesAdded || _missed.isEmpty);

  /// Writes lesson_done once. True when it reached the record. It never calls setState or
  /// reads context, so it ends the same way after the session is gone.
  Future<bool> _writeDone() async {
    try {
      await widget.store
          .markLessonDone(widget.lesson.id, atUtc: widget.clock.now().toUtc());
      return true;
    } catch (e, s) {
      reportCaught(e, s, reason: 'while marking ${widget.lesson.id} done');
      return false;
    }
  }

  /// Ends the run after Finish. A first run waits for the lesson_done write its last
  /// answer started, and writes no second one. A run with no answerable try writes it
  /// here.
  Future<void> _finish() async {
    var saved = false;
    if (_repeat == false) {
      setState(() => _saving = true);
      saved = await (_doneWrite ??= _writeDone());
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _done = true;
      _doneSaved = saved;
    });
    widget.onFinished?.call(LessonRun(
      lesson: widget.lesson,
      repeat: _repeat!,
      answers: List.unmodifiable(_answers),
      doneSaved: saved,
    ));
  }

  Future<void> _openRule() async {
    final t = _current;
    if (t == null) return;
    // Only an open try loses its tick: the answer is still to come. An answer being
    // written is already given.
    final voids = t.answerable && _answered == null && !_saving;
    if (voids) setState(() => _ruleOpened = true);
    await showRuleCards(
        context, ruleCardsFor(widget.lesson, t.itemId, sheet: widget.sheet),
        voids: voids);
  }

  Future<void> _say(String text) async {
    if (text.isEmpty) return;
    final speak = widget.speak ?? SpeechService.instance.speak;
    // A play that ends after the learner moved on must not show its error on the new try.
    final index = _index;
    final error = await speak(text);
    if (mounted && index == _index) setState(() => _voiceError = error);
  }

  // --- building -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final current = _current;
    final Widget body;
    if (_startFailed) {
      body = _centered(Text(kLessonNotStarted,
          key: const ValueKey('lesson-not-started'), style: qrText(t)));
    } else if (_repeat == null) {
      body = _centered(const CircularProgressIndicator());
    } else if (_done) {
      body = widget.onFinished != null ? const SizedBox.shrink() : _end(t);
    } else if (current == null) {
      // The run is past its last try and the end is not set yet: Finish waits for a first
      // run's lesson_done write, and a frame can build before that write ends.
      body = _centered(
          const CircularProgressIndicator(key: ValueKey('lesson-finishing')));
    } else {
      body = _tryView(t, current);
    }
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: body,
        ),
      ),
    );
  }

  Widget _centered(Widget child) =>
      Center(child: Padding(padding: const EdgeInsets.all(24), child: child));

  Widget _end(QuietRoomTokens t) {
    final right = _answers.where((a) => a.right).length;
    return _centered(Column(
      key: const ValueKey('lesson-end'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_repeat! ? 'Repeat done' : 'Lesson done',
            style: qrText(t,
                size: 20, weight: FontWeight.w600, color: t.inkStrong)),
        const SizedBox(height: 8),
        Text('$right of ${_answers.length} right', style: qrText(t)),
        if (_repeat == false && !_doneSaved) ...[
          const SizedBox(height: 8),
          Text(kLessonEndNotSaved,
              key: const ValueKey('lesson-end-not-saved'),
              style: qrText(t, color: t.clay600)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('lesson-close'),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Close'),
        ),
      ],
    ));
  }

  Widget _tryView(QuietRoomTokens t, LessonTry lt) {
    final rules = ruleCardsOf(widget.lesson, sheet: widget.sheet);
    final missesStart = lt.round == TryRound.misses &&
        _index == widget.lesson.tries.length &&
        _answered == null;
    return SingleChildScrollView(
      key: ValueKey('lesson-try ${lt.key} ${lt.round.name}'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text('Try ${_index + 1} of ${_run.length}',
                key: const ValueKey('lesson-progress'),
                style: qrText(t, size: 13, color: t.inkMuted)),
            if (lt.round == TryRound.misses) ...[
              const SizedBox(width: 8),
              Container(
                key: const ValueKey('misses-round'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: t.amberSurface,
                    borderRadius: BorderRadius.circular(10)),
                child: Text(kMissesRound,
                    style: qrText(t, size: 12, color: t.amber700)),
              ),
            ],
            const Spacer(),
            if (rules.isNotEmpty && lt.kind != TryKind.ruleCard)
              TextButton.icon(
                key: const ValueKey('lesson-rule-button'),
                onPressed: _openRule,
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text(kRuleCardButton),
              ),
          ]),
          if (missesStart) ...[
            const SizedBox(height: 4),
            Text(kMissesRoundStarts,
                style: qrText(t, size: 14, color: t.inkMuted)),
          ],
          const SizedBox(height: 12),
          ..._tryBody(t, lt),
          if (_voiceError != null) ...[
            const SizedBox(height: 8),
            Text(_voiceError!,
                key: const ValueKey('voice-error'),
                style: qrText(t, size: 13, color: t.clay600)),
          ],
          // The card's item can be marked to raise with Mari, as on the practice cards.
          // A mark is never an attempt, so it leaves the try's answer and tick alone.
          const SizedBox(height: 8),
          DiscussToggle(
              key: ValueKey('discuss-${lt.itemId}'),
              itemId: lt.itemId,
              store: widget.store,
              clock: widget.clock),
          const SizedBox(height: 16),
          Column(
            key: _afterAnswer,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_answered != null) _answerSheet(t, lt, _answered!),
              if (!lt.answerable || _answered != null)
                FilledButton(
                  key: const ValueKey('lesson-next'),
                  onPressed: _saving ? null : _next,
                  child: Text(_isLastIndex ? 'Finish' : 'Next'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _tryBody(QuietRoomTokens t, LessonTry lt) {
    switch (lt.kind) {
      case TryKind.newCard:
        return [
          if (lt.picture != null && lt.choiceMode == ChoiceMode.picture)
            _pictureBox(lt.picture!, height: 180)
          else
            Text(lt.prompt,
                key: const ValueKey('new-card-word'),
                textAlign: TextAlign.center,
                style: qrText(t,
                    size: 44, weight: FontWeight.w600, color: t.inkStrong)),
          const SizedBox(height: 8),
          if (lt.picture != null && lt.choiceMode == ChoiceMode.picture)
            _big(t, lt.prompt),
          if (lt.answer != lt.prompt) _line(t, lt.answer),
          _line(t, lt.en, muted: true),
          _voice(lt),
        ];
      case TryKind.ruleCard:
        return [RuleCard(rule: lt)];
      case TryKind.pickMeaning:
        return [
          if (lt.picture != null) _labeledPicture(t, lt.picture!),
          _big(t, lt.prompt),
          _voice(lt),
          const SizedBox(height: 8),
          ..._choices(t, lt),
        ];
      case TryKind.hearPick:
        return [
          _line(t, 'Listen, then pick the meaning.', muted: true),
          _voice(lt),
          const SizedBox(height: 8),
          if (lt.choiceMode == ChoiceMode.picture &&
              lt.choicePictures.length == lt.choices.length)
            _pictureChoices(t, lt)
          else
            ..._choices(t, lt),
        ];
      case TryKind.pickCell:
        return [
          _line(t, 'Pick the marked cell.', muted: true),
          _big(t, lt.prompt),
          const SizedBox(height: 8),
          ..._choices(t, lt),
        ];
      case TryKind.pickReading:
        return [
          _line(t, kPickReadingHeading,
              muted: true, key: const ValueKey('try-heading pickReading')),
          _big(t, lt.prompt),
          _line(t, lt.en, muted: true),
          const SizedBox(height: 8),
          ..._choices(t, lt),
        ];
      case TryKind.pickCorrection:
        return [
          _line(t, kPickCorrectionHeading,
              muted: true, key: const ValueKey('try-heading pickCorrection')),
          _big(t, lt.prompt),
          const SizedBox(height: 8),
          ..._choices(t, lt),
        ];
      case TryKind.fillKey:
        return [
          _big(t, lt.prompt),
          _line(t, lt.en, muted: true),
          const SizedBox(height: 8),
          if (lt.choices.isNotEmpty) ..._choices(t, lt) else _typedAnswer(t),
        ];
      case TryKind.buildTiles:
        return [
          _line(t, 'Build the sentence.', muted: true),
          _big(t, lt.prompt),
          const SizedBox(height: 8),
          _tiles(t, lt),
        ];
      case TryKind.sayIt:
        return [
          if (lt.picture != null) _labeledPicture(t, lt.picture!),
          _line(t, 'Say it in Japanese.', muted: true),
          _big(t, lt.prompt),
          const SizedBox(height: 8),
          ..._selfGrade(t, lt),
        ];
      case TryKind.rolePlay:
        final role = roleLabel(lt.speaker);
        final you = lt.speaker == 'you';
        return [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              key: ValueKey('role-label $role'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: t.surfaceTinted,
                  borderRadius: BorderRadius.circular(12)),
              child: Text(role,
                  style: qrText(t, size: 13, weight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 8),
          if (you) ...[
            _line(t, 'Say your line.', muted: true),
            _big(t, lt.en.isEmpty ? lt.prompt : lt.en),
            const SizedBox(height: 8),
            ..._selfGrade(t, lt),
          ] else ...[
            _line(t, 'Listen, then pick what $role said.', muted: true),
            _voice(lt),
            if (_answered != null) _big(t, lt.prompt),
            const SizedBox(height: 8),
            ..._choices(t, lt),
          ],
        ];
    }
  }

  Widget _big(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            key: const ValueKey('try-prompt'),
            style: qrText(t,
                size: 24, weight: FontWeight.w600, color: t.inkStrong)),
      );

  Widget _line(QuietRoomTokens t, String text,
          {bool muted = false, Key? key}) =>
      text.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(text,
                  key: key,
                  style:
                      qrText(t, size: 15, color: muted ? t.inkMuted : t.ink)),
            );

  /// The voice of [lt], labeled by its role (D17).
  Widget _voice(LessonTry lt) {
    final text = voiceTextOf(lt);
    if (text.isEmpty) return const SizedBox.shrink();
    final role = roleLabel(lt.speaker);
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: ValueKey('voice $role'),
        onPressed: () => _say(text),
        icon: const Icon(Icons.volume_up_outlined, size: 18),
        label: Text('Play · $role'),
      ),
    );
  }

  Widget _pictureBox(String file, {double height = 120}) => SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: (widget.picture ?? _coursePicture)(context, file),
        ),
      );

  static Widget _coursePicture(BuildContext context, String file) => Image(
        image: coursePicture(file),
        fit: BoxFit.contain,
        // The learner sees a missing picture as an icon; the try still works by its text.
        errorBuilder: (context, error, stack) =>
            const Center(child: Icon(Icons.image_not_supported_outlined)),
      );

  /// The word and meaning a picture shows once the try is answered (D9).
  String _pictureText(String file, {String? meaning}) {
    final word = _pictures[file];
    return word == null
        ? (meaning ?? '')
        : '${word.label} · ${meaning ?? word.en}';
  }

  /// The word and meaning a picture shows once the try is answered (D9).
  Widget _pictureLabel(QuietRoomTokens t, String file, {String? meaning}) {
    final text = _pictureText(file, meaning: meaning);
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(text,
          key: ValueKey('picture-label $file'),
          textAlign: TextAlign.center,
          style: qrText(t, size: 13, color: t.inkStrong)),
    );
  }

  Widget _labeledPicture(QuietRoomTokens t, String file) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pictureBox(file, height: 160),
          if (_answered != null) _pictureLabel(t, file),
          const SizedBox(height: 8),
        ],
      );

  Color? _choiceColor(QuietRoomTokens t, LessonTry lt, String choice) {
    if (_answered == null) return null;
    if (choice == lt.answer) return t.sage100;
    if (choice == _picked) return t.claySurface;
    return null;
  }

  List<Widget> _choices(QuietRoomTokens t, LessonTry lt) => [
        for (final i in choiceOrder(lt))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              key: ValueKey('choice ${lt.choices[i]}'),
              style: OutlinedButton.styleFrom(
                backgroundColor: _choiceColor(t, lt, lt.choices[i]),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _answered != null || _saving
                  ? null
                  : () => _answer(lt.choices[i]),
              child: Text(lt.choices[i], style: qrText(t, size: 16)),
            ),
          ),
      ];

  /// The screen reader label of the picture choice at [place] (1-based) of [count]. Before
  /// the answer it names only the place, so it gives no answer away. After the answer it
  /// adds the word and meaning the picture shows (#484).
  String _pictureChoiceLabel(LessonTry lt, int i,
      {required int place, required int count}) {
    final where = 'Picture $place of $count';
    if (_answered == null) return where;
    final shows = _pictureText(lt.choicePictures[i]!, meaning: lt.choices[i]);
    return shows.isEmpty ? where : '$where, $shows';
  }

  Widget _pictureChoices(QuietRoomTokens t, LessonTry lt) {
    final order = choiceOrder(lt);
    final open = _answered == null && !_saving;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (place, i) in order.indexed)
          SizedBox(
            width: 140,
            // One button node per picture. The node carries the tap, since excludeSemantics
            // drops the InkWell's own tap action.
            child: Semantics(
              container: true,
              button: true,
              enabled: open,
              excludeSemantics: true,
              label: _pictureChoiceLabel(lt, i,
                  place: place + 1, count: order.length),
              onTap: open ? () => _answer(lt.choices[i]) : null,
              child: InkWell(
                key: ValueKey('picture-choice ${lt.choicePictures[i]}'),
                onTap: open ? () => _answer(lt.choices[i]) : null,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _choiceColor(t, lt, lt.choices[i]),
                    border: Border.all(color: t.border),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(children: [
                    _pictureBox(lt.choicePictures[i]!, height: 100),
                    if (_answered != null)
                      _pictureLabel(t, lt.choicePictures[i]!,
                          meaning: lt.choices[i]),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _typedAnswer(QuietRoomTokens t) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('typed-answer'),
            controller: _typed,
            enabled: _answered == null && !_saving,
            decoration:
                const InputDecoration(hintText: 'Type the missing part'),
            onChanged: (_) {
              if (_empty) setState(() => _empty = false);
            },
            onSubmitted: (_) => _checkTyped(),
          ),
          if (_empty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(kTypeAnswerFirst,
                  key: const ValueKey('typed-empty'),
                  style: qrText(t, size: 13, color: t.inkMuted)),
            ),
          const SizedBox(height: 8),
          if (_answered == null)
            FilledButton(
              key: const ValueKey('check-answer'),
              onPressed: _saving ? null : _checkTyped,
              child: const Text('Check'),
            ),
        ],
      );

  Widget _tiles(QuietRoomTokens t, LessonTry lt) {
    final open = _answered == null && !_saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('built-sentence'),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: t.borderControl),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (k, i) in _built.indexed)
              ActionChip(
                key: ValueKey('built-tile $k'),
                label: Text(lt.tiles[i]),
                onPressed:
                    open ? () => setState(() => _built.removeAt(k)) : null,
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in tileOrder(lt))
            if (!_built.contains(i))
              ActionChip(
                key: ValueKey(poolTileKey(lt.tiles, i)),
                label: Text(lt.tiles[i]),
                onPressed: open ? () => setState(() => _built.add(i)) : null,
              ),
        ]),
        const SizedBox(height: 10),
        if (_answered == null)
          FilledButton(
            key: const ValueKey('check-answer'),
            onPressed: open && _built.length == lt.tiles.length
                ? () => _answer([for (final i in _built) lt.tiles[i]].join())
                : null,
            child: const Text('Check'),
          ),
      ],
    );
  }

  /// A say try: say it aloud, show the answer and hear it, then Got it or Missed it.
  List<Widget> _selfGrade(QuietRoomTokens t, LessonTry lt) {
    if (!_revealed) {
      return [
        FilledButton(
          key: const ValueKey('show-answer'),
          onPressed: () => setState(() => _revealed = true),
          child: const Text('I said it. Show the answer'),
        ),
      ];
    }
    return [
      Text(rightAnswerText(lt),
          key: const ValueKey('revealed-answer'),
          style: qrText(t, size: 20, color: t.inkStrong)),
      const SizedBox(height: 6),
      _voice(lt),
      const SizedBox(height: 8),
      if (_answered == null)
        Row(children: [
          Expanded(
            child: FilledButton(
              key: const ValueKey('got-it'),
              onPressed: _saving ? null : () => _record(true),
              child: const Text('Got it'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('missed-it'),
              onPressed: _saving ? null : () => _record(false),
              child: const Text('Missed it'),
            ),
          ),
        ]),
    ];
  }

  /// The answer sheet: right or wrong, the right answer and the gain.
  Widget _answerSheet(QuietRoomTokens t, LessonTry lt, LessonAnswered a) {
    final gain = a.gain;
    return Container(
      key: const ValueKey('answer-sheet'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: a.right ? t.sage100 : t.claySurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(a.right ? kLessonRight : kLessonWrong,
              key: ValueKey(a.right ? 'answer-right' : 'answer-wrong'),
              style: qrText(t,
                  size: 18, weight: FontWeight.w600, color: t.inkStrong)),
          const SizedBox(height: 4),
          Text('The answer: ${rightAnswerText(lt)}',
              key: const ValueKey('right-answer'), style: qrText(t)),
          const SizedBox(height: 8),
          if (gain.progress != null)
            ProgressGainLine(progress: gain.progress!)
          else
            Text(gain.line!,
                key: const ValueKey('gain-line'),
                style: qrText(t, size: 14, color: t.inkMuted)),
          if (_lost)
            Text(kAnswerNotSaved,
                key: const ValueKey('answer-not-saved'),
                style: qrText(t, size: 14, color: t.clay600)),
        ],
      ),
    );
  }
}
