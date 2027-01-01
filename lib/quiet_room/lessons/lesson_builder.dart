// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Cuts each sheet into lessons and gives each item its tries (plan
// 2026-12-16-lessons-and-learning-tree, Task 4, D2, D7, D8, PIN-2).
//
// The cut walks a sheet's items in sheet order and fills a lesson toward the lesson
// minutes target, [kLessonMinMinutes] to [kLessonMaxMinutes]. The estimate is the try count
// times [kSecondsPerTry]. No lesson runs past the target (#568):
// * a pattern stays in one lesson with the words its examples use, and a block that ties
//   them stays whole while it fits the target;
// * a block past the target splits: each pattern keeps only the words its own examples
//   use, patterns that share a used word stay together, and every other word of the
//   block stands alone;
// * a pattern, sentence or table still past the target splits across lessons between
//   its units: a table cell, or a pattern's example, its rule card with the first;
// * a lesson under the target joins the next one when the two fit the target, else it
//   stands, and the last lesson of a sheet may run short, and stands.
// A split pattern or table is an item of each lesson that holds its tries.
//
// Each word gets a new card, pick the meaning, hear and pick, and say it. A `kanji` item
// gets pick the reading among its on and kun readings in place of say it (contract v2, plan
// 2026-12-16-sheet-upload-and-extraction, Task 15, D13). Each pattern gets its rule card,
// then fill the key and build with tiles (or role-play, for a line with a speaker) per
// example; an example joins a pattern when it holds the pattern's key or one of its `keys`.
// A correction also gets pick the correction, between its right and its wrong sentence. A
// pick try with fewer than two choices is left out. Each marked table cell gets pick the
// marked cell. With no picture, the new card shows the word large and hear and pick shows
// English choices (D8). No match pairs and no odd one out (PIN-7). The misses round is added
// at run time ([withMissesRound]).
//
// No try gives its answer away (Task 25, D18 to D20), by the rules `lean.py` keeps:
// * two words of a sheet with the same kana and the same surface are one item, its meanings
//   joined; with two surfaces they stay two, each marked [LessonItem.sameKana] so every list
//   labels it with its meaning ([LessonItem.listLabel]). No lesson teaches the id of a word
//   that joined another, and a skill can still list it, so [mergedWordsOf] names its partner;
// * a fill-the-key try is typed, so it offers no endings of other patterns; `lean.warnings`
//   names a key that is a fixed tail of every example;
// * a `staff` line's wrong meanings come from sentences that share a word with it first,
//   then the rest of the sheet;
// * a table try's wrong choices come from the marked cell's own column only, and its prompt
//   joins every label cell of its row and column (D13, TRIAL-2);
// * a `kanji` item never merges with an item of another kind (D13).
//
// The course gives the lean records when it has them (`jp_lessons_lean.json`), else the
// existing words and grammar files: [loadLessonSheets]. The learner's own sheets follow,
// once each is ready (Looks right): [withReadySheets]. The course catalog holds none of
// their items, so [ownSheetItems] makes them, and [withOwnSheetItems] and
// [lookupWithOwnSheets] add them to the catalog that the fold, the tree, the daily plan, the
// core skills, skill detail, the sheet lesson page and the lesson session read. A replay of
// the study record erases the mastery of an id its lookup does not know, so every replay
// reads [replayLookup], which holds the same items. The build is pure: the same records
// always give the same lessons, with no clock and no random source.
//
// Each lesson of a ready sheet takes a Little tree skill from its material's skill map and
// the upload's sheet skill ([lessonSkill] in skill_mapping.dart, plan
// 2026-12-26-two-trees-and-design-gaps, Task 2.1, D2, PIN-2). The build saves nothing.

import 'dart:convert';

import '../../components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, ItemKind;
import '../../components/pages/quiet_room_mastery/item_catalog.dart'
    show ItemCatalog, ItemDef, ProbeDef;
import '../../components/pages/quiet_room_mastery/jp_store.dart'
    show ItemLookup;
import '../course_source.dart' show CourseNoMaterial;
import '../course_source_firebase.dart' show readySheets, readySheetsStrict;
import '../goals/goal_model.dart' show MergedWords;
import '../lesson_catalog.dart';
import '../report_caught.dart';
import 'lesson_model.dart';
import 'skill_mapping.dart' show ReadySheet, lessonSkill;
import 'lesson_tries.dart'
    show choiceOrder, isProduction, isSelfGraded, templateOf;

/// The lesson minutes target: a lesson aims at this many minutes or more (D2).
const int kLessonMinMinutes = 10;

/// The lesson minutes target: a lesson aims at this many minutes or fewer (D2).
const int kLessonMaxMinutes = 15;

/// The lesson time target the docs name: [kLessonMinMinutes] to [kLessonMaxMinutes].
const (int, int) kLessonTargetMinutes = (kLessonMinMinutes, kLessonMaxMinutes);

/// The seconds one try takes in the estimate (assumption A3, backstop row 1).
const int kSecondsPerTry = 20;

/// Choices for a word: its own meaning and up to three others from the same sheet, as
/// `lean.CHOICES` builds them in the pipeline.
const int kWordChoices = 4;

/// The most tries a lesson takes before the cut closes it.
const int _maxTries = kLessonMaxMinutes * 60 ~/ kSecondsPerTry;

/// The blank a fill-the-key try shows in place of the key.
const String _blank = '＿＿';

// ---------------------------------------------------------------------------
// Entry points

/// The sheets of the lean records [doc], each cut into lessons, in file order.
///
/// Each lesson takes the skill most of its items share ([lessonSkill], plan
/// 2026-12-26-two-trees-and-design-gaps, Task 2.1, D2, PIN-2): an item's skill in
/// [skillOf], else [sheetSkill]. With neither, as for the course, a lesson has no skill. The
/// cut does not read the skills, so the #568 cut rules stay.
List<LessonSheet> buildLeanSheets(LeanDoc doc,
        {Map<String, String> skillOf = const {}, String? sheetSkill}) =>
    [
      for (final s in doc.sheets)
        _cut(_fromLean(s), skillOf: skillOf, sheetSkill: sheetSkill)
    ];

/// The sheets of the existing course files, one per lesson number in number order: the
/// lesson's words from [words] and its grammar points from [grammar].
List<LessonSheet> buildCourseSheets(JpLessonsDoc words, JpGrammarDoc grammar) {
  final numbers = {
    ...words.lessons.map((l) => l.lesson),
    ...grammar.lessons.map((l) => l.lesson),
  }.toList()
    ..sort();
  return [
    for (final n in numbers)
      _cut(_fromCourse(
          n, words.lessonByNumber(n), _grammarLesson(grammar, n), grammar.raw)),
  ];
}

/// The course's sheets cut into lessons: from the lean file when [readFile] gives one,
/// else from the existing course files [words] and [grammar].
///
/// A course with no lean file is the usual case for an older upload, and [readFile] then
/// fails, so a failed read means "no lean file". A lean file that is read but is not lean
/// records throws a FormatException, as a broken course file does in LessonCatalog.
Future<List<LessonSheet>> loadLessonSheets({
  required Future<String> Function(String name) readFile,
  required Future<JpLessonsDoc> Function() words,
  required Future<JpGrammarDoc> Function() grammar,
}) async {
  String? text;
  try {
    text = await readFile(kCourseLeanFile);
  } on Object {
    // quiet: no lean file is the usual case for an older upload, so the course files below are the source
    text = null;
  }
  if (text != null) {
    final doc = json.decode(text);
    if (doc is! Map<String, Object?>) {
      throw const FormatException(
          '$kCourseLeanFile: the top level is not an object');
    }
    return buildLeanSheets(LeanDoc.fromJson(doc));
  }
  return buildCourseSheets(await words(), await grammar());
}

/// [loadLessonSheets] over the signed-in account's course ([LessonCatalog]), then the
/// learner's ready sheets ([withReadySheets], [readySheets]).
Future<List<LessonSheet>> courseLessonSheets() => withReadySheets(
      () => loadLessonSheets(
        readFile: LessonCatalog.source.readFile,
        words: LessonCatalog.lessons,
        grammar: LessonCatalog.grammar,
      ),
      ready: readySheets,
    );

/// The sheets of [course], then the sheets of the learner's own ready sheets [ready], each
/// cut into lessons (plan 2026-12-16-sheet-upload-and-extraction, Task 4, D3, PIN-3).
///
/// [ready] gives only sheets the learner confirmed with Looks right, so a sheet in review
/// adds nothing. An uploaded sheet carries no course lesson number, so it never stands in for
/// a course lesson. A ready sheet whose id a course sheet already holds is left out. An
/// account whose only material is its sheets has no course ([CourseNoMaterial]): its ready
/// sheets stand alone, and with none the error stands. A ready sheet the builder throws on
/// is reported and left out.
///
/// Each ready sheet builds with its material's skill map, and an item the map does not name
/// takes the upload's sheet skill (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D2,
/// D3, PIN-2, PIN-3). Its sheet carries that [SheetSkill] and the material's subject, and
/// the upload's source file name and add time, which Library > Lessons shows (Task 4.1,
/// PIN-14).
Future<List<LessonSheet>> withReadySheets(
  Future<List<LessonSheet>> Function() course, {
  required Future<List<ReadySheet>> Function() ready,
}) async {
  List<LessonSheet> base;
  CourseNoMaterial? none;
  StackTrace? noneAt;
  try {
    base = await course();
  } on CourseNoMaterial catch (e, s) {
    // quiet: no course is a state of the account; its ready sheets may still stand alone
    base = const [];
    none = e;
    noneAt = s;
  }
  final own = await ready();
  final taken = {for (final s in base) s.id};
  // Each ready sheet builds alone, so one the builder cannot read is reported and left
  // out, and the course and the other sheets still open, as ReadySheets does for a read.
  final built = <(LessonSheet, ReadySheet)>[];
  for (final r in own) {
    if (!taken.add(r.sheet.id)) continue;
    try {
      final skill = r.sheetSkill;
      for (final s in buildLeanSheets(LeanDoc(sheets: [r.sheet]),
          skillOf: r.skillOf, sheetSkill: skill.id)) {
        built.add((s, r));
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'ready sheet build');
    }
  }
  if (none != null && built.isEmpty) Error.throwWithStackTrace(none, noneAt!);
  return [
    ...base,
    for (final (s, r) in built)
      LessonSheet(
          id: s.id,
          number: null,
          title: s.title,
          lessons: s.lessons,
          own: true,
          sheetSkill: r.sheetSkill,
          subject: r.subject,
          sourceName: r.sourceName,
          addedAt: r.addedAt,
          mergedInto: s.mergedInto),
  ];
}

// ---------------------------------------------------------------------------
// The words merged away

/// The words the same-kana rule folded away on [sheets], course and uploaded, each to its
/// partner, the word it joined ([LessonSheet.mergedInto], plan
/// 2026-12-30-lesson-end-and-fixes, Task 2.1, #673, PIN-2, PIN-10). `goalItemState` in
/// goal_model.dart reads a skill's item through it.
///
/// An id that a lesson of another sheet teaches earns its own state, so it is not merged
/// away. An id folded on two sheets keeps its first partner. Null [sheets], as after a failed
/// lesson load, gives none. Pure.
MergedWords mergedWordsOf(Iterable<LessonSheet>? sheets) {
  final all = [...?sheets];
  if (all.every((s) => s.mergedInto.isEmpty)) return const {};
  final taught = {
    for (final s in all)
      for (final l in s.lessons)
        for (final i in l.items) i.id
  };
  final out = <String, String>{};
  for (final s in all) {
    for (final e in s.mergedInto.entries) {
      if (!taught.contains(e.key)) out.putIfAbsent(e.key, () => e.value);
    }
  }
  return out;
}

/// [mergedWordsOf] the lessons [load] reads, for a screen that reads no lesson itself. An
/// account with no material has none. A failed load is reported and gives none, so the screen
/// still shows, and a merged-away word then reads its own state. Never throws.
Future<MergedWords> loadMergedWords(
    [Future<List<LessonSheet>> Function() load = courseLessonSheets]) async {
  try {
    return mergedWordsOf(await load());
  } on CourseNoMaterial {
    // quiet: no material is a state of the account, not a fault; no word is merged
    return const {};
  } catch (e, s) {
    reportCaught(e, s, reason: 'while loading the merged words');
    return const {};
  }
}

// ---------------------------------------------------------------------------
// The items of the learner's own sheets

/// The mastery items of the learner's own ready sheets among [sheets] ([LessonSheet.own]),
/// one per lesson item, in sheet and lesson order. A course sheet adds none: the course
/// catalog holds its items.
///
/// The course catalog holds no item of an uploaded sheet, whose ids [buildLeanSheets] mints
/// from the sheet id. These items let an answer on such a lesson fold into mastery, fill its
/// lesson pill and grow its leaves. Each item keeps its lesson item id. Its probes are its
/// answerable tries, each under its try key, with the template the answer logs
/// ([templateOf]), so the item's formats are the formats its tries ask. A try lists its right
/// choice first, and the daily session shows a probe's options as given, so each probe's
/// options are the try's choices in the order the lesson screen shows them ([choiceOrder]).
/// A word is a word, a table a table row, and a pattern or a sentence a grammar point. A word
/// made from a lean `kanji` item keeps its [ItemDef.kanji] flag, so the Big tree counts it
/// toward Kanji (`coreSkillsOf`, PIN-18). None of them has a course lesson number. Pure.
List<ItemDef> ownSheetItems(Iterable<LessonSheet> sheets) {
  final out = <ItemDef>[];
  final seen = <String>{};
  for (final sheet in sheets) {
    if (!sheet.own) continue;
    final probes = <String, Map<String, ProbeDef>>{};
    for (final lesson in sheet.lessons) {
      for (final t in lesson.tries) {
        final template = templateOf(t);
        if (template == null) continue;
        (probes[t.itemId] ??= {})[t.key] ??= ProbeDef(
          id: t.key,
          template: template,
          text: t.prompt,
          answer: t.answer,
          production: isProduction(t),
          selfGraded: isSelfGraded(t),
          options: [for (final i in choiceOrder(t)) t.choices[i]],
          accepted: t.accepted,
        );
      }
    }
    for (final lesson in sheet.lessons) {
      for (final item in lesson.items) {
        if (!seen.add(item.id)) continue;
        final (kind, level) = switch (item.kind) {
          LessonItemKind.word => (ItemKind.word, 1),
          LessonItemKind.table => (ItemKind.tableRow, 2),
          LessonItemKind.pattern || LessonItemKind.sentence => (
              ItemKind.grammar,
              2
            ),
        };
        out.add(ItemDef(
          id: item.id,
          kind: kind,
          title: item.label,
          prereqLevel: level,
          probes: [...?probes[item.id]?.values],
          sheetId: sheet.id,
          kanji: item.kanji,
        ));
      }
    }
  }
  return out;
}

/// [catalog] with the items of the learner's own ready sheets among [sheets]
/// ([ownSheetItems]). Null [sheets], as after a failed lesson load, adds none.
ItemCatalog withOwnSheetItems(
        ItemCatalog catalog, Iterable<LessonSheet>? sheets) =>
    catalog.withItems(ownSheetItems(sheets ?? const []));

/// [lookup], then the items of the learner's own ready sheets among [sheets]
/// ([ownSheetItems]) for an id [lookup] does not know.
ItemLookup lookupWithOwnSheets(
    ItemLookup lookup, Iterable<LessonSheet> sheets) {
  final own = {for (final i in ownSheetItems(sheets)) i.id: i};
  if (own.isEmpty) return lookup;
  return (id) => lookup(id) ?? own[id];
}

/// The lookup of an account with no course: it knows no item. [courseItemLookup] gives it
/// for [CourseNoMaterial].
ItemDef? noCourseLookup(String id) => null;

/// The lookup of the catalog the signed-in account's course gives ([ItemCatalog.load]). An
/// account whose only material is its own ready sheets has no course catalog
/// ([CourseNoMaterial]), so it gets [noCourseLookup], and its items come from its sheets
/// alone ([lookupWithOwnSheets]). Any other failure throws.
Future<ItemLookup> courseItemLookup() async {
  try {
    return (await ItemCatalog.load()).byId;
  } on CourseNoMaterial {
    // quiet: the account's own sheets stand alone, with no course catalog to read
    return noCourseLookup;
  }
}

/// The lookup every replay of the study record reads: the course catalog ([course]), then
/// the items of the learner's own ready sheets ([ready], [ownSheetItems]).
///
/// A replay keeps no mastery for an id its lookup does not know, and then replaces the
/// whole mastery table (`replayLog`, `JpStore.replaceDerived`). So a lookup without the
/// own-sheet items erases what the learner earned on an uploaded sheet. The readers are the
/// sync's replay and the kept-record join (`JpSyncHost`), the mastery rule rebuild
/// (`upgradeMasteryRule`), and Rebuild from log and Import on the study record page.
///
/// The sheets come from a read that throws when it fails ([readySheetsStrict]), never
/// from [readySheets], which gives none. A failed read then stops the replay before it
/// writes: the sync's replay flag stays set, and the next sync tries again. A ready sheet
/// the builder throws on is reported and left out ([withReadySheets]), as the lesson load
/// leaves it out. An account with no course and no ready sheet has nothing to replay
/// against, so its [CourseNoMaterial] stands, as [ItemCatalog.load] throws it.
///
/// The course's lesson sheets are not read: only the own sheets add items. So a ready sheet
/// under a course sheet's id still adds its items here, each only where the course knows no
/// item of that id.
Future<ItemLookup> replayLookup({
  Future<ItemLookup> Function() course = courseItemLookup,
  Future<List<ReadySheet>> Function() ready = readySheetsStrict,
}) async {
  final base = await course();
  final own = await withReadySheets(() async => const [], ready: ready);
  if (identical(base, noCourseLookup) && own.isEmpty) {
    throw const CourseNoMaterial();
  }
  return lookupWithOwnSheets(base, own);
}

/// The misses round of [missed]: each answerable try once, in the order given, marked as
/// the misses round. A try with no answer (a new card, a rule card) is left out.
List<LessonTry> missesRound(Iterable<LessonTry> missed) {
  final seen = <String>{};
  return [
    for (final t in missed)
      if (t.answerable && seen.add(t.key)) t.inMissesRound(),
  ];
}

/// The run's try list: [tries], then a misses round of the [missed] tries in their order
/// in [tries]. Nothing is added when none was missed.
List<LessonTry> withMissesRound(
    List<LessonTry> tries, Iterable<LessonTry> missed) {
  final keys = {for (final t in missed) t.key};
  return [
    ...tries,
    ...missesRound(tries.where((t) => keys.contains(t.key))),
  ];
}

// ---------------------------------------------------------------------------
// One sheet, from either source

/// A word of a sheet, with the forms an example may spell it with.
class _Word {
  const _Word(this.item, this.kind, this.forms, this.surface,
      {this.readings = const []});

  final LessonItem item;

  /// The lean kind, or `word` for the existing course files. Choices prefer the same kind.
  final String kind;
  final List<String> forms;

  /// The word as the sheet prints it: the lean surface, or the course word's kanji forms
  /// (its kana when it has none). Two words merge only when it is the same (D18).
  final String surface;

  /// A `kanji` item's on, then kun readings, as printed (v2). Empty for any other word.
  final List<String> readings;

  bool get isKanji => kind == kLeanKanjiKind;

  /// This word with [item]'s meaning set to [en] and its same-kana flag to [sameKana].
  _Word copyWith({String? en, bool? sameKana}) => _Word(
      LessonItem(
        id: item.id,
        kind: item.kind,
        label: item.label,
        kana: item.kana,
        en: en ?? item.en,
        picture: item.picture,
        sameKana: sameKana ?? item.sameKana,
        kanji: item.kanji,
      ),
      kind,
      forms,
      surface,
      readings: readings);
}

/// What joins the meanings of two merged words (`lean.MEANING_JOIN`, D18).
const String kMeaningJoin = '; ';

/// The same-kana rule of [words] (D18), as `lean._merged` keeps it: a word with the kana and
/// the surface of an earlier word joins it, its meaning added once with [kMeaningJoin]. A
/// `kanji` item joins only a `kanji` item (D13). A word whose kana another word still shares
/// is marked [LessonItem.sameKana].
///
/// Each word that joins adds its id to [mergedInto], to the id of the word it joined
/// ([LessonSheet.mergedInto]). A word that carries the same id as that word adds no pair.
List<_Word> _sameKanaRule(List<_Word> words, Map<String, String> mergedInto) {
  final out = <_Word>[];
  final first = <(String, String, bool), int>{};
  for (final w in words) {
    final kana = w.item.kana;
    final key = (kana, w.surface, w.isKanji);
    final at = kana.isEmpty ? null : first[key];
    if (at == null) {
      if (kana.isNotEmpty) first[key] = out.length;
      out.add(w);
      continue;
    }
    final partner = out[at].item.id;
    if (w.item.id != partner) mergedInto.putIfAbsent(w.item.id, () => partner);
    final en = out[at].item.en;
    if (w.item.en.isEmpty || en.split(kMeaningJoin).contains(w.item.en)) {
      continue;
    }
    out[at] = out[at]
        .copyWith(en: en.isEmpty ? w.item.en : '$en$kMeaningJoin${w.item.en}');
  }
  final counts = <String, int>{};
  for (final w in out) {
    counts.update(w.item.kana, (n) => n + 1, ifAbsent: () => 1);
  }
  return [
    for (final w in out)
      w.item.kana.isNotEmpty && counts[w.item.kana]! > 1
          ? w.copyWith(sameKana: true)
          : w,
  ];
}

/// A pattern, sentence or table of a sheet: its item, its tries in units, and the texts
/// whose words it must stay with.
class _Extra {
  const _Extra(this.item, this.units, this.texts);

  final LessonItem item;

  /// The tries in the runs the cut never splits: a pattern's rule card with its first
  /// example, then each further example's tries, or one table cell's try.
  final List<List<LessonTry>> units;
  final List<String> texts;

  List<LessonTry> get tries => [for (final u in units) ...u];
}

class _Sheet {
  const _Sheet(this.id, this.number, this.title, this.words, this.extras,
      this.mergedInto);

  final String id;
  final int? number;
  final String title;
  final List<_Word> words;

  /// The word ids [_sameKanaRule] folded away, each to the id it joined.
  final Map<String, String> mergedInto;
  final List<_Extra> extras;
}

/// Numbers each try within its kind and item, so [LessonTry.key] is unique.
class _Tries {
  final List<LessonTry> list = [];
  final Map<String, int> _counts = {};
  final List<int> _starts = [0];

  /// Starts a new unit at the next try ([units]).
  void cut() {
    if (list.length > _starts.last) _starts.add(list.length);
  }

  /// [list] in the units [cut] marks: the runs the lesson cut never splits.
  List<List<LessonTry>> get units => [
        for (final (k, s) in _starts.indexed)
          if (s < list.length)
            list.sublist(
                s, k + 1 < _starts.length ? _starts[k + 1] : list.length),
      ];

  void add({
    required TryKind kind,
    required String itemId,
    required AttemptFormat? format,
    required String prompt,
    required String answer,
    List<String> accepted = const [],
    String en = '',
    List<String> choices = const [],
    List<String?> choicePictures = const [],
    ChoiceMode choiceMode = ChoiceMode.text,
    String? picture,
    List<String> tiles = const [],
    String? speaker,
  }) {
    final slot = '${kind.name}:$itemId';
    final index = _counts[slot] ?? 0;
    _counts[slot] = index + 1;
    list.add(LessonTry(
      kind: kind,
      itemId: itemId,
      format: format,
      prompt: prompt,
      answer: answer,
      accepted: List.unmodifiable(accepted),
      en: en,
      choices: List.unmodifiable(choices),
      choicePictures: List.unmodifiable(choicePictures),
      choiceMode: choiceMode,
      picture: picture,
      tiles: List.unmodifiable(tiles),
      speaker: speaker,
      index: index,
    ));
  }
}

int? _numberOf(String sheetId) {
  final m = RegExp(r'(\d+)$').firstMatch(sheetId);
  return m == null ? null : int.parse(m[1]!);
}

_Sheet _fromLean(LeanSheet s) {
  final mergedInto = <String, String>{};
  final words = _sameKanaRule([
    for (final i in s.items)
      _Word(
        LessonItem(
          id: i.itemId(s.id),
          kind: LessonItemKind.word,
          label: i.surface,
          kana: i.kana,
          en: i.en,
          picture: i.picture,
          kanji: i.isKanji,
        ),
        i.kind,
        [i.surface, i.kana],
        i.surface,
        readings: i.isKanji ? [...i.on, ...i.kun] : const [],
      ),
  ], mergedInto);
  final sentenceWords = [for (final e in s.examples) _sentenceWords(e, words)];
  List<String> meanings(int k) => _meaningChoices(s.examples, sentenceWords, k);
  final extras = <_Extra>[];
  final attached = <int>{};
  for (final (k, p) in s.patterns.indexed) {
    final id = '${s.id}.p$k';
    final tries = _Tries()
      ..add(
          kind: TryKind.ruleCard,
          itemId: id,
          format: null,
          prompt: p.pattern,
          answer: p.explain);
    final texts = <String>[];
    for (final (n, e) in s.examples.indexed) {
      if (attached.contains(n)) continue;
      final key = _keyOf(e, p.allKeys);
      if (key == null) continue;
      // The rule card shares a unit with the first example, so no lesson holds it alone.
      if (texts.isNotEmpty) tries.cut();
      attached.add(n);
      texts.addAll([e.plain, e.kana]);
      tries.add(
          kind: TryKind.fillKey,
          itemId: id,
          format: AttemptFormat.write,
          prompt: _blankKey(e, key),
          answer: key,
          en: e.en);
      _exampleTry(tries, id, e, meanings(n));
    }
    extras.add(_Extra(
        LessonItem(id: id, kind: LessonItemKind.pattern, label: p.pattern),
        tries.units,
        texts));
  }
  for (final (n, e) in s.examples.indexed) {
    if (attached.contains(n)) continue;
    final id = '${s.id}.e$n';
    final tries = _Tries();
    _exampleTry(tries, id, e, meanings(n));
    extras.add(_Extra(
        LessonItem(
            id: id,
            kind: LessonItemKind.sentence,
            label: e.plain,
            kana: e.kana,
            en: e.en),
        tries.units,
        [e.plain, e.kana]));
  }
  for (final (k, t) in s.tables.indexed) {
    final id = '${s.id}.t$k';
    extras.add(
        _Extra(LessonItem(id: id, kind: LessonItemKind.table, label: t.title), [
      for (final cell in _tableTries(id, t)) [cell]
    ], const []));
  }
  return _Sheet(s.id, _numberOf(s.id), s.title, words, extras, mergedInto);
}

final RegExp _endMarks = RegExp(r'[。、？！]+$');

/// The key of [keys] that [e] holds, or null when it holds none: the first that ends a
/// phrase (end marks aside), else the first the sentence holds. With one key this is that key
/// whenever the sentence holds it.
String? _keyOf(LeanExample e, List<String> keys) {
  for (final key in keys) {
    if (e.tiles.any((t) => t.replaceFirst(_endMarks, '').endsWith(key))) {
      return key;
    }
  }
  for (final key in keys) {
    if (e.plain.contains(key)) return key;
  }
  return null;
}

/// The fill-the-key prompt of [e]: the first phrase that ends with [key] (end marks aside)
/// gets its ending blanked, so a key that also sits inside an earlier word is not the one
/// blanked. With no such phrase, the first match in the sentence is blanked.
String _blankKey(LeanExample e, String key) {
  final tiles = e.tiles;
  for (final (i, tile) in tiles.indexed) {
    final bare = tile.replaceFirst(_endMarks, '');
    if (!bare.endsWith(key)) continue;
    return [
      ...tiles.take(i),
      tile.replaceRange(bare.length - key.length, bare.length, _blank),
      ...tiles.skip(i + 1),
    ].join(' ');
  }
  return e.plain.replaceFirst(key, _blank);
}

/// A kanji run of a sentence: one word two sentences can share (D20), as `lean._KANJI_RUN`.
final RegExp _kanjiRun = RegExp(r'[々㐀-䶿一-鿿]+');

/// The words of [e] that another sentence can share: each word of the sheet whose usable
/// form it holds, and each of its kanji runs. As `lean._sentence_words` reads them.
Set<String> _sentenceWords(LeanExample e, List<_Word> words) {
  final texts = [
    e.plain.replaceAll(RegExp(r'\s+'), ''),
    e.kana.replaceAll(RegExp(r'\s+'), ''),
  ];
  return {
    for (final m in _kanjiRun.allMatches(texts.first)) 'kanji:${m[0]}',
    for (final (n, w) in words.indexed)
      if ([w.item.label, w.item.kana]
          .where(_usable)
          .any((f) => texts.any((t) => t.contains(f))))
        'item:$n',
  };
}

/// The meanings a staff line [k] offers: its own, then up to [kWordChoices] - 1 others of
/// the sheet, those of sentences that share a word with it first ([words]), then the rest,
/// each group in sheet order (D20). No meaning twice. As `lean._meaning_choices` picks them.
List<String> _meaningChoices(
    List<LeanExample> examples, List<Set<String>> words, int k) {
  bool shares(int n) => words[n].intersection(words[k]).isNotEmpty;
  final others = [
    for (var n = 0; n < examples.length; n++)
      if (n != k) n
  ];
  final picked = [examples[k].en];
  for (final n in [
    ...others.where(shares),
    ...others.where((n) => !shares(n))
  ]) {
    if (picked.length == kWordChoices) break;
    if (!picked.contains(examples[n].en)) picked.add(examples[n].en);
  }
  return picked;
}

/// A lean example's tries: [_lineTry], then pick the correction for a correction.
void _exampleTry(
    _Tries tries, String id, LeanExample e, List<String> meanings) {
  _lineTry(tries, id, e, meanings);
  _correctionTry(tries, id, e);
}

/// A correction's try (v2, D13): its meaning as the prompt, and its right sentence and its
/// wrong one as the choices, the right one first, both as printed. The page's reason rides
/// in `en`. A wrong sentence that prints the same as the right one gets no try: the pipeline
/// refuses it, so only a hand-edited file reaches this.
void _correctionTry(_Tries tries, String id, LeanExample e) {
  final wrong = e.wrongPlain;
  if (wrong == null || wrong.trim().isEmpty || wrong == e.plain) return;
  tries.add(
    kind: TryKind.pickCorrection,
    itemId: id,
    format: AttemptFormat.pick,
    prompt: e.en,
    answer: e.plain,
    en: e.why ?? '',
    choices: [e.plain, wrong],
  );
}

/// A lean example's line try: role-play for a line with a speaker, else build with tiles
/// when it has two or more phrases. A `staff` line picks its meaning from [meanings]
/// ([_meaningChoices]); with fewer than two to pick from it gets no try, as a pick that
/// cannot be missed would earn a free tick.
void _lineTry(_Tries tries, String id, LeanExample e, List<String> meanings) {
  final speaker = e.speaker;
  if (speaker != null) {
    final you = speaker == 'you';
    final choices = you ? const <String>[] : meanings;
    if (!you && choices.length < 2) return;
    tries.add(
      kind: TryKind.rolePlay,
      itemId: id,
      // A `you` line is said. A `staff` line is heard, and its meaning picked.
      format: you ? AttemptFormat.say : AttemptFormat.hear,
      prompt: e.plain,
      answer: you ? e.kana : e.en,
      en: e.en,
      choices: choices,
      choiceMode: you ? ChoiceMode.text : ChoiceMode.english,
      speaker: speaker,
    );
    return;
  }
  final tiles = e.tiles;
  if (tiles.length < 2) return;
  tries.add(
      kind: TryKind.buildTiles,
      itemId: id,
      format: AttemptFormat.write,
      prompt: e.en,
      answer: tiles.join(),
      en: e.en,
      tiles: tiles);
}

/// What joins the label cells of a table try's prompt.
const String kTableLabelJoin = ' · ';

/// One try per marked cell: every label cell of its row, then of its column, joined with
/// [kTableLabelJoin] as the prompt, the marked cell as the answer, and the unmarked body
/// cells of its own column as the other choices (D13, TRIAL-2). Cells read without their
/// braces, and two cells that print the same are one choice. A cell with no other choice
/// gets no try, as in `lean._table_tries`. A marked cell on a label, outside its row or past
/// the first row's width, or a blank marked cell, gets no try: the pipeline refuses each, so
/// only a hand-edited file reaches this.
List<LessonTry> _tableTries(String id, LeanTable t) {
  final cells = [
    for (final row in t.cells) [for (final c in row) plainOf(c)]
  ];
  final rows = t.labelRows;
  final cols = t.labelCols;
  final marked = t.marked.toSet();
  final tries = _Tries();
  String? cell(int i, int j) =>
      i < cells.length && j < cells[i].length ? cells[i][j] : null;
  for (final (r, c) in t.marked) {
    if (r < rows ||
        c < cols ||
        r >= cells.length ||
        c >= cells[r].length ||
        c >= cells[0].length ||
        cells[r][c].trim().isEmpty) {
      continue;
    }
    final answer = cells[r][c];
    final choices = [answer];
    for (var i = rows; i < cells.length; i++) {
      final text = cell(i, c);
      if (text != null &&
          !marked.contains((i, c)) &&
          text.trim().isNotEmpty &&
          !choices.contains(text)) {
        choices.add(text);
      }
    }
    if (choices.length < 2) continue;
    final labels = [
      for (var j = 0; j < cols; j++) cell(r, j),
      for (var i = 0; i < rows; i++) cell(i, c),
    ].whereType<String>().where((l) => l.trim().isNotEmpty);
    tries.add(
        kind: TryKind.pickCell,
        itemId: id,
        format: AttemptFormat.pick,
        prompt: labels.join(kTableLabelJoin),
        answer: answer,
        choices: choices);
  }
  return tries.list;
}

GrammarLesson? _grammarLesson(JpGrammarDoc grammar, int n) {
  for (final g in grammar.lessons) {
    if (g.lesson == n) return g;
  }
  return null;
}

/// The `explain` line of the grammar point [id] in the grammar file's map, or empty.
String _explainOf(Map<String, Object?> raw, String id) {
  for (final lesson in (raw['grammar'] as List?) ?? const []) {
    if (lesson is! Map) continue;
    for (final point in (lesson['points'] as List?) ?? const []) {
      if (point is Map && point['id'] == id) {
        final explain = point['explain'];
        return explain is String ? explain : '';
      }
    }
  }
  return '';
}

_Sheet _fromCourse(int number, JpLesson? lesson, GrammarLesson? grammar,
    Map<String, Object?> raw) {
  final id = 'L${number.toString().padLeft(2, '0')}';
  final mergedInto = <String, String>{};
  final words = _sameKanaRule([
    for (final w in lesson?.items ?? const <JpWord>[])
      _Word(
        LessonItem(
          id: w.itemId,
          kind: LessonItemKind.word,
          label: w.kana,
          kana: w.kana,
          en: w.gloss,
          picture: w.image?.split('/').last,
        ),
        'word',
        [w.kana, ...w.kanji],
        w.kanji.isEmpty ? w.kana : w.kanji.join('・'),
      ),
  ], mergedInto);
  final extras = <_Extra>[];
  for (final p in grammar?.points ?? const <GrammarPoint>[]) {
    final tries = _Tries()
      ..add(
          kind: TryKind.ruleCard,
          itemId: p.id,
          format: null,
          prompt: p.pattern,
          answer: _explainOf(raw, p.id));
    // Each question and each example is a unit, and the rule card joins the first.
    void unit() {
      if (tries.list.length > 1) tries.cut();
    }

    for (final q in p.practice) {
      final options = q.raw['options'];
      final opts = options is List
          ? options.whereType<String>().toList()
          : const <String>[];
      // A choose question with fewer than two choices cannot be missed, so it is left out.
      final choose = q.kind == 'choose' && opts.length >= 2;
      if (q.kind != 'fill' && !choose) continue;
      unit();
      tries.add(
        kind: TryKind.fillKey,
        itemId: p.id,
        format: choose ? AttemptFormat.pick : AttemptFormat.write,
        prompt: q.prompt,
        answer: q.answer,
        accepted: q.accepted,
        en: q.raw['en'] is String ? q.raw['en']! as String : '',
        choices: choose ? opts : const [],
      );
    }
    for (final e in p.examples) {
      final tiles = e.jp.split(' ').where((t) => t.isNotEmpty).toList();
      if (tiles.length < 2) continue;
      unit();
      tries.add(
          kind: TryKind.buildTiles,
          itemId: p.id,
          format: AttemptFormat.write,
          prompt: e.en,
          answer: tiles.join(),
          en: e.en,
          tiles: tiles);
    }
    extras.add(_Extra(
      LessonItem(id: p.id, kind: LessonItemKind.pattern, label: p.pattern),
      tries.units,
      [...p.examples.map((e) => e.jp), ...p.practice.map((q) => q.prompt)],
    ));
  }
  return _Sheet(id, number, grammar?.title ?? '', words, extras, mergedInto);
}

// ---------------------------------------------------------------------------
// Tries of a word

/// The words a pick or hear try of word [k] offers: the word, then up to [kWordChoices] - 1
/// others of the same sheet, the same kind first, each group in sheet order from the word
/// on. No two share a reading or a meaning, so a same-kana word is never a wrong choice
/// (D18). As `lean._choices` picks them.
List<LessonItem> _choiceWords(List<_Word> words, int k) {
  final word = words[k];
  final ring = [...words.skip(k + 1), ...words.take(k)];
  final picked = [word.item];
  for (final other in [
    ...ring.where((o) => o.kind == word.kind),
    ...ring.where((o) => o.kind != word.kind),
  ]) {
    if (picked.length == kWordChoices) break;
    if (picked
        .every((p) => p.en != other.item.en && p.kana != other.item.kana)) {
      picked.add(other.item);
    }
  }
  return picked;
}

/// A `kanji` word's reading choices: its kana, then its other on and kun readings in that
/// order, none twice once katakana folds to hiragana, as `lean._reading_choices` picks them.
List<String> _readingChoices(_Word w) {
  final picked = [w.item.kana];
  final seen = {hiraganaOf(w.item.kana)};
  for (final r in w.readings) {
    if (seen.add(hiraganaOf(r))) picked.add(r);
  }
  return picked;
}

/// [text] with its katakana folded to hiragana, as `lean.hiragana` folds it.
String hiraganaOf(String text) => String.fromCharCodes(
    [for (final c in text.runes) c >= 0x30A1 && c <= 0x30F6 ? c - 0x60 : c]);

List<LessonTry> _wordTries(List<_Word> words, int k) {
  final item = words[k].item;
  final choices = _choiceWords(words, k);
  final pictures = [for (final c in choices) c.picture];
  final allPictures = pictures.every((p) => p != null);
  final tries = _Tries()
    ..add(
      kind: TryKind.newCard,
      itemId: item.id,
      format: null,
      prompt: item.label,
      answer: item.kana,
      en: item.en,
      picture: item.picture,
      // With no picture, the card shows the word large (D8).
      choiceMode: item.picture == null ? ChoiceMode.text : ChoiceMode.picture,
    );
  // A pick with one choice cannot be missed and would earn a free tick, so a word with no
  // other choice on its sheet gets no pick the meaning and no hear and pick.
  if (choices.length >= 2) {
    tries
      ..add(
        kind: TryKind.pickMeaning,
        itemId: item.id,
        format: AttemptFormat.pick,
        prompt: item.label,
        answer: item.en,
        choices: [for (final c in choices) c.en],
        choiceMode: ChoiceMode.english,
        picture: item.picture,
      )
      ..add(
        kind: TryKind.hearPick,
        itemId: item.id,
        format: AttemptFormat.hear,
        prompt: item.kana,
        answer: item.en,
        choices: [for (final c in choices) c.en],
        // Pictures only when every choice has one, else English (D8).
        choicePictures: allPictures ? pictures : const [],
        choiceMode: allPictures ? ChoiceMode.picture : ChoiceMode.english,
        picture: item.picture,
      );
  }
  if (words[k].isKanji) {
    // A kanji picks its reading in place of say it: its readings are not words to say
    // (D13). A kanji with one reading gets no pick, as a pick that cannot be missed would
    // earn a free tick.
    final readings = _readingChoices(words[k]);
    if (readings.length >= 2) {
      tries.add(
        kind: TryKind.pickReading,
        itemId: item.id,
        format: AttemptFormat.pick,
        prompt: item.label,
        answer: item.kana,
        en: item.en,
        choices: readings,
      );
    }
    return tries.list;
  }
  return (tries
        ..add(
          kind: TryKind.sayIt,
          itemId: item.id,
          format: AttemptFormat.say,
          prompt: item.en,
          answer: item.kana,
          en: item.en,
          picture: item.picture,
        ))
      .list;
}

// ---------------------------------------------------------------------------
// The cut

/// One item's run of tries that the cut never splits: a word's tries, or one unit of a
/// pattern, sentence or table ([_Extra.units]).
typedef _Unit = (LessonItem, List<LessonTry>);

/// A run of the sheet the cut keeps in one lesson when it fits in [_maxTries]: one word,
/// or a pattern with its words.
class _Block {
  _Block(this.units);

  final List<_Unit> units;

  int get size => units.fold(0, (n, u) => n + u.$2.length);
}

/// The fewest tries a lesson takes before the cut lets it stand alone.
const int _minTries = kLessonMinMinutes * 60 ~/ kSecondsPerTry;

final RegExp _kanji = RegExp(r'[々㐀-䶿一-鿿]');

/// True if [form] names a word in a text: two or more characters, or a kanji. A single
/// kana would match almost any sentence.
bool _usable(String form) => form.length >= 2 || _kanji.hasMatch(form);

/// True if [texts] use word [w]: they hold one of its usable forms.
bool _uses(_Word w, List<String> texts) =>
    w.forms.where(_usable).any((f) => texts.any((t) => t.contains(f)));

/// The first and last word of [words] that [texts] use, or null when they use none.
(int, int)? _span(List<_Word> words, List<String> texts) {
  int? first;
  int? last;
  for (final (i, w) in words.indexed) {
    if (!_uses(w, texts)) continue;
    first ??= i;
    last = i;
  }
  return first == null ? null : (first, last!);
}

/// A block of the words [words] and the patterns [extras] that runs past [_maxTries], as
/// smaller blocks (#568). Each pattern keeps only the words its own texts use. Patterns
/// that share any such word join one block, through a chain of shared words too, so no
/// pattern runs before a word it uses. Every other word stands alone. The blocks come in
/// the order of their lowest word.
List<_Block> _splitBlock(_Sheet s, List<List<LessonTry>> wordTries,
    List<int> words, List<_Extra> extras) {
  // Union-find over the patterns: [owner] maps a word to the first pattern that uses it.
  final parent = [for (var k = 0; k < extras.length; k++) k];
  int find(int k) {
    while (parent[k] != k) {
      k = parent[k] = parent[parent[k]];
    }
    return k;
  }

  final owner = <int, int>{};
  for (final (k, e) in extras.indexed) {
    for (final w in words) {
      if (!_uses(s.words[w], e.texts)) continue;
      final o = owner[w];
      if (o == null) {
        owner[w] = k;
        continue;
      }
      final (a, b) = (find(o), find(k));
      // The lower pattern number roots the merged set.
      if (a < b) {
        parent[b] = a;
      } else if (b < a) {
        parent[a] = b;
      }
    }
  }
  final out = <_Block>[];
  final placed = <int>{};
  for (final w in words) {
    final o = owner[w];
    if (o == null) {
      out.add(_Block([(s.words[w].item, wordTries[w])]));
      continue;
    }
    final g = find(o);
    if (!placed.add(g)) continue;
    out.add(_Block([
      for (final v in words)
        if (owner[v] case final p? when find(p) == g)
          (s.words[v].item, wordTries[v]),
      for (final (k, e) in extras.indexed)
        if (find(k) == g)
          for (final u in e.units) (e.item, u),
    ]));
  }
  return out;
}

LessonSheet _cut(_Sheet s,
    {Map<String, String> skillOf = const {}, String? sheetSkill}) {
  final extras = s.extras.where((e) => e.tries.isNotEmpty).toList();
  final spans = [for (final e in extras) _span(s.words, e.texts)];

  // Joins overlapping spans, so a block holds every pattern that shares its words.
  final ends = <int, int>{};
  final sorted = spans.whereType<(int, int)>().toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
  int? start;
  var end = -1;
  for (final (a, b) in sorted) {
    if (start != null && a <= end) {
      if (b > end) end = b;
      continue;
    }
    if (start != null) ends[start] = end;
    start = a;
    end = b;
  }
  if (start != null) ends[start] = end;

  final wordTries = [
    for (var w = 0; w < s.words.length; w++) _wordTries(s.words, w)
  ];
  final blocks = <_Block>[];
  var i = 0;
  while (i < s.words.length) {
    final last = ends[i] ?? i;
    final words = [for (var w = i; w <= last; w++) w];
    final tied = [
      for (final (k, e) in extras.indexed)
        if (spans[k] case (final a, _) when a >= i && a <= last) e
    ];
    final block = _Block([
      for (final w in words) (s.words[w].item, wordTries[w]),
      for (final e in tied)
        for (final u in e.units) (e.item, u),
    ]);
    if (block.size > _maxTries && tied.isNotEmpty) {
      blocks.addAll(_splitBlock(s, wordTries, words, tied));
    } else {
      blocks.add(block);
    }
    i = last + 1;
  }
  // A pattern, sentence or table that uses no word of the sheet follows the words.
  for (final (k, e) in extras.indexed) {
    if (spans[k] == null) {
      blocks.add(_Block([for (final u in e.units) (e.item, u)]));
    }
  }

  final parts = <(List<LessonItem>, List<LessonTry>)>[];
  var items = <LessonItem>[];
  var tries = <LessonTry>[];
  void close() {
    if (tries.isEmpty) return;
    parts.add((items, tries));
    items = [];
    tries = [];
  }

  void add(_Unit u) {
    final (item, unitTries) = u;
    if (!items.any((i) => i.id == item.id)) items.add(item);
    tries.addAll(unitTries);
  }

  for (final b in blocks) {
    if (b.size <= _maxTries) {
      if (tries.length + b.size > _maxTries) close();
      b.units.forEach(add);
      continue;
    }
    // A block still past the target, such as a big table or example set, splits across
    // lessons between its units.
    for (final u in b.units) {
      if (tries.length + u.$2.length > _maxTries) close();
      add(u);
    }
  }
  close();

  // A lesson under the target joins the next one when the two fit in [_maxTries]. Else it
  // stands, as the last lesson does.
  for (var k = 0; k + 1 < parts.length;) {
    final (aItems, aTries) = parts[k];
    final (bItems, bTries) = parts[k + 1];
    if (aTries.length >= _minTries ||
        aTries.length + bTries.length > _maxTries) {
      k++;
      continue;
    }
    parts
      ..[k] = (
        [
          ...aItems,
          for (final b in bItems)
            if (!aItems.any((a) => a.id == b.id)) b
        ],
        [...aTries, ...bTries]
      )
      ..removeAt(k + 1);
  }

  final lessons = [
    for (final (n, (items, tries)) in parts.indexed)
      Lesson(
        sheetId: s.id,
        number: n + 1,
        items: List.unmodifiable(items),
        tries: List.unmodifiable(tries),
        minutes: tries.length * kSecondsPerTry / 60,
        skillId: lessonSkill(items, skillOf, sheetSkill: sheetSkill),
      ),
  ];
  return LessonSheet(
      id: s.id,
      number: s.number,
      title: s.title,
      lessons: List.unmodifiable(lessons),
      mergedInto: Map.unmodifiable(s.mergedInto));
}
