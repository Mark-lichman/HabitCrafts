// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// An account's material (plan 2026-12-11-onboarding, Task 7, D6, D7, #327): what feeds its
// catalog when it has no course of its own. Each material is one Firestore document,
// `users/{uid}/jp_materials/{id}`, with a `kind` (`starter`, `sample` or `sheet`), the
// `sampleId` of a sample, the `status` of a sheet and the `addedAt` time. Only the owner reads
// or writes them (firebase/firestore.rules).
//
// - The starter course is built into the app: [kStarterCourseAsset], written by
//   pipeline/jp/starter_kana.py.
// - A sample is a course folder in Storage at `samples/jp/{sampleId}/`, laid out as an
//   account's `course/` folder, with its own `manifest.json` (pipeline/jp/course_upload.py
//   --sample). Any signed-in learner may read it (firebase/storage.rules).
// - A sheet is the learner's own study sheet (plan 2026-12-16-sheet-upload-and-extraction,
//   Task 3, D8): its pages sit in Storage under `users/{uid}/sheets/{id}/`, and adding the
//   material starts the extraction (firebase/sheet_functions/extract.js). Its `status` moves
//   through [kSheetExtracting], [kSheetReview] or [kSheetFailed], then [kSheetReady]. The
//   upload and the job view are lib/quiet_room/sheets/. After Looks right the learner may link
//   it to small goals: their ids sit in its [kGoalIdsField] (Task 5, D4, PIN-4,
//   goal_linking_widget.dart). The goal offer's AI sort saves each item's small goal beside
//   them, in [kSkillOfField] (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3, PIN-3).
// - A sheet belongs to one subject, in its [kSubjectField]. Every sheet so far is Japanese, so
//   an absent field reads as [kSubjectJapanese] (D13, PIN-13, A2). Only a subject in
//   [kVettedSubjects] has a skill tree and gets the AI sort.
//
// A kind this build does not know reads as null and is skipped. The app writes a material
// only when the learner adds it, and never writes back one it read, so a build older than a
// kind leaves that material unchanged on the account.
//
// [AccountCourseSource] (course_source.dart) reads the materials only when the account has
// no course manifest. It joins the starter course and each sample into one words file and
// one grammar file with [composeCourse]. An account with its own course keeps it unchanged.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The starter course's words file in the app bundle.
const String kStarterCourseAsset =
    'assets/jsons/starter_course/jp_lessons.json';

/// The starter course's words file from the app bundle.
Future<String> loadStarterLessons() =>
    rootBundle.loadString(kStarterCourseAsset);

/// The Storage folder that holds every sample.
const String kSamplesFolder = 'samples/jp';

/// A sample's own manifest file, beside its course files.
const String kSampleManifestFile = 'manifest.json';

/// The kinds of material. A kind a later build writes reads as null and is skipped.
enum MaterialKind {
  starter,
  sample,
  sheet;

  /// The kind stored as [name], or null for a kind this build does not know.
  static MaterialKind? parse(Object? name) {
    for (final k in values) {
      if (k.name == name) return k;
    }
    return null;
  }
}

/// True when [id] is a sample id course_upload.py accepts: a plain slug of a to z, 0 to 9,
/// `-` and `_`, up to 64 long. The id becomes a Storage folder and a folder on the device,
/// so nothing else passes.
bool isSampleId(String? id) => id != null && _sampleId.hasMatch(id);

final RegExp _sampleId = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');

/// The status of a sheet material. The extraction writes the first three, and the app writes
/// [kSheetReady] at Looks right (firebase/sheet_functions/extract.js).
const String kSheetExtracting = 'extracting';
const String kSheetReview = 'review';
const String kSheetFailed = 'failed';
const String kSheetReady = 'ready';

/// The field of a sheet material that holds the ids of the small goals the learner linked it
/// to (plan 2026-12-16-sheet-upload-and-extraction, Task 5, D4, PIN-4). The links sit on the
/// material, never on the goal document, so a goal save never drops them.
const String kGoalIdsField = 'goalIds';

/// The field of a sheet material that maps each of its lesson item ids to the small goal the
/// AI sort placed it under (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3, PIN-3).
/// The goal offer writes it with [kGoalIdsField]. An item it does not name goes to the
/// sheet skill (`skill_mapping.dart`).
const String kSkillOfField = 'skillOf';

/// The field of a sheet material that names its subject (D13, PIN-13).
const String kSubjectField = 'subject';

/// The subject a material with no [kSubjectField] reads as: every sheet uploaded so far is
/// Japanese (assumption A2). Course sheets read as it too.
const String kSubjectJapanese = 'Japanese';

/// The subjects that have a skill tree and get the AI sort (#645). Japanese alone for now.
const List<String> kVettedSubjects = [kSubjectJapanese];

/// True when [subject] is in [kVettedSubjects].
bool isVettedSubject(String subject) => kVettedSubjects.contains(subject);

/// The subject a [kSubjectField] value reads as: its text, or [kSubjectJapanese] when it is
/// absent, blank or not text.
String subjectOf(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : kSubjectJapanese;

/// The skill map a [kSkillOfField] value reads as: every entry when it is a map of text to
/// text, else none. A bad field gives an empty map, so its items go to the sheet skill.
Map<String, String> skillOfField(Object? value) {
  if (value is! Map) return const {};
  final out = <String, String>{};
  for (final e in value.entries) {
    final k = e.key, v = e.value;
    if (k is! String || v is! String || k.isEmpty || v.isEmpty) {
      return const {};
    }
    out[k] = v;
  }
  return Map.unmodifiable(out);
}

/// The field of a sheet material that holds the ids of its lean sheets, written with the
/// links, so each goal's Little tree knows which sheets the links belong to without reading
/// the file.
const String kLeanSheetIdsField = 'leanSheetIds';

/// The field of a sheet material that holds the name of the first file the learner picked,
/// such as `number.pdf` (plan 2026-12-26-two-trees-and-design-gaps, Task 4.1, PIN-14). The
/// pages upload as `page-1` and on, so the material is the one place the name stays. Library
/// > Lessons names the sheet by it.
const String kSheetSourceNameField = 'sourceName';

/// The links of the ready sheets among [materials]: each lean sheet id to the goal ids its
/// material is linked to. A sheet not yet ready links nothing, and a value that is not a
/// string is skipped.
Map<String, Set<String>> goalLinksBySheet(Iterable<CourseMaterial> materials) {
  final links = <String, Set<String>>{};
  for (final m in materials) {
    if (m.kind != MaterialKind.sheet || m.status != kSheetReady) continue;
    if (m.goalIds.isEmpty) continue;
    for (final sheet in m.leanSheetIds) {
      links.putIfAbsent(sheet, () => <String>{}).addAll(m.goalIds);
    }
  }
  return links;
}

/// One material of an account: `users/{uid}/jp_materials/{id}`.
@immutable
class CourseMaterial {
  const CourseMaterial({
    required this.id,
    required this.kind,
    this.sampleId,
    this.status,
    this.addedAt,
    this.goalIds = const [],
    this.leanSheetIds = const [],
    this.skillOf = const {},
    this.subject = kSubjectJapanese,
  });

  /// The learner's sheet [id], new: its pages are uploaded and its extraction starts when it
  /// is added.
  factory CourseMaterial.sheet(String id, {DateTime? addedAt}) =>
      CourseMaterial(
          id: id,
          kind: MaterialKind.sheet,
          status: kSheetExtracting,
          addedAt: addedAt);

  /// The starter course. Its id is fixed, so adding it twice keeps one document.
  factory CourseMaterial.starter({DateTime? addedAt}) => CourseMaterial(
      id: kStarterMaterialId, kind: MaterialKind.starter, addedAt: addedAt);

  /// The sample [sampleId]. Its id is fixed per sample, so adding it twice keeps one.
  factory CourseMaterial.sample(String sampleId, {DateTime? addedAt}) =>
      CourseMaterial(
          id: 'sample-$sampleId',
          kind: MaterialKind.sample,
          sampleId: sampleId,
          addedAt: addedAt);

  /// Reads the document [id]'s fields. An unknown kind reads as null, and a time that is
  /// not a [DateTime] reads as null.
  factory CourseMaterial.fromMap(String id, Map<String, Object?> data) {
    final sample = data['sampleId'];
    final status = data['status'];
    final added = data['addedAt'];
    return CourseMaterial(
      id: id,
      kind: MaterialKind.parse(data['kind']),
      sampleId: sample is String ? sample : null,
      status: status is String ? status : null,
      addedAt: added is DateTime ? added : null,
      goalIds: _strings(data[kGoalIdsField]),
      leanSheetIds: _strings(data[kLeanSheetIdsField]),
      skillOf: skillOfField(data[kSkillOfField]),
      subject: subjectOf(data[kSubjectField]),
    );
  }

  final String id;

  /// Null for a kind a later build wrote.
  final MaterialKind? kind;

  /// The sample's id, for a sample.
  final String? sampleId;

  /// A sheet's status: [kSheetExtracting], [kSheetReview], [kSheetFailed] or [kSheetReady].
  final String? status;

  final DateTime? addedAt;

  /// A sheet's linked small goal ids ([kGoalIdsField]), empty when it has none.
  final List<String> goalIds;

  /// A sheet's lean sheet ids, written with its links ([kLeanSheetIdsField]).
  final List<String> leanSheetIds;

  /// A sheet's lesson item ids to the small goal the AI sort placed each under
  /// ([kSkillOfField]), empty when it has none or the field is bad.
  final Map<String, String> skillOf;

  /// The material's subject ([kSubjectField]), [kSubjectJapanese] when absent.
  final String subject;

  /// True when this build can load the material: the starter course, or a sample with a
  /// plain id ([isSampleId]).
  bool get loadable =>
      kind == MaterialKind.starter ||
      (kind == MaterialKind.sample && isSampleId(sampleId));

  /// The document's fields. A null field is left out.
  Map<String, Object?> toMap() => {
        if (kind != null) 'kind': kind!.name,
        if (sampleId != null) 'sampleId': sampleId,
        if (status != null) 'status': status,
        if (addedAt != null) 'addedAt': addedAt,
        if (goalIds.isNotEmpty) kGoalIdsField: goalIds,
        if (leanSheetIds.isNotEmpty) kLeanSheetIdsField: leanSheetIds,
        if (skillOf.isNotEmpty) kSkillOfField: skillOf,
        if (subject != kSubjectJapanese) kSubjectField: subject,
      };

  @override
  bool operator ==(Object other) =>
      other is CourseMaterial &&
      other.id == id &&
      other.kind == kind &&
      other.sampleId == sampleId &&
      other.status == status &&
      other.addedAt == addedAt &&
      listEquals(other.goalIds, goalIds) &&
      listEquals(other.leanSheetIds, leanSheetIds) &&
      mapEquals(other.skillOf, skillOf) &&
      other.subject == subject;

  @override
  int get hashCode => Object.hash(
      id,
      kind,
      sampleId,
      status,
      addedAt,
      Object.hashAll(goalIds),
      Object.hashAll(leanSheetIds),
      Object.hashAllUnordered([
        for (final e in skillOf.entries) Object.hash(e.key, e.value),
      ]),
      subject);

  @override
  String toString() => 'CourseMaterial($id, ${kind?.name}, $sampleId)';
}

/// The starter course's material id.
const String kStarterMaterialId = 'starter';

/// An account's materials and the shared samples. The app uses the Firebase one
/// (course_source_firebase.dart). Tests pass their own.
abstract class MaterialsRemote {
  /// Every material of the account. A document that does not read is skipped.
  Future<List<CourseMaterial>> materials();

  /// Saves [material] on the account, in place of one with the same id.
  Future<void> add(CourseMaterial material);

  /// The bytes of [path] in the sample [sampleId]'s folder: a course file name,
  /// [kSampleManifestFile], or `img/<file>` for a picture.
  Future<Uint8List> downloadSample(String sampleId, String path);
}

/// One sample's decoded course files.
class SampleCourse {
  const SampleCourse({required this.id, required this.lessons, this.grammar});

  final String id;

  /// The decoded words file.
  final Map<String, Object?> lessons;

  /// The decoded grammar file, or null when the sample has none.
  final Map<String, Object?>? grammar;
}

/// The words and grammar files of the starter course ([starterLessons], the decoded asset,
/// or null when the account did not add it) joined with [samples], in that order.
///
/// The words come lesson by lesson in that order. The grammar comes from the samples, as the
/// starter course has none. An item already taken from an earlier source is left out of a
/// later one, so two samples that share a word or a grammar point give one item. Each lesson
/// number appears once: a later source's lesson with a number already taken adds its items
/// (or grammar points) to the end of that lesson. A sample keeps the lesson numbers of its
/// own sheets (course_upload.py --sample does not renumber), so two samples can both hold
/// lesson 1. The starter course's numbers are -19 to 0, apart from any sheet's. A verb pair
/// keeps its `verb_pair` library row beside it, so the rows stay in the pairs' order.
({String lessons, String grammar}) composeCourse({
  Map<String, Object?>? starterLessons,
  List<SampleCourse> samples = const [],
}) {
  final names = <String>[];
  final lessons = <Map<String, Object?>>[];
  final byNumber = <Object?, List<Object?>>{};
  final words = <String>{};
  final missing = <Object?>[];
  var count = 0;

  void addWords(Map<String, Object?> doc) {
    final course = doc['course'];
    if (course is String && course.isNotEmpty) names.add(course);
    final m = doc['missingLessons'];
    if (m is List) missing.addAll(m.whereType<int>());
    for (final lesson in _maps(doc['lessons'])) {
      final kept = [
        for (final w in _maps(lesson['items']))
          if (words.add(_wordItemId(w))) w,
      ];
      if (kept.isEmpty) continue;
      count += kept.length;
      _addLesson(lessons, byNumber, lesson, 'items', kept);
    }
  }

  if (starterLessons != null) addWords(starterLessons);
  for (final s in samples) {
    addWords(s.lessons);
  }

  final grammar = _joinGrammar([
    for (final s in samples)
      if (s.grammar case final g?) g,
  ]);
  return (
    lessons: json.encode({
      'course': names.join(' · '),
      'lessonCount': lessons.length,
      'itemCount': count,
      // A number goes in once, and only when no source supplies that lesson.
      'missingLessons': [
        for (final n in {...missing})
          if (!byNumber.containsKey(n)) n,
      ],
      'lessons': lessons,
    }),
    grammar: json.encode(grammar),
  );
}

/// Adds [lesson] with its [kept] entries under [key] to [lessons]. When a lesson with the
/// same `lesson` number is already there, [kept] goes after that lesson's entries instead,
/// and the earlier lesson's other fields stay. Readers key on the number and take the first
/// match (`JpLessonsDoc.lessonByNumber`), so each number must appear once.
void _addLesson(
  List<Map<String, Object?>> lessons,
  Map<Object?, List<Object?>> byNumber,
  Map<String, Object?> lesson,
  String key,
  List<Object?> kept,
) {
  final have = byNumber[lesson['lesson']];
  if (have != null) {
    have.addAll(kept);
    return;
  }
  final entries = [...kept];
  byNumber[lesson['lesson']] = entries;
  lessons.add({...lesson, key: entries});
}

/// A word's item id, as `JpWord.itemId` gives it: the stem of its picture, else its id.
String _wordItemId(Map<String, Object?> word) {
  final image = word['image'];
  if (image is String && image.isNotEmpty) {
    final file = image.split('/').last;
    final dot = file.lastIndexOf('.');
    return dot > 0 ? file.substring(0, dot) : file;
  }
  final id = word['id'];
  return id is String ? id : '';
}

/// The grammar keys [_joinGrammar] joins by their own rule. Every other key joins as a list
/// with each entry kept once (by its `id` when it has one), or as the first value given.
const Set<String> _ownRule = {'grammar', 'pairs', 'catalog', 'conjugation'};

Map<String, Object?> _joinGrammar(List<Map<String, Object?>> docs) {
  final other = <String, Object?>{};
  final otherSeen = <String, Set<String>>{};
  final grammar = <Map<String, Object?>>[];
  final grammarByNumber = <Object?, List<Object?>>{};
  final points = <String>{};
  final pairs = <Object?>[];
  final pairKeys = <String>{};
  final catalog = <Object?>[];
  final rowKeys = <String>{};
  final forms = <String>[];
  final verbs = <Object?>[];
  final verbKeys = <String>{};

  for (final doc in docs) {
    for (final e in doc.entries) {
      if (_ownRule.contains(e.key)) continue;
      final value = e.value;
      if (value is List) {
        final list = other.putIfAbsent(e.key, () => <Object?>[]);
        if (list is! List<Object?>) continue;
        final seen = otherSeen.putIfAbsent(e.key, () => <String>{});
        for (final v in value) {
          final key =
              v is Map && v['id'] != null ? 'id:${v['id']}' : json.encode(v);
          if (seen.add(key)) list.add(v);
        }
      } else {
        other.putIfAbsent(e.key, () => value);
      }
    }
    for (final lesson in _maps(doc['grammar'])) {
      final kept = [
        for (final p in _maps(lesson['points']))
          if (points.add('${p['id']}')) p,
      ];
      if (kept.isNotEmpty) {
        _addLesson(grammar, grammarByNumber, lesson, 'points', kept);
      }
    }
    // Each pair keeps the verb_pair row at its own index.
    final docPairs = _maps(doc['pairs']);
    final docRows = _maps(doc['catalog']);
    final pairRows = [
      for (final r in docRows)
        if (r['type'] == 'verb_pair') r
    ];
    for (var i = 0; i < docPairs.length; i++) {
      final p = docPairs[i];
      if (!pairKeys.add('${p['transitive']}|${p['intransitive']}')) continue;
      pairs.add(p);
      if (i < pairRows.length) catalog.add(pairRows[i]);
    }
    for (final r in docRows) {
      if (r['type'] == 'verb_pair') continue;
      if (rowKeys.add('${r['type']}|${r['id']}')) catalog.add(r);
    }
    final conj = doc['conjugation'];
    if (conj is Map) {
      for (final f
          in (conj['forms'] as List? ?? const []).whereType<String>()) {
        if (!forms.contains(f)) forms.add(f);
      }
      for (final v in _maps(conj['verbs'])) {
        if (verbKeys.add('${v['dictionary']}')) verbs.add(v);
      }
    }
  }
  return {
    ...other,
    'grammar': grammar,
    'pairs': pairs,
    'conjugation': {'forms': forms, 'verbs': verbs},
    'catalog': catalog,
  };
}

List<Map<String, Object?>> _maps(Object? list) => list is List
    ? [
        for (final m in list)
          if (m is Map) m.cast<String, Object?>()
      ]
    : const [];

/// The strings of [list], or none when it is not a list.
List<String> _strings(Object? list) =>
    list is List ? [...list.whereType<String>()] : const [];
