// The item catalog: every mastery item the record tracks, with a stable id and its probes.
// Source plan: docs/plans/2026-11-02-jp-mastery-queue.md. The app tracks the idea, not the
// lesson (D1), and a word's id is its image stem (D19). Built once per loaded course from the two
// lesson assets, `jp_grammar.json` and the word file `jp_lessons.json`, both read through
// `LessonCatalog` (lib/quiet_room/). Nothing here is stored: the ids are the join key
// between the catalog, the attempt log and the scheduler, so they must never change for the
// same data. The items of the learner's own ready sheets follow the course's
// ([ItemCatalog.withItems], `ownSheetItems` in lesson_builder.dart), each marked with its
// sheet ([ItemDef.sheetId]).
//
// | kind        | id                         | probes                                       |
// |-------------|----------------------------|----------------------------------------------|
// | grammar     | `mari.L31.3`               | its practice items, a say card per item, then its examples (Say-it) |
// | particle    | `mari.particle.14`         | its cloze, a choose card over it, a say card over it, then a cloze per drafted sentence |
// | word        | image stem, `L30_02`       | card recall, spoken recall, reading typed, a say card, a hear card |
// | conjugation | `conj.<form>.g<group>`     | the verbs of that group that have the form, a say card per verb |
// | pair        | the catalog id             | both directions, a say card per direction    |
// | tableRow    | `ref.<table>.<row>`        | the cells of the row, irregular ones flagged, a say card per cell |
//
// The say card (plan 2026-11-06, Task 6, D3, D18, PIN-12) is scored by Azure against its
// answer's hiragana, under [kSayCardTemplate], and shows the prompt only, never the answer: a
// grammar point or a particle says the whole sentence from its prompt and English; a word from
// its picture and meaning; a conjugation from the verb and the form name; a pair from the other
// side; a table row from the number and the counter. A say card twins the probe whose sentence,
// verb, direction or cell it asks, `say.<id>` (a word's is `say`), so the transfer clause counts
// the two as one (`transferKeyOf`, mastery_rule.dart). A particle's choose card (`choose.cloze`)
// offers its cloze answer among other particles that cannot complete the sentence
// ([particleChooseOptions], PIN-3, PIN-7).
//
// A particle asks each of its `sentences` as a cloze (plan 2026-11-06, Task 9, D4, PIN-4): the
// first is its `cloze`, under the id it always had ([kParticleClozeId]); the drafted ones are
// `cloze.1` and `cloze.2` ([particleClozeId]), typed only. Each is its own sentence for the
// transfer clause, and the session moves between them (`nextProbe`, D11). A particle whose
// asset has no `sentences` keeps its one cloze.
//
// Prerequisite level orders introductions: 0 for particles, conjugation ideas, pairs and table
// rows; 1 for the words of a lesson; 2 for the grammar of a lesson. A grammar point's `prereqs`
// are the conjugation ideas of the forms it uses, one per verb group.
//
// A probe is `scored` when an answer on it can count toward Mastered: a tick in Learning or a
// surprise check (mastery_rule.dart). A grammar
// point's examples are the Say-it sentences, which never count (D4), so they are probes for
// lookup and practice but not scored; `templateCount`, `probeCount`, `hasProductionProbe` and
// `modes` (type it, see it, say it: PIN-7) cover scored probes only.
//
// Every probe names its format, pick, hear, say or write (`ProbeDef.format`, plan 2026-11-30,
// Task 2, from `AttemptTemplate.format` in attempt.dart), and an item names the formats of its
// scored probes (`ItemDef.formats`).
//
// The hear card (plan 2026-11-30, Task 7) is a word's: the card plays the word's hiragana and
// shows only English meanings to pick from ([wordHearOptions]). Its `text` is what it plays,
// never what it shows. A word whose file has too few different meanings gets none.

import '/quiet_room/course_source.dart' show CourseNoMaterial;
import '/quiet_room/lesson_catalog.dart';
import 'attempt.dart';
import 'mastery_rule.dart';

/// The template of a grammar point's example sentence: the Say-it track, never scored (D4).
const String kSayItTemplate = 'say';

/// The template of the scored say card every kind has (plan 2026-11-06, Task 6, D18): a
/// spoken answer scored by Azure that counts, unlike [kSayItTemplate]. Its attempts carry the
/// session's source, never `Source.sayIt`.
const String kSayCardTemplate = 'sayCard';

/// The template of a hear card: audio only, then the meaning (plan 2026-11-30, Task 2). Its
/// format is hear ([AttemptFormat.hear]). A word has one ([kWordHearId], Task 7).
const String kHearTemplate = 'hear';

/// The id of a word's one hear card (plan 2026-11-30, Task 7).
const String kWordHearId = 'hear';

/// The meanings a word's hear card offers: 3, the right one once among them.
const int kHearOptions = 3;

/// Hiragana, katakana (full and half width) and kanji: text a hear card must never show.
final RegExp kJapaneseText = RegExp('[぀-ヿ㐀-鿿豈-﫿ｦ-ﾟ]');

/// The options of the hear card for the word at [index] in [glosses] (every word's meaning,
/// in word-file order), or null when fewer than [kHearOptions] different meanings exist or
/// the word's own meaning holds Japanese. The wrong meanings are the next words' in file
/// order (the same lesson first, so they are words the learner meets together), skipping an
/// empty one, one with Japanese in it, one equal to the answer and a repeat. The answer's
/// place moves with [index], so the same data always builds the same card.
List<String>? wordHearOptions(int index, List<String> glosses) {
  final answer = glosses[index].trim();
  if (answer.isEmpty || kJapaneseText.hasMatch(answer)) return null;
  final seen = {answer.toLowerCase()};
  final wrong = <String>[];
  for (var k = 1; k < glosses.length && wrong.length < kHearOptions - 1; k++) {
    final g = glosses[(index + k) % glosses.length].trim();
    if (g.isEmpty || kJapaneseText.hasMatch(g)) continue;
    if (!seen.add(g.toLowerCase())) continue;
    wrong.add(g);
  }
  if (wrong.length < kHearOptions - 1) return null;
  final at = index % kHearOptions;
  return [...wrong.take(at), answer, ...wrong.skip(at)];
}

/// The id of the say card that twins the probe [probeId] (`say.p0`); see `transferKeyOf`.
String sayCardId(String probeId) => 'say.$probeId';

/// The id of a word's one say card.
const String kWordSayCardId = 'say';

/// The id of a particle's first cloze, the sentence of its `cloze` (plan 2026-11-02). The
/// record already holds attempts under it, so it never changes.
const String kParticleClozeId = 'cloze';

/// The id of the cloze over a particle's sentence [index] in its `sentences` (plan 2026-11-06,
/// Task 9): `cloze` for the first, `cloze.1` and `cloze.2` for the drafted ones.
String particleClozeId(int index) =>
    index == 0 ? kParticleClozeId : '$kParticleClozeId.$index';

/// The id of a particle's choose card, which twins its cloze.
const String kParticleChooseId = 'choose.cloze';

/// The options a particle's choose card offers: 3, the answer once among them.
const int kParticleChooseOptions = 3;

/// The prompt with its blank (a run of ＿ or _) filled by [answer], as the text before, the
/// answer and the text after. A prompt with no blank reads as the answer alone.
(String, String, String) fillBlank(String prompt, String answer) {
  final m = RegExp(r'[＿_]+').firstMatch(prompt);
  if (m == null) return ('', answer, '');
  return (prompt.substring(0, m.start), answer, prompt.substring(m.end));
}

/// The whole sentence of a fill-in [prompt] with [answer] in its blank: what a say card hears.
String wholeSentence(String prompt, String answer) {
  final (before, filled, after) = fillBlank(prompt, answer);
  return '$before$filled$after';
}

/// The particles that complete a bare noun or a phrase ending in one (にとって after わたし),
/// and the ones that join a clause or follow の or な (のに after やくそくした). A particle's
/// choose card takes its wrong options from the other list only, so a wrong option cannot
/// complete the sentence (PIN-3, A4). A particle that fits both kinds of slot is in neither
/// list: として (〜たとして, "supposing"), でも, ながら (こどもながら) and ばかり (〜たばかり) are
/// never wrong options, though each still gets a choose card of its own.
const List<String> kNounSlotParticles = ['によって', 'にとって', 'について', 'しか'];
const List<String> kClauseSlotParticles = [
  'のに',
  'ので',
  'けれど',
  'ように',
  'ために',
  'とおりに',
  'まま',
];

/// The wrong-option list of each particle, by its cloze answer: the list of the other slot.
/// A particle missing here gets no choose card: the catalog never builds a card it cannot
/// show has one right option.
const Map<String, List<String>> kParticleWrongOptions = {
  'によって': kClauseSlotParticles,
  'として': kClauseSlotParticles,
  'にとって': kClauseSlotParticles,
  'について': kClauseSlotParticles,
  'でも': kClauseSlotParticles,
  'しか': kClauseSlotParticles,
  'ながら': kClauseSlotParticles,
  'ように': kNounSlotParticles,
  'ために': kNounSlotParticles,
  'のに': kNounSlotParticles,
  'ので': kNounSlotParticles,
  'けれど': kNounSlotParticles,
  'とおりに': kNounSlotParticles,
  'まま': kNounSlotParticles,
  'ばかり': kNounSlotParticles,
};

/// The options of the choose card for the particle at [index] whose cloze answer is [answer]
/// with [accepted] forms, or null when [kParticleWrongOptions] has no list for it. The wrong
/// options come from that list, never the answer or an accepted form, picked and placed by
/// [index], so the same data always builds the same card and the answer moves between places.
List<String>? particleChooseOptions(
    int index, String answer, List<String> accepted) {
  final pool = [
    for (final p in kParticleWrongOptions[answer] ?? const <String>[])
      if (p != answer && !accepted.contains(p)) p
  ];
  if (pool.length < kParticleChooseOptions - 1) return null;
  final wrong = [
    for (var i = 0; i < kParticleChooseOptions - 1; i++)
      pool[(index + i) % pool.length]
  ];
  final at = index % kParticleChooseOptions;
  return [...wrong.take(at), answer, ...wrong.skip(at)];
}

/// The templates of the self-graded drill probes. The drills screen writes its attempts with
/// these, so a drill and the catalog never name one template two ways.
const String kConjugateTemplate = 'conjugate';
const String kCellTemplate = 'cell';

/// A pair's two directions, each its own template and probe id: shown the intransitive verb,
/// recall the transitive one ([kPairToTransitive]), and the reverse.
const String kPairToTransitive = 'transitive';
const String kPairToIntransitive = 'intransitive';

/// The id of the conjugation idea for [form] in verb [group] (1, 2 or 3).
String conjugationItemId(String form, int group) => 'conj.$form.g$group';

/// The id of the reference table row [row] of table [tableId].
String tableRowItemId(String tableId, String row) => 'ref.$tableId.$row';

/// The pair ids, in the order of `grammar['pairs']`: the pairs carry no id in their own list,
/// so the catalog lists one `verb_pair` row per pair in the same order, titled
/// `intransitive / transitive`. Checked, so a reordered asset fails loudly rather than
/// shifting ids. Throws a [StateError] when the two lists do not line up.
List<String> pairItemIds(Map<String, dynamic> grammar) {
  final pairs = _maps(grammar['pairs']);
  final rows = [
    for (final c in _maps(grammar['catalog']))
      if (c['type'] == 'verb_pair') c
  ];
  if (rows.length != pairs.length) {
    throw StateError(
        'item catalog: ${pairs.length} pairs but ${rows.length} verb_pair rows');
  }
  final ids = <String>[];
  for (var i = 0; i < pairs.length; i++) {
    final title = _pairTitle(pairs[i]);
    if (rows[i]['title'] != title) {
      throw StateError(
          'item catalog: pair $i is "$title" but its catalog row is "${rows[i]['title']}"');
    }
    ids.add(rows[i]['id'] as String);
  }
  return ids;
}

String _pairTitle(Map<String, dynamic> p) =>
    '${_str(p['intransitive'])} / ${_str(p['transitive'])}';

/// One question over an item.
class ProbeDef {
  const ProbeDef({
    required this.id,
    required this.template,
    required this.text,
    required this.answer,
    this.production = false,
    this.selfGraded = false,
    this.scored = true,
    this.irregular = false,
    this.options = const [],
    this.accepted = const [],
  });

  /// Unique within its item; the `probe` of an attempt.
  final String id;

  /// The question kind: choose, fill, say, cloze, card, spoken, typed, conjugate, a pair
  /// direction (`transitive`, `intransitive`), cell or the say card ([kSayCardTemplate]).
  final String template;

  /// What the learner sees: the sentence, the reading, the verb or the cell's column.
  final String text;

  /// The expected answer.
  final String answer;

  /// Whether the learner produces the answer (typed, spoken, conjugate) rather than picks it.
  final bool production;

  /// Whether the probe has no machine check, so the learner grades it after the reveal
  /// (PIN-13).
  final bool selfGraded;

  /// Whether an answer on this probe can count toward Mastered: a tick or a check.
  final bool scored;

  /// A table cell whose reading is not the regular one (a sound change or a special reading).
  final bool irregular;

  /// The options of a choose card the catalog builds itself (a particle's, or a pick or hear
  /// try of a learner's own sheet); empty otherwise, where the host reads them from the
  /// lesson data.
  final List<String> options;

  /// The other right answers of a typed try of a learner's own sheet; empty otherwise, where
  /// the host reads them from the lesson data.
  final List<String> accepted;

  /// The format of [template] (pick, hear, say or write), or null for a template this build
  /// does not know.
  AttemptFormat? get format => formatOfTemplate(template);
}

/// The say card that twins [base]: it shows [base]'s text, never the answer (PIN-12), and
/// Azure hears [answer], else [base]'s answer.
ProbeDef _sayCard(ProbeDef base, {String? answer}) => ProbeDef(
      id: sayCardId(base.id),
      template: kSayCardTemplate,
      text: base.text,
      answer: answer ?? base.answer,
      production: true,
    );

/// One mastery item.
class ItemDef implements ItemDefLike {
  ItemDef({
    required this.id,
    required this.kind,
    required this.title,
    required this.probes,
    required this.prereqLevel,
    this.lesson,
    this.prereqs = const [],
    this.sheetId,
    this.kanji = false,
  });

  @override
  final String id;
  @override
  final ItemKind kind;

  /// True for a word of the learner's own sheet made from a lean `kanji` item. Its [kind]
  /// stays [ItemKind.word] (the data model has no kanji kind), and the Big tree counts it
  /// toward Kanji, not Words (`coreSkillsOf`, plan 2026-12-26, Task 3.3, PIN-18). Always
  /// false for an item of the course.
  final bool kanji;

  /// The learner's own sheet the item comes from (plan 2026-12-16-sheet-upload-and-extraction,
  /// `ownSheetItems` in lesson_builder.dart), or null for an item of the course. Its probes
  /// are the lesson tries, which carry their own choices and answers.
  final String? sheetId;

  /// The display name: the pattern, the reading, the expression, the form or the row.
  final String title;

  /// The lesson a grammar point or a word belongs to, and the first Mari grammar lesson that
  /// teaches a particle (its `taught_in`); null for the lesson-free kinds and particles.
  final int? lesson;

  /// 0 particles, conjugation ideas, pairs and table rows; 1 words; 2 grammar.
  final int prereqLevel;

  /// A level-0 item that every learner gets, whatever lessons they tick, once any lesson is
  /// ticked (seed.dart): everything at level 0 except a particle a Mari lesson teaches, which
  /// follows that lesson (operator ruling, 2026-11-05). An item of a learner's own sheet is
  /// never one: it sits on its sheet's lessons.
  bool get isFoundation =>
      sheetId == null &&
      prereqLevel == 0 &&
      !(kind == ItemKind.particle && lesson != null);

  /// Ids of the items this one builds on.
  final List<String> prereqs;

  final List<ProbeDef> probes;

  Iterable<ProbeDef> get scoredProbes => probes.where((p) => p.scored);

  @override
  int get templateCount => scoredProbes.map((p) => p.template).toSet().length;

  @override
  bool get hasProductionProbe => scoredProbes.any((p) => p.production);

  /// Different sentences, verbs, directions or cells: a say card or a choose card counts as
  /// the probe it twins (`transferKeyOf`).
  @override
  int get probeCount =>
      scoredProbes.map((p) => transferKeyOf(p.id)).toSet().length;

  /// The modes of the scored probes (D18): type it, see it, say it. A template with no mode
  /// adds none.
  @override
  Set<ProbeMode> get modes => {
        for (final p in scoredProbes)
          if (modeOfTemplate(p.template) case final m?) m
      };

  /// The formats of the scored probes (plan 2026-11-30, Task 2): the Learning rule asks only
  /// for the formats an item has.
  @override
  Set<AttemptFormat> get formats => {
        for (final p in scoredProbes)
          if (p.format case final f?) f
      };
}

/// Every mastery item, in a stable order: grammar, particles, words, conjugation ideas, pairs,
/// table rows, each in asset order.
class ItemCatalog {
  ItemCatalog._(this.items) : _byId = {for (final i in items) i.id: i} {
    if (_byId.length != items.length) {
      throw StateError('item catalog: duplicate item ids');
    }
  }

  final List<ItemDef> items;
  final Map<String, ItemDef> _byId;

  /// The catalog last built, with the parsed files it was built from.
  static ({
    JpGrammarDoc grammar,
    JpLessonsDoc lessons,
    ItemCatalog catalog
  })? _built;

  /// The catalog of the course [LessonCatalog] holds now, built once per parsed course.
  ///
  /// Nothing here outlives [LessonCatalog]'s own cache. A failed course load throws and
  /// stores nothing, so the next call retries. When the account changes, [LessonCatalog]
  /// parses the new account's files, and this builds a new catalog from them. A course
  /// upload seen during the load ([LessonCatalog.changes]) starts the load again, so the
  /// grammar and the words always come from one upload.
  static Future<ItemCatalog> load() async {
    final owner = LessonCatalog.source.owner;
    final version = LessonCatalog.changes.value;
    final grammar = await LessonCatalog.grammar();
    final lessons = await LessonCatalog.lessons();
    // The account or the course changed during the load, so the two files may belong to
    // two accounts or to two uploads.
    if (LessonCatalog.source.owner != owner ||
        LessonCatalog.changes.value != version) {
      return load();
    }
    final built = _built;
    if (built != null &&
        identical(built.grammar, grammar) &&
        identical(built.lessons, lessons)) {
      return built.catalog;
    }
    final catalog = ItemCatalog._build(grammar.raw, [
      for (final l in lessons.lessons)
        for (final w in l.items) (lesson: l.lesson, word: w),
    ]);
    _built = (grammar: grammar, lessons: lessons, catalog: catalog);
    return catalog;
  }

  /// The catalog of an account with no course: it holds no item.
  static final ItemCatalog noCourse = ItemCatalog._(const []);

  /// [load], or [noCourse] for an account whose only material is its own sheets
  /// ([CourseNoMaterial]), so its ready sheets can still stand alone (#564). Any other
  /// failure throws. A caller that keeps the course catalog must never keep [noCourse], so
  /// a course added later loads on the next call.
  static Future<ItemCatalog> loadOrNoCourse() async {
    try {
      return await load();
    } on CourseNoMaterial {
      // quiet: no course is a state of the account, and its ready sheets may stand alone
      return noCourse;
    }
  }

  ItemDef? byId(String id) => _byId[id];

  /// This catalog with [extra] after its own items, such as the items of the learner's own
  /// ready sheets (`withOwnSheetItems`, lesson_builder.dart). An extra item whose id this
  /// catalog or an earlier extra item already holds is left out, so a course item keeps its
  /// own probes. With nothing to add, this catalog itself.
  ItemCatalog withItems(Iterable<ItemDef> extra) {
    final ids = {..._byId.keys};
    final added = [
      for (final i in extra)
        if (ids.add(i.id)) i
    ];
    return added.isEmpty ? this : ItemCatalog._([...items, ...added]);
  }

  List<ItemDef> ofKind(ItemKind kind) =>
      items.where((i) => i.kind == kind).toList();

  /// Builds the catalog from the decoded `jp_grammar.json` and `jp_lessons.json`.
  factory ItemCatalog.fromDocs(
          Map<String, dynamic> grammar, Map<String, dynamic> lessons) =>
      ItemCatalog._build(grammar, [
        for (final lesson in _maps(lessons['lessons']))
          for (final w in _maps(lesson['items']))
            (lesson: lesson['lesson'] as int?, word: JpWord.fromJson(w)),
      ]);

  /// Builds the catalog from the decoded grammar file and every word with its lesson.
  factory ItemCatalog._build(
      Map<String, dynamic> grammar, List<_LessonWord> words) {
    final conj = grammar['conjugation'] as Map<String, dynamic>;
    final forms = (conj['forms'] as List).cast<String>();
    final verbs = (conj['verbs'] as List).cast<Map<String, dynamic>>();
    final ideas = _conjugationIdeas(forms, verbs);
    final ideaIds = {for (final i in ideas) i.id};
    return ItemCatalog._([
      ..._grammarPoints(grammar, ideaIds),
      ..._particles(grammar),
      ..._words(words),
      ...ideas,
      ..._pairs(grammar),
      ..._tableRows(grammar),
    ]);
  }
}

List<Map<String, dynamic>> _maps(Object? list) =>
    (list as List? ?? const []).cast<Map<String, dynamic>>();

String _str(Object? v) => v as String? ?? '';

List<ItemDef> _grammarPoints(
    Map<String, dynamic> grammar, Set<String> conjugationIds) {
  final out = <ItemDef>[];
  for (final lesson in _maps(grammar['grammar'])) {
    for (final point in _maps(lesson['points'])) {
      final practice = _maps(point['practice']);
      final examples = _maps(point['examples']);
      final asked = [
        for (var i = 0; i < practice.length; i++)
          ProbeDef(
            id: 'p$i',
            template: _str(practice[i]['kind']),
            text: _str(practice[i]['prompt']),
            answer: _str(practice[i]['answer']),
            production: practice[i]['kind'] == 'fill',
          ),
      ];
      final probes = [
        ...asked,
        // Say the whole sentence from its prompt (and its English, which the host shows).
        for (final p in asked)
          _sayCard(p, answer: wholeSentence(p.text, p.answer)),
        for (var i = 0; i < examples.length; i++)
          ProbeDef(
            id: 'ex$i',
            template: kSayItTemplate,
            text: _str(examples[i]['jp']),
            answer: _str(examples[i]['jp']),
            production: true,
            selfGraded: true,
            scored: false,
          ),
      ];
      // A point names the forms it uses (`conj.te`); the items are per verb group.
      final prereqs = [
        for (final form
            in (point['prereqs'] as List? ?? const []).cast<String>())
          for (final g in const [1, 2, 3])
            if (conjugationIds.contains('$form.g$g')) '$form.g$g'
      ];
      out.add(ItemDef(
        id: point['id'] as String,
        kind: ItemKind.grammar,
        title: _str(point['pattern']),
        lesson: lesson['lesson'] as int?,
        prereqLevel: 2,
        prereqs: prereqs,
        probes: probes,
      ));
    }
  }
  return out;
}

List<ItemDef> _particles(Map<String, dynamic> grammar) {
  final out = <ItemDef>[];
  final all = _maps(grammar['particles']);
  for (var i = 0; i < all.length; i++) {
    final p = all[i];
    final cloze = p['cloze'];
    if (cloze is! Map<String, dynamic>) continue;
    final asked = ProbeDef(
      id: kParticleClozeId,
      template: 'cloze',
      text: _str(cloze['prompt']),
      answer: _str(cloze['answer']),
      production: true,
    );
    // One cloze per drafted sentence (Task 9, D4). Sentence 0 is the cloze above, so it keeps
    // its id; the rest take their place in `sentences`.
    final sentences = _maps(p['sentences']);
    final more = [
      for (var s = 1; s < sentences.length; s++)
        ProbeDef(
          id: particleClozeId(s),
          template: 'cloze',
          text: _str(sentences[s]['prompt']),
          answer: _str(sentences[s]['answer']),
          production: true,
        ),
    ];
    final options = particleChooseOptions(i, asked.answer,
        (cloze['accepted'] as List? ?? const []).cast<String>());
    out.add(ItemDef(
      id: p['id'] as String,
      kind: ItemKind.particle,
      title: _str(p['expression']),
      lesson: _firstLesson(p['taught_in']),
      prereqLevel: 0,
      probes: [
        asked,
        if (options != null)
          ProbeDef(
            id: kParticleChooseId,
            template: 'choose',
            text: asked.text,
            answer: asked.answer,
            options: options,
          ),
        _sayCard(asked, answer: wholeSentence(asked.text, asked.answer)),
        ...more,
      ],
    ));
  }
  return out;
}

/// The lowest lesson number in a particle's `taught_in`, or null when it names none.
int? _firstLesson(Object? taughtIn) {
  final ns = [
    if (taughtIn is List)
      for (final n in taughtIn)
        if (n is int) n
  ];
  return ns.isEmpty ? null : ns.reduce((a, b) => a < b ? a : b);
}

/// One word of the word file with the number of the lesson that lists it.
typedef _LessonWord = ({int? lesson, JpWord word});

List<ItemDef> _words(List<_LessonWord> words) {
  final glosses = [for (final x in words) x.word.gloss];
  return [
    for (var i = 0; i < words.length; i++)
      _word(words[i], wordHearOptions(i, glosses)),
  ];
}

/// One word's item. [hearOptions] null builds no hear card.
ItemDef _word(_LessonWord lw, List<String>? hearOptions) {
  final (:lesson, word: w) = lw;
  return ItemDef(
    id: w.itemId,
    kind: ItemKind.word,
    title: w.kana,
    lesson: lesson,
    prereqLevel: 1,
    probes: [
      // The picture and meaning, then the learner reveals and grades (PIN-13).
      ProbeDef(
          id: 'card',
          template: 'card',
          text: w.gloss,
          answer: w.kana,
          selfGraded: true),
      ProbeDef(
          id: 'spoken',
          template: 'spoken',
          text: w.gloss,
          answer: w.kana,
          production: true),
      ProbeDef(
          id: 'typed',
          template: 'typed',
          text: w.gloss,
          answer: w.kana,
          production: true),
      // Say the word from its picture and meaning.
      ProbeDef(
          id: kWordSayCardId,
          template: kSayCardTemplate,
          text: w.gloss,
          answer: w.kana,
          production: true),
      // Hear the word, then pick its meaning (plan 2026-11-30, Task 7). The text is what
      // the card plays, never what it shows: a hear card shows no Japanese.
      if (hearOptions != null && w.kana.isNotEmpty)
        ProbeDef(
            id: kWordHearId,
            template: kHearTemplate,
            text: w.kana,
            answer: w.gloss.trim(),
            options: hearOptions),
    ],
  );
}

List<ItemDef> _conjugationIdeas(
    List<String> forms, List<Map<String, dynamic>> verbs) {
  final out = <ItemDef>[];
  for (final form in forms) {
    for (final group in const [1, 2, 3]) {
      final asked = [
        for (final v in verbs)
          if (v['group'] == group && _str(v[form]).isNotEmpty)
            ProbeDef(
              id: _str(v['dictionary']),
              template: kConjugateTemplate,
              text: _str(v['dictionary']),
              answer: _str(v[form]),
              production: true,
              selfGraded: true,
            ),
      ];
      // Say the form from the verb; the card names the form.
      final probes = [...asked, for (final p in asked) _sayCard(p)];
      if (probes.isEmpty) continue;
      out.add(ItemDef(
        id: conjugationItemId(form, group),
        kind: ItemKind.conjugation,
        title: '$form, group $group',
        prereqLevel: 0,
        probes: probes,
      ));
    }
  }
  return out;
}

/// One item per pair, with the ids from [pairItemIds].
List<ItemDef> _pairs(Map<String, dynamic> grammar) {
  final pairs = _maps(grammar['pairs']);
  final ids = pairItemIds(grammar);
  final out = <ItemDef>[];
  for (var i = 0; i < pairs.length; i++) {
    final p = pairs[i];
    // Shown the intransitive verb, give the transitive one, and the reverse.
    final asked = [
      ProbeDef(
          id: kPairToTransitive,
          template: kPairToTransitive,
          text: _str(p['intransitive']),
          answer: _str(p['transitive']),
          selfGraded: true),
      ProbeDef(
          id: kPairToIntransitive,
          template: kPairToIntransitive,
          text: _str(p['transitive']),
          answer: _str(p['intransitive']),
          selfGraded: true),
    ];
    out.add(ItemDef(
      id: ids[i],
      kind: ItemKind.pair,
      title: _pairTitle(p),
      prereqLevel: 0,
      // Say the partner from the other side.
      probes: [...asked, for (final a in asked) _sayCard(a)],
    ));
  }
  return out;
}

List<ItemDef> _tableRows(Map<String, dynamic> grammar) {
  final out = <ItemDef>[];
  for (final table in _maps(grammar['reference'])) {
    final cells = _maps(table['cells']);
    for (final row in (table['rows'] as List).cast<String>()) {
      final asked = [
        for (final c in cells)
          if (c['row'] == row)
            ProbeDef(
              id: _str(c['col']),
              template: kCellTemplate,
              text: '$row ${_str(c['col'])}',
              answer: _str(c['reading']),
              selfGraded: true,
              irregular: c['mark'] != 'regular',
            ),
      ];
      // Say the reading from the number and the counter.
      final probes = [...asked, for (final p in asked) _sayCard(p)];
      if (probes.isEmpty) continue;
      out.add(ItemDef(
        id: tableRowItemId(table['id'] as String, row),
        kind: ItemKind.tableRow,
        title: '${_str(table['title'])}: $row',
        prereqLevel: 0,
        probes: probes,
      ));
    }
  }
  return out;
}
