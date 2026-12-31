// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The starter tree (plan 2026-12-09 starter tree, Task 7, D1, O2, O3, End state 1): from a big
// goal, a template the learner picks, the course, the day and the pace, a proposed set of small
// goals with gates and roots. [starterTree] is pure: no Flutter widget, no Firebase, no clock.
// It only proposes. No screen shows or saves it (plan 2026-12-26, Task 3.1, PIN-11).
// It reads [SmallGoalDraft] and the lesson sheets from goal_setup_widget.dart, where small goal
// setup keeps them, and calls no widget code.
//
// Each proposed skill ([StarterSkill]) is a [SmallGoalDraft] plus a stable key, a start day,
// a gate of the keys of earlier proposed skills and the small goal ids of open skills, and its
// roots. The four templates ([StarterTemplate]):
//   * Talk with a person: up to [kTopicSkills] topic skills from word sheets, and a repair skill
//     with the course's repair words ([kRepairKana]), all with no gate. Then a story skill gated
//     on all of them, and an advice skill gated on the story skill, each from a grammar sheet
//     (a word sheet the topics left, when no grammar sheet is open).
//   * Read a book: kana reading from the first word sheet, then every other word and grammar
//     sheet in lesson order, each gated on the one before. A kanji skill gated on kana reading
//     waits with [kKanjiWaitLine] and has no tools, because the course has no kanji items yet
//     (O2, option a).
//   * Pass an exam: the word and grammar sheets of lessons [kExamLessons], in lesson order, each
//     gated on the one before, plus a listening skill of hear-card words as a second root.
//   * Everyday talk: the word sheets of lessons [kEverydayLessons], each with a spoken can-do,
//     each gated on the one before.
// A sheet whose items have all left Learning is left out, and the chain closes over the gap: a
// later skill gated on it gates on its gate instead. A word the lessons merged into another
// counts with that word (`goalItemState`, goal_model.dart).
// A skill whose tools all sit in the goal's open skills ([starterTree]'s openSkills, Tasks 10
// and 14) is left out too, so a second tree on a goal with skills proposes no repeat. A later
// skill gated on it gates on the open skills that hold its tools, by their small goal ids, and
// starts no earlier than the day after the last of them ends (#376). It also gates on the
// left-out skill's own gate, so it still waits for an earlier kept skill (#382). A Read a book
// tree leaves out its kanji waiting skill when an open skill already waits on
// [kKanjiItemsGate] (#377).
//
// The skills run one after another from today, in the order of the list. A skill's span is
// the days its new items need at the pace ([spanFor]: practice days a week times the items daily
// practice teaches, [kTeachPerDay]), 2 to 6 weeks. A skill that runs past the big goal's due
// day ends on it if 2 weeks remain, and is left out if not, with every skill gated on it. The
// kanji skill waits beside the chain, so it takes no days from it. [proposeStarterTree] also
// counts the skills the due day left out, and gives the due day that keeps them all, so
// a caller can say so and offer it (onboarding plan 2026-12-11, Task 12, #397).
//
// A key phrase is a short kana sentence ([isKeyPhraseSentence]), never a single word and never
// a pattern with its 〜 cut out (#395). A grammar skill takes the first such sentence of its own
// sheet: a point's example, then the whole sentence of a say card. With none, it takes its
// first pattern's title as written, 〜 and all. A word skill (a topic, kana reading, a lesson's
// words) takes the first such sentence of its lesson's grammar that uses one of its words, else
// the template's phrase for that kind of skill. The repair, story, advice, listening and kanji
// skills keep their template phrases.

import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/plan_builder.dart'
    show kTeachPerDay;
import 'goal_checks.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart'
    show
        SheetKind,
        SheetTools,
        SmallGoalDraft,
        draftSuccessQuestions,
        goalLessonName,
        sheetsOf;

/// The four shapes of a starter tree (O3). A caller picks one. [id] names the template in
/// the goals diagram (`opmTemplate=<id>`, Task 9).
enum StarterTemplate {
  talkWithAPerson('Talk with a person'),
  readABook('Read a book'),
  passAnExam('Pass an exam'),
  everydayTalk('Everyday talk');

  const StarterTemplate(this.label);

  /// The name the learner reads.
  final String label;

  /// The stable id of the template.
  String get id => name;
}

/// At most this many topic skills in a Talk with a person tree.
const int kTopicSkills = 4;

/// The tool titles a repair skill looks for, in kana.
const List<String> kRepairKana = [
  'もういちど',
  'もう いちど',
  'ゆっくり',
  'わかりません',
  'すみません',
];

/// The lessons of a Pass an exam tree: the grammar lessons and their word sheets.
const (int, int) kExamLessons = (26, 50);

/// The lessons of an Everyday talk tree.
const (int, int) kEverydayLessons = (1, 25);

/// At most this many hear-card words in a listening skill.
const int kListeningTools = 10;

/// Shown on the kanji skill of a Read a book tree (O2).
const String kKanjiWaitLine = 'Opens when kanji items arrive';

/// The gate id a waiting skill saves with ([StarterSkill.waitsFor]). It names no skill, so the
/// skill stays locked. An open skill that carries it already waits on kanji items, so a Read a
/// book tree adds no second kanji skill.
const String kKanjiItemsGate = 'kanji items';

/// The key phrase of each kind of skill the sheets give no sentence for. A grammar skill with no
/// sentence takes its pattern's title instead, and takes [kGrammarKeyPhrase] only when every
/// pattern title of its sheet is blank.
const String kRepairKeyPhrase = 'もういちど おねがいします';
const String kStoryKeyPhrase = 'このまえ、こんな ことが ありました';
const String kAdviceKeyPhrase = 'どう したら いいですか';
const String kListeningKeyPhrase = 'もう すこし ゆっくり おねがいします';
const String kKanaKeyPhrase = 'ひらがなと カタカナ';
const String kKanjiKeyPhrase = 'かんじを よみます';
const String kWordsKeyPhrase = 'これは なんですか';
const String kGrammarKeyPhrase = 'もう いちど いって みます';

/// The most letters a key phrase sentence holds, spaces not counted (#395).
const int kKeyPhraseMaxLetters = 20;

/// One proposed skill of a starter tree.
class StarterSkill {
  const StarterSkill({
    required this.key,
    required this.draft,
    required this.startDay,
    required this.roots,
    this.gate = const [],
    this.waitsFor,
  });

  /// Stable within its tree: "topic.words-3", "repair", "grammar-26". Gates name it.
  final String key;

  /// The small goal it proposes: can-do, tools, key phrase, success questions, end day and a
  /// milestone on the end day.
  final SmallGoalDraft draft;

  /// The local day it starts.
  final int startDay;

  /// The keys of the earlier proposed skills that must be done before this one opens, and the
  /// small goal ids of the goal's open skills it waits on.
  final List<String> gate;

  /// The core skills it builds.
  final Set<CoreSkill> roots;

  /// Why it cannot open yet, when it waits on something the course lacks ([kKanjiWaitLine]).
  /// Such a skill has no tools.
  final String? waitsFor;
}

/// Whether [text] is a kana phrase: hiragana, katakana, the long mark, Japanese punctuation and
/// spaces, with at least one kana letter. Kanji, Latin letters and digits are not kana.
bool isKana(String text) =>
    RegExp(r'^[　-ヿ～\s!?！？]+$').hasMatch(text) &&
    RegExp(r'[ぁ-ヺ]').hasMatch(text);

/// Whether [text] can be a key phrase as a sentence (#395): kana ([isKana]), two or more words
/// apart by a space, no 〜 or ～ mark, and at most [kKeyPhraseMaxLetters] letters.
bool isKeyPhraseSentence(String text) {
  final t = text.trim();
  return isKana(t) &&
      !_tilde.hasMatch(t) &&
      RegExp(r'\S\s+\S').hasMatch(t) &&
      t.replaceAll(RegExp(r'\s'), '').length <= kKeyPhraseMaxLetters;
}

/// A starter tree and what its due day left out (#397).
class StarterProposal {
  const StarterProposal({
    required this.skills,
    this.leftOut = 0,
    this.dueDayForAll,
  });

  /// The proposed skills, in tree order ([starterTree]).
  final List<StarterSkill> skills;

  /// How many skills the due day left out: each that would end past it with under 2 weeks
  /// left to run, and each gated on one.
  final int leftOut;

  /// The earliest due day that keeps every skill, or null when the due day left none out.
  final int? dueDayForAll;
}

/// The days a skill with [fresh] new items needs at [practiceDaysPerWeek] practice days a week
/// of [dailyNew] new items each, 2 to 6 weeks.
int spanFor({
  required int fresh,
  required int practiceDaysPerWeek,
  required int dailyNew,
}) {
  final perWeek = practiceDaysPerWeek * dailyNew;
  final days =
      perWeek <= 0 ? kSmallGoalMaxDays : (fresh * 7 + perWeek - 1) ~/ perWeek;
  return days.clamp(kSmallGoalMinDays, kSmallGoalMaxDays);
}

/// The starter tree for [big] from [template], over [catalog], seen on [today], at
/// [practiceDaysPerWeek] practice days a week (read as 1 to 7) of [dailyNew] new items each.
/// The default is what daily practice teaches ([kTeachPerDay]), not the daily new limit.
/// [leftLearning] says whether an item has left Learning, read through [goalItemState]
/// (`leftLearningIn`, goal_tree_widget.dart), so a word the lessons merged into another never
/// keeps a grown sheet open. [openSkills] are the goal's open
/// skills, active and not done, locked or not (the caller picks them). A proposed skill with
/// tools, all of them in open skills, is left out, and a later skill gated on it gates on the
/// open skills that hold its tools, from the day after they end, and on the left-out skill's own
/// gate. An open skill that waits on
/// [kKanjiItemsGate] leaves out the kanji skill of a Read a book tree. The skills come in tree
/// order: a gate names only earlier skills and open skills. Pure.
List<StarterSkill> starterTree({
  required BigGoal big,
  required StarterTemplate template,
  required ItemCatalog catalog,
  required int today,
  required int practiceDaysPerWeek,
  required bool Function(String itemId) leftLearning,
  int dailyNew = kTeachPerDay,
  List<SmallGoal> openSkills = const [],
}) =>
    proposeStarterTree(
      big: big,
      template: template,
      catalog: catalog,
      today: today,
      practiceDaysPerWeek: practiceDaysPerWeek,
      leftLearning: leftLearning,
      dailyNew: dailyNew,
      openSkills: openSkills,
    ).skills;

/// The [starterTree] of the same inputs, with how many skills [big]'s due day left out and the
/// due day that keeps them all (#397). [removed] names the skill keys a caller removed: the tree
/// leaves them out, drops them from every gate, and lays out the rest from [today], so the
/// left-out count and the due day that keeps them all count only the kept
/// skills. A removed key the tree lacks changes nothing. Pure.
StarterProposal proposeStarterTree({
  required BigGoal big,
  required StarterTemplate template,
  required ItemCatalog catalog,
  required int today,
  required int practiceDaysPerWeek,
  required bool Function(String itemId) leftLearning,
  int dailyNew = kTeachPerDay,
  List<SmallGoal> openSkills = const [],
  Set<String> removed = const {},
}) {
  bool open(SheetTools s) => s.items.any((i) => !leftLearning(i.id));
  final sheets = sheetsOf(catalog).where(open).toList();
  final phrases = _Phrases(catalog);
  final kanjiWaits = openSkills.any((s) => s.gate.contains(kKanjiItemsGate));
  final specs = [
    for (final s in _uncovered(
        switch (template) {
          StarterTemplate.talkWithAPerson =>
            _talk(sheets, catalog, leftLearning, phrases),
          StarterTemplate.readABook =>
            _book(sheets, phrases, kanji: !kanjiWaits),
          StarterTemplate.passAnExam =>
            _exam(sheets, catalog, leftLearning, phrases),
          StarterTemplate.everydayTalk => _everyday(sheets, phrases),
        },
        openSkills))
      if (!removed.contains(s.key))
        removed.isEmpty
            ? s
            : s.withGate([
                for (final k in s.gate)
                  if (!removed.contains(k)) k
              ]),
  ];
  ({List<StarterSkill> skills, int leftOut}) placeBy(int dueDay) => _place(
        specs,
        today: today,
        dueDay: dueDay,
        practiceDaysPerWeek: practiceDaysPerWeek.clamp(
            kMinPracticeDaysPerWeek, kMaxPracticeDaysPerWeek),
        dailyNew: dailyNew,
        leftLearning: leftLearning,
        catalog: catalog,
        openEnds: {for (final s in openSkills) s.id: s.endDay},
      );
  final placed = placeBy(big.dueDay);
  if (placed.leftOut == 0) return StarterProposal(skills: placed.skills);
  // With no due day in the way, every skill fits: the last end day keeps them all.
  final all = placeBy(kNoDueDay).skills;
  return StarterProposal(
    skills: placed.skills,
    leftOut: placed.leftOut,
    dueDayForAll: all.fold<int>(
        big.dueDay, (d, s) => d > s.draft.endDay ? d : s.draft.endDay),
  );
}

/// A due day no tree reaches. It must fit in 31 bits, because a shift past 31 bits is 0 on the
/// web build, and a due day of 0 leaves every skill out. Public only so a test can pin that.
const int kNoDueDay = 1 << 30;

/// A proposed skill before its days are set.
class _Spec {
  const _Spec({
    required this.key,
    required this.canDo,
    required this.toolIds,
    required this.keyPhrase,
    this.gate = const [],
    this.extraRoots = const {},
    this.source,
    this.waitsFor,
  });

  final String key;
  final String canDo;
  final List<String> toolIds;
  final String keyPhrase;
  final List<String> gate;
  final Set<CoreSkill> extraRoots;
  final String? source;
  final String? waitsFor;

  /// A waiting skill sits beside the chain, so it takes no days from it.
  bool get beside => waitsFor != null;

  /// This spec with its gate set to [g].
  _Spec withGate(List<String> g) => _Spec(
        key: key,
        canDo: canDo,
        toolIds: toolIds,
        keyPhrase: keyPhrase,
        gate: g,
        extraRoots: extraRoots,
        source: source,
        waitsFor: waitsFor,
      );
}

/// The 〜 and ～ marks a tool title may carry.
final RegExp _tilde = RegExp('[〜～]');

/// [title] with its 〜 marks cut and its ends trimmed. Only a repair-word match reads it: a key
/// phrase never cuts a 〜 (#395).
String _bare(String title) => title.replaceAll(_tilde, '').trim();

/// The sentences of a grammar or particle [item], in order: its examples, then the whole
/// sentence of each say card. A word has none: its say card is the word alone.
Iterable<String> _sentencesOf(ItemDef item) => item.kind == ItemKind.word
    ? const []
    : [
        for (final p in item.probes)
          if (p.template == kSayItTemplate) p.text.trim(),
        for (final p in item.probes)
          if (p.template == kSayCardTemplate) p.answer.trim(),
      ];

/// The key phrases a catalog's sheets give (#395).
class _Phrases {
  _Phrases(ItemCatalog catalog) {
    for (final i in catalog.items) {
      final lesson = i.lesson;
      if (lesson == null) continue;
      for (final s in _sentencesOf(i)) {
        if (isKeyPhraseSentence(s)) (_byLesson[lesson] ??= []).add(s);
      }
    }
  }

  /// The key phrase sentences of each lesson's grammar, in catalog order.
  final Map<int, List<String>> _byLesson = {};

  /// The key phrase of [s]. A grammar sheet: its first key phrase sentence, else its first
  /// pattern's title as written. A word sheet: the first key phrase sentence of its lesson that
  /// uses one of its words, else [wordsFallback].
  String of(SheetTools s, {String wordsFallback = kWordsKeyPhrase}) {
    if (s.kind == SheetKind.grammar) {
      for (final i in s.items) {
        for (final t in _sentencesOf(i)) {
          if (isKeyPhraseSentence(t)) return t;
        }
      }
      for (final i in s.items) {
        if (i.title.trim().isNotEmpty) return i.title.trim();
      }
      return kGrammarKeyPhrase;
    }
    // A one-letter word would match nearly any sentence, so it does not count.
    final words = {
      for (final i in s.items)
        if (_bare(i.title) case final w when w.length > 1) w
    };
    for (final t in _byLesson[s.lesson] ?? const <String>[]) {
      if (words.any(t.contains)) return t;
    }
    return wordsFallback;
  }
}

String _patterns(SheetTools s) =>
    s.items.take(2).map((i) => i.title).join(' and ');

/// Talk with a person: topics and repair, then story, then advice.
List<_Spec> _talk(List<SheetTools> sheets, ItemCatalog catalog,
    bool Function(String) leftLearning, _Phrases phrases) {
  final repair = [
    for (final i in catalog.items)
      if (!leftLearning(i.id) &&
          kRepairKana.any((k) => _bare(i.title).contains(k)))
        i
  ];
  final repairIds = {for (final i in repair) i.id};
  final words = <SheetTools>[];
  for (final s in sheets.where((s) => s.kind == SheetKind.words)) {
    final rest = [
      for (final i in s.items)
        if (!repairIds.contains(i.id)) i
    ];
    if (rest.every((i) => leftLearning(i.id))) continue;
    words.add(SheetTools(kind: s.kind, lesson: s.lesson, items: rest));
  }
  final grammar = sheets.where((s) => s.kind == SheetKind.grammar).toList();
  final topics = words.take(kTopicSkills).toList();
  // Story and advice take grammar sheets, then any word sheets the topics left.
  final later = [...grammar, ...words.skip(kTopicSkills)];
  final out = <_Spec>[
    for (final s in topics)
      _Spec(
        key: 'topic.${s.key}',
        canDo:
            'I can chat about the topics of ${goalLessonName(s.lesson)} in a talk.',
        toolIds: s.itemIds,
        keyPhrase: phrases.of(s),
        source: s.label,
      ),
  ];
  if (repair.isNotEmpty) {
    out.add(_Spec(
      key: 'repair',
      canDo: 'I can ask for a word again, or more slowly, when I miss it.',
      toolIds: [for (final i in repair) i.id],
      keyPhrase: kRepairKeyPhrase,
      extraRoots: const {CoreSkill.listening},
    ));
  }
  final roots = [for (final s in out) s.key];
  if (later.isNotEmpty) {
    final s = later.first;
    out.add(_Spec(
      key: 'story',
      canDo: 'I can tell a short story about my week in a talk.',
      toolIds: s.itemIds,
      keyPhrase: kStoryKeyPhrase,
      gate: roots,
      source: s.label,
    ));
  }
  if (later.length > 1) {
    final s = later[1];
    out.add(_Spec(
      key: 'advice',
      canDo: 'I can ask for advice and give some back in a talk.',
      toolIds: s.itemIds,
      keyPhrase: kAdviceKeyPhrase,
      gate: const ['story'],
      source: s.label,
    ));
  }
  return out;
}

/// [sheets] by lesson, words before grammar in one lesson.
List<SheetTools> _byLesson(Iterable<SheetTools> sheets) => sheets.toList()
  ..sort((a, b) => a.lesson != b.lesson
      ? a.lesson.compareTo(b.lesson)
      : a.kind.index.compareTo(b.kind.index));

/// [specs] as a chain: each gated on the one before, the first on nothing.
List<_Spec> _chain(List<_Spec> specs) => [
      for (final (i, s) in specs.indexed)
        i == 0 ? s : s.withGate([specs[i - 1].key]),
    ];

_Spec _sheetSpec(SheetTools s, String canDo, _Phrases phrases) => _Spec(
      key: s.key,
      canDo: canDo,
      toolIds: s.itemIds,
      keyPhrase: phrases.of(s),
      source: s.label,
    );

/// Read a book: kana reading, a waiting kanji skill beside it, then the sheets in lesson order.
/// [kanji] false leaves the kanji skill out, as when an open skill already waits on kanji items.
List<_Spec> _book(List<SheetTools> sheets, _Phrases phrases,
    {bool kanji = true}) {
  final ordered = _byLesson(sheets);
  final kanaSheet = ordered.where((s) => s.kind == SheetKind.words).firstOrNull;
  final rest = [
    for (final s in ordered)
      if (s != kanaSheet) s
  ];
  final chain = _chain([
    if (kanaSheet != null)
      _Spec(
        key: 'kana',
        canDo:
            'I can read the words of ${goalLessonName(kanaSheet.lesson)} aloud from kana.',
        toolIds: kanaSheet.itemIds,
        keyPhrase: phrases.of(kanaSheet, wordsFallback: kKanaKeyPhrase),
        source: kanaSheet.label,
      ),
    for (final s in rest)
      _sheetSpec(
          s,
          s.kind == SheetKind.words
              ? 'I can read the words of ${goalLessonName(s.lesson)} on a page of the book.'
              : 'I can read ${_patterns(s)} on a page of the book.',
          phrases),
  ]);
  if (!kanji) return chain;
  const wait = _Spec(
    key: 'kanji',
    canDo: 'I can read the first kanji of the book.',
    toolIds: [],
    keyPhrase: kKanjiKeyPhrase,
    extraRoots: {CoreSkill.kanji},
    waitsFor: kKanjiWaitLine,
  );
  if (kanaSheet == null) return [wait, ...chain];
  return [
    chain.first,
    wait.withGate([chain.first.key]),
    ...chain.skip(1),
  ];
}

bool _inRange(int lesson, (int, int) range) =>
    lesson >= range.$1 && lesson <= range.$2;

/// Pass an exam: the sheets of the exam lessons in order, a listening skill as a second root.
List<_Spec> _exam(List<SheetTools> sheets, ItemCatalog catalog,
    bool Function(String) leftLearning, _Phrases phrases) {
  final chain = _chain([
    for (final s
        in _byLesson(sheets.where((s) => _inRange(s.lesson, kExamLessons))))
      _sheetSpec(
          s,
          s.kind == SheetKind.words
              ? 'I can answer exam questions on the words of ${goalLessonName(s.lesson)}.'
              : 'I can answer exam questions on the grammar of ${goalLessonName(s.lesson)}.',
          phrases),
  ]);
  final hear = [
    for (final i in catalog.items)
      if (i.kind == ItemKind.word &&
          !leftLearning(i.id) &&
          _inRange(i.lesson ?? 0, kExamLessons) &&
          i.probes.any((p) => p.id == kWordHearId))
        i
  ];
  final listening = hear.isEmpty
      ? null
      : _Spec(
          key: 'listening',
          canDo: 'I can catch the words I hear in an exam listening question.',
          toolIds: [for (final i in hear.take(kListeningTools)) i.id],
          keyPhrase: kListeningKeyPhrase,
          extraRoots: const {CoreSkill.listening},
        );
  if (listening == null) return chain;
  return [...chain.take(1), listening, ...chain.skip(1)];
}

/// Everyday talk: the word sheets of the first lessons, each with a spoken can-do.
List<_Spec> _everyday(List<SheetTools> sheets, _Phrases phrases) => _chain([
      for (final s in _byLesson(sheets.where((s) =>
          s.kind == SheetKind.words && _inRange(s.lesson, kEverydayLessons))))
        _sheetSpec(
            s,
            'I can say the words of ${goalLessonName(s.lesson)} out loud in an everyday talk.',
            phrases),
    ]);

/// [specs] less each spec with tools that all sit in the [open] skills. A later spec gated on a
/// left-out one gates instead on the open skills that hold any of its tools, by their small goal
/// ids (#376), and on the left-out spec's own gate once earlier gaps are resolved, no id twice
/// (#382). A spec with no tools (a waiting skill) covers nothing, so it stays.
List<_Spec> _uncovered(List<_Spec> specs, List<SmallGoal> open) {
  final covered = {for (final o in open) ...o.itemIds};
  if (covered.isEmpty) return specs;
  final gapGate = <String, List<String>>{};
  final out = <_Spec>[];
  for (final s in specs) {
    final gate = <String>[
      for (final k in s.gate) ...gapGate[k] ?? [k],
    ];
    final unique = gate.toSet().toList();
    if (s.toolIds.isNotEmpty && s.toolIds.every(covered.contains)) {
      final tools = s.toolIds.toSet();
      gapGate[s.key] = {
        for (final o in open)
          if (o.itemIds.any(tools.contains)) o.id,
        ...unique,
      }.toList();
      continue;
    }
    out.add(s.withGate(unique));
  }
  return out;
}

/// The core skills of [toolIds]: Words for a word, Grammar for any other item, and
/// Conversation for its can-do, as rootsOf in goal_setup_widget.dart gives a hand-made skill.
Set<CoreSkill> _toolRoots(List<String> toolIds, ItemCatalog catalog) => {
      for (final id in toolIds)
        if (catalog.byId(id)?.kind case final kind?)
          kind == ItemKind.word ? CoreSkill.words : CoreSkill.grammar,
      CoreSkill.conversation,
    };

/// [specs] laid out one after another from [today], each ending on or before [dueDay]. A spec
/// gated on a proposed skill starts no earlier than its end day, and one gated on an open skill
/// ([openEnds], id to end day) no earlier than the day after its end day. Also counts the specs
/// the due day left out, with every spec gated on one.
({List<StarterSkill> skills, int leftOut}) _place(
  List<_Spec> specs, {
  required int today,
  required int dueDay,
  required int practiceDaysPerWeek,
  required int dailyNew,
  required bool Function(String) leftLearning,
  required ItemCatalog catalog,
  Map<String, int> openEnds = const {},
}) {
  final out = <StarterSkill>[];
  final endOf = <String, int>{};
  int? readyOn(String k) =>
      endOf[k] ?? switch (openEnds[k]) { final e? => e + 1, null => null };
  var cursor = today;
  var leftOut = 0;
  for (final s in specs) {
    // A gate that is not ready names a spec the due day left out.
    if (s.gate.any((k) => readyOn(k) == null)) {
      leftOut++;
      continue;
    }
    final gateEnd = s.gate.fold(today, (int d, k) {
      final r = readyOn(k)!;
      return d > r ? d : r;
    });
    final start = s.beside ? gateEnd : (cursor > gateEnd ? cursor : gateEnd);
    final fresh = s.toolIds.toSet().where((id) => !leftLearning(id)).length;
    var end = start +
        spanFor(
            fresh: fresh,
            practiceDaysPerWeek: practiceDaysPerWeek,
            dailyNew: dailyNew);
    if (end > dueDay) {
      if (dueDay - start < kSmallGoalMinDays) {
        leftOut++;
        continue;
      }
      end = dueDay;
    }
    final draft = SmallGoalDraft(
      canDo: s.canDo,
      toolIds: s.toolIds,
      keyPhrase: s.keyPhrase,
      successQuestions: draftSuccessQuestions(s.canDo),
      endDay: end,
      milestoneDay: end,
      source: s.source,
    );
    out.add(StarterSkill(
      key: s.key,
      draft: draft,
      startDay: start,
      gate: s.gate,
      roots: {..._toolRoots(s.toolIds, catalog), ...s.extraRoots},
      waitsFor: s.waitsFor,
    ));
    endOf[s.key] = end;
    if (!s.beside) cursor = end;
  }
  return (skills: out, leftOut: leftOut);
}
