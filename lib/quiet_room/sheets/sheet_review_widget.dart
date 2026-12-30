// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The review screen of a learner's own study sheet (plan 2026-12-16-sheet-upload-and-extraction,
// Task 4, D3, D17, PIN-3, PIN-17). The extraction has written the sheet's lean records to
// `users/{uid}/sheets/{id}/lean.json` and moved the material to `review`
// (firebase/sheet_functions/extract.js). The screen shows:
// - the found items, each with its kana and meaning. The learner can fix an item's words or
//   remove it. An example can be removed too;
// - a Check mark on each item and example whose Japanese came from a picture or from romaji
//   (`from`: `picture` or `romaji`), for the learner to check before Looks right (D17);
// - each correction's wrong sentence and its reason, the sheet's tip boxes (`notes`), its
//   patterns and its tables;
// - the lesson cut: the lessons plan 1's lesson building cuts from the records as they stand;
// - a "Something may be missing" line when a warning on the sheet's material starts with
//   `count gap:` (plan 2026-12-19-navigation-and-journeys, Task 18, #567). The extraction's
//   count check writes those warnings (firebase/sheet_functions/extract.js). The warnings
//   read never holds the review: a failed read is reported and shows no line.
// Looks right writes the records back with the learner's edits, then moves the material's
// `status` from `review` to `ready`, the one change the rules let the owner make
// (firebase/firestore.rules). Only then do the sheet's lessons join the learner's lessons
// (`withReadySheets` in lesson_builder.dart): nothing joins practice before Looks right.
// The save is bounded by [kSheetSaveTimeout]. A save past it frees Back, though the late
// write may still land. [SheetReviewer] holds the save per account and sheet until it
// settles, and the hold outlives the page, so a page reopened after Back reads it too.
// While the hold is set, Looks right, Fix and Remove stay off and a muted line says the
// last save is still going. So two writes of the lean file never overlap, no edit is made
// that the late write would drop, and a retry after a late write shows the not-in-review
// line.
//
// Once the sheet is ready, the screen opens the goal offer (Task 5, D4, PIN-4,
// goal_linking_widget.dart), then closes. It passes the offer the items of the lesson cut
// ([sheetSortItemsOf]), the material's subject and the reviewer's AI sort, which Link runs
// (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3, PIN-3). A subject read that
// fails is reported and reads as Japanese, as an absent field does (A2).
//
// Every Firebase client is a parameter, so tests run on fake_cloud_firestore and a map of
// files.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart' show CourseUnavailable;
import '/quiet_room/course_source_firebase.dart';
import '/quiet_room/goals/goal_source.dart' show GoalSource;
import '/quiet_room/lessons/lesson_builder.dart' show buildLeanSheets;
import '/quiet_room/lessons/lesson_model.dart';
import '/quiet_room/materials.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'goal_linking_widget.dart';

/// The review screen's words.
const String kSheetReviewTitle = 'Check your sheet';
const String kSheetReviewIntroLine =
    'This is what we found on your sheet. Fix or remove anything that is wrong, then tap '
    'Looks right. Nothing joins your practice before that.';
const String kSheetReviewCheckLine =
    'Lines marked Check came from a picture or from romaji, so make sure they are right.';
const String kSheetReviewWordsHeading = 'Words';
const String kSheetReviewExamplesHeading = 'Sentences';
const String kSheetReviewPatternsHeading = 'Patterns';
const String kSheetReviewTablesHeading = 'Tables';
const String kSheetReviewNotesHeading = 'Tips from the sheet';
const String kSheetReviewLessonsHeading = 'Your lessons';
const String kSheetReviewNoLessonsLine =
    'Nothing is left to learn. Keep at least one word or sentence.';
const String kLooksRightLabel = 'Looks right';
const String kSheetReviewLoadFailedLine =
    'Your sheet did not load. Check the connection and try again.';
const String kSheetReviewSaveFailedLine =
    'That did not save. Check the connection and try again.';
const String kSheetReviewNotInReviewLine =
    'This sheet is no longer waiting for your check. Go back to Library > Lessons.';
const String kSheetReviewLoadingLine = 'Loading your sheet…';
const String kSheetReviewSavingLine = 'Saving your sheet…';

/// Shown when the extraction's count check found fewer records than the sheet prints
/// (#567): a material warning that starts with [kCountGapPrefix].
const String kSheetReviewMissingLine =
    'Something may be missing. Your sheet seems to hold more than we found, so compare '
    'it with this list.';

/// The start of each count-check warning: `COUNT_GAP` in firebase/sheet_functions/lean.js.
const String kCountGapPrefix = 'count gap:';

/// The reason a failed warnings read carries to the crash reporter.
const String kSheetReviewWarningsReason = 'sheet review warnings';
const String kSheetReviewSubjectReason = 'sheet review subject';

/// Whether [warnings] hold a count gap, so the review shows [kSheetReviewMissingLine].
bool hasCountGap(Iterable<String> warnings) =>
    warnings.any((w) => w.startsWith(kCountGapPrefix));

/// Shown while a held save still runs, after the bound or on a page reopened during the
/// hold, so the learner knows why Looks right is off.
const String kSheetReviewStillSavingLine =
    'Your last save is still going. Looks right comes back when it ends.';

/// How long Looks right may take to save before the screen frees Back.
/// Looks right itself stays off until the save settles.
/// The bound covers a Firestore read, a Storage write and a Firestore update, so it is
/// longer than [kSheetReadTimeout].
const Duration kSheetSaveTimeout = Duration(seconds: 30);
const String kSheetReviewTryAgainLabel = 'Try again';

/// The Check marks (D17).
const String kCheckPictureLabel = 'Check: from a picture';
const String kCheckRomajiLabel = 'Check: from romaji';

/// The fix dialog's words.
const String kFixItemTitle = 'Fix this word';
const String kFixSurfaceLabel = 'As the sheet prints it';
const String kFixKanaLabel = 'Kana';
const String kFixMeaningLabel = 'Meaning';
const String kFixSaveLabel = 'Save';
const String kFixCancelLabel = 'Cancel';
const String kFixLabel = 'Fix';
const String kRemoveLabel = 'Remove';

/// The words a correction shows beside its sentence.
const String kWrongPrefix = 'Not: ';
const String kWhyPrefix = 'Why: ';

/// The button on a sheet's job that opens the review.
const String kCheckSheetLabel = 'Check your sheet';

/// The reasons a failure carries to the crash reporter.
const String kSheetReviewLoadReason = 'sheet review load';
const String kSheetReviewSaveReason = 'sheet review Looks right';

/// The `from` values the review marks for a check (D17).
const String kFromPicture = 'picture';
const String kFromRomaji = 'romaji';

/// The Check label of a record whose `from` is [from], or null for one the page printed.
String? checkLabelOf(Object? from) => switch (from) {
      kFromPicture => kCheckPictureLabel,
      kFromRomaji => kCheckRomajiLabel,
      _ => null,
    };

/// "1 thing to learn", "3 things to learn".
String _things(int n) => n == 1 ? '1 thing to learn' : '$n things to learn';

/// The lesson cut's line for [lesson]: its number, its item count and its minutes.
String lessonCutLine(Lesson lesson) {
  return 'Lesson ${lesson.number} · ${_things(lesson.items.length)} · '
      'about ${lesson.shownMinutes} min';
}

/// Writes bytes to a Storage path with a content type.
typedef WriteSheetFile = Future<void> Function(
    String path, Uint8List bytes, String contentType);

/// Thrown by [SheetReviewer.confirm] when the sheet is not waiting for its check.
class SheetNotInReview implements Exception {
  const SheetNotInReview(this.sheetId, this.status);

  final String sheetId;
  final Object? status;

  @override
  String toString() => 'SheetNotInReview: $sheetId is ${status ?? 'absent'}';
}

/// Reads a sheet's lean records for its review, and marks it ready at Looks right.
class SheetReviewer {
  SheetReviewer({
    required this.uid,
    required this.firestore,
    required this.read,
    required this.write,
    DateTime Function()? now,
    this.sort,
  }) : now = now ?? DateTime.now;

  /// The signed-in account's reviewer, on Firebase, with the app's AI sort.
  factory SheetReviewer.firebase(String uid) => SheetReviewer(
        uid: uid,
        firestore: FirebaseFirestore.instance,
        sort: firebaseSkillSort,
        read: (path) =>
            FirebaseStorage.instance.ref(path).getData(32 * 1024 * 1024),
        write: (path, bytes, type) async {
          await FirebaseStorage.instance
              .ref(path)
              .putData(bytes, SettableMetadata(contentType: type));
        },
      );

  final String uid;
  final FirebaseFirestore firestore;
  final ReadSheetFile read;
  final WriteSheetFile write;
  final DateTime Function() now;

  /// The AI sort the goal offer runs at Link ([SkillSort], plan
  /// 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3). Null sorts nothing, so every item
  /// goes to the sheet skill, as a failed sort does.
  final SkillSort? sort;

  CollectionReference<Map<String, dynamic>> get _materials =>
      firestore.collection('users/$uid/jp_materials');

  /// The Looks right saves still running, per Firestore, account and sheet. It outlives
  /// the review page and the reviewer, because both callers build a fresh reviewer and a
  /// fresh page on each open. An entry is removed when its save settles.
  static final Map<(FirebaseFirestore, String, String), Future<void>>
      _inFlight = {};

  /// The Looks right save of [sheetId] that still runs, or null when none does. A page
  /// reopened after Back reads it, so Looks right stays off until the first save settles.
  Future<void>? saving(String sheetId) => _inFlight[(firestore, uid, sheetId)];

  /// The sheets waiting for the learner's check (`review`), oldest added first.
  Future<List<String>> waiting() async => (await jobs()).waiting;

  /// The sheets the extraction could not read ([kSheetFailed]), oldest added first.
  Future<List<String>> failed() async => (await jobs()).failed;

  /// The sheets waiting for the learner's check and the sheets that failed, from one read
  /// of the materials, each oldest added first. Library > Lessons draws a row for each
  /// (`SheetJobsPanel`, #565).
  Future<({List<String> waiting, List<String> failed})> jobs() async {
    final docs = (await _materials.get()).docs;
    return (
      waiting: sheetIdsWithStatus(docs, kSheetReview),
      failed: sheetIdsWithStatus(docs, kSheetFailed),
    );
  }

  /// The warnings the extraction wrote on the sheet [sheetId]'s material (`warnings`,
  /// firebase/sheet_functions/extract.js), or none when it has none. An entry that is not
  /// text is skipped.
  Future<List<String>> warnings(String sheetId) async {
    if (!isSheetId(sheetId)) {
      throw CourseUnavailable('not a sheet id: $sheetId');
    }
    final raw = (await _materials.doc(sheetId).get()).data()?['warnings'];
    return [
      if (raw is List)
        for (final w in raw)
          if (w is String) w
    ];
  }

  /// The subject of the sheet [sheetId]'s material ([kSubjectField]), Japanese when absent
  /// ([subjectOf]).
  Future<String> subject(String sheetId) async {
    if (!isSheetId(sheetId)) {
      throw CourseUnavailable('not a sheet id: $sheetId');
    }
    return subjectOf(
        (await _materials.doc(sheetId).get()).data()?[kSubjectField]);
  }

  /// The sheet [sheetId]'s lean file, decoded. Throws [CourseUnavailable] when it is absent
  /// and a [FormatException] when it is not lean records.
  Future<Map<String, Object?>> load(String sheetId) async {
    if (!isSheetId(sheetId)) {
      throw CourseUnavailable('not a sheet id: $sheetId');
    }
    final path = sheetLeanPath(uid, sheetId);
    final bytes = await read(path);
    if (bytes == null) throw CourseUnavailable('$path is empty');
    final doc = json.decode(utf8.decode(bytes));
    if (doc is! Map<String, Object?>) {
      throw const FormatException(
          '$kSheetLeanFile: the top level is not an object');
    }
    LeanDoc.fromJson(doc);
    return doc;
  }

  /// Looks right: writes [doc], the records with the learner's edits, over the sheet's lean
  /// file, then moves its material from `review` to `ready`. Throws [SheetNotInReview] when
  /// the material is not in review, before anything is written.
  ///
  /// The save is held in [saving] until it settles. A confirm of a sheet whose earlier
  /// save still runs waits for that save first, so two writes of the lean file never
  /// overlap.
  Future<void> confirm(String sheetId, Map<String, Object?> doc) {
    final key = (firestore, uid, sheetId);
    final prior = _inFlight[key];
    final save = prior == null
        ? _confirm(sheetId, doc)
        : prior
            .then((_) {}, onError: (Object _) {})
            .then((_) => _confirm(sheetId, doc));
    _inFlight[key] = save;
    // A listener of [save] itself, so the entry is gone before any caller's listener runs.
    save.whenComplete(() {
      if (identical(_inFlight[key], save)) _inFlight.remove(key);
    }).ignore();
    return save;
  }

  Future<void> _confirm(String sheetId, Map<String, Object?> doc) async {
    if (!isSheetId(sheetId)) {
      throw CourseUnavailable('not a sheet id: $sheetId');
    }
    LeanDoc.fromJson(doc);
    final ref = _materials.doc(sheetId);
    final status = (await ref.get()).data()?['status'];
    if (status != kSheetReview) throw SheetNotInReview(sheetId, status);
    await write(sheetLeanPath(uid, sheetId),
        Uint8List.fromList(utf8.encode(json.encode(doc))), 'application/json');
    await ref.update({'status': kSheetReady, 'readyAt': now().toUtc()});
  }
}

/// Opens the review of the sheet [sheetId] over [context]. Completes true when the learner
/// tapped Looks right and the sheet is ready. [goals] feeds the goal offer after Looks right,
/// and null reads the app's shared goal source.
Future<bool> openSheetReview(BuildContext context,
    {required SheetReviewer reviewer,
    required String sheetId,
    GoalSource? goals,
    Duration saveTimeout = kSheetSaveTimeout}) async {
  final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => SheetReviewPage(
        reviewer: reviewer,
        sheetId: sheetId,
        goals: goals,
        saveTimeout: saveTimeout),
  ));
  return done ?? false;
}

/// The review screen. See the file comment.
class SheetReviewPage extends StatefulWidget {
  const SheetReviewPage({
    super.key,
    required this.reviewer,
    required this.sheetId,
    this.goals,
    this.saveTimeout = kSheetSaveTimeout,
  });

  final SheetReviewer reviewer;
  final String sheetId;

  /// The goals the goal offer reads after Looks right. Null reads the app's shared goal
  /// source (`sharedGoalSource`).
  final GoalSource? goals;

  /// How long Looks right may take to save: [kSheetSaveTimeout].
  final Duration saveTimeout;

  @override
  State<SheetReviewPage> createState() => _SheetReviewPageState();
}

typedef _Json = Map<String, Object?>;

class _SheetReviewPageState extends State<SheetReviewPage> {
  _Json? _doc;
  bool _loadFailed = false;
  bool _busy = false;

  /// The Looks right save of this sheet that still runs, held by [SheetReviewer.saving]
  /// until it settles. The hold outlives this page, so a page reopened after Back reads
  /// the same save. A save past the bound frees Back but may still write the lean file, so
  /// Looks right, Fix and Remove stay off until it settles: two writes of the lean file
  /// never overlap, and no edit is made that the late write would drop.
  Future<void>? get _saving => widget.reviewer.saving(widget.sheetId);

  /// Why the last Looks right did not save, or null when it has not failed.
  String? _saveFailedLine;

  /// Whether a save runs: this page's own bounded wait, or a held save past it.
  bool get _locked => _busy || _saving != null;

  /// Whether the material's warnings hold a count gap ([hasCountGap]).
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadWarnings());
    if (_saving case final save?) _watch(save);
  }

  /// Reads the material's warnings beside the lean file. The line is a hint, so a failed
  /// read is reported and shows no line: it never holds the review.
  Future<void> _loadWarnings() async {
    try {
      final warnings = await widget.reviewer
          .warnings(widget.sheetId)
          .timeout(kSheetReadTimeout);
      if (mounted && hasCountGap(warnings)) setState(() => _missing = true);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetReviewWarningsReason);
    }
  }

  /// Rebuilds the page when [save] settles, so Looks right, Fix and Remove come back.
  /// A save that settles after this page's own wait ended sets the line: none when it
  /// landed, the save-failed or not-in-review line when it failed. When a confirm chained
  /// behind [save] is now held, the page follows that save too.
  /// A failure inside the bound was reported by the page that started it. A failure past
  /// the bound is not reported: that page reported only the timeout.
  void _watch(Future<void> save) {
    unawaited(
        save.then<Object?>((_) => null, onError: (Object e) => e).then((error) {
      // While this page's own wait runs, [_looksRight] sets the line.
      if (!mounted || _busy) return;
      setState(() => _saveFailedLine = switch (error) {
            null => null,
            SheetNotInReview() => kSheetReviewNotInReviewLine,
            _ => kSheetReviewSaveFailedLine,
          });
      final next = _saving;
      if (next != null && !identical(next, save)) _watch(next);
    }));
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final doc = await widget.reviewer.load(widget.sheetId);
      // A deep copy, so the learner's edits never touch what the reader returned.
      final copy = json.decode(json.encode(doc)) as _Json;
      if (mounted) setState(() => _doc = copy);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetReviewLoadReason);
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  List<_Json> get _sheets => _maps(_doc?['sheets']);

  /// The records of [sheet] under [key], as the list the edits change.
  static List<Object?> _list(_Json sheet, String key) {
    final v = sheet[key];
    if (v is List<Object?>) return v;
    final made = <Object?>[];
    sheet[key] = made;
    return made;
  }

  /// The lesson cut of the records as they stand, or none when they do not build.
  List<LessonSheet> _cut() {
    final doc = _doc;
    if (doc == null) return const [];
    try {
      return buildLeanSheets(LeanDoc.fromJson(doc));
    } catch (e, s) {
      reportCaught(e, s, reason: 'sheet review cut');
      return const [];
    }
  }

  Future<void> _fix(_Json item) async {
    final fixed = await showDialog<({String surface, String kana, String en})>(
      context: context,
      builder: (_) => _FixDialog(
        surface: '${item['surface'] ?? ''}',
        kana: '${item['kana'] ?? ''}',
        en: '${item['en'] ?? ''}',
      ),
    );
    if (fixed == null || !mounted) return;
    setState(() {
      item['surface'] = fixed.surface;
      item['kana'] = fixed.kana;
      item['en'] = fixed.en;
    });
  }

  void _remove(List<Object?> list, int index) =>
      setState(() => list.removeAt(index));

  /// The material's subject, bounded. A failed or slow read is reported and reads as
  /// Japanese, as an absent field does (A2).
  Future<String> _subject() async {
    try {
      return await widget.reviewer
          .subject(widget.sheetId)
          .timeout(kSheetReadTimeout);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetReviewSubjectReason);
      return kSubjectJapanese;
    }
  }

  Future<void> _looksRight() async {
    final doc = _doc;
    if (doc == null || _locked) return;
    final save = widget.reviewer.confirm(widget.sheetId, doc);
    setState(() {
      _busy = true;
      _saveFailedLine = null;
    });
    _watch(save);
    String? failed;
    try {
      // Bounded, so a save that never answers frees Back. Looks right, Fix and Remove stay
      // off until the save settles ([_saving]). A late write may still land, and a retry
      // then shows the not-in-review line.
      await save.timeout(widget.saveTimeout);
    } on SheetNotInReview catch (e, s) {
      // A retry never saves a sheet that left review, so the line does not blame the
      // connection.
      reportCaught(e, s, reason: kSheetReviewSaveReason);
      failed = kSheetReviewNotInReviewLine;
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetReviewSaveReason);
      failed = kSheetReviewSaveFailedLine;
    }
    if (!mounted) return;
    if (failed == null) {
      // The sheet is ready: offer the learner's goals, then close.
      final subject = await _subject();
      if (!mounted) return;
      await openGoalOffer(
        context,
        links: SheetGoalLinks(
            uid: widget.reviewer.uid, firestore: widget.reviewer.firestore),
        materialId: widget.sheetId,
        leanSheetIds: [
          for (final s in _sheets)
            if (s['id'] case final String id) id
        ],
        goals: widget.goals,
        items: sheetSortItemsOf(_cut()),
        subject: subject,
        sort: widget.reviewer.sort,
      );
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _saveFailedLine = failed;
    });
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
                    key: ValueKey('sheet-review ${widget.sheetId}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const QrHeading(kSheetReviewTitle),
                      const SizedBox(height: QuietRoomMetrics.space16),
                      ..._body(t),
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

  List<Widget> _body(QuietRoomTokens t) {
    if (_loadFailed) {
      return [
        Text(kSheetReviewLoadFailedLine, style: qrText(t, color: t.clay600)),
        const SizedBox(height: QuietRoomMetrics.space12),
        QrSecondaryButton(label: kSheetReviewTryAgainLabel, onPressed: _load),
      ];
    }
    if (_doc == null) {
      return [
        Text(kSheetReviewLoadingLine, style: qrText(t, color: t.inkMuted))
      ];
    }
    final sheets = _sheets;
    final marks = sheets.any((s) => [
          ..._maps(s['items']),
          ..._maps(s['examples']),
        ].any((r) => checkLabelOf(r['from']) != null));
    final cut = _cut();
    final lessonCount = cut.fold<int>(0, (n, s) => n + s.lessons.length);
    return [
      Text(kSheetReviewIntroLine, style: qrText(t, size: 15)),
      if (_missing) ...[
        const SizedBox(height: QuietRoomMetrics.space8),
        Text(kSheetReviewMissingLine,
            key: const ValueKey('sheet-review-missing'),
            style: qrText(t, color: t.amber700)),
      ],
      if (marks) ...[
        const SizedBox(height: QuietRoomMetrics.space8),
        Text(kSheetReviewCheckLine,
            key: const ValueKey('sheet-review-check-line'),
            style: qrText(t, color: t.amber700)),
      ],
      for (final (k, s) in sheets.indexed) ..._sheet(t, k, s),
      const SizedBox(height: QuietRoomMetrics.space24),
      const _Heading(kSheetReviewLessonsHeading),
      if (lessonCount == 0)
        Text(kSheetReviewNoLessonsLine,
            key: const ValueKey('sheet-review-no-lessons'),
            style: qrText(t, color: t.clay600)),
      for (final s in cut)
        for (final l in s.lessons)
          Padding(
            padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space4),
            child: Text(lessonCutLine(l),
                key: ValueKey('sheet-review-lesson ${l.id}'),
                style: qrText(t, size: 15)),
          ),
      const SizedBox(height: QuietRoomMetrics.space24),
      QrPrimaryButton(
        key: const ValueKey('sheet-review-looks-right'),
        label: kLooksRightLabel,
        onPressed: _locked || lessonCount == 0 ? null : _looksRight,
      ),
      if (_busy) ...[
        const SizedBox(height: QuietRoomMetrics.space12),
        Text(kSheetReviewSavingLine,
            key: const ValueKey('sheet-review-saving'),
            style: qrText(t, color: t.inkMuted)),
      ] else if (_saving != null) ...[
        // A held save past the bound: this line says why Looks right is off, in place of
        // the save-failed line, because the save may still land.
        const SizedBox(height: QuietRoomMetrics.space12),
        Text(kSheetReviewStillSavingLine,
            key: const ValueKey('sheet-review-still-saving'),
            style: qrText(t, color: t.inkMuted)),
      ] else if (_saveFailedLine case final line?) ...[
        const SizedBox(height: QuietRoomMetrics.space12),
        Text(line, style: qrText(t, color: t.clay600)),
      ],
    ];
  }

  List<Widget> _sheet(QuietRoomTokens t, int k, _Json sheet) {
    final title = sheet['title'];
    final items = _list(sheet, 'items');
    final examples = _list(sheet, 'examples');
    final patterns = _maps(sheet['patterns']);
    final tables = _maps(sheet['tables']);
    final notes = [
      for (final n
          in sheet['notes'] is List ? sheet['notes'] as List : const [])
        if (n is String && n.trim().isNotEmpty) n
    ];
    return [
      if (title is String && title.trim().isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space24),
        Text(title,
            style: qrText(t,
                size: 18, weight: FontWeight.w600, color: t.inkStrong)),
      ],
      if (notes.isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space16),
        const _Heading(kSheetReviewNotesHeading),
        for (final (n, note) in notes.indexed)
          _Card(
            key: ValueKey('sheet-review-note $k.$n'),
            children: [Text(note, style: qrText(t, size: 15))],
          ),
      ],
      if (items.isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space16),
        const _Heading(kSheetReviewWordsHeading),
        for (final (n, raw) in items.indexed)
          if (raw is _Json) _itemRow(t, k, n, items, raw),
      ],
      if (examples.isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space16),
        const _Heading(kSheetReviewExamplesHeading),
        for (final (n, raw) in examples.indexed)
          if (raw is _Json) _exampleRow(t, k, n, examples, raw),
      ],
      if (patterns.isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space16),
        const _Heading(kSheetReviewPatternsHeading),
        for (final (n, p) in patterns.indexed)
          _Card(key: ValueKey('sheet-review-pattern $k.$n'), children: [
            Text('${p['pattern'] ?? ''}',
                style: qrText(t, size: 15, weight: FontWeight.w600)),
            if (p['explain'] is String)
              Text(p['explain'] as String, style: qrText(t, color: t.inkMuted)),
          ]),
      ],
      if (tables.isNotEmpty) ...[
        const SizedBox(height: QuietRoomMetrics.space16),
        const _Heading(kSheetReviewTablesHeading),
        for (final (n, tb) in tables.indexed)
          _Card(key: ValueKey('sheet-review-table $k.$n'), children: [
            Text(
                tb['title'] is String && (tb['title'] as String).isNotEmpty
                    ? tb['title'] as String
                    : 'Table ${n + 1}',
                style: qrText(t, size: 15)),
          ]),
      ],
    ];
  }

  Widget _itemRow(
      QuietRoomTokens t, int k, int n, List<Object?> items, _Json item) {
    final check = checkLabelOf(item['from']);
    final surface = '${item['surface'] ?? ''}';
    final kana = '${item['kana'] ?? ''}';
    return _Card(
      key: ValueKey('sheet-review-item $k.$n'),
      children: [
        if (check != null)
          _CheckMark(
              key: ValueKey('sheet-review-check item $k.$n'), label: check),
        Text(kana.isEmpty || kana == surface ? surface : '$surface · $kana',
            style: qrText(t, size: 16, weight: FontWeight.w600)),
        Text('${item['en'] ?? ''}', style: qrText(t, color: t.inkMuted)),
        Row(children: [
          QrQuietLink(
            key: ValueKey('sheet-review-fix $k.$n'),
            label: kFixLabel,
            onPressed: _locked ? null : () => unawaited(_fix(item)),
          ),
          const SizedBox(width: QuietRoomMetrics.space16),
          QrQuietLink(
            key: ValueKey('sheet-review-remove item $k.$n'),
            label: kRemoveLabel,
            onPressed: _locked ? null : () => _remove(items, n),
          ),
        ]),
      ],
    );
  }

  Widget _exampleRow(
      QuietRoomTokens t, int k, int n, List<Object?> examples, _Json e) {
    final check = checkLabelOf(e['from']);
    final text = e['text'] is String ? plainOf(e['text'] as String) : '';
    final wrong = e['wrong'] is String ? plainOf(e['wrong'] as String) : null;
    final why = e['why'];
    return _Card(
      key: ValueKey('sheet-review-example $k.$n'),
      children: [
        if (check != null)
          _CheckMark(
              key: ValueKey('sheet-review-check example $k.$n'), label: check),
        Text(text, style: qrText(t, size: 16)),
        Text('${e['en'] ?? ''}', style: qrText(t, color: t.inkMuted)),
        if (wrong != null)
          Text('$kWrongPrefix$wrong',
              key: ValueKey('sheet-review-wrong $k.$n'),
              style: qrText(t, color: t.clay600)),
        if (why is String && why.trim().isNotEmpty)
          Text('$kWhyPrefix$why',
              key: ValueKey('sheet-review-why $k.$n'),
              style: qrText(t, color: t.inkMuted)),
        Align(
          alignment: Alignment.centerLeft,
          child: QrQuietLink(
            key: ValueKey('sheet-review-remove example $k.$n'),
            label: kRemoveLabel,
            onPressed: _locked ? null : () => _remove(examples, n),
          ),
        ),
      ],
    );
  }
}

/// A section heading on the review screen.
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
      child: Text(text,
          style: qrText(t, size: 15, weight: FontWeight.w600, color: t.ink)),
    );
  }
}

/// One record on the review screen.
class _Card extends StatelessWidget {
  const _Card({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// The Check mark on a record from a picture or from romaji (D17).
class _CheckMark extends StatelessWidget {
  const _CheckMark({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.visibility_outlined, size: 16, color: t.amber700),
        const SizedBox(width: 4),
        Text(label,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.amber700)),
      ]),
    );
  }
}

/// The marks an item's kana may print beside its kana: `ITEM_MARKS` in
/// firebase/sheet_functions/lean.js (sheet_review_test.dart pins the two equal).
const String kLeanItemMarks = '○△。？！、';

/// The marks a kana text may hold beside hiragana and katakana: `KANA_EXTRA` in
/// firebase/sheet_functions/lean.js (sheet_review_test.dart pins the two equal).
const String kLeanKanaExtra = 'ー〜～（）()・／ 　';

/// The hiragana and katakana code point ranges, start in and end out: `HIRAGANA` and
/// `KATAKANA` in firebase/sheet_functions/lean.js (sheet_review_test.dart pins them equal).
const List<int> kLeanHiragana = [0x3041, 0x3097];
const List<int> kLeanKatakana = [0x30a1, 0x30fb];

/// Whether [kana] passes the lean contract's kana rule for an item: with its
/// [kLeanItemMarks] taken out, it is one or more hiragana, katakana or [kLeanKanaExtra]
/// characters (lean.js `itemErrors`, lean.py). Romaji, kanji and digits are not kana.
bool isLeanItemKana(String kana) {
  final rest =
      kana.runes.where((r) => !kLeanItemMarks.runes.contains(r)).toList();
  if (rest.isEmpty) return false;
  return rest.every((r) =>
      (r >= kLeanHiragana[0] && r < kLeanHiragana[1]) ||
      (r >= kLeanKatakana[0] && r < kLeanKatakana[1]) ||
      kLeanKanaExtra.runes.contains(r));
}

/// The fix dialog: an item's words, each required, the kana as kana ([isLeanItemKana]).
class _FixDialog extends StatefulWidget {
  const _FixDialog(
      {required this.surface, required this.kana, required this.en});

  final String surface;
  final String kana;
  final String en;

  @override
  State<_FixDialog> createState() => _FixDialogState();
}

class _FixDialogState extends State<_FixDialog> {
  late final TextEditingController _surface =
      TextEditingController(text: widget.surface);
  late final TextEditingController _kana =
      TextEditingController(text: widget.kana);
  late final TextEditingController _en = TextEditingController(text: widget.en);

  @override
  void dispose() {
    _surface.dispose();
    _kana.dispose();
    _en.dispose();
    super.dispose();
  }

  bool get _complete =>
      [_surface, _kana, _en].every((c) => c.text.trim().isNotEmpty) &&
      isLeanItemKana(_kana.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text(kFixItemTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field('surface', kFixSurfaceLabel, _surface),
            _field('kana', kFixKanaLabel, _kana),
            _field('en', kFixMeaningLabel, _en),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('review-fix-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(kFixCancelLabel),
          ),
          TextButton(
            key: const ValueKey('review-fix-save'),
            onPressed: _complete
                ? () => Navigator.of(context).pop((
                      surface: _surface.text.trim(),
                      kana: _kana.text.trim(),
                      en: _en.text.trim(),
                    ))
                : null,
            child: const Text(kFixSaveLabel),
          ),
        ],
      );

  Widget _field(String name, String label, TextEditingController c) =>
      TextField(
        key: ValueKey('review-fix-$name'),
        controller: c,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() {}),
      );
}

List<_Json> _maps(Object? list) => list is List
    ? [
        for (final m in list)
          if (m is Map) m.cast<String, Object?>()
      ]
    : const [];
