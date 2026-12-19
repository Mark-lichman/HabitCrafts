// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// What a lesson is made of (plan 2026-12-16-lessons-and-learning-tree, Task 4, D2, D7, D8,
// D16).
//
// Two halves:
// * the lean records, as `pipeline/jp/lean.py` defines them and `course_upload.py`
//   publishes them per account in `jp_lessons_lean.json`: [LeanDoc] and its parts;
// * a sheet cut into lessons, and each lesson's tries: [LessonSheet], [Lesson],
//   [LessonItem] and [LessonTry]. lesson_builder.dart builds them, from the lean records
//   when the course has them, else from the existing course files.
//
// The reader keeps every record's map in `raw`, so a field or kind a later contract adds
// stays opaque here and never throws. A required field that is absent or not text throws a
// FormatException that names the sheet, as lesson_catalog.dart does for the course files.

import '../../components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat;

/// The lean file's name in the account's course folder (`lean.LEAN_FILE` in the pipeline).
const String kCourseLeanFile = 'jp_lessons_lean.json';

typedef _Json = Map<String, Object?>;

// ---------------------------------------------------------------------------
// The lean records

/// The decoded lean file: one record per sheet, in file order.
class LeanDoc {
  const LeanDoc({required this.sheets});

  factory LeanDoc.fromJson(Map<String, Object?> json) {
    final sheets = json['sheets'];
    if (sheets is! List || sheets.any((s) => s is! _Json)) {
      throw const FormatException(
          '$kCourseLeanFile: "sheets" is not a list of sheet records');
    }
    return LeanDoc(
        sheets: [for (final s in sheets.cast<_Json>()) LeanSheet.fromJson(s)]);
  }

  final List<LeanSheet> sheets;
}

/// One sheet's lean records.
class LeanSheet {
  const LeanSheet({
    required this.id,
    required this.title,
    required this.items,
    required this.examples,
    required this.patterns,
    required this.tables,
  });

  factory LeanSheet.fromJson(Map<String, Object?> json) {
    final id = _req(json, 'id', 'a sheet');
    final where = 'sheet $id';
    return LeanSheet(
      id: id,
      title: _opt(json, 'title') ?? '',
      items: [
        for (final r in _records(json, 'items', where))
          LeanItem.fromJson(r, where)
      ],
      examples: [
        for (final r in _records(json, 'examples', where))
          LeanExample.fromJson(r, where)
      ],
      patterns: [
        for (final r in _records(json, 'patterns', where))
          LeanPattern.fromJson(r, where)
      ],
      tables: [
        for (final r in _records(json, 'tables', where))
          LeanTable.fromJson(r, where)
      ],
    );
  }

  final String id;
  final String title;
  final List<LeanItem> items;
  final List<LeanExample> examples;
  final List<LeanPattern> patterns;
  final List<LeanTable> tables;
}

/// A word or phrase the sheet teaches.
class LeanItem {
  const LeanItem({
    required this.raw,
    required this.kind,
    required this.surface,
    required this.kana,
    required this.en,
    this.id,
    this.image,
  });

  factory LeanItem.fromJson(Map<String, Object?> json, String where) =>
      LeanItem(
        raw: json,
        kind: _req(json, 'kind', '$where item'),
        surface: _req(json, 'surface', '$where item'),
        kana: _req(json, 'kana', '$where item'),
        en: _req(json, 'en', '$where item'),
        id: _opt(json, 'id'),
        image: _opt(json, 'image'),
      );

  final Map<String, Object?> raw;

  /// `vocabulary`, `counter`, `phrase` or a kind a later contract adds: kept as written.
  final String kind;

  /// The item as the page prints it.
  final String surface;
  final String kana;
  final String en;

  /// The course word file's id, when the item joins one.
  final String? id;

  /// The picture path, such as `assets/lessons/img/L02_00.webp`, or null for none.
  final String? image;

  /// The picture's file name, such as `L02_00.webp`, or null for an item with none.
  String? get picture => image?.split('/').last;

  /// The id the study record keys this item by: the picture's stem, as
  /// `JpWord.itemId` reads it, else [id], else the surface within [sheetId].
  String itemId(String sheetId) {
    final file = picture;
    if (file != null && file.isNotEmpty) {
      final dot = file.lastIndexOf('.');
      return dot > 0 ? file.substring(0, dot) : file;
    }
    return id ?? '$sheetId.$surface';
  }
}

/// One example sentence: its phrases split by spaces, each kanji word followed by its
/// reading in braces (`水{みず}を 飲{の}みます。`).
class LeanExample {
  const LeanExample(
      {required this.raw, required this.text, required this.en, this.speaker});

  factory LeanExample.fromJson(Map<String, Object?> json, String where) =>
      LeanExample(
        raw: json,
        text: _req(json, 'text', '$where example'),
        en: _req(json, 'en', '$where example'),
        speaker: _opt(json, 'speaker'),
      );

  final Map<String, Object?> raw;
  final String text;
  final String en;

  /// `staff` or `you` for a question and its reply, else null.
  final String? speaker;

  /// The sentence as printed, braces dropped, phrase spaces kept.
  String get plain => plainOf(text);

  /// The sentence in kana: each kanji word replaced by its reading, phrase spaces kept.
  String get kana => kanaOf(text);

  /// One tile per phrase, as printed.
  List<String> get tiles => [
        for (final p in text.split(RegExp(r'\s+')))
          if (p.isNotEmpty) plainOf(p)
      ];
}

/// A grammar pattern and the particle or ending it teaches.
class LeanPattern {
  const LeanPattern(
      {required this.raw,
      required this.pattern,
      required this.explain,
      required this.key});

  factory LeanPattern.fromJson(Map<String, Object?> json, String where) =>
      LeanPattern(
        raw: json,
        pattern: _req(json, 'pattern', '$where pattern'),
        explain: _req(json, 'explain', '$where pattern'),
        key: _req(json, 'key', '$where pattern'),
      );

  final Map<String, Object?> raw;
  final String pattern;
  final String explain;
  final String key;
}

/// A table: its cells row by row, the first row and column the labels, and the body cells
/// the page marks.
class LeanTable {
  const LeanTable(
      {required this.raw,
      required this.title,
      required this.cells,
      required this.marked});

  factory LeanTable.fromJson(Map<String, Object?> json, String where) {
    final cells = json['cells'];
    if (cells is! List ||
        cells.any((r) => r is! List || r.any((c) => c is! String))) {
      throw FormatException('$where table: "cells" is not rows of text');
    }
    final marked = json['marked'] ?? const [];
    if (marked is! List ||
        marked.any(
            (m) => m is! List || m.length != 2 || m.any((v) => v is! int))) {
      throw FormatException(
          '$where table: "marked" is not row and column pairs');
    }
    return LeanTable(
      raw: json,
      title: _opt(json, 'title') ?? '',
      cells: [for (final r in cells) (r as List).cast<String>()],
      marked: [for (final m in marked) ((m as List)[0] as int, m[1] as int)],
    );
  }

  final Map<String, Object?> raw;
  final String title;
  final List<List<String>> cells;

  /// The marked body cells as (row, column).
  final List<(int, int)> marked;
}

/// A kanji run followed by its reading in braces.
final RegExp _ruby = RegExp(r'([々〆ヶ㐀-䶿一-鿿]+)\{([^{}]*)\}');

/// [text] with each reading in braces dropped.
String plainOf(String text) => text.replaceAllMapped(_ruby, (m) => m[1]!);

/// [text] with each kanji run and its braces replaced by the reading.
String kanaOf(String text) => text.replaceAllMapped(_ruby, (m) => m[2]!);

String _req(_Json json, String key, String where) {
  final v = json[key];
  if (v is String && v.trim().isNotEmpty) return v;
  throw FormatException('$kCourseLeanFile: $where has no "$key"');
}

String? _opt(_Json json, String key) {
  final v = json[key];
  return v is String && v.isNotEmpty ? v : null;
}

List<_Json> _records(_Json json, String key, String where) {
  final v = json[key] ?? const [];
  if (v is! List || v.any((r) => r is! _Json)) {
    throw FormatException(
        '$kCourseLeanFile: $where "$key" is not a list of records');
  }
  return v.cast<_Json>();
}

// ---------------------------------------------------------------------------
// Lessons

/// A sheet cut into lessons, in the sheet's order.
class LessonSheet {
  const LessonSheet(
      {required this.id,
      required this.number,
      required this.title,
      required this.lessons});

  /// The sheet id, such as `L02`.
  final String id;

  /// The course's lesson number for the sheet, or null when its id carries none.
  final int? number;

  /// The sheet's title, or empty when the course gives none.
  final String title;
  final List<Lesson> lessons;
}

/// One lesson: a cut of one sheet's items, aimed at the lesson minutes target.
class Lesson {
  const Lesson({
    required this.sheetId,
    required this.number,
    required this.items,
    required this.tries,
    required this.minutes,
  });

  final String sheetId;

  /// 1 for the sheet's first lesson, in sheet order.
  final int number;

  /// `<sheet id>.<number>`, such as `L02.1`.
  String get id => '$sheetId.$number';

  /// The items the lesson teaches, in sheet order.
  final List<LessonItem> items;

  /// The tries of a first run, in order. The misses round is added at run time
  /// (`withMissesRound`).
  final List<LessonTry> tries;

  /// The estimate: the try count times `kSecondsPerTry`.
  final double minutes;
}

/// What a lesson item is.
enum LessonItemKind { word, pattern, sentence, table }

/// One item a lesson teaches.
class LessonItem {
  const LessonItem({
    required this.id,
    required this.kind,
    required this.label,
    this.kana = '',
    this.en = '',
    this.picture,
    this.sameKana = false,
  });

  /// The id the study record keys it by.
  final String id;
  final LessonItemKind kind;

  /// The word as printed, or the pattern, sentence or table title.
  final String label;
  final String kana;
  final String en;

  /// The picture file name, or null for an item with none.
  final String? picture;

  /// True for a word whose kana another word of its sheet shares (D18). The builder has
  /// merged a word with the same kana and the same surface already, so the two differ in
  /// surface and meaning.
  final bool sameKana;

  /// The item's label in a list: [label], with its meaning in brackets when [sameKana], so
  /// two words with one kana never show as two identical rows (D18).
  String get listLabel => sameKana && en.isNotEmpty ? '$label ($en)' : label;
}

/// The tries of a lesson (D7). No match pairs, no odd one out (PIN-7).
enum TryKind {
  /// Meets a new word: its picture, else the word large. No answer.
  newCard,

  /// Picks the word's meaning.
  pickMeaning,

  /// Hears the word and picks it: pictures, else English.
  hearPick,

  /// Builds a sentence from its phrase tiles.
  buildTiles,

  /// Fills a pattern's key into a sentence.
  fillKey,

  /// Says the word.
  sayIt,

  /// Picks the marked cell of a table.
  pickCell,

  /// Says a `you` line or answers a `staff` line it hears.
  rolePlay,

  /// Reads a pattern's rule. No answer.
  ruleCard,
}

/// How a try shows its item or its choices (D8).
enum ChoiceMode {
  /// The sheet's own pictures.
  picture,

  /// English meanings, in place of missing pictures.
  english,

  /// Text: the word large on a new card, or the choices as written.
  text,
}

/// Which round of a run a try belongs to.
enum TryRound { first, misses }

/// One try of a lesson.
class LessonTry {
  const LessonTry({
    required this.kind,
    required this.itemId,
    required this.format,
    required this.prompt,
    required this.answer,
    this.accepted = const [],
    this.en = '',
    this.choices = const [],
    this.choicePictures = const [],
    this.choiceMode = ChoiceMode.text,
    this.picture,
    this.tiles = const [],
    this.speaker,
    this.round = TryRound.first,
    this.index = 0,
  });

  final TryKind kind;

  /// The item the try credits.
  final String itemId;

  /// The Learning format an answer counts toward, or null for a try with no answer.
  final AttemptFormat? format;

  /// What the try shows or asks.
  final String prompt;

  /// The right answer, or the text a no-answer try teaches.
  final String answer;

  /// Other answers that count as right, as the course file's practice item lists them.
  final List<String> accepted;

  /// The English of the prompt, when the try has one.
  final String en;

  /// The choices: the right one first for a word or a table, else as the course file
  /// lists them. The screen orders them.
  final List<String> choices;

  /// The picture file of each choice, where [choiceMode] is [ChoiceMode.picture].
  final List<String?> choicePictures;
  final ChoiceMode choiceMode;

  /// The item's picture file, or null for none (the new card then shows the word large).
  final String? picture;

  /// A sentence's phrase tiles, in order.
  final List<String> tiles;

  /// `staff` or `you` on a role-play line.
  final String? speaker;
  final TryRound round;

  /// The try's place among its item's tries of the same kind, so [key] stays unique.
  final int index;

  /// True for a try the learner answers.
  bool get answerable => format != null;

  /// The same for the same try, in either round.
  String get key => '${kind.name}:$itemId:$index';

  /// This try in the misses round.
  LessonTry inMissesRound() => LessonTry(
        kind: kind,
        itemId: itemId,
        format: format,
        prompt: prompt,
        answer: answer,
        accepted: accepted,
        en: en,
        choices: choices,
        choicePictures: choicePictures,
        choiceMode: choiceMode,
        picture: picture,
        tiles: tiles,
        speaker: speaker,
        round: TryRound.misses,
        index: index,
      );
}
