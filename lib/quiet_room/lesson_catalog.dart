// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The one loader for the two Japanese lesson files (plan
// 2026-11-28-habitcrafts-standards-hardening, Task 2). `jp_lessons.json` holds the words
// and `jp_grammar.json` holds grammar, particles, verb pairs, reference tables and
// conjugations. Both are written by pipeline/jp/publish.py, never by hand, and uploaded to
// the learner's account: an account's own course is per account and never in the repo (plan
// 2026-11-30-learning-mastery-build, Task 19, D4). An account with no course of its own
// loads its materials instead: the starter course in the app bundle, which is in the repo,
// and the samples it chose (plan 2026-12-11-onboarding, Task 7, materials.dart). The files
// come from a [CourseSource], the signed-in account's course or materials cached on the
// device (course_source.dart).
//
// Each file is read and parsed once per account and course upload, into typed classes that
// cover every field today's parsers read: the lesson, library and practice screens and the
// item catalog for the words, and the study kit and item catalog for the grammar. A new
// upload seen while the app runs drops the parsed files and bumps [LessonCatalog.changes],
// which the Library and the item page listen to (plan 2026-12-09-starter-tree, Task 1).
//
// A required field that is absent or has the wrong type throws a FormatException that
// names it, so a pipeline change fails loudly instead of rendering a blank lesson. An
// optional field reads as null, an empty string or an empty list, as the parsers did
// before. Firestore and SQLite data stay maps: this file covers the course files only.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:flutter/painting.dart' show ImageProvider;

import 'course_source.dart';
import 'course_source_firebase.dart';

typedef _Json = Map<String, Object?>;

/// Loads each lesson file once per account and course upload, and hands every caller the
/// same parsed copy.
class LessonCatalog {
  LessonCatalog._();

  static Future<JpLessonsDoc>? _lessons;
  static Future<JpGrammarDoc>? _grammar;
  static CourseSource? _source;

  /// The owner the parsed files belong to ([CourseSource.owner]).
  static Object? _loadedFor;

  /// Where the course files come from: the signed-in account's course unless a test set
  /// its own ([useSourceForTest]).
  static CourseSource get source {
    final known = _source;
    if (known != null) return known;
    final made = _source = firebaseCourseSource();
    _follow(made);
    return made;
  }

  /// Bumped each time the course changed while the app runs, such as a new upload seen by
  /// the manifest watch ([CourseChanges]). The parsed files are dropped before it bumps, so
  /// a screen that listens reloads by reading [lessons] or [grammar] again.
  static ValueListenable<int> get changes => _changes;
  static final ValueNotifier<int> _changes = ValueNotifier<int>(0);

  static StreamSubscription<void>? _following;

  /// Listens to [from]'s changes, when it has any, in place of the last source's.
  static void _follow(CourseSource? from) {
    unawaited(_following?.cancel());
    _following = null;
    if (from is CourseChanges) {
      _following = (from as CourseChanges).changes.listen((_) {
        // A change from a source no longer in use is not this catalog's.
        if (!identical(_source, from)) return;
        _lessons = null;
        _grammar = null;
        _changes.value++;
      });
    }
  }

  /// The words file. A failed load is dropped from the cache, so the next call retries.
  static Future<JpLessonsDoc> lessons() {
    _forgetOtherOwner();
    _keepWatching();
    return _lessons ??= _loadLessons(source);
  }

  /// The grammar file. A failed load is dropped from the cache, so the next call retries.
  static Future<JpGrammarDoc> grammar() {
    _forgetOtherOwner();
    _keepWatching();
    return _grammar ??= _loadGrammar(source);
  }

  /// A cached parsed file reads nothing from the source, so the source's watch could stay
  /// stopped after a sign-out and sign-in of the same account. Each read restarts it.
  static void _keepWatching() {
    final from = source;
    if (from is CourseChanges) (from as CourseChanges).watch();
  }

  /// Drops the parsed files when the account changed since they loaded.
  static void _forgetOtherOwner() {
    final owner = source.owner;
    if (owner != _loadedFor) {
      _lessons = null;
      _grammar = null;
      _loadedFor = owner;
    }
  }

  static Future<JpLessonsDoc> _loadLessons(CourseSource from) async {
    try {
      final raw = await from.readFile(kCourseLessonsFile);
      return JpLessonsDoc.fromJson(_decode(raw, kCourseLessonsFile));
    } catch (_) {
      _lessons = null;
      rethrow;
    }
  }

  static Future<JpGrammarDoc> _loadGrammar(CourseSource from) async {
    try {
      final raw = await from.readFile(kCourseGrammarFile);
      return JpGrammarDoc.fromJson(_decode(raw, kCourseGrammarFile));
    } catch (_) {
      _grammar = null;
      rethrow;
    }
  }

  /// Forgets both parsed files, so a test starts from a cold cache. The source stays.
  @visibleForTesting
  static void resetForTest() {
    _lessons = null;
    _grammar = null;
  }

  /// Reads the course from [source] from now on, from a cold cache. Null goes back to the
  /// signed-in account's course.
  @visibleForTesting
  static void useSourceForTest(CourseSource? source) {
    _source = source;
    _follow(source);
    _loadedFor = null;
    resetForTest();
  }

  static _Json _decode(String raw, String file) {
    final doc = json.decode(raw);
    if (doc is! _Json) {
      throw FormatException('$file: the top level is not an object');
    }
    return doc;
  }
}

/// A course picture by its path in the words file (`image`, such as
/// `assets/lessons/img/L30_02.webp`) or by its file name (`L30_02.webp`). Only the file
/// name counts: the picture comes from the course source's cache, never from the app bundle.
ImageProvider coursePicture(String path) =>
    LessonCatalog.source.picture(path.split('/').last);

/// The picture file of a word: a word's item id is its picture stem (D19), so `L30_02`
/// shows `L30_02.webp`.
String wordPicture(String wordId) => '$wordId.webp';

// ---------------------------------------------------------------------------
// jp_lessons.json

/// The decoded words file.
class JpLessonsDoc {
  const JpLessonsDoc({
    required this.course,
    required this.itemCount,
    required this.missingLessons,
    required this.lessons,
  });

  factory JpLessonsDoc.fromJson(Map<String, Object?> json) {
    final lessons = _objects(json, 'lessons', 'jp_lessons.json')
        .map(JpLesson.fromJson)
        .toList(growable: false);
    return JpLessonsDoc(
      course: _optString(json, 'course'),
      itemCount: _optInt(json, 'itemCount') ??
          lessons.fold<int>(0, (n, l) => n + l.items.length),
      missingLessons: _ints(json, 'missingLessons'),
      lessons: lessons,
    );
  }

  /// The course name the word-card screen shows under the lesson title.
  final String course;

  /// The word count from the words file header, or the sum of the lesson items when the header
  /// has none.
  final int itemCount;

  /// Lesson numbers that have no usable source sheet.
  final List<int> missingLessons;

  /// The lessons in file order.
  final List<JpLesson> lessons;

  /// Every word, lesson by lesson, in file order.
  Iterable<JpWord> get words => lessons.expand((l) => l.items);

  /// The lesson numbered [lesson], or null when the file has none.
  JpLesson? lessonByNumber(int lesson) {
    for (final l in lessons) {
      if (l.lesson == lesson) return l;
    }
    return null;
  }
}

/// One lesson of the words file.
class JpLesson {
  const JpLesson(
      {required this.lesson, required this.source, required this.items});

  factory JpLesson.fromJson(Map<String, Object?> json) {
    final lesson = _reqInt(json, 'lesson', 'lesson');
    return JpLesson(
      lesson: lesson,
      source: _optString(json, 'source'),
      items: _objects(json, 'items', 'lesson $lesson')
          .map(JpWord.fromJson)
          .toList(growable: false),
    );
  }

  /// The lesson number.
  final int lesson;

  /// The source sheet the words came from.
  final String source;

  /// The words in file order.
  final List<JpWord> items;
}

/// One word. Every key the file carries has a field, and [toJson] gives the map back for
/// code that still passes words around as maps.
class JpWord {
  const JpWord({
    required this.id,
    required this.kana,
    required this.gloss,
    this.image,
    this.kanji = const [],
    this.speech = const [],
    this.context,
    this.verbGroup,
    this.groupUncertain,
    this.intransitive,
    this.dictionary,
    this.teForm,
  });

  /// The file's key for [speech] (`WORD_SPEECH` in pipeline/jp/publish.py).
  static const String speechKey = 'speech';

  factory JpWord.fromJson(Map<String, Object?> json) {
    final id = _reqString(json, 'id', 'word');
    return JpWord(
      id: id,
      kana: _optString(json, 'kana'),
      gloss: _optString(json, 'gloss'),
      image: _nullString(json, 'image'),
      kanji: _strings(json, 'kanji'),
      speech: _strings(json, speechKey),
      context: _nullString(json, 'context'),
      verbGroup: _optInt(json, 'verbGroup'),
      groupUncertain: _nullBool(json, 'groupUncertain'),
      intransitive: _nullString(json, 'intransitive'),
      dictionary: _nullString(json, 'dictionary'),
      teForm: _nullString(json, 'teForm'),
    );
  }

  final String id;
  final String kana;

  /// The English meaning.
  final String gloss;

  /// The picture's path as the words file writes it, or null for a word with no picture.
  /// [coursePicture] shows it from the course cache by its file name.
  final String? image;

  /// The kanji spellings, which the speech judge accepts beside the kana.
  final List<String> kanji;

  /// The card's speech-only kanji forms, written with their readings: the word after its
  /// context phrase (`頭{あたま}が 痛{いた}いです` for いたいです with あたまが), then the word
  /// alone (plan 2026-11-30, Task 9). Extraction drafts them with any kanji, and no screen
  /// prints them. Empty for a word the file gives none.
  final List<String> speech;

  /// Every form the speech judge compares a transcript of this card with, beside its
  /// kana: [kanji], then [speech].
  List<String> get kanjiForms => wordKanjiForms(toJson());

  final String? context;

  /// The verb group (1, 2 or 3) of a verb, else null.
  final int? verbGroup;

  /// The file's flag for a verb group the pipeline could not settle, or null when the
  /// word carries no flag. Read [isGroupUncertain] to branch on it.
  final bool? groupUncertain;

  /// True only when the file flags the verb group as unsettled.
  bool get isGroupUncertain => groupUncertain == true;

  /// The intransitive partner of a transitive verb, else null.
  final String? intransitive;

  final String? dictionary;
  final String? teForm;

  /// The id the item catalog and the study store key this word by: the stem of its
  /// picture (`assets/lessons/img/L30_02.webp` is `L30_02`), else [id].
  String get itemId {
    final path = image;
    if (path == null || path.isEmpty) return id;
    final file = path.split('/').last;
    final dot = file.lastIndexOf('.');
    return dot > 0 ? file.substring(0, dot) : file;
  }

  /// The word as the file spells it, with absent optional keys left out.
  Map<String, dynamic> toJson() => {
        'id': id,
        'kana': kana,
        'gloss': gloss,
        if (image != null) 'image': image,
        if (kanji.isNotEmpty) 'kanji': kanji,
        if (speech.isNotEmpty) speechKey: speech,
        if (context != null) 'context': context,
        if (verbGroup != null) 'verbGroup': verbGroup,
        if (dictionary != null) 'dictionary': dictionary,
        if (teForm != null) 'teForm': teForm,
        if (groupUncertain != null) 'groupUncertain': groupUncertain,
        if (intransitive != null) 'intransitive': intransitive,
      };
}

/// [JpWord.kanjiForms] of a word passed around as its [JpWord.toJson] map, as the practice
/// screen holds its cards: the `kanji` spellings, then the speech-only kanji forms.
List<String> wordKanjiForms(Map<String, dynamic> word) => [
      for (final key in const ['kanji', JpWord.speechKey])
        ...((word[key] as List?) ?? const []).cast<String>(),
    ];

// ---------------------------------------------------------------------------
// jp_grammar.json

/// The decoded grammar file. [raw] keeps the decoded map for callers that still read
/// keys this class does not type, such as the seed, the export and the grammar screen.
class JpGrammarDoc {
  const JpGrammarDoc({
    required this.raw,
    required this.lessons,
    required this.particles,
    required this.pairs,
    required this.reference,
    required this.conjugation,
    required this.catalog,
  });

  factory JpGrammarDoc.fromJson(Map<String, Object?> json) {
    const file = 'jp_grammar.json';
    final conj = json['conjugation'];
    return JpGrammarDoc(
      raw: json,
      lessons: _objects(json, 'grammar', file)
          .map(GrammarLesson.fromJson)
          .toList(growable: false),
      particles: _optObjects(json, 'particles')
          .map(GrammarParticle.fromJson)
          .toList(growable: false),
      pairs: _optObjects(json, 'pairs')
          .map(VerbPair.fromJson)
          .toList(growable: false),
      reference: _optObjects(json, 'reference')
          .map(ReferenceTable.fromJson)
          .toList(growable: false),
      conjugation: conj is _Json
          ? Conjugation.fromJson(conj)
          : const Conjugation(forms: [], verbs: []),
      catalog: _optObjects(json, 'catalog')
          .map(CatalogRow.fromJson)
          .toList(growable: false),
    );
  }

  final Map<String, Object?> raw;

  /// The grammar lessons, each with its points.
  final List<GrammarLesson> lessons;
  final List<GrammarParticle> particles;
  final List<VerbPair> pairs;
  final List<ReferenceTable> reference;
  final Conjugation conjugation;

  /// The library rows. A `verb_pair` row carries the id of the pair at the same index.
  final List<CatalogRow> catalog;
}

/// One lesson of grammar points.
class GrammarLesson {
  const GrammarLesson(
      {required this.lesson, required this.title, required this.points});

  factory GrammarLesson.fromJson(Map<String, Object?> json) {
    final lesson = _reqInt(json, 'lesson', 'grammar lesson');
    return GrammarLesson(
      lesson: lesson,
      title: _optString(json, 'title'),
      points: _objects(json, 'points', 'grammar lesson $lesson')
          .map(GrammarPoint.fromJson)
          .toList(growable: false),
    );
  }

  final int lesson;
  final String title;
  final List<GrammarPoint> points;
}

/// One grammar point.
class GrammarPoint {
  const GrammarPoint({
    required this.id,
    required this.pattern,
    required this.prereqs,
    required this.practice,
    required this.examples,
  });

  factory GrammarPoint.fromJson(Map<String, Object?> json) => GrammarPoint(
        id: _reqString(json, 'id', 'grammar point'),
        pattern: _optString(json, 'pattern'),
        prereqs: _strings(json, 'prereqs'),
        practice: _optObjects(json, 'practice')
            .map(PracticeItem.fromJson)
            .toList(growable: false),
        examples: _optObjects(json, 'examples')
            .map(GrammarExample.fromJson)
            .toList(growable: false),
      );

  final String id;
  final String pattern;

  /// The conjugation forms the point uses, such as `conj.te`.
  final List<String> prereqs;
  final List<PracticeItem> practice;
  final List<GrammarExample> examples;
}

/// One practice question of a grammar point. [raw] keeps the decoded map for the study
/// kit, which reads hints, options and the wrong-answer notes beside these fields.
class PracticeItem {
  const PracticeItem({
    required this.raw,
    required this.kind,
    required this.prompt,
    required this.answer,
    required this.accepted,
    required this.answerRuby,
    required this.acceptedRuby,
    this.speech,
  });

  factory PracticeItem.fromJson(Map<String, Object?> json) => PracticeItem(
        raw: json,
        kind: _optString(json, 'kind'),
        prompt: _optString(json, 'prompt'),
        answer: _optString(json, 'answer'),
        accepted: _strings(json, 'accepted'),
        answerRuby: _nullString(json, 'answer_ruby'),
        acceptedRuby: _strings(json, 'accepted_ruby'),
        speech: _nullString(json, 'sentence_speech'),
      );

  /// The speech-only kanji form of the whole sentence, the prompt with its answer filled
  /// in, or null when the file has none (see [GrammarExample.speech]).
  final String? speech;

  /// [speech] as the speech judge takes it ([speechKanjiForms]).
  List<String> get speechForms => speechKanjiForms(speech);

  final Map<String, Object?> raw;

  /// `fill` for a typed answer, else the card kind.
  final String kind;
  final String prompt;
  final String answer;

  /// Other answers that count as right.
  final List<String> accepted;

  /// The answer with its kanji and readings, or null when the file has none.
  final String? answerRuby;
  final List<String> acceptedRuby;
}

/// One example sentence of a grammar point.
class GrammarExample {
  const GrammarExample({required this.jp, required this.en, this.speech});

  factory GrammarExample.fromJson(Map<String, Object?> json) => GrammarExample(
        jp: _optString(json, 'jp'),
        en: _optString(json, 'en'),
        speech: _nullString(json, 'jp_speech'),
      );

  final String jp;
  final String en;

  /// The sentence's speech-only kanji form, `頭{あたま}が 痛{いた}いんです。`, or null when the
  /// file has none (plan 2026-11-30, Task 9). Unlike the `_ruby` twin it is not kept to the
  /// N5/N4 kanji list, and no screen prints it: it is how a recognizer may write the sentence.
  final String? speech;

  /// [speech] as the speech judge takes it: one plain kanji surface per form.
  List<String> get speechForms => speechKanjiForms(speech);
}

/// The plain kanji surfaces of a speech-only kanji form (plan 2026-11-30, Task 9), for
/// `SpeechService.judge`'s `kanjiForms`: each `{reading}` dropped, and one form per sentence
/// where the form joins several with ／, as the speaking drill splits them. Null or blank
/// gives none.
List<String> speechKanjiForms(String? speech) {
  if (speech == null) return const [];
  return List.unmodifiable([
    for (final part in speech.split('／'))
      if (part.replaceAll(_readingBracket, '').trim().isNotEmpty)
        part.replaceAll(_readingBracket, '').trim(),
  ]);
}

final RegExp _readingBracket = RegExp(r'\{[^{}]*\}');

/// One particle.
class GrammarParticle {
  const GrammarParticle({
    required this.id,
    required this.expression,
    required this.taughtIn,
    required this.cloze,
    required this.sentences,
  });

  factory GrammarParticle.fromJson(Map<String, Object?> json) {
    final cloze = json['cloze'];
    return GrammarParticle(
      id: _reqString(json, 'id', 'particle'),
      expression: _optString(json, 'expression'),
      taughtIn: _ints(json, 'taught_in'),
      cloze: cloze is _Json ? ClozeSentence.fromJson(cloze) : null,
      sentences: _optObjects(json, 'sentences')
          .map(ClozeSentence.fromJson)
          .toList(growable: false),
    );
  }

  final String id;
  final String expression;

  /// The lessons that teach it.
  final List<int> taughtIn;

  /// The first cloze, or null when the particle has none.
  final ClozeSentence? cloze;

  /// Every drafted sentence. Sentence 0 repeats [cloze].
  final List<ClozeSentence> sentences;
}

/// A sentence with one blank.
class ClozeSentence {
  const ClozeSentence(
      {required this.prompt, required this.answer, required this.accepted});

  factory ClozeSentence.fromJson(Map<String, Object?> json) => ClozeSentence(
        prompt: _optString(json, 'prompt'),
        answer: _optString(json, 'answer'),
        accepted: _strings(json, 'accepted'),
      );

  final String prompt;
  final String answer;
  final List<String> accepted;
}

/// A transitive and intransitive verb pair.
class VerbPair {
  const VerbPair({required this.transitive, required this.intransitive});

  factory VerbPair.fromJson(Map<String, Object?> json) => VerbPair(
        transitive: _optString(json, 'transitive'),
        intransitive: _optString(json, 'intransitive'),
      );

  final String transitive;
  final String intransitive;
}

/// One reference table, such as a counter.
class ReferenceTable {
  const ReferenceTable({
    required this.id,
    required this.title,
    required this.rows,
    required this.cells,
  });

  factory ReferenceTable.fromJson(Map<String, Object?> json) {
    final id = _reqString(json, 'id', 'reference table');
    return ReferenceTable(
      id: id,
      title: _optString(json, 'title'),
      rows: _strings(json, 'rows'),
      cells: _optObjects(json, 'cells')
          .map(GrammarTableCell.fromJson)
          .toList(growable: false),
    );
  }

  final String id;
  final String title;
  final List<String> rows;
  final List<GrammarTableCell> cells;
}

/// One cell of a reference table.
class GrammarTableCell {
  const GrammarTableCell({
    required this.row,
    required this.col,
    required this.reading,
    required this.mark,
  });

  factory GrammarTableCell.fromJson(Map<String, Object?> json) =>
      GrammarTableCell(
        row: _optString(json, 'row'),
        col: _optString(json, 'col'),
        reading: _optString(json, 'reading'),
        mark: _optString(json, 'mark'),
      );

  final String row;
  final String col;
  final String reading;

  /// `regular`, or the kind of irregular reading.
  final String mark;
}

/// The conjugation table: the form names and each verb's forms.
class Conjugation {
  const Conjugation({required this.forms, required this.verbs});

  factory Conjugation.fromJson(Map<String, Object?> json) => Conjugation(
        forms: _strings(json, 'forms'),
        verbs: _optObjects(json, 'verbs')
            .map((v) => ConjugatedVerb.fromJson(v, _strings(json, 'forms')))
            .toList(growable: false),
      );

  /// The form names in file order, such as `masu` and `te`.
  final List<String> forms;
  final List<ConjugatedVerb> verbs;
}

/// One verb of the conjugation table.
class ConjugatedVerb {
  const ConjugatedVerb({
    required this.dictionary,
    required this.group,
    required this.forms,
  });

  factory ConjugatedVerb.fromJson(
          Map<String, Object?> json, List<String> formNames) =>
      ConjugatedVerb(
        dictionary: _optString(json, 'dictionary'),
        group: _optInt(json, 'group'),
        forms: {
          for (final f in formNames)
            if (_optString(json, f).isNotEmpty) f: _optString(json, f),
        },
      );

  final String dictionary;

  /// The verb group (1, 2 or 3), or null when the file has none.
  final int? group;
  final Map<String, String> forms;

  /// The verb in [form], or an empty string when the table leaves it blank.
  String form(String form) => forms[form] ?? '';
}

/// One library row of the grammar file.
class CatalogRow {
  const CatalogRow({required this.id, required this.type, required this.title});

  factory CatalogRow.fromJson(Map<String, Object?> json) => CatalogRow(
        id: _reqString(json, 'id', 'catalog row'),
        type: _optString(json, 'type'),
        title: _optString(json, 'title'),
      );

  final String id;
  final String type;
  final String title;
}

// ---------------------------------------------------------------------------
// Field readers. A required reader throws a FormatException that names the field.

String _reqString(_Json json, String key, String where) {
  final v = json[key];
  if (v is String && v.isNotEmpty) return v;
  throw FormatException('$where: "$key" is missing or not a non-empty string');
}

int _reqInt(_Json json, String key, String where) {
  final v = json[key];
  if (v is int) return v;
  throw FormatException('$where: "$key" is missing or not an int');
}

String _optString(_Json json, String key) {
  final v = json[key];
  return v is String ? v : '';
}

String? _nullString(_Json json, String key) {
  final v = json[key];
  return v is String ? v : null;
}

bool? _nullBool(_Json json, String key) {
  final v = json[key];
  return v is bool ? v : null;
}

int? _optInt(_Json json, String key) {
  final v = json[key];
  return v is int ? v : null;
}

List<String> _strings(_Json json, String key) {
  final v = json[key];
  return v is List ? List.unmodifiable(v.whereType<String>()) : const [];
}

List<int> _ints(_Json json, String key) {
  final v = json[key];
  return v is List ? List.unmodifiable(v.whereType<int>()) : const [];
}

List<_Json> _objects(_Json json, String key, String where) {
  final v = json[key];
  if (v is! List) {
    throw FormatException('$where: "$key" is missing or not a list');
  }
  return v.whereType<_Json>().toList(growable: false);
}

List<_Json> _optObjects(_Json json, String key) {
  final v = json[key];
  return v is List ? v.whereType<_Json>().toList(growable: false) : const [];
}
