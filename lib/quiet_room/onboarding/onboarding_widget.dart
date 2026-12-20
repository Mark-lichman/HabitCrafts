// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The onboarding screen at `/onboarding` (plan 2026-12-11-onboarding, Task 14, D1, D4, End
// state 5). The start gate (onboarding_gate.dart) sends an account here until its onboarding
// document says `done`. The screen shows one step at a time, read from that document
// (onboarding_state.dart):
//   * welcome: what the steps set up, and Begin;
//   * material: what the learner will study (material_step.dart). A sample or the starter
//     course is added here. A sheet is added by its upload, which the step opens while
//     `kSheetUploadReady` is true, and the step only moves on with it;
//   * level: where the learner is starting, asked in plain words (D4). The answer is saved as
//     the document's `level`;
//   * any later step: the builder [OnboardingWidget.laterSteps] holds for it (the north star,
//     goal, habit, tree and first practice steps of Tasks 15 and 16). A step with no builder
//     shows a holding line.
// Each move saves the next step to the document before it shows, so a restart, or another
// device on the account, opens the step the learner was on. A failed save keeps the step on
// screen and says why. On a wide web window the steps sit in one centered column no wider than
// [QuietRoomMetrics.readMax]. No line on these steps names the writing systems or a test level.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '/auth/firebase_auth/auth_util.dart' show currentUserUid;
import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart' show AccountCourseSource;
import '/quiet_room/course_source_firebase.dart' show FirebaseMaterials;
import '/quiet_room/lesson_catalog.dart';
import '/quiet_room/materials.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/sheet_upload.dart';
import 'material_step.dart';
import 'onboarding_gate.dart' show OnboardingPlaceholderWidget;
import 'onboarding_state.dart';

/// The step that asks where the learner is starting.
const String kOnboardingStepLevel = 'level';

/// The step after the level: the north star (Task 15).
const String kOnboardingStepNorthStar = 'northStar';

/// One answer on the level step.
@immutable
class OnboardingLevel {
  const OnboardingLevel(this.id, this.label, this.line);

  /// What the document stores.
  final String id;
  final String label;
  final String line;
}

/// The level answers, from the first steps on, in plain words (D4).
const List<OnboardingLevel> kOnboardingLevels = [
  OnboardingLevel('new', 'I am just starting', 'No Japanese yet.'),
  OnboardingLevel('sounds', 'I know some of the sounds',
      'I can read a few Japanese letters.'),
  OnboardingLevel('words', 'I know some words',
      'I can say hello and a few everyday words.'),
  OnboardingLevel('talk', 'I can have a short talk',
      'I can talk about my day in simple sentences.'),
];

const String kOnboardingBeginLabel = 'Begin';
const String kOnboardingBackLabel = 'Back';

/// What a learner reads when the document does not load or a step does not save.
const String kOnboardingLoadFailedLine =
    'Your setup did not load. Check the connection and try again.';
const String kOnboardingSaveFailedLine =
    'That did not save. Check the connection and try again.';

/// The reasons a failure carries to the crash reporter.
const String kOnboardingLoadFailedReason = 'onboarding: read failed';
const String kOnboardingSaveFailedReason = 'onboarding: save failed';

/// Builds a step after the level. [save] saves the next state and shows its step. It reports
/// its own failure and returns false.
typedef OnboardingStepBuilder = Widget Function(BuildContext context,
    OnboardingState state, Future<bool> Function(OnboardingState next) save);

/// The `/onboarding` route's screen: the onboarding of the signed-in account, on Firebase.
/// Firebase is reached only when it builds.
class FirebaseOnboardingWidget extends StatelessWidget {
  const FirebaseOnboardingWidget({super.key, this.laterSteps = const {}});

  /// The steps after the level, by step name.
  final Map<String, OnboardingStepBuilder> laterSteps;

  @override
  Widget build(BuildContext context) {
    final uid = currentUserUid;
    return OnboardingWidget(
      key: ValueKey('onboarding-$uid'),
      store: OnboardingStore(firestore: FirebaseFirestore.instance, uid: uid),
      materials: FirebaseMaterials(uid),
      shelf: firebaseSampleShelf(),
      sheetUploader: SheetUploader.firebase(uid),
      laterSteps: laterSteps,
    );
  }
}

/// Loads the course again at the next read, so the catalog takes in a new material.
void _refreshCatalog() {
  final source = LessonCatalog.source;
  if (source is AccountCourseSource) source.refresh();
}

/// The onboarding steps, one at a time.
class OnboardingWidget extends StatefulWidget {
  const OnboardingWidget({
    super.key,
    required this.store,
    required this.materials,
    required this.shelf,
    this.sheetUploader,
    this.sheetUploadReady = kSheetUploadReady,
    this.onMaterialAdded = _refreshCatalog,
    this.laterSteps = const {},
  });

  /// The route the start gate goes to.
  static String get routeName => OnboardingPlaceholderWidget.routeName;
  static String get routePath => OnboardingPlaceholderWidget.routePath;

  /// The account's onboarding document.
  final OnboardingStore store;

  /// The account's materials. A material pick adds to them.
  final MaterialsRemote materials;

  /// The shared samples.
  final SampleShelf shelf;

  /// The learner's sheet upload. Null keeps "Add your study sheet" on the next-update sheet.
  final SheetUploader? sheetUploader;

  /// Whether "Add your study sheet" opens the upload: `kSheetUploadReady`. Tests pass their
  /// own.
  final bool sheetUploadReady;

  /// Called after a material is added.
  final VoidCallback onMaterialAdded;

  /// The steps after the level, by step name.
  final Map<String, OnboardingStepBuilder> laterSteps;

  @override
  State<OnboardingWidget> createState() => _OnboardingWidgetState();
}

class _OnboardingWidgetState extends State<OnboardingWidget> {
  OnboardingState? _state;
  bool _loadFailed = false;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retryLoad() {
    setState(() => _loadFailed = false);
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await widget.store.load();
      if (!mounted) return;
      setState(() => _state = state ?? const OnboardingState());
    } catch (e, s) {
      reportCaught(e, s, reason: kOnboardingLoadFailedReason);
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Saves [next] and shows its step. A failure keeps the step on screen and says why.
  Future<bool> _save(OnboardingState next) async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await widget.store.save(next);
    } catch (e, s) {
      reportCaught(e, s, reason: kOnboardingSaveFailedReason);
      if (mounted) {
        setState(() {
          _saving = false;
          _saveFailed = true;
        });
      }
      return false;
    }
    if (mounted) {
      setState(() {
        _saving = false;
        _state = next;
      });
    }
    return true;
  }

  /// The current state with [step], and the other fields kept.
  OnboardingState _at(String step,
      {String? material, String? sampleId, String? level}) {
    final s = _state!;
    return OnboardingState(
      step: step,
      material: material ?? s.material,
      sampleId: sampleId ?? s.sampleId,
      level: level ?? s.level,
      done: s.done,
    );
  }

  Future<void> _pick(CourseMaterial material) async {
    try {
      await widget.materials.add(CourseMaterial(
        id: material.id,
        kind: material.kind,
        sampleId: material.sampleId,
        addedAt: DateTime.now().toUtc(),
      ));
    } catch (e, s) {
      reportCaught(e, s, reason: kOnboardingSaveFailedReason);
      if (mounted) setState(() => _saveFailed = true);
      return;
    }
    await _added(material);
  }

  /// Moves on with [material], already on the account: a sheet its upload added, or a
  /// material [_pick] added.
  Future<void> _added(CourseMaterial material) async {
    widget.onMaterialAdded();
    if (!mounted) return;
    await _save(_at(kOnboardingStepLevel,
        material: material.kind!.name, sampleId: material.sampleId));
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              key: const ValueKey('onboarding-column'),
              constraints:
                  const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
              child: Padding(
                padding: const EdgeInsets.all(QuietRoomMetrics.gutter),
                child: _body(t),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(QuietRoomTokens t) {
    if (_loadFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(kOnboardingLoadFailedLine, style: qrText(t, color: t.clay600)),
          const SizedBox(height: QuietRoomMetrics.space12),
          QrSecondaryButton(label: kTryAgainLabel, onPressed: _retryLoad),
        ],
      );
    }
    final state = _state;
    if (state == null) return const SizedBox(height: QuietRoomMetrics.space48);
    final step = switch (state.step) {
      kOnboardingStepWelcome => _welcome(t),
      kOnboardingStepMaterial => _material(t),
      kOnboardingStepLevel => _level(t),
      _ => _later(t, state),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        step,
        if (_saveFailed) ...[
          const SizedBox(height: QuietRoomMetrics.space16),
          Text(kOnboardingSaveFailedLine, style: qrText(t, color: t.clay600)),
        ],
      ],
    );
  }

  Widget _welcome(QuietRoomTokens t) => Column(
        key: const ValueKey('onboarding-welcome'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrHeading('Welcome'),
          const SizedBox(height: QuietRoomMetrics.space16),
          Text(
            'A few short steps set up your study: what you will study, where '
            'you are starting, and a first goal. Then your first practice.',
            style: qrText(t, size: 16),
          ),
          const SizedBox(height: QuietRoomMetrics.space32),
          QrPrimaryButton(
            label: kOnboardingBeginLabel,
            onPressed:
                _saving ? null : () => _save(_at(kOnboardingStepMaterial)),
          ),
        ],
      );

  Widget _material(QuietRoomTokens t) => Column(
        key: const ValueKey('onboarding-material'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrHeading('What will you study?'),
          const SizedBox(height: QuietRoomMetrics.space8),
          Text('You can add more later.', style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: QuietRoomMetrics.space24),
          MaterialStep(
            shelf: widget.shelf,
            onPick: _pick,
            onSheetAdded: _added,
            uploader: widget.sheetUploader,
            uploadReady: widget.sheetUploadReady,
          ),
          const SizedBox(height: QuietRoomMetrics.space16),
          Align(
            alignment: Alignment.centerLeft,
            child: QrQuietLink(
              label: kOnboardingBackLabel,
              onPressed:
                  _saving ? null : () => _save(_at(kOnboardingStepWelcome)),
            ),
          ),
        ],
      );

  Widget _level(QuietRoomTokens t) => Column(
        key: const ValueKey('onboarding-level'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrHeading('Where are you starting?'),
          const SizedBox(height: QuietRoomMetrics.space8),
          Text('Pick the one closest to you.',
              style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: QuietRoomMetrics.space24),
          for (final level in kOnboardingLevels) ...[
            OnboardingChoiceCard(
              key: ValueKey('level-${level.id}'),
              title: level.label,
              line: level.line,
              onTap: _saving
                  ? null
                  : () => _save(_at(kOnboardingStepNorthStar, level: level.id)),
            ),
            const SizedBox(height: QuietRoomMetrics.space12),
          ],
          const SizedBox(height: QuietRoomMetrics.space4),
          Align(
            alignment: Alignment.centerLeft,
            child: QrQuietLink(
              label: kOnboardingBackLabel,
              onPressed:
                  _saving ? null : () => _save(_at(kOnboardingStepMaterial)),
            ),
          ),
        ],
      );

  Widget _later(QuietRoomTokens t, OnboardingState state) {
    final build = widget.laterSteps[state.step];
    if (build != null) return build(context, state, _save);
    return Column(
      key: const ValueKey('onboarding-later'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrHeading('Almost there'),
        const SizedBox(height: QuietRoomMetrics.space16),
        Text('The next steps are on the way.',
            style: qrText(t, color: t.inkMuted)),
      ],
    );
  }
}
