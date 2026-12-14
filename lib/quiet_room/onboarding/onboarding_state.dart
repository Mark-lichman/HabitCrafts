// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The onboarding step (plan 2026-12-11-onboarding, Task 9, End state 5, A4). One Firestore
// document, `users/{uid}/jp_profile/onboarding`, holds where the learner is in onboarding: the
// step, the material choice, the level answer (Task 14) and `done`. It lives on the account, not
// the device, so the step survives a restart and a switch to another device. The rules let only
// the owner read or write it, signed in with a real account and with a `users/{uid}` profile
// (firebase/firestore.rules, `jpOwner`). Account delete removes it with the rest of
// `users/{uid}`.
//
// Who counts as onboarded ([OnboardingStore.isOnboarded]):
//   * the document exists: its `done` decides, so a goal saved during onboarding does not
//     end it early;
//   * no document: any `jp_goals` document or a course manifest (`jp_course/manifest`)
//     counts as done (A4). An account made before onboarding existed opens Today.
//
// A save merges into the document, so a field a later build wrote stays. A field of the
// wrong type reads as its default. A step this build does not know is kept as written.

import 'package:cloud_firestore/cloud_firestore.dart';

/// The first onboarding step: the welcome.
const String kOnboardingStepWelcome = 'welcome';

/// The step that picks the learner's material.
const String kOnboardingStepMaterial = 'material';

/// Where one account is in onboarding.
class OnboardingState {
  const OnboardingState({
    this.step = kOnboardingStepWelcome,
    this.material,
    this.sampleId,
    this.level,
    this.done = false,
  });

  /// Reads a stored document. A missing field, or one of the wrong type, reads as its
  /// default.
  factory OnboardingState.fromMap(Map<String, dynamic> map) {
    String? text(String key) {
      final v = map[key];
      return v is String && v.isNotEmpty ? v : null;
    }

    return OnboardingState(
      step: text('step') ?? kOnboardingStepWelcome,
      material: text('material'),
      sampleId: text('sampleId'),
      level: text('level'),
      done: map['done'] == true,
    );
  }

  /// The step the learner is on. A later build may write a step this one does not know.
  final String step;

  /// The kind of material the learner chose (`starter`, `sample` or `sheet`, as the kinds
  /// in materials.dart), or null before the choice.
  final String? material;

  /// The sample the learner chose, when [material] is a sample.
  final String? sampleId;

  /// The learner's answer on the level step (Task 14, D4): one of the ids in
  /// onboarding_widget.dart's `kOnboardingLevels`, or null before the answer. Left out of the
  /// document when null, so a save without it keeps the stored answer.
  final String? level;

  /// Onboarding is finished. The start screen then opens Today.
  final bool done;

  Map<String, dynamic> toMap() => {
        'step': step,
        if (material != null) 'material': material,
        if (sampleId != null) 'sampleId': sampleId,
        if (level != null) 'level': level,
        'done': done,
      };
}

/// Whether the account [uid] is onboarded, read from the app's Firestore. The start gate's
/// check (onboarding_gate.dart).
Future<bool> firebaseOnboardingCheck(String uid) =>
    OnboardingStore(firestore: FirebaseFirestore.instance, uid: uid)
        .isOnboarded();

/// One account's onboarding document, and the A4 check for an account made before it.
class OnboardingStore {
  OnboardingStore({required this.firestore, required this.uid});

  final FirebaseFirestore firestore;

  /// The signed-in, non-anonymous user's id.
  final String uid;

  DocumentReference<Map<String, dynamic>> get _doc =>
      firestore.doc('users/$uid/jp_profile/onboarding');

  /// The stored state, or null when the account has no onboarding document.
  Future<OnboardingState?> load() async {
    final data = (await _doc.get()).data();
    return data == null ? null : OnboardingState.fromMap(data);
  }

  /// Saves [state], merged into the document so a field a later build wrote stays.
  Future<void> save(OnboardingState state) =>
      _doc.set(state.toMap(), SetOptions(merge: true));

  /// Whether the start screen opens Today for this account. The document's `done` decides
  /// when it exists. With no document, any goal or a course manifest counts as done (A4).
  Future<bool> isOnboarded() async {
    final state = await load();
    if (state != null) return state.done;
    final found = await Future.wait([
      firestore
          .collection('users/$uid/jp_goals')
          .limit(1)
          .get()
          .then((q) => q.docs.isNotEmpty),
      firestore
          .doc('users/$uid/jp_course/manifest')
          .get()
          .then((d) => d.exists),
    ]);
    return found.any((f) => f);
  }
}
