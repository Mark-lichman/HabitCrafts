// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Little tree skill each lesson sits in (plan 2026-12-26-two-trees-and-design-gaps,
// Task 2.1, D2, D3, PIN-2, PIN-3, OPM SD4 Skill Mapping). Everything here is pure: it reads
// records and saves nothing.
//
// * An own-sheet item takes the small goal the AI sort placed it under, from its material's
//   `skillOf` map (the goal offer saves it at Link, goal_linking_widget.dart). An item the
//   map does not name takes its upload's sheet skill ([SheetSkill], [sheetSkillId]): one per
//   upload, named after the upload's title ([uploadTitleOf]) and shared by all its pages.
//   Inside it, words and kanji group under Vocabulary and patterns, sentences and table rows
//   under Grammar ([sheetSkillGroupOf]).
// * A course item takes the first small goal, in goal order, whose `itemIds` hold its
//   catalog id ([courseSkillOf]). An unmatched course item takes no Little tree skill and
//   does not vote, so a course lesson with no matched item sits on no Little tree
//   ([withCourseSkills]).
// * A lesson takes the skill most of its items share. A tie goes to the tied skill that
//   comes first in the lesson's item order, and the sheet skill votes like any skill
//   ([lessonSkill]).
//
// The lesson builder applies the own-sheet rule as it cuts a ready sheet
// (`withReadySheets`), from the [ReadySheet] that pairs the lean records with their
// material's map and subject. The Little tree reads the goals and applies the course rule.

import '../goals/goal_model.dart' show SmallGoal;
import '../materials.dart' show kSubjectJapanese;
import 'lesson_model.dart';

/// What a sheet skill id starts with, so it never reads as a small goal id.
const String kSheetSkillPrefix = 'sheet:';

/// The sheet skill id of the upload [materialId].
String sheetSkillId(String materialId) => '$kSheetSkillPrefix$materialId';

/// The labels of the two groups inside a sheet skill.
const String kSheetSkillVocabularyLabel = 'Vocabulary';
const String kSheetSkillGrammarLabel = 'Grammar';

/// The groups inside a sheet skill.
enum SheetSkillGroup {
  vocabulary(kSheetSkillVocabularyLabel),
  grammar(kSheetSkillGrammarLabel);

  const SheetSkillGroup(this.label);

  /// The group's heading.
  final String label;
}

/// The sheet skill group of an item of [kind]: words and kanji under Vocabulary, patterns,
/// sentences and table rows under Grammar.
SheetSkillGroup sheetSkillGroupOf(LessonItemKind kind) => switch (kind) {
      LessonItemKind.word => SheetSkillGroup.vocabulary,
      LessonItemKind.pattern ||
      LessonItemKind.sentence ||
      LessonItemKind.table =>
        SheetSkillGroup.grammar,
    };

/// The sheet skill group of [lesson]: the group most of its items share, a tie to the group
/// first in item order. A lesson with no item reads as Vocabulary.
SheetSkillGroup sheetSkillGroupOfLesson(Lesson lesson) =>
    _majority([for (final i in lesson.items) sheetSkillGroupOf(i.kind)]) ??
    SheetSkillGroup.vocabulary;

/// The title of the upload whose lean sheets are [sheets]: the first non-blank sheet title,
/// else [materialId].
String uploadTitleOf(Iterable<LeanSheet> sheets, String materialId) {
  for (final s in sheets) {
    if (s.title.trim().isNotEmpty) return s.title;
  }
  return materialId;
}

/// One lean sheet of a ready upload, with its material's skill map and subject, read from
/// the same material record (`ReadySheets.sheets`, D2, PIN-2).
class ReadySheet {
  ReadySheet(
    this.sheet, {
    String? materialId,
    this.skillOf = const {},
    this.subject = kSubjectJapanese,
    String? uploadTitle,
    this.sourceName,
    this.addedAt,
  })  : materialId = materialId ?? sheet.id,
        uploadTitle = uploadTitle ?? uploadTitleOf([sheet], sheet.id);

  /// The lean records of one page set of the upload.
  final LeanSheet sheet;

  /// The lean sheet's id ([LeanSheet.id]).
  String get id => sheet.id;

  /// The material id of the upload. Its pages share it, and so their sheet skill.
  final String materialId;

  /// Each lesson item id to the small goal the AI sort placed it under. An item it does not
  /// name goes to the sheet skill.
  final Map<String, String> skillOf;

  /// The material's subject.
  final String subject;

  /// The upload's title ([uploadTitleOf]), which names the sheet skill.
  final String uploadTitle;

  /// The name of the upload's first picked file (`kSheetSourceNameField`), or null when the
  /// material holds none.
  final String? sourceName;

  /// When the learner added the upload (the material's `addedAt`), in UTC, or null.
  final DateTime? addedAt;

  /// The upload's sheet skill.
  SheetSkill get sheetSkill =>
      SheetSkill(id: sheetSkillId(materialId), title: uploadTitle);
}

/// The skill of a lesson with [items]: each item votes for its skill in [skillOf], else for
/// [sheetSkill]. An item with neither does not vote. The skill with the most votes wins, and
/// a tie goes to the tied skill first in item order. Null when no item votes.
String? lessonSkill(Iterable<LessonItem> items, Map<String, String> skillOf,
        {String? sheetSkill}) =>
    _majority([for (final i in items) skillOf[i.id] ?? sheetSkill]);

/// The course map of [goals]: each catalog id in a small goal's `itemIds` to that goal's id.
/// An id in two small goals takes the first in goal order. A course item it does not name
/// takes no Little tree skill.
Map<String, String> courseSkillOf(Iterable<SmallGoal> goals) {
  final out = <String, String>{};
  for (final g in goals) {
    for (final id in g.itemIds) {
      out.putIfAbsent(id, () => g.id);
    }
  }
  return out;
}

/// [sheets] with each course sheet's lessons under the skill of the course map of [goals]
/// ([courseSkillOf], [lessonSkill]). An unmatched item does not vote, so a lesson with no
/// matched item gets no skill and sits on no Little tree. An own sheet stays as built: its
/// item ids come from the sheet, so no course id matches them.
List<LessonSheet> withCourseSkills(
    Iterable<LessonSheet> sheets, Iterable<SmallGoal> goals) {
  final map = courseSkillOf(goals);
  return [
    for (final s in sheets)
      if (s.own)
        s
      else
        LessonSheet(
          id: s.id,
          number: s.number,
          title: s.title,
          own: s.own,
          sheetSkill: s.sheetSkill,
          subject: s.subject,
          sourceName: s.sourceName,
          addedAt: s.addedAt,
          mergedInto: s.mergedInto,
          lessons: List.unmodifiable([
            for (final l in s.lessons) l.withSkill(lessonSkill(l.items, map)),
          ]),
        ),
  ];
}

/// The vote with the most entries among [votes], a tie to the first in order. Null entries
/// do not vote. Null when none votes.
T? _majority<T extends Object>(Iterable<T?> votes) {
  final counts = <T, int>{};
  for (final v in votes) {
    if (v == null) continue;
    counts[v] = (counts[v] ?? 0) + 1;
  }
  T? best;
  var most = 0;
  // A map literal keeps first-seen order, so the first tied entry stays best.
  for (final e in counts.entries) {
    if (e.value > most) {
      best = e.key;
      most = e.value;
    }
  }
  return best;
}
