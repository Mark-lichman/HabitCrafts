// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The start gate and the onboarding route (plan 2026-12-11-onboarding, Task 9, End state 5).
// nav.dart's start screen wraps Today in [OnboardingGate] for a signed-in account. The gate
// asks whether the account is onboarded (onboarding_state.dart) and then:
//   * onboarded: it shows Today;
//   * not onboarded: it goes to `/onboarding`, so the address bar and a web reload follow;
//   * the read failed: it reports the error and shows Today, so a Firestore outage never
//     traps an existing learner in onboarding.
// Until the answer arrives it shows the bare Quiet Room canvas, never Today or onboarding.
//
// An onboarded account stays onboarded, so the gate remembers each account it found
// onboarded for the life of the app. The router rebuilds the start screen on every sign-in
// change, and a remembered account shows Today on the first frame with no second read. A
// "not onboarded" answer is never remembered, because onboarding sets `done` later.
//
// [OnboardingPlaceholderWidget] holds the `/onboarding` route name and path, which the push
// handler knows. The route builds the one-screen start there (onboarding_widget.dart): What
// will you study?, then the first practice. The placeholder screen stays only for the gate's
// own tests.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';

/// Answers whether the account [uid] is onboarded. A throw is a failed read.
typedef OnboardingCheck = Future<bool> Function(String uid);

/// The reason a failed gate read carries to the crash reporter.
const String kOnboardingGateReadFailed = 'onboarding gate: read failed';

final Set<String> _onboarded = {};

/// Forgets every account the gate found onboarded.
@visibleForTesting
void debugResetOnboardingGate() => _onboarded.clear();

/// Shows [child] for an onboarded account, and sends any other account to `/onboarding`.
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({
    super.key,
    required this.uid,
    required this.check,
    required this.child,
  });

  /// The signed-in, non-anonymous user's id.
  final String uid;

  /// Whether [uid] is onboarded.
  final OnboardingCheck check;

  /// The screen an onboarded account opens: Today.
  final Widget child;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _open = _onboarded.contains(widget.uid);
    if (!_open) _ask();
  }

  /// A sign-in to another account on the same page asks again for that account.
  @override
  void didUpdateWidget(OnboardingGate old) {
    super.didUpdateWidget(old);
    if (old.uid == widget.uid) return;
    _open = _onboarded.contains(widget.uid);
    if (!_open) _ask();
  }

  Future<void> _ask() async {
    final uid = widget.uid;
    final bool onboarded;
    try {
      onboarded = await widget.check(uid);
    } catch (e, s) {
      reportCaught(e, s, reason: kOnboardingGateReadFailed);
      if (mounted && uid == widget.uid) setState(() => _open = true);
      return;
    }
    if (!mounted || uid != widget.uid) return;
    if (onboarded) {
      _onboarded.add(uid);
      setState(() => _open = true);
    } else {
      GoRouter.of(context).goNamed(OnboardingPlaceholderWidget.routeName);
    }
  }

  @override
  Widget build(BuildContext context) => _open
      ? widget.child
      : ColoredBox(
          color: QuietRoomTokens.of(context).canvas,
          child: const SizedBox.expand());
}

/// The `/onboarding` route name and path, and a plain Quiet Room screen the gate's tests route
/// to. The app's route builds the one-screen start (onboarding_widget.dart) instead: What will
/// you study?, then the first practice.
class OnboardingPlaceholderWidget extends StatelessWidget {
  const OnboardingPlaceholderWidget({super.key});

  static String routeName = 'onboarding';
  static String routePath = '/onboarding';

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
            child: Padding(
              padding: const EdgeInsets.all(QuietRoomMetrics.space24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const QrHeading('Welcome'),
                  const SizedBox(height: QuietRoomMetrics.space16),
                  Text(
                    'A few short steps set up your study. They are on the way.',
                    style: qrText(t, color: t.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
