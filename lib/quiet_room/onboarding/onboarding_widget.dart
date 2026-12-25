// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The onboarding screen at `/onboarding`: the one-screen start (plan
// 2026-12-19-navigation-and-journeys, Task 13, D9, End state 9; first built by plan
// 2026-12-11-onboarding, Task 14). The start gate (onboarding_gate.dart) sends an account here
// until its onboarding document says `done` (onboarding_state.dart). The screen asks one
// question, What will you study? (material_step.dart). A sample or the starter course is added
// here. A sheet is added by its upload, which the step opens while `kSheetUploadReady` is true,
// and the step only moves on with it.
//
// The answer saves the first practice step with `done: true` ([onboardingDone]), then opens
// the first practice session, and Today when it closes ([runFirstPractice], first_day_step.dart).
// So a new account reaches its first practice after one choice past sign-up. No welcome, level,
// goal, habit or tree step comes before or after it: the habit is asked on Today and goals live
// on the Goals tab. A failed save keeps the question on screen, opens nothing, and says why. A
// done account that opens this route sees Go to Today ([FirstDayDoneView]).
//
// On a wide web window the screen sits in one centered column no wider than
// [QuietRoomMetrics.readMax]. No line on it names the writing systems or a test level.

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
import 'first_day_step.dart';
import 'material_step.dart';
import 'onboarding_gate.dart' show OnboardingPlaceholderWidget;
import 'onboarding_state.dart';

/// The one question's heading.
const String kOnboardingQuestion = 'What will you study?';

/// What a learner reads when the document does not load or a step does not save.
const String kOnboardingLoadFailedLine =
    'Your setup did not load. Check the connection and try again.';
const String kOnboardingSaveFailedLine =
    'That did not save. Check the connection and try again.';

/// The reasons a failure carries to the crash reporter.
const String kOnboardingLoadFailedReason = 'onboarding: read failed';
const String kOnboardingSaveFailedReason = 'onboarding: save failed';

/// The `/onboarding` route's screen: the onboarding of the signed-in account, on Firebase.
/// Firebase is reached only when it builds.
class FirebaseOnboardingWidget extends StatelessWidget {
  const FirebaseOnboardingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = currentUserUid;
    return OnboardingWidget(
      key: ValueKey('onboarding-$uid'),
      store: OnboardingStore(firestore: FirebaseFirestore.instance, uid: uid),
      materials: FirebaseMaterials(uid),
      shelf: firebaseSampleShelf(),
      sheetUploader: SheetUploader.firebase(uid),
    );
  }
}

/// Loads the course again at the next read, so the catalog takes in a new material.
void _refreshCatalog() {
  final source = LessonCatalog.source;
  if (source is AccountCourseSource) source.refresh();
}

/// The one-screen start: What will you study?, then the first practice.
class OnboardingWidget extends StatefulWidget {
  const OnboardingWidget({
    super.key,
    required this.store,
    required this.materials,
    required this.shelf,
    this.sheetUploader,
    this.sheetUploadReady = kSheetUploadReady,
    this.onMaterialAdded = _refreshCatalog,
    this.openFirstPractice = openFirstPracticeSession,
    this.openToday = goToday,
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

  /// Opens the first practice session: the Review session. Tests pass their own.
  final OpenFirstPractice openFirstPractice;

  /// Opens Today once the first practice closes. Tests pass their own.
  final OpenToday openToday;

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

  /// Saves [next] and shows it. A failure keeps the question on screen and says why.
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

  /// Ends onboarding with [material], already on the account: a sheet its upload added, or a
  /// material [_pick] added. Saves done, then opens the first practice, then Today.
  Future<void> _added(CourseMaterial material) async {
    widget.onMaterialAdded();
    if (!mounted) return;
    final saved = await _save(onboardingDone(OnboardingState(
        material: material.kind!.name, sampleId: material.sampleId)));
    if (!saved || !mounted) return;
    await runFirstPractice(context,
        open: widget.openFirstPractice, today: widget.openToday);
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
    final step = state.done
        ? FirstDayDoneView(
            onToday: _saving ? null : () => widget.openToday(context))
        : _material(t);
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

  Widget _material(QuietRoomTokens t) => Column(
        key: const ValueKey('onboarding-material'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrHeading(kOnboardingQuestion),
          const SizedBox(height: QuietRoomMetrics.space8),
          Text('Pick one. You can add more later.',
              style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: QuietRoomMetrics.space24),
          MaterialStep(
            shelf: widget.shelf,
            onPick: _pick,
            onSheetAdded: _added,
            uploader: widget.sheetUploader,
            uploadReady: widget.sheetUploadReady,
          ),
        ],
      );
}
