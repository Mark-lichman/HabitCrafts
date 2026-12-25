// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The first practice, the end of onboarding (plan 2026-12-11-onboarding, Task 16; one-screen
// start, plan 2026-12-19-navigation-and-journeys, Task 13, D9, End state 9). The one onboarding
// question, What will you study? (onboarding_widget.dart), hands its answer here:
//   * [onboardingDone] is the state it saves: the first practice step with `done: true`. The
//     save comes before the practice opens, so a restart during the practice opens Today, and
//     the start gate finds the account onboarded;
//   * [runFirstPractice] then opens today's practice ([openReviewSession]), as Start on Today
//     does. A first launch there shows the seed confirmation, and the say card asks for the mic
//     at its first use, as before. When the practice closes, Today opens. A practice that does
//     not open never traps the learner: Today opens all the same.
// No step screen comes between the answer and the practice. A done account that opens the
// onboarding route sees [FirstDayDoneView]: one line and Go to Today.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/review_page.dart'
    show openReviewSession;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'onboarding_state.dart';

const String kFirstDayTitle = 'Your first practice';
const String kFirstDayTodayLabel = 'Go to Today';

/// Shown to a done account on the onboarding route, over Go to Today.
const String kFirstDayAfterLine =
    'Your study is set up. Today shows your practice each day.';

/// The reason a practice that failed to open carries to the crash reporter.
const String kFirstDayOpenFailedReason =
    'onboarding: first practice open failed';

/// Opens today's practice over [context], and completes when it closes.
typedef OpenFirstPractice = Future<void> Function(BuildContext context);

/// Opens Today, after onboarding is done.
typedef OpenToday = void Function(BuildContext context);

/// Today's practice: the Review session.
Future<void> openFirstPracticeSession(BuildContext context) =>
    openReviewSession(context);

/// Today is the start screen at `/`, behind the start gate.
void goToday(BuildContext context) => GoRouter.of(context).go('/');

/// [state] marked done, on the first practice step.
OnboardingState onboardingDone(OnboardingState state) => OnboardingState(
      step: kOnboardingStepFirstDay,
      material: state.material,
      sampleId: state.sampleId,
      done: true,
    );

/// Opens the first practice over [context], then Today when it closes. A practice that throws
/// is reported, and Today opens all the same.
Future<void> runFirstPractice(
  BuildContext context, {
  OpenFirstPractice open = openFirstPracticeSession,
  OpenToday today = goToday,
}) async {
  try {
    await open(context);
  } catch (e, s) {
    reportCaught(e, s, reason: kFirstDayOpenFailedReason);
  }
  if (context.mounted) today(context);
}

/// What a done account sees on the onboarding route: one line and Go to Today.
class FirstDayDoneView extends StatelessWidget {
  const FirstDayDoneView({super.key, required this.onToday});

  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Column(
      key: const ValueKey('onboarding-first-day'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrHeading(kFirstDayTitle),
        const SizedBox(height: QuietRoomMetrics.space16),
        Text(kFirstDayAfterLine, style: qrText(t, size: 15, color: t.ink)),
        const SizedBox(height: QuietRoomMetrics.space24),
        QrPrimaryButton(label: kFirstDayTodayLabel, onPressed: onToday),
      ],
    );
  }
}
