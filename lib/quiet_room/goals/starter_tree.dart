// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The starter tree (plan 2026-12-09 starter tree, Task 7, D1, O2, O3, End state 1): from a big
// goal, a template the learner picks, the course, the day and the pace, a proposed set of small
// goals with gates and roots. [starterTree] is pure: no Flutter widget, no Firebase, no clock.
// It only proposes. Nothing saves until the learner taps Save on the starter tree screen (D2).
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
// later skill gated on it gates on its gate instead.
// A skill whose tools all sit in the goal's open skills ([starterTree]'s openSkills, Tasks 10
// and 14) is left out too, so a second tree on a goal with skills proposes no repeat. A later
// skill gated on it gates on the open skills that hold its tools, by their small goal ids, and
// starts no earlier than the day after the last of them ends (#376). It also gates on the
// left-out skill's own gate, so it still waits for an earlier kept skill (#382). A Read a book
// tree leaves out its kanji waiting skill when an open skill already waits on
// [kKanjiItemsGate] (#377).
//
// The skills run one after another from today, in the order of the list. A skill's span is
// the days its new items need at the pace ([spanFor]: lessons a week times the items the daily
// lesson teaches, [kTeachPerDay]), 2 to 6 weeks. A skill that runs past the big goal's due
// day ends on it if 2 weeks remain, and is left out if not, with every skill gated on it. The
// kanji skill waits beside the chain, so it takes no days from it.
//
// A key phrase is kana ([isKana]): a tool's own title when it is kana, else the template's kana
// phrase for that kind of skill.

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

/// The four shapes of a starter tree (O3). The learner picks one. [id] names the template in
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

/// The key phrase of each kind of skill when no tool title is kana.
const String kRepairKeyPhrase = 'もういちど おねがいします';
const String kStoryKeyPhrase = 'このまえ、こんな ことが ありました';
const String kAdviceKeyPhrase = 'どう したら いいですか';
const String kListeningKeyPhrase = 'もう すこし ゆっくり おねがいします';
const String kKanaKeyPhrase = 'ひらがなと カタカナ';
const String kKanjiKeyPhrase = 'かんじを よみます';
const String kWordsKeyPhrase = 'これは なんですか';
const String kGrammarKeyPhrase = 'もう いちど いって みます';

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

/// The days a skill with [fresh] new items needs at [lessonsPerWeek] daily lessons a week of
/// [dailyNew] new items each, 2 to 6 weeks.
int spanFor({
  required int fresh,
  required int lessonsPerWeek,
  required int dailyNew,
}) {
  final perWeek = lessonsPerWeek * dailyNew;
  final days =
      perWeek <= 0 ? kSmallGoalMaxDays : (fresh * 7 + perWeek - 1) ~/ perWeek;
  return days.clamp(kSmallGoalMinDays, kSmallGoalMaxDays);
}

/// The starter tree for [big] from [template], over [catalog], seen on [today], at
/// [lessonsPerWeek] daily lessons a week (read as 1 to 7) of [dailyNew] new items each. The
/// default is what the daily lesson teaches ([kTeachPerDay]), not the daily new limit.
/// [leftLearning] says whether an item has left Learning. [openSkills] are the goal's open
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
  required int lessonsPerWeek,
  required bool Function(String itemId) leftLearning,
  int dailyNew = kTeachPerDay,
  List<SmallGoal> openSkills = const [],
}) {
  bool open(SheetTools s) => s.items.any((i) => !leftLearning(i.id));
  final sheets = sheetsOf(catalog).where(open).toList();
  final kanjiWaits = openSkills.any((s) => s.gate.contains(kKanjiItemsGate));
  final specs = switch (template) {
    StarterTemplate.talkWithAPerson => _talk(sheets, catalog, leftLearning),
    StarterTemplate.readABook => _book(sheets, kanji: !kanjiWaits),
    StarterTemplate.passAnExam => _exam(sheets, catalog, leftLearning),
    StarterTemplate.everydayTalk => _everyday(sheets),
  };
  return _place(
    _uncovered(specs, openSkills),
    today: today,
    dueDay: big.dueDay,
    lessonsPerWeek:
        lessonsPerWeek.clamp(kMinLessonsPerWeek, kMaxLessonsPerWeek),
    dailyNew: dailyNew,
    leftLearning: leftLearning,
    catalog: catalog,
    openEnds: {for (final s in openSkills) s.id: s.endDay},
  );
}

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

/// [title] with its 〜 marks cut and its ends trimmed.
String _bare(String title) => title.replaceAll(_tilde, '').trim();

/// The first tool title of [items] that is kana once its 〜 marks are cut, else [fallback].
String _phrase(Iterable<ItemDef> items, String fallback) {
  for (final i in items) {
    final t = _bare(i.title);
    if (isKana(t)) return t;
  }
  return fallback;
}

String _sheetPhrase(SheetTools s) => _phrase(
    s.items, s.kind == SheetKind.words ? kWordsKeyPhrase : kGrammarKeyPhrase);

String _patterns(SheetTools s) =>
    s.items.take(2).map((i) => i.title).join(' and ');

/// Talk with a person: topics and repair, then story, then advice.
List<_Spec> _talk(List<SheetTools> sheets, ItemCatalog catalog,
    bool Function(String) leftLearning) {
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
        keyPhrase: _sheetPhrase(s),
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

_Spec _sheetSpec(SheetTools s, String canDo) => _Spec(
      key: s.key,
      canDo: canDo,
      toolIds: s.itemIds,
      keyPhrase: _sheetPhrase(s),
      source: s.label,
    );

/// Read a book: kana reading, a waiting kanji skill beside it, then the sheets in lesson order.
/// [kanji] false leaves the kanji skill out, as when an open skill already waits on kanji items.
List<_Spec> _book(List<SheetTools> sheets, {bool kanji = true}) {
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
        keyPhrase: _phrase(kanaSheet.items, kKanaKeyPhrase),
        source: kanaSheet.label,
      ),
    for (final s in rest)
      _sheetSpec(
          s,
          s.kind == SheetKind.words
              ? 'I can read the words of ${goalLessonName(s.lesson)} on a page of the book.'
              : 'I can read ${_patterns(s)} on a page of the book.'),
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
    bool Function(String) leftLearning) {
  final chain = _chain([
    for (final s
        in _byLesson(sheets.where((s) => _inRange(s.lesson, kExamLessons))))
      _sheetSpec(
          s,
          s.kind == SheetKind.words
              ? 'I can answer exam questions on the words of ${goalLessonName(s.lesson)}.'
              : 'I can answer exam questions on the grammar of ${goalLessonName(s.lesson)}.'),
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
List<_Spec> _everyday(List<SheetTools> sheets) => _chain([
      for (final s in _byLesson(sheets.where((s) =>
          s.kind == SheetKind.words && _inRange(s.lesson, kEverydayLessons))))
        _sheetSpec(s,
            'I can say the words of ${goalLessonName(s.lesson)} out loud in an everyday talk.'),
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
/// ([openEnds], id to end day) no earlier than the day after its end day.
List<StarterSkill> _place(
  List<_Spec> specs, {
  required int today,
  required int dueDay,
  required int lessonsPerWeek,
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
  for (final s in specs) {
    if (s.gate.any((k) => readyOn(k) == null)) continue;
    final gateEnd = s.gate.fold(today, (int d, k) {
      final r = readyOn(k)!;
      return d > r ? d : r;
    });
    final start = s.beside ? gateEnd : (cursor > gateEnd ? cursor : gateEnd);
    final fresh = s.toolIds.toSet().where((id) => !leftLearning(id)).length;
    var end = start +
        spanFor(
            fresh: fresh, lessonsPerWeek: lessonsPerWeek, dailyNew: dailyNew);
    if (end > dueDay) {
      if (dueDay - start < kSmallGoalMinDays) continue;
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
  return out;
}
