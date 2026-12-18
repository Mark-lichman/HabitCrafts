// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The first practice step, the last step of onboarding (plan 2026-12-11-onboarding, Task 16, End
// state 5, #321, #328). It follows the tree step (goal_steps.dart) and shows:
//   * what the dots mean, in one card (progress_dots_info.dart): one dot is one right answer
//     without help, each format fills at most one dot a day, and Learning ends when all fill;
//   * the pace, the same line as Today's first-run line ([kTodayPaceLine], tonight_card.dart);
//   * "Start today's practice", which opens today's practice ([openReviewSession]), as Start
//     on Today does. A first launch there shows the seed confirmation, and the say card asks
//     for the mic at its first use, as before.
// When the practice closes, the step offers Done. Done saves `done: true` to the onboarding
// document (onboarding_state.dart), then opens Today. The start gate then finds the account
// onboarded. A failed save keeps the step on screen, and the onboarding screen says why.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/review_page.dart'
    show openReviewSession;
import '/components/pages/quiet_room_mastery/tonight_card.dart'
    show kTodayPaceLine;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/progress_dots_info.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'goal_steps.dart'
    show kOnboardingStepFirstDay, kOnboardingStepTree, onboardingAt;
import 'onboarding_state.dart';
import 'onboarding_widget.dart';

const String kFirstDayTitle = 'Your first practice';
const String kFirstDayStartLabel = "Start today's practice";
const String kFirstDayAgainLabel = 'Open the practice again';
const String kFirstDayDoneLabel = 'Done';

/// Shown after the practice closes, over Done.
const String kFirstDayAfterLine =
    'Your study is set up. Today shows your practice each day.';

/// The reason a practice that failed to open carries to the crash reporter.
const String kFirstDayOpenFailedReason = 'onboarding: first lesson open failed';

/// Opens today's practice over [context], and completes when it closes.
typedef OpenFirstLesson = Future<void> Function(BuildContext context);

/// Opens Today, after onboarding is done.
typedef OpenToday = void Function(BuildContext context);

Future<void> _openReview(BuildContext context) => openReviewSession(context);

/// Today is the start screen at `/`, behind the start gate.
void _goToday(BuildContext context) => GoRouter.of(context).go('/');

/// [state] marked done, on the first practice step.
OnboardingState onboardingDone(OnboardingState state) => OnboardingState(
      step: kOnboardingStepFirstDay,
      material: state.material,
      sampleId: state.sampleId,
      level: state.level,
      done: true,
    );

/// The first practice step by step name, for [OnboardingWidget.laterSteps].
Map<String, OnboardingStepBuilder> onboardingFirstDaySteps({
  OpenFirstLesson openLesson = _openReview,
  OpenToday openToday = _goToday,
}) =>
    {
      kOnboardingStepFirstDay: (context, state, save) => FirstDayStep(
            key: const ValueKey('onboarding-first-day'),
            state: state,
            save: save,
            openLesson: openLesson,
            openToday: openToday,
          ),
    };

/// The first practice step: the dots, the pace, today's practice, and Done.
class FirstDayStep extends StatefulWidget {
  const FirstDayStep({
    super.key,
    required this.state,
    required this.save,
    this.openLesson = _openReview,
    this.openToday = _goToday,
  });

  final OnboardingState state;

  /// Saves the next onboarding state and shows its step. Returns false on a failed save.
  final Future<bool> Function(OnboardingState next) save;

  final OpenFirstLesson openLesson;
  final OpenToday openToday;

  @override
  State<FirstDayStep> createState() => _FirstDayStepState();
}

class _FirstDayStepState extends State<FirstDayStep> {
  /// The practice was opened and has closed.
  bool _opened = false;
  bool _busy = false;

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.openLesson(context);
    } catch (e, s) {
      // A practice that does not open never traps the learner: Done still shows.
      reportCaught(e, s, reason: kFirstDayOpenFailedReason);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _opened = true;
      });
    }
  }

  Future<void> _done() async {
    if (_busy) return;
    setState(() => _busy = true);
    final saved = await widget.save(onboardingDone(widget.state));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) widget.openToday(context);
  }

  Future<void> _back() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.save(onboardingAt(widget.state, kOnboardingStepTree));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrHeading(kFirstDayTitle),
        const SizedBox(height: QuietRoomMetrics.space16),
        const ProgressDotsInfoCard(),
        const SizedBox(height: QuietRoomMetrics.space16),
        Text(kTodayPaceLine,
            key: const ValueKey('first-day-pace'),
            style: qrText(t, size: 15, color: t.ink)),
        const SizedBox(height: QuietRoomMetrics.space24),
        if (!_opened) ...[
          QrPrimaryButton(
              label: kFirstDayStartLabel, onPressed: _busy ? null : _start),
          const SizedBox(height: QuietRoomMetrics.space16),
          Align(
            alignment: Alignment.centerLeft,
            child: QrQuietLink(
                label: kOnboardingBackLabel, onPressed: _busy ? null : _back),
          ),
        ] else ...[
          Text(kFirstDayAfterLine, style: qrText(t, size: 15, color: t.ink)),
          const SizedBox(height: QuietRoomMetrics.space16),
          QrPrimaryButton(
              label: kFirstDayDoneLabel, onPressed: _busy ? null : _done),
          const SizedBox(height: QuietRoomMetrics.space12),
          QrSecondaryButton(
              label: kFirstDayAgainLabel, onPressed: _busy ? null : _start),
        ],
      ],
    );
  }
}
