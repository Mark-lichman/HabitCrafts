// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The goal offer of a learner's own study sheet (plan 2026-12-16-sheet-upload-and-extraction,
// Task 5, D4, PIN-4). After Looks right the review screen (sheet_review_widget.dart) opens
// the offer. It lists the small goals a sheet can be linked to ([treeGoalsOf],
// tree_labels.dart), read through the app's shared goal source ([sharedGoalSource]) when no
// source is passed. The goal picked at Add a sheet ([kSheetPickedGoalField]) starts chosen
// (plan 2026-12-26, Task 3.1, PIN-3), so Link still saves and runs the sort. The learner picks the
// goals the sheet helps with, and Link stores their ids in the material's [kGoalIdsField],
// with the material's lean sheet ids in [kLeanSheetIdsField]. The links sit on the material,
// never on the goal document, because a goal save replaces the whole goal document. The
// owner may write these fields (firebase/firestore.rules, `sheetUpdateOk`).
//
// Not now links nothing. With no goal to offer, or when the goals do not load, the offer does
// not open. Each read and write is bounded, so a call that never answers never holds the
// learner on the screen.
//
// Link also runs the AI sort (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3,
// PIN-3, OPM SD4). The review passes the sheet's items and its subject. For a vetted subject
// ([isVettedSubject]) the offer sends the linked small goals and the items to the sort client
// ([SkillSort], in the app the `sortSheetSkills` callable, firebase/sheet_functions/skills.js)
// with a timeout. Each item the reply places under a linked goal goes into the material's
// [kSkillOfField], saved beside [kGoalIdsField] in one material update. A failed or slow sort
// is reported and saves an empty map, so every item goes to the sheet skill and the link
// still saves. An unvetted subject gets no call. An item with nothing for the sort to read,
// as an untitled table has, is left out of the request ([sheetSortItemsOf]), and a long field
// is cut ([skillSortRequestOf]), so one such item never costs the sheet its sort.
//
// Each goal's Little tree and the lesson session's What grew read the links through
// [signedInSheetGoals] (goal_tree_widget.dart, lesson_session_page.dart). On the tree a linked
// skill is no gap, and the sheet's sheet skill shows while a lesson sits in it, and always for
// a subject that is not vetted.
//
// Add a sheet asks which goal first ([pickSheetGoal], [SheetGoalPickerPage], plan 2026-12-26,
// Task 3.1, #638). It lists the same small goals as the offer. A goal gap's Add a sheet for
// this goal skips the picker, since its goal is known. With no goal to offer, or when the
// goals do not load, the picker does not open and the upload opens with no goal. None of
// these also goes on with no goal, so an upload is never blocked.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source_firebase.dart'
    show kSheetReadTimeout, signedInUid;
import '/quiet_room/goals/goal_model.dart' show SmallGoal;
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/lessons/lesson_model.dart' show LessonItem, LessonSheet;
import '/quiet_room/materials.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/sheet_upload.dart' show kSheetPickedGoalField;
import '/quiet_room/tree/tree_labels.dart' show kLittleTreeTitle, treeGoalsOf;

/// The goal offer's words.
const String kGoalOfferTitle = 'Link this sheet to a goal';
const String kGoalOfferLine =
    "Pick each goal this sheet helps with. Each goal's $kLittleTreeTitle then shows the sheet.";
const String kGoalOfferLinkLabel = 'Link';
const String kGoalOfferNotNowLabel = 'Not now';
const String kGoalOfferSavingLine = 'Saving…';
const String kGoalOfferSaveFailedLine =
    'That did not save. Check the connection and try again.';

/// The goal picker's words (Add a sheet, plan 2026-12-26, Task 3.1, #638).
const String kSheetGoalPickTitle = 'Which goal is this sheet for?';
const String kSheetGoalPickLine =
    'Pick the goal first. After the sheet is read, you can link it to more goals.';
const String kSheetGoalPickNoneLabel = 'None of these';

/// The reasons a failure carries to the crash reporter.
const String kSheetGoalPickLoadReason = 'goal picker goals load';
const String kPickedGoalReadReason = 'goal offer picked goal read';
const String kGoalLinkSaveReason = 'goal offer link';
const String kGoalOfferLoadReason = 'goal offer goals load';
const String kGoalLinksReadReason = 'goal links read';
const String kSkillSortReason = 'goal offer skill sort';

/// The callable that sorts a sheet's items under small goals
/// (firebase/sheet_functions/skills.js).
const String kSkillSortFunction = 'sortSheetSkills';

/// The region the sheet functions run in (firebase/sheet_functions).
const String kSheetFunctionsRegion = 'us-central1';

/// How long the AI sort may take before Link saves an empty map.
const Duration kSkillSortTimeout = Duration(seconds: 30);

/// One item of a sheet that the AI sort places: its lesson item id, and what the sort
/// reads, its surface, meaning and kind.
@immutable
class SheetSortItem {
  const SheetSortItem({
    required this.id,
    required this.surface,
    required this.meaning,
    required this.kind,
  });

  /// The lesson item id, the key of [kSkillOfField]. It is never sent.
  final String id;
  final String surface;
  final String meaning;

  /// The lesson item kind's name: `word`, `pattern`, `sentence` or `table`.
  final String kind;

  @override
  bool operator ==(Object other) =>
      other is SheetSortItem &&
      other.id == id &&
      other.surface == surface &&
      other.meaning == meaning &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(id, surface, meaning, kind);

  @override
  String toString() => 'SheetSortItem($id, $surface, $kind)';
}

/// The longest field the sort callable reads: `MAX_FIELD_CHARS` in
/// firebase/sheet_functions/skills.js. A longer goal field refuses the whole request there,
/// so [skillSortRequestOf] cuts each field to it.
const int kSkillSortFieldChars = 500;

/// [text] cut to [kSkillSortFieldChars] UTF-16 units, as the callable counts them, and never
/// between the halves of a surrogate pair.
String skillSortField(String text) {
  if (text.length <= kSkillSortFieldChars) return text;
  final last = text.codeUnitAt(kSkillSortFieldChars - 1);
  final splitsPair = last >= 0xD800 && last <= 0xDBFF;
  return text.substring(
      0, splitsPair ? kSkillSortFieldChars - 1 : kSkillSortFieldChars);
}

/// What the sort reads as the surface of [item]: its label, else its meaning when the label
/// is blank, as an untitled table's is. Null when both are blank: the sort has nothing to
/// read.
String? _sortSurfaceOf(LessonItem item) {
  if (item.label.trim().isNotEmpty) return item.label;
  if (item.en.trim().isNotEmpty) return item.en;
  return null;
}

/// The items of [sheets] the AI sort places: each lesson item once, in sheet and lesson
/// order. An item with nothing for the sort to read ([_sortSurfaceOf]) is left out, so it
/// goes to the sheet skill and the other items still sort.
List<SheetSortItem> sheetSortItemsOf(Iterable<LessonSheet> sheets) {
  final seen = <String>{};
  return [
    for (final s in sheets)
      for (final l in s.lessons)
        for (final i in l.items)
          if (seen.add(i.id))
            if (_sortSurfaceOf(i) case final String surface)
              SheetSortItem(
                  id: i.id, surface: surface, meaning: i.en, kind: i.kind.name),
  ];
}

/// The request the [kSkillSortFunction] callable takes for [goals] and [items]: each goal's
/// id, can-do line and key phrase, and each item's surface, meaning and kind, in order, each
/// field cut by [skillSortField]. An item id is never sent.
Map<String, Object?> skillSortRequestOf(
        List<SmallGoal> goals, List<SheetSortItem> items) =>
    {
      'goals': [
        for (final g in goals)
          {
            'id': g.id,
            'canDo': skillSortField(g.canDo),
            'keyPhrase': skillSortField(g.keyPhrase),
          }
      ],
      'items': [
        for (final i in items)
          {
            'surface': skillSortField(i.surface),
            'meaning': skillSortField(i.meaning),
            'kind': skillSortField(i.kind),
          }
      ],
    };

/// Sorts [items] under [goals]: the reply holds one small goal id, or null, per item, in
/// item order. Throws when the sort fails.
typedef SkillSort = Future<List<String?>> Function(
    List<SmallGoal> goals, List<SheetSortItem> items);

/// The app's [SkillSort]: the [kSkillSortFunction] callable, sent [skillSortRequestOf].
Future<List<String?>> firebaseSkillSort(
    List<SmallGoal> goals, List<SheetSortItem> items) async {
  final callable = FirebaseFunctions.instanceFor(region: kSheetFunctionsRegion)
      .httpsCallable(kSkillSortFunction,
          options: HttpsCallableOptions(timeout: kSkillSortTimeout));
  final reply = await callable.call<Object?>(skillSortRequestOf(goals, items));
  return skillSortReplyOf(reply.data);
}

/// The goal ids of a sort reply `{skills: [id or null, …]}`. Throws a [FormatException] for
/// any other shape.
List<String?> skillSortReplyOf(Object? data) {
  final skills = data is Map ? data['skills'] : null;
  if (skills is! List || skills.any((s) => s != null && s is! String)) {
    throw const FormatException('the skill sort reply holds no skills list');
  }
  return [for (final s in skills) s as String?];
}

/// The skill map of a sort [reply] for [items]: each item id to the goal the reply names,
/// when it is one of [goalIds]. An item the reply places nowhere is left out, so it goes to
/// the sheet skill. Throws a [FormatException] when the reply does not hold one entry per
/// item.
Map<String, String> skillMapOf(
    List<SheetSortItem> items, List<String?> reply, Iterable<String> goalIds) {
  if (reply.length != items.length) {
    throw FormatException(
        'the skill sort gave ${reply.length} answers for ${items.length} items');
  }
  final goals = goalIds.toSet();
  return {
    for (final (k, i) in items.indexed)
      if (reply[k] case final String g when goals.contains(g)) i.id: g,
  };
}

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
  /// in place of any links it had, with the AI sort's [skillOf] map in the same update.
  Future<void> save(
      String materialId, List<String> goalIds, List<String> leanSheetIds,
      {Map<String, String> skillOf = const {}}) {
    final fields = <String, Object?>{
      kGoalIdsField: goalIds,
      kLeanSheetIdsField: leanSheetIds,
      kSkillOfField: skillOf,
    };
    final update = _update ??
        (String id, Map<String, Object?> f) => _materials.doc(id).update(f);
    return update(materialId, fields).timeout(timeout);
  }

  /// The small goal id the learner picked at Add a sheet for the material [materialId]
  /// ([kSheetPickedGoalField]), or null when none was picked.
  Future<String?> pickedGoal(String materialId) async {
    final snap = await _materials.doc(materialId).get().timeout(timeout);
    final id = snap.data()?[kSheetPickedGoalField];
    return id is String && id.isNotEmpty ? id : null;
  }

  /// Each ready sheet's lean sheet id to the goal ids it is linked to ([goalLinksBySheet]).
  Future<Map<String, Set<String>>> bySheet() async {
    final snap = await _materials.get().timeout(timeout);
    return goalLinksBySheet([
      for (final d in snap.docs) CourseMaterial.fromMap(d.id, d.data()),
    ]);
  }
}

/// The goal links of the learner's own sheets ([SheetGoalLinks.bySheet]), read by [load] when
/// it is given, else for the signed-in account. None signed out, or when the read fails
/// (reported).
Future<Map<String, Set<String>>> signedInSheetGoals(
    {Future<Map<String, Set<String>>> Function()? load}) async {
  try {
    if (load != null) return await load();
    final uid = signedInUid();
    if (uid == null) return const {};
    return await SheetGoalLinks.firebase(uid).bySheet();
  } catch (e, s) {
    reportCaught(e, s, reason: kGoalLinksReadReason);
    return const {};
  }
}

/// Opens the goal offer of the material [materialId] over [context], and completes when the
/// learner leaves it. Reads the goals from [goals], or the app's shared goal source when null.
/// With no goal to offer, or when the goals fail or pass [timeout] (reported), it opens
/// nothing. [items], [subject], [sort] and [sortTimeout] feed the AI sort at Link
/// ([GoalOfferPage]).
Future<void> openGoalOffer(
  BuildContext context, {
  required SheetGoalLinks links,
  required String materialId,
  required List<String> leanSheetIds,
  GoalSource? goals,
  Duration timeout = kSheetReadTimeout,
  List<SheetSortItem> items = const [],
  String subject = kSubjectJapanese,
  SkillSort? sort,
  Duration sortTimeout = kSkillSortTimeout,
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
  // The goal picked at Add a sheet starts chosen. A failed read starts with none (reported).
  String? picked;
  try {
    picked = await links.pickedGoal(materialId);
  } catch (e, s) {
    reportCaught(e, s, reason: kPickedGoalReadReason);
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => GoalOfferPage(
      links: links,
      materialId: materialId,
      leanSheetIds: leanSheetIds,
      goals: offer,
      chosen: {if (picked != null) picked},
      items: items,
      subject: subject,
      sort: sort,
      sortTimeout: sortTimeout,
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
    this.chosen = const {},
    this.items = const [],
    this.subject = kSubjectJapanese,
    this.sort,
    this.sortTimeout = kSkillSortTimeout,
  });

  final SheetGoalLinks links;
  final String materialId;
  final List<String> leanSheetIds;

  /// The small goals to offer, in the order shown.
  final List<SmallGoal> goals;

  /// The goal ids that start chosen: the goal picked at Add a sheet (PIN-3). An id that is
  /// not in [goals] is left out.
  final Set<String> chosen;

  /// The sheet's items, for the AI sort ([sheetSortItemsOf]).
  final List<SheetSortItem> items;

  /// The sheet's subject. Only a vetted subject gets the sort ([isVettedSubject]).
  final String subject;

  /// The AI sort client. Null sorts nothing, so every item goes to the sheet skill, as a
  /// failed sort does.
  final SkillSort? sort;

  /// How long [sort] may take.
  final Duration sortTimeout;

  @override
  State<GoalOfferPage> createState() => _GoalOfferPageState();
}

class _GoalOfferPageState extends State<GoalOfferPage> {
  final Set<String> _chosen = {};
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _chosen.addAll([
      for (final g in widget.goals)
        if (widget.chosen.contains(g.id)) g.id
    ]);
  }

  /// The last sort's goal ids and map, so a Link retried after a failed save sorts the same
  /// goals only once.
  (String, Map<String, String>)? _sorted;

  /// The AI sort's map for the linked [goals], or an empty map when the subject is not
  /// vetted, there is no item or no client, or the sort fails or passes its timeout
  /// (reported). It never throws, so a failed sort never blocks the link.
  Future<Map<String, String>> _skillOf(List<SmallGoal> goals) async {
    final sort = widget.sort;
    if (sort == null ||
        widget.items.isEmpty ||
        !isVettedSubject(widget.subject)) {
      return const {};
    }
    final key = [for (final g in goals) g.id].join('\n');
    if (_sorted case (final k, final map) when k == key) return map;
    try {
      final reply = await sort(goals, widget.items).timeout(widget.sortTimeout);
      final map =
          skillMapOf(widget.items, reply, [for (final g in goals) g.id]);
      _sorted = (key, map);
      return map;
    } catch (e, s) {
      reportCaught(e, s, reason: kSkillSortReason);
      return const {};
    }
  }

  Future<void> _link() async {
    if (_busy || _chosen.isEmpty) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final linked = [
      for (final g in widget.goals)
        if (_chosen.contains(g.id)) g
    ];
    final skillOf = await _skillOf(linked);
    try {
      await widget.links.save(
        widget.materialId,
        [for (final g in linked) g.id],
        widget.leanSheetIds,
        skillOf: skillOf,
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

/// What the goal picker of Add a sheet returned: the small goal the learner picked, or null
/// for None of these, or when no goal could be offered.
class SheetGoalPick {
  const SheetGoalPick(this.goalId);

  final String? goalId;
}

/// Asks which goal a new sheet is for, before its upload (plan 2026-12-26, Task 3.1, #638).
/// Reads the goals from [goals], or the app's shared goal source when null. Completes with
/// the pick, or null when the learner went back. With no goal to offer, or when the goals
/// fail or pass [timeout] (reported), it opens nothing and completes with no goal, so the
/// upload still opens.
Future<SheetGoalPick?> pickSheetGoal(
  BuildContext context, {
  GoalSource? goals,
  Duration timeout = kSheetReadTimeout,
}) async {
  List<SmallGoal> offer;
  try {
    offer = treeGoalsOf(
        await (goals ?? sharedGoalSource()).load().timeout(timeout));
  } catch (e, s) {
    reportCaught(e, s, reason: kSheetGoalPickLoadReason);
    return const SheetGoalPick(null);
  }
  if (offer.isEmpty) return const SheetGoalPick(null);
  if (!context.mounted) return null;
  return Navigator.of(context).push<SheetGoalPick>(MaterialPageRoute(
    builder: (_) => SheetGoalPickerPage(goals: offer),
  ));
}

/// The goal picker of Add a sheet: one row per small goal, and None of these. A tap pops
/// with the pick.
class SheetGoalPickerPage extends StatelessWidget {
  const SheetGoalPickerPage({super.key, required this.goals});

  /// The small goals to offer, in the order shown.
  final List<SmallGoal> goals;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Scaffold(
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
                  key: const ValueKey('sheet-goal-picker'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const QrHeading(kSheetGoalPickTitle),
                    const SizedBox(height: QuietRoomMetrics.space8),
                    Text(kSheetGoalPickLine, style: qrText(t, size: 15)),
                    const SizedBox(height: QuietRoomMetrics.space16),
                    for (final g in goals) ...[
                      QrSecondaryButton(
                        key: ValueKey('sheet-goal-pick ${g.id}'),
                        label: g.canDo,
                        onPressed: () =>
                            Navigator.of(context).pop(SheetGoalPick(g.id)),
                      ),
                      const SizedBox(height: QuietRoomMetrics.space8),
                    ],
                    const SizedBox(height: QuietRoomMetrics.space8),
                    Align(
                      child: QrQuietLink(
                        key: const ValueKey('sheet-goal-pick-none'),
                        label: kSheetGoalPickNoneLabel,
                        onPressed: () => Navigator.of(context)
                            .pop(const SheetGoalPick(null)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
