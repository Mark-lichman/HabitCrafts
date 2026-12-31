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
//
// Contract v2 (plan 2026-12-16-sheet-upload-and-extraction, Task 15, D13, PIN-13) adds
// optional fields, each read here. `lean.py`'s module docstring defines them and their values.
// An optional field of the wrong shape reads as absent, except a mark's reason, which must be
// text or the table throws. `lean.errors()` refuses both before an upload, so only a
// hand-edited file reaches this.

import '../../components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat;
import '../materials.dart' show kSubjectJapanese;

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
    this.notes = const [],
  });

  factory LeanSheet.fromJson(Map<String, Object?> json) {
    final id = _req(json, 'id', 'a sheet');
    final where = 'sheet $id';
    return LeanSheet(
      id: id,
      title: _opt(json, 'title') ?? '',
      notes: _texts(json, 'notes'),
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

  /// The sheet's tip boxes, in page order (v2).
  final List<String> notes;
}

/// The item kind that lists its readings in `on` and `kun` (`lean.KANJI`).
const String kLeanKanjiKind = 'kanji';

/// Where the sheet prints an item's picture (v2): the page, numbered from 1, and the box as
/// fractions of the page, left, top, right and bottom.
class LeanPictureBox {
  const LeanPictureBox({required this.page, required this.box});

  /// The box of [json], or null when it is not `{page, box}` with four numbers.
  static LeanPictureBox? fromJson(Object? json) {
    if (json is! _Json) return null;
    final page = json['page'];
    final box = json['box'];
    if (page is! int || box is! List || box.length != 4) return null;
    if (box.any((v) => v is! num)) return null;
    return LeanPictureBox(
        page: page, box: [for (final v in box) (v as num).toDouble()]);
  }

  final int page;

  /// Left, top, right and bottom, each 0 to 1.
  final List<double> box;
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
    this.from,
    this.wordClass,
    this.on = const [],
    this.kun = const [],
    this.strokes,
    this.variants = const [],
    this.parent,
    this.pictureBox,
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
        from: _opt(json, 'from'),
        wordClass: _opt(json, 'class'),
        on: _texts(json, 'on'),
        kun: _texts(json, 'kun'),
        strokes: json['strokes'] is int ? json['strokes']! as int : null,
        variants: _texts(json, 'variants'),
        parent: _opt(json, 'parent'),
        pictureBox: LeanPictureBox.fromJson(json['picture']),
      );

  final Map<String, Object?> raw;

  /// `vocabulary`, `counter`, `phrase`, `kanji` or a kind a later contract adds: kept as
  /// written.
  final String kind;

  /// The item as the page prints it.
  final String surface;

  /// The reading. A `kanji` item holds one of its [on] and [kun] readings here.
  final String kana;
  final String en;

  /// The course word file's id, when the item joins one.
  final String? id;

  /// The picture path, such as `assets/lessons/img/L02_00.webp`, or null for none.
  final String? image;

  /// Where its Japanese came from (v2): `page`, `romaji` or `picture`; null reads as `page`.
  final String? from;

  /// Its verb or adjective class (v2, the record's `class`), or null.
  final String? wordClass;

  /// A `kanji` item's on and kun readings (v2), as printed.
  final List<String> on;
  final List<String> kun;

  /// A `kanji` item's stroke count (v2), or null.
  final int? strokes;

  /// The sound changes of a counter or word (v2), such as ぽん and ぼん.
  final List<String> variants;

  /// The surface of the kanji or counter the item belongs to (v2), or null.
  final String? parent;

  /// Where the sheet prints the item's picture (v2, the record's `picture`), or null.
  final LeanPictureBox? pictureBox;

  /// Whether the item is a `kanji` item.
  bool get isKanji => kind == kLeanKanjiKind;

  /// The picture's file name, such as `L02_00.webp`, or null for an item with none.
  String? get picture => image?.split('/').last;

  /// The id the study record keys this item by: the picture's stem, as
  /// `JpWord.itemId` reads it, else [id], else the surface within [sheetId]. A `kanji` item
  /// with neither marks its surface as a kanji, so the kanji 水 and the word 水 stay two.
  String itemId(String sheetId) {
    final file = picture;
    if (file != null && file.isNotEmpty) {
      final dot = file.lastIndexOf('.');
      return dot > 0 ? file.substring(0, dot) : file;
    }
    return id ?? (isKanji ? '$sheetId.kanji:$surface' : '$sheetId.$surface');
  }
}

/// One example sentence: its phrases split by spaces, each kanji word followed by its
/// reading in braces (`水{みず}を 飲{の}みます。`).
class LeanExample {
  const LeanExample({
    required this.raw,
    required this.text,
    required this.en,
    this.speaker,
    this.from,
    this.wrong,
    this.why,
  });

  factory LeanExample.fromJson(Map<String, Object?> json, String where) =>
      LeanExample(
        raw: json,
        text: _req(json, 'text', '$where example'),
        en: _req(json, 'en', '$where example'),
        speaker: _opt(json, 'speaker'),
        from: _opt(json, 'from'),
        wrong: _opt(json, 'wrong'),
        why: _opt(json, 'why'),
      );

  final Map<String, Object?> raw;

  /// The sentence. On a correction, the corrected sentence.
  final String text;
  final String en;

  /// `staff` or `you` for a question and its reply, else null.
  final String? speaker;

  /// Where its Japanese came from (v2), as [LeanItem.from].
  final String? from;

  /// The sentence the page marks wrong (v2), written as [text] is, or null for an example
  /// that is no correction.
  final String? wrong;

  /// The page's reason for the correction (v2), or null.
  final String? why;

  /// The wrong sentence as printed, braces dropped, or null.
  String? get wrongPlain => wrong == null ? null : plainOf(wrong!);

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
  const LeanPattern({
    required this.raw,
    required this.pattern,
    required this.explain,
    required this.key,
    this.keys = const [],
  });

  factory LeanPattern.fromJson(Map<String, Object?> json, String where) =>
      LeanPattern(
        raw: json,
        pattern: _req(json, 'pattern', '$where pattern'),
        explain: _req(json, 'explain', '$where pattern'),
        key: _req(json, 'key', '$where pattern'),
        keys: _texts(json, 'keys'),
      );

  final Map<String, Object?> raw;
  final String pattern;
  final String explain;
  final String key;

  /// The alternatives beside [key] (v2), such as で beside て.
  final List<String> keys;

  /// [key], then each of [keys] it does not repeat: every key a try accepts.
  List<String> get allKeys => [
        key,
        for (final k in keys)
          if (k != key) k
      ];
}

/// The label rows and columns of a table when the record gives none (`lean.LABEL_DEFAULT`).
const int kLeanLabelDefault = 1;

/// A table: its cells row by row, its label rows and columns, and the body cells the page
/// marks.
class LeanTable {
  const LeanTable({
    required this.raw,
    required this.title,
    required this.cells,
    required this.marked,
    this.labelRows = kLeanLabelDefault,
    this.labelCols = kLeanLabelDefault,
    this.reasons = const {},
  });

  factory LeanTable.fromJson(Map<String, Object?> json, String where) {
    final cells = json['cells'];
    if (cells is! List ||
        cells.any((r) => r is! List || r.any((c) => c is! String))) {
      throw FormatException('$where table: "cells" is not rows of text');
    }
    final marked = json['marked'] ?? const [];
    // A mark is [row, column], or [row, column, reason] (v2).
    if (marked is! List ||
        marked.any((m) =>
            m is! List ||
            (m.length != 2 && m.length != 3) ||
            m.take(2).any((v) => v is! int) ||
            (m.length == 3 && m[2] is! String))) {
      throw FormatException(
          '$where table: "marked" is not row and column pairs');
    }
    return LeanTable(
      raw: json,
      title: _opt(json, 'title') ?? '',
      cells: [for (final r in cells) (r as List).cast<String>()],
      marked: [for (final m in marked) ((m as List)[0] as int, m[1] as int)],
      labelRows: _count(json, 'labelRows'),
      labelCols: _count(json, 'labelCols'),
      reasons: {
        for (final m in marked)
          if ((m as List).length == 3 && (m[2] as String).trim().isNotEmpty)
            (m[0] as int, m[1] as int): m[2] as String,
      },
    );
  }

  final Map<String, Object?> raw;
  final String title;
  final List<List<String>> cells;

  /// The marked body cells as (row, column).
  final List<(int, int)> marked;

  /// How many rows, from the top, and columns, from the left, are labels (v2).
  final int labelRows;
  final int labelCols;

  /// The page's reason for a marked cell (v2), by (row, column).
  final Map<(int, int), String> reasons;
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

/// The non-blank texts of the optional list [key], or none when it is absent or not a list.
List<String> _texts(_Json json, String key) {
  final v = json[key];
  if (v is! List) return const [];
  return List.unmodifiable(
      v.whereType<String>().where((s) => s.trim().isNotEmpty));
}

/// The optional label count [key], or [kLeanLabelDefault] when it is absent or below 1.
int _count(_Json json, String key) {
  final v = json[key];
  return v is int && v >= 1 ? v : kLeanLabelDefault;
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

/// The Little tree skill of one upload that holds the items the AI sort placed nowhere
/// (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3, PIN-3). All the pages of an
/// upload share it. `skill_mapping.dart` makes it.
class SheetSkill {
  const SheetSkill({required this.id, required this.title});

  /// The skill id a lesson carries ([Lesson.skillId]): `sheetSkillId` of the upload.
  final String id;

  /// The upload's title.
  final String title;

  @override
  bool operator ==(Object other) =>
      other is SheetSkill && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => 'SheetSkill($id, $title)';
}

/// A sheet cut into lessons, in the sheet's order.
class LessonSheet {
  const LessonSheet(
      {required this.id,
      required this.number,
      required this.title,
      required this.lessons,
      this.own = false,
      this.sheetSkill,
      this.subject = kSubjectJapanese,
      this.sourceName,
      this.addedAt,
      this.mergedInto = const {}});

  /// The sheet id, such as `L02`.
  final String id;

  /// The course's lesson number for the sheet, or null when its id carries none.
  final int? number;

  /// The sheet's title, or empty when the course gives none.
  final String title;
  final List<Lesson> lessons;

  /// True for a sheet the learner uploaded and confirmed (`withReadySheets`). The course
  /// catalog holds none of its items, so `ownSheetItems` makes them.
  final bool own;

  /// The sheet skill of an [own] sheet's upload, or null for a course sheet.
  final SheetSkill? sheetSkill;

  /// The subject the sheet belongs to: its material's, and [kSubjectJapanese] for a course
  /// sheet (D13, PIN-13).
  final String subject;

  /// The name of the first file the learner picked for an [own] sheet, such as `number.pdf`
  /// (`kSheetSourceNameField`), or null for a course sheet or an upload that saved none.
  /// Library > Lessons names the sheet by it (plan 2026-12-26-two-trees-and-design-gaps,
  /// Task 4.1, PIN-14).
  final String? sourceName;

  /// When the learner added an [own] sheet, in UTC, or null when unknown.
  final DateTime? addedAt;

  /// Each word id the same-kana rule folded into an earlier word of this sheet (D18), to that
  /// word's id. No lesson of the sheet teaches a folded id. `mergedWordsOf` in
  /// lesson_builder.dart reads the pairs of every sheet.
  final Map<String, String> mergedInto;
}

/// One lesson: a cut of one sheet's items, aimed at the lesson minutes target.
class Lesson {
  const Lesson({
    required this.sheetId,
    required this.number,
    required this.items,
    required this.tries,
    required this.minutes,
    this.skillId,
  });

  /// This lesson under the skill [skillId].
  Lesson withSkill(String? skillId) => Lesson(
        sheetId: sheetId,
        number: number,
        items: items,
        tries: tries,
        minutes: minutes,
        skillId: skillId,
      );

  final String sheetId;

  /// The Little tree skill the lesson sits in, or null when it sits in none (plan
  /// 2026-12-26-two-trees-and-design-gaps, Task 2.1, D2, PIN-2): a small goal id, or the id
  /// of its upload's [SheetSkill]. The skill most of its items share wins (`lessonSkill` in
  /// skill_mapping.dart).
  final String? skillId;

  /// 1 for the sheet's first lesson, in sheet order.
  final int number;

  /// `<sheet id>.<number>`, such as `L02.1`.
  String get id => '$sheetId.$number';

  /// The items the lesson teaches, in cut order. A pattern or table split across lessons
  /// (`lesson_builder.dart`, #568) is an item of each lesson that holds its tries.
  final List<LessonItem> items;

  /// The tries of a first run, in order. The misses round is added at run time
  /// (`withMissesRound`).
  final List<LessonTry> tries;

  /// The estimate: the try count times `kSecondsPerTry`.
  final double minutes;

  /// The whole minutes every screen prints for [minutes]: rounded up, and never under 1.
  /// Home's lesson card and the review's lesson cut read it, so they agree.
  int get shownMinutes {
    final m = minutes.ceil();
    return m < 1 ? 1 : m;
  }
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
    this.kanji = false,
  });

  /// The id the study record keys it by.
  final String id;
  final LessonItemKind kind;

  /// True for a word made from a lean `kanji` item ([LeanItem.isKanji]). Its [kind] stays
  /// [LessonItemKind.word], so the lesson teaches it as a word, and `ownSheetItems` keeps the
  /// flag so the Big tree counts it toward Kanji (plan 2026-12-26, Task 3.3, PIN-18).
  final bool kanji;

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

  /// Picks a `kanji` item's reading among its on and kun readings (contract v2, D13). It
  /// plays no voice: the voice would say the answer.
  pickReading,

  /// Picks the right sentence of a correction over the wrong one (contract v2, D13). It
  /// plays no voice: the voice would say the answer.
  pickCorrection,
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
