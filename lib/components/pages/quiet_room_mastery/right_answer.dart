// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The right answer's moment (#319, operator ruling 2026-12-06). A right answer on the Practice
// now card (item_detail_widget.dart) or the daily practice's verdict card (session_widget.dart)
// shows [kRightTitle] under a check that pops in ([RightAnswerBadge]), with a light haptic tap
// and a soft chime. No confetti and no streak.
//
// When the answer moved the item along its path, a +1 line says how ([ProgressGainLine]): a
// tick toward Learning shows that format's tick dots with the new one filling in; a right
// surprise check shows the check circles. What moved is read off the mastery fold's own states
// before and after the answer (`answerProgressOf`, mastery_rule.dart), never a second rule.
// The Practice now card and the daily practice pass it through `countedProgressOf`
// (item_detail_widget.dart): the fold keeps a credit in a format already full, but that answer
// adds no tick the learner sees, so it gets no +1 line (#486).
//
// Early practice moves nothing, so it keeps the cheer and says it counts later, never on
// which day ([earlyCountsLine], #324). A right answer with a hint says plainly, and kindly,
// that a hint earns no tick ([kHintNoTick]).
//
// The chime is decoration: it never blocks the card, and a sound that fails to load or play
// leaves the card whole. The visual style follows the operator's "One word's path" and
// celebration boards: a 52px hero circle with a check, 14px tick dots filled sage, 28px check
// circles filled with the hero color.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:just_audio/just_audio.dart';

import '/flutter_flow/quiet_room.dart';
import '../quiet_room_grammar/jp_study_kit.dart' show qrText;
import 'attempt.dart';
import 'mastery_rule.dart';
import 'probe_widgets.dart' show checksLabel, formatTicks, kFormatNames;

/// The heading of a right answer.
const String kRightTitle = '正解! Nice.';

/// The +1 of a tick toward leaving Learning.
const String kTowardLearning = '+1 toward Learning';

/// The +1 of a right surprise check toward Mastered.
const String kTowardMastered = '+1 toward Mastered';

/// The line under a right answer with a hint: friendly, and plain that it earns no tick.
const String kHintNoTick =
    'Nice recall. A hint earns no tick, so try it without one next time.';

/// The line under a right answer after a look at the sheet: help too, so no tick.
const String kSheetNoTick =
    'Nice recall. A look at the sheet earns no tick, so try it from memory next time.';

/// The line under a right answer that earns nothing for another reason: a spoken close, which
/// took no hint, or a right second try.
const String kNoCreditLine = 'No credit this time.';

/// The line under a right answer the fold gives no tick, by why: a look at the sheet
/// ([kSheetNoTick]), a spoken close or a second try ([kNoCreditLine]), else a hint
/// ([kHintNoTick]). Pure.
String helpedRightLine(
        {required bool lookedAtLesson,
        bool spokenClose = false,
        bool secondTry = false}) =>
    spokenClose || secondTry
        ? kNoCreditLine
        : lookedAtLesson
            ? kSheetNoTick
            : kHintNoTick;

/// The early-practice line of an item with no due day yet: it counts once it is in daily
/// practice.
const String kEarlyCountsLater =
    'Right again. It counts once it joins your daily practice.';

/// The bundled chime of a right answer: a soft two-note sine, about 0.4 s.
const String kRightChimeAsset = 'assets/sounds/right_answer_chime.wav';

/// The early-practice line of an item in the daily practice: it counts when it comes up there.
/// No day: a learning item shows no dates (#324).
const String kEarlyCountsWhenDue =
    'Right again. It counts when it comes up in your daily practice.';

/// The line of a right early answer: whether it would count later, by whether the item has a
/// next review [dueDay]. It never names the day (#324).
String earlyCountsLine(int? dueDay) =>
    dueDay == null ? kEarlyCountsLater : kEarlyCountsWhenDue;

/// The line on the third right surprise check, naming the item.
String masteredForGoodLine(String heading) => 'You know $heading for good.';

/// The words of a +1 line: "+1 toward Learning · Say" or "+1 toward Mastered · 2 of 3 checks".
String progressGainLabel(AnswerProgress p) => p.isTick
    ? '$kTowardLearning · ${kFormatNames[p.format]}'
    : '$kTowardMastered · ${checksLabel(p.checks)}';

/// Plays the right-answer chime.
abstract class AnswerChime {
  /// Starts the chime. Never throws: a sound that fails leaves the card as it is.
  Future<void> play();
}

/// The chime through just_audio, from [kRightChimeAsset]. One player for the app, made on the
/// first right answer, so a run with no right answer touches no platform channel.
class AssetAnswerChime implements AnswerChime {
  const AssetAnswerChime();

  static AudioPlayer? _player;
  static bool _loaded = false;

  @override
  Future<void> play() async {
    try {
      final p = _player ??= AudioPlayer();
      if (!_loaded) {
        await p.setAsset(kRightChimeAsset);
        await p.setVolume(0.6);
        _loaded = true;
      }
      await p.seek(Duration.zero);
      await p.play();
    } catch (e) {
      // quiet: the chime is decoration on a card that is already whole; a device with no
      // audio output, or a web page the browser keeps silent, must never break the answer.
      _loaded = false;
    }
  }
}

/// Replaces the chime in tests, so no test plays sound or opens a platform channel.
@visibleForTesting
AnswerChime? debugAnswerChimeOverride;

AnswerChime get _chime => debugAnswerChimeOverride ?? const AssetAnswerChime();

/// The check that pops in over a right answer, with a light haptic tap and the chime, once
/// per card.
class RightAnswerBadge extends StatefulWidget {
  const RightAnswerBadge({super.key});

  @override
  State<RightAnswerBadge> createState() => _RightAnswerBadgeState();
}

class _RightAnswerBadgeState extends State<RightAnswerBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420))
    ..forward();
  late final Animation<double> _scale =
      CurvedAnimation(parent: _pop, curve: Curves.easeOutBack);
  late final Animation<double> _fade = CurvedAnimation(
      parent: _pop, curve: const Interval(0, 0.5, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    unawaited(HapticFeedback.lightImpact().catchError((Object _) {
      // quiet: a phone with no vibration motor still shows the whole card.
    }));
    _playChime();
  }

  /// Plays the chime and drops any failure: the card is whole without it.
  void _playChime() {
    try {
      unawaited(_chime.play().catchError((Object _) {
        // quiet: the chime is decoration; a failed sound never breaks the card.
      }));
    } catch (_) {
      // quiet: the chime is decoration; a failed sound never breaks the card.
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space12),
      child: FadeTransition(
        opacity: _fade,
        child: ScaleTransition(
          scale: _scale,
          alignment: Alignment.centerLeft,
          child: Container(
            key: const ValueKey('right-answer-check'),
            width: 52,
            height: 52,
            decoration:
                BoxDecoration(color: t.heroFill, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, color: t.heroInk, size: 30),
          ),
        ),
      ),
    );
  }
}

/// The +1 line of an answer that moved the item: the words, then the format's tick dots with
/// the new one filling in, or the check circles. Practice now and the daily practice show it
/// only for a counted gain (`countedProgressOf`), never for a credit in a format already full
/// (#486).
class ProgressGainLine extends StatefulWidget {
  const ProgressGainLine({super.key, required this.progress});

  final AnswerProgress progress;

  @override
  State<ProgressGainLine> createState() => _ProgressGainLineState();
}

class _ProgressGainLineState extends State<ProgressGainLine>
    with SingleTickerProviderStateMixin {
  // The new dot fills after the check has popped in.
  late final AnimationController _fill = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700))
    ..forward();
  late final Animation<double> _grow = CurvedAnimation(
      parent: _fill, curve: const Interval(0.45, 1, curve: Curves.easeOutBack));

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final p = widget.progress;
    final Widget marks;
    final String marksLabel;
    if (p.isTick) {
      final need = kFormatCreditsNeeded[p.format]!;
      marksLabel = formatTicks(p.have, need);
      marks = Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < need; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _dot(t, filled: i < p.have, fresh: i == p.have - 1),
          ),
      ]);
    } else {
      marksLabel = checksLabel(p.checks);
      marks = Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < kChecksToMaster; i++)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _circle(t, filled: i < p.checks, fresh: i == p.checks - 1),
          ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          Text(progressGainLabel(p),
              key: const ValueKey('progress-gain'),
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.inkStrong)),
          Semantics(
              key: ValueKey('progress-marks $marksLabel'),
              label: marksLabel,
              child: ExcludeSemantics(child: marks)),
        ],
      ),
    );
  }

  /// One tick dot: 14px, filled sage when earned; the new one grows in.
  Widget _dot(QuietRoomTokens t, {required bool filled, required bool fresh}) {
    final empty = Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.sage300, width: 1.5),
      ),
    );
    if (!filled) return empty;
    final full = Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: t.sage600, shape: BoxShape.circle),
    );
    if (!fresh) return full;
    return Stack(alignment: Alignment.center, children: [
      empty,
      ScaleTransition(scale: _grow, child: full),
    ]);
  }

  /// One check circle: 28px, filled with the hero color and a check when right.
  Widget _circle(QuietRoomTokens t,
      {required bool filled, required bool fresh}) {
    final empty = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.sage300, width: 2),
      ),
    );
    if (!filled) return empty;
    final full = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: t.heroFill, shape: BoxShape.circle),
      child: Icon(Icons.check_rounded, color: t.heroInk, size: 16),
    );
    if (!fresh) return full;
    return Stack(alignment: Alignment.center, children: [
      empty,
      ScaleTransition(scale: _grow, child: full),
    ]);
  }
}
