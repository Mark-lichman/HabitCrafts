// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The goal offer of a learner's own study sheet (plan 2026-12-16-sheet-upload-and-extraction,
// Task 5, D4, PIN-4). After Looks right the review screen (sheet_review_widget.dart) opens
// the offer. It lists the small goals Your tree shows ([treeGoalsOf]), read through the app's
// shared goal source ([sharedGoalSource]) when no source is passed. The learner picks the
// goals the sheet helps with, and Link stores their ids in the material's [kGoalIdsField],
// with the material's lean sheet ids in [kLeanSheetIdsField]. The links sit on the material,
// never on the goal document, because a goal save replaces the whole goal document. The
// owner may write these fields (firebase/firestore.rules, `sheetUpdateOk`).
//
// Not now links nothing. With no goal to offer, or when the goals do not load, the offer does
// not open. Each read and write is bounded, so a call that never answers never holds the
// learner on the screen.
//
// Your tree reads the links ([SheetGoalLinks.bySheet]) and hands them to the tree model
// (learning_tree.dart): a linked goal is no gap, and the sheet shows under it.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source_firebase.dart' show kSheetReadTimeout;
import '/quiet_room/goals/goal_model.dart' show SmallGoal;
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/materials.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/your_tree_widget.dart' show treeGoalsOf;

/// The goal offer's words.
const String kGoalOfferTitle = 'Link this sheet to a goal';
const String kGoalOfferLine =
    'Pick each goal this sheet helps with. Your tree then shows the sheet under it.';
const String kGoalOfferLinkLabel = 'Link';
const String kGoalOfferNotNowLabel = 'Not now';
const String kGoalOfferSavingLine = 'Saving…';
const String kGoalOfferSaveFailedLine =
    'That did not save. Check the connection and try again.';

/// The reasons a failure carries to the crash reporter.
const String kGoalLinkSaveReason = 'goal offer link';
const String kGoalOfferLoadReason = 'goal offer goals load';
const String kGoalLinksReadReason = 'goal links read';

/// Writes [fields] over the material [materialId].
typedef UpdateMaterial = Future<void> Function(
    String materialId, Map<String, Object?> fields);

/// Stores and reads the goal links of an account's sheets: `users/{uid}/jp_materials`.
class SheetGoalLinks {
  SheetGoalLinks({
    required this.uid,
    required this.firestore,
    this.timeout = kSheetReadTimeout,
    UpdateMaterial? update,
  }) : _update = update;

  /// The signed-in account's links, on Firebase.
  factory SheetGoalLinks.firebase(String uid) =>
      SheetGoalLinks(uid: uid, firestore: FirebaseFirestore.instance);

  final String uid;
  final FirebaseFirestore firestore;

  /// How long one read or write may take. A call past it throws a `TimeoutException`.
  final Duration timeout;

  final UpdateMaterial? _update;

  CollectionReference<Map<String, dynamic>> get _materials =>
      firestore.collection('users/$uid/jp_materials');

  /// Links the material [materialId], whose lean sheets are [leanSheetIds], to [goalIds],
  /// in place of any links it had.
  Future<void> save(
      String materialId, List<String> goalIds, List<String> leanSheetIds) {
    final fields = <String, Object?>{
      kGoalIdsField: goalIds,
      kLeanSheetIdsField: leanSheetIds,
    };
    final update = _update ??
        (String id, Map<String, Object?> f) => _materials.doc(id).update(f);
    return update(materialId, fields).timeout(timeout);
  }

  /// Each ready sheet's lean sheet id to the goal ids it is linked to ([goalLinksBySheet]).
  Future<Map<String, Set<String>>> bySheet() async {
    final snap = await _materials.get().timeout(timeout);
    return goalLinksBySheet([
      for (final d in snap.docs) CourseMaterial.fromMap(d.id, d.data()),
    ]);
  }
}

/// Opens the goal offer of the material [materialId] over [context], and completes when the
/// learner leaves it. Reads the goals from [goals], or the app's shared goal source when null.
/// With no goal to offer, or when the goals fail or pass [timeout] (reported), it opens
/// nothing.
Future<void> openGoalOffer(
  BuildContext context, {
  required SheetGoalLinks links,
  required String materialId,
  required List<String> leanSheetIds,
  GoalSource? goals,
  Duration timeout = kSheetReadTimeout,
}) async {
  List<SmallGoal> offer;
  try {
    offer = treeGoalsOf(
        await (goals ?? sharedGoalSource()).load().timeout(timeout));
  } catch (e, s) {
    reportCaught(e, s, reason: kGoalOfferLoadReason);
    return;
  }
  if (offer.isEmpty || !context.mounted) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => GoalOfferPage(
      links: links,
      materialId: materialId,
      leanSheetIds: leanSheetIds,
      goals: offer,
    ),
  ));
}

/// The goal offer. See the file comment.
class GoalOfferPage extends StatefulWidget {
  const GoalOfferPage({
    super.key,
    required this.links,
    required this.materialId,
    required this.leanSheetIds,
    required this.goals,
  });

  final SheetGoalLinks links;
  final String materialId;
  final List<String> leanSheetIds;

  /// The small goals to offer, in the order shown.
  final List<SmallGoal> goals;

  @override
  State<GoalOfferPage> createState() => _GoalOfferPageState();
}

class _GoalOfferPageState extends State<GoalOfferPage> {
  final Set<String> _chosen = {};
  bool _busy = false;
  bool _failed = false;

  Future<void> _link() async {
    if (_busy || _chosen.isEmpty) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.links.save(
        widget.materialId,
        [
          for (final g in widget.goals)
            if (_chosen.contains(g.id)) g.id
        ],
        widget.leanSheetIds,
      );
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalLinkSaveReason);
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: t.canvas,
        appBar: AppBar(
          backgroundColor: t.canvas,
          foregroundColor: t.ink,
          elevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
                child: Padding(
                  padding: const EdgeInsets.all(QuietRoomMetrics.gutter),
                  child: Column(
                    key: ValueKey('goal-offer-page ${widget.materialId}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const QrHeading(kGoalOfferTitle),
                      const SizedBox(height: QuietRoomMetrics.space8),
                      Text(kGoalOfferLine, style: qrText(t, size: 15)),
                      const SizedBox(height: QuietRoomMetrics.space16),
                      for (final g in widget.goals)
                        CheckboxListTile(
                          key: ValueKey('goal-offer ${g.id}'),
                          value: _chosen.contains(g.id),
                          title: Text(g.canDo, style: qrText(t, size: 15)),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          onChanged: _busy
                              ? null
                              : (on) => setState(() => on == true
                                  ? _chosen.add(g.id)
                                  : _chosen.remove(g.id)),
                        ),
                      const SizedBox(height: QuietRoomMetrics.space16),
                      QrPrimaryButton(
                        key: const ValueKey('goal-offer-link'),
                        label: kGoalOfferLinkLabel,
                        onPressed: _busy || _chosen.isEmpty ? null : _link,
                      ),
                      if (_busy) ...[
                        const SizedBox(height: QuietRoomMetrics.space12),
                        Text(kGoalOfferSavingLine,
                            style: qrText(t, color: t.inkMuted)),
                      ],
                      if (_failed) ...[
                        const SizedBox(height: QuietRoomMetrics.space12),
                        Text(kGoalOfferSaveFailedLine,
                            style: qrText(t, color: t.clay600)),
                      ],
                      const SizedBox(height: QuietRoomMetrics.space8),
                      Align(
                        child: QrQuietLink(
                          key: const ValueKey('goal-offer-not-now'),
                          label: kGoalOfferNotNowLabel,
                          onPressed:
                              _busy ? null : () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
