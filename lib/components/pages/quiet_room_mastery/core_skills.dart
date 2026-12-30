// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The core skill counts (plan 2026-11-30, Task 12, End state 15; spec
// docs/learning-and-mastery-pathways.md, "Points"). [CoreSkillsPanel] draws them as quiet
// text; the old Japanese home that showed it under the daily practice card is deleted (plan
// 2026-12-19-navigation-and-journeys, Task 3). The quest log, All goals, draws them as bars
// with Kanji and a "Next: …" line per skill ([CoreSkillBars], design update plan 2026-12-06,
// Task 7, board MTQuestLog). The bars read the counts and add no counting rule.
//
// - Words and Grammar show two numbers, out of everything on the learner's sheets: Mastered (the
//   points) and studied. "Words: 4 Mastered. Studied: 547 of the 632 words on your sheets."
//   A word is on a sheet when it has a word lesson. A grammar point or a particle is on a sheet
//   when it has a grammar lesson. Loading more sheets raises the totals. Studied counts the items
//   past Seed, met in a lesson or practice (plan 2026-12-16-sheet-upload-and-extraction, Task 14,
//   #488, D15, PIN-15). It calls the one stage count ([stageCountOf], learning_tree.dart) that
//   the Little tree card's stage counts on Home call, so the two count by one rule. Marking a
//   lesson studied moves it only once the learner meets the lesson's items, and studied never
//   adds a point.
// - An item of the learner's own sheet (one with a `sheetId`) counts by its kind (plan
//   2026-12-26-two-trees-and-design-gaps, Task 3.3, PIN-18): a word toward Words, a kanji
//   ([ItemDef.kanji]) toward Kanji, and a pattern, sentence or table row toward Grammar. A
//   course table row still counts toward none.
// - Listening and Conversation run to a named level out of [kLevelTop]: "Listening 6 / 10: slow,
//   clear talk". Listening counts the Mastered items that have a hear card: the hear format
//   feeds Listening. Conversation counts the can-dos of the small goals marked done.
//
// The points follow the goal model's rules (goal_model.dart, Task 23): a unit counts once, an
// item on the day it first reached Mastered (`MasteryState.masteredOn`, kept when a later miss
// resets the checks, so points never go down), and a can-do on the day its skill is done
// ([pointsAcrossGoals]). The core skills cover everything the learner proved, so no goal start
// day applies to the item points here.
//
// The level ladders are this build's choice: the spec names only level 6 of Listening ("slow,
// clear talk"). Each ladder is a const table, so a later build can retune it without a rule
// change.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/progress_marks.dart' show SkillDot, skillColour, skillName;
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart' show AttemptFormat, ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'mastery_rule.dart';
import '/quiet_room/tree/learning_tree.dart'
    show ItemStage, stageCountOf, stageOf, itemsPastSeed;

/// The top of each named level ladder.
const int kLevelTop = 10;

/// The name of level 0: no unit yet.
const String kNotStarted = 'not started';

/// One step of a level ladder: reached at [units] units, called [name].
class LevelStep {
  const LevelStep(this.units, this.name);

  final int units;
  final String name;
}

/// Listening, in Mastered items that have a hear card. Level 6 is the spec's own example. The top
/// step sits at or below the shipped items with a hear card (681 when tuned), so the current
/// course can reach level 10 (operator ruling 2026-12-04; core_skills_test checks it).
const List<LevelStep> kListeningLevels = [
  LevelStep(1, 'a first word'),
  LevelStep(10, 'single words'),
  LevelStep(25, 'short phrases'),
  LevelStep(50, 'set phrases'),
  LevelStep(100, 'short questions'),
  LevelStep(200, 'slow, clear talk'),
  LevelStep(300, 'everyday talk, slowly'),
  LevelStep(400, 'everyday talk'),
  LevelStep(500, 'natural speed'),
  LevelStep(650, 'native speed'),
];

/// Conversation, in can-dos done.
const List<LevelStep> kConversationLevels = [
  LevelStep(1, 'a first exchange'),
  LevelStep(2, 'greetings and thanks'),
  LevelStep(4, 'simple questions'),
  LevelStep(6, 'about yourself'),
  LevelStep(9, 'short exchanges'),
  LevelStep(12, 'small talk'),
  LevelStep(16, 'everyday topics'),
  LevelStep(21, 'longer talks'),
  LevelStep(27, 'opinions and stories'),
  LevelStep(34, 'free conversation'),
];

/// Words, Kanji or Grammar: the Mastered points and the studied items, out of the [total] on the
/// sheets.
class SheetCount {
  const SheetCount(
      {required this.mastered,
      required this.studied,
      required this.total,
      int? waiting})
      : _waiting = waiting;

  /// Nothing on the sheets.
  static const none = SheetCount(mastered: 0, studied: 0, total: 0);

  final int mastered;
  final int studied;
  final int total;
  final int? _waiting;

  /// The studied items with no point yet. [coreSkillsOf] counts this itself, item by item.
  /// Without that count it reads [studied] less [mastered].
  int get waiting => _waiting ?? (studied - mastered).clamp(0, studied);
}

/// Listening or Conversation: its [units], and the [level] with its [name] they reach.
class SkillLevel {
  const SkillLevel(
      {required this.units, required this.level, required this.name});

  final int units;

  /// 0 to [kLevelTop].
  final int level;
  final String name;
}

/// The core skills. Tonight shows four of them, and the quest log shows all five.
class CoreSkills {
  const CoreSkills({
    required this.words,
    this.kanji = SheetCount.none,
    required this.grammar,
    required this.listening,
    required this.conversation,
  });

  final SheetCount words;

  /// Kanji, counted like Words, from the kanji of the learner's own sheets ([ItemDef.kanji],
  /// PIN-18). The course has no kanji item, so a learner with no own kanji sees none.
  final SheetCount kanji;
  final SheetCount grammar;
  final SkillLevel listening;
  final SkillLevel conversation;
}

/// Whether [item] is a word on a word sheet.
bool onWordSheet(ItemDef item) =>
    item.kind == ItemKind.word && item.lesson != null;

/// Whether [item] is a grammar point or a particle on a grammar sheet.
bool onGrammarSheet(ItemDef item) =>
    (item.kind == ItemKind.grammar || item.kind == ItemKind.particle) &&
    item.lesson != null;

/// Whether [item] counts toward Words on the Big tree: a word on a course word sheet, or a
/// word of the learner's own sheet that is not a kanji (PIN-18).
bool countsToWords(ItemDef item) => item.sheetId == null
    ? onWordSheet(item)
    : item.kind == ItemKind.word && !item.kanji;

/// Whether [item] counts toward Kanji on the Big tree: a kanji of the learner's own sheet. The
/// course has no kanji item, so only an own sheet adds one (PIN-18).
bool countsToKanji(ItemDef item) =>
    item.sheetId != null && item.kind == ItemKind.word && item.kanji;

/// Whether [item] counts toward Grammar on the Big tree: a grammar point or a particle on a
/// course grammar sheet, or a pattern, sentence or table row of the learner's own sheet
/// (PIN-18).
bool countsToGrammar(ItemDef item) => item.sheetId == null
    ? onGrammarSheet(item)
    : item.kind == ItemKind.grammar ||
        item.kind == ItemKind.particle ||
        item.kind == ItemKind.tableRow;

/// The item points in [mastery]: one per item that ever reached Mastered, on the day it first
/// did. Pure.
List<Point> masteredPoints(Map<String, MasteryState> mastery) => [
      for (final s in mastery.values)
        if (s.masteredOn case final day?)
          Point(unit: s.itemId, day: day, kind: PointKind.item),
    ];

/// The level [units] reach on [ladder]: the highest step whose threshold they meet, or level 0.
SkillLevel levelOf(int units, List<LevelStep> ladder) {
  var level = 0;
  var name = kNotStarted;
  for (var i = 0; i < ladder.length; i++) {
    if (units < ladder[i].units) break;
    level = i + 1;
    name = ladder[i].name;
  }
  return SkillLevel(units: units, level: level, name: name);
}

/// The core skills over [items], the mastery states [mastery] and the learner's [goals]. An
/// item is studied once it is past Seed ([stageCountOf], #488). Pure.
CoreSkills coreSkillsOf({
  required Iterable<ItemDef> items,
  required Map<String, MasteryState> mastery,
  GoalSnapshot goals = GoalSnapshot.empty,
}) {
  final all = items.toList();
  final points = {for (final p in masteredPoints(mastery)) p.unit};
  ItemStage stage(String id) => stageOf(mastery[id]);

  SheetCount count(bool Function(ItemDef) onSheet) {
    final ids = {
      for (final i in all)
        if (onSheet(i)) i.id
    };
    // A studied item with no point waits for Mastered. A point outlives a miss, so it is
    // counted from the point, not the stage.
    final waiting = ids
        .where((id) => stage(id) != ItemStage.seed && !points.contains(id))
        .length;
    return SheetCount(
        mastered: ids.where(points.contains).length,
        studied: itemsPastSeed(stageCountOf(ids, stage)),
        total: ids.length,
        waiting: waiting);
  }

  final heard = all
      .where((i) =>
          i.formats.contains(AttemptFormat.hear) && points.contains(i.id))
      .length;
  final masteredOn = {
    for (final s in mastery.values)
      if (s.masteredOn case final day?) s.itemId: day
  };
  final canDos = pointsAcrossGoals(goals.bigGoals, goals.smallGoals,
          masteredOn: masteredOn)
      .where((p) => p.kind == PointKind.canDo)
      .length;
  return CoreSkills(
    words: count(countsToWords),
    kanji: count(countsToKanji),
    grammar: count(countsToGrammar),
    listening: levelOf(heard, kListeningLevels),
    conversation: levelOf(canDos, kConversationLevels),
  );
}

/// Reads the core skills from [store] over [catalog], with [goals] for Conversation. Writes
/// nothing.
Future<CoreSkills> loadCoreSkills(JpStore store, ItemCatalog catalog,
        {GoalSnapshot goals = GoalSnapshot.empty}) async =>
    coreSkillsOf(
      items: catalog.items,
      mastery: await store.allMastery(),
      goals: goals,
    );

/// "Words: 4 Mastered. Studied: 547 of the 632 words on your sheets."
String wordsLine(SheetCount c) => 'Words: ${c.mastered} Mastered. '
    'Studied: ${c.studied} of the ${c.total} words on your sheets.';

/// "Grammar: 1 Mastered. Studied: 30 of the 80 patterns on your sheets."
String grammarLine(SheetCount c) => 'Grammar: ${c.mastered} Mastered. '
    'Studied: ${c.studied} of the ${c.total} patterns on your sheets.';

/// "Listening 6 / 10: slow, clear talk".
String levelLine(String skill, SkillLevel l) =>
    '$skill ${l.level} / $kLevelTop: ${l.name}';

/// The Next line of a sheet count: the studied [plural] still on the way to Mastered first, then
/// the ones neither studied nor Mastered. A Mastered item is not left to study, so it is not in
/// that count. [singular] names one.
String sheetNext(SheetCount c, String singular, String plural) {
  String noun(int n) => n == 1 ? singular : plural;
  if (c.total == 0) return 'Next: load a sheet with $plural';
  final waiting = c.waiting;
  if (waiting > 0) {
    return 'Next: $waiting studied ${noun(waiting)} on the way to Mastered';
  }
  // Mastered items and waiting items are disjoint, so the rest are unstudied and not Mastered.
  final unstudied = c.total - c.mastered - waiting;
  if (unstudied > 0) {
    return 'Next: study a lesson for $unstudied more ${noun(unstudied)}';
  }
  return 'Next: every $singular on your sheets is Mastered';
}

/// The Next line of a level skill: the [plural] units still to reach the next step of
/// [ladder]. [singular] names one.
String levelNext(
    SkillLevel l, List<LevelStep> ladder, String singular, String plural) {
  if (l.level >= ladder.length) return 'Next: you are at the top level';
  final step = ladder[l.level];
  final more = step.units - l.units;
  return 'Next: $more more ${more == 1 ? singular : plural} for ${step.name}';
}

/// One row of the quest log's core skills panel: the [skill], its [value] in real units, the
/// two bar fills from 0 to 1, and its [next] line.
class CoreSkillRow {
  const CoreSkillRow({
    required this.skill,
    required this.value,
    required this.mastered,
    required this.studied,
    required this.next,
  });

  final CoreSkill skill;

  /// "4 Mastered · 547 of 632 studied", or "6 of 10 · slow, clear talk".
  final String value;

  /// The solid fill: Mastered out of the sheets, or the level out of [kLevelTop].
  final double mastered;

  /// The light fill behind it: studied out of the sheets. A level skill has none, so it equals
  /// [mastered].
  final double studied;

  /// "Next: …".
  final String next;
}

/// The five rows of [s] in the board's order: Words, Kanji, Grammar, Listening, Conversation.
/// Pure. It reads the counts and never changes how they are counted.
List<CoreSkillRow> coreSkillRows(CoreSkills s) {
  CoreSkillRow sheet(
      CoreSkill skill, SheetCount c, String singular, String plural) {
    if (c.total == 0) {
      return CoreSkillRow(
          skill: skill,
          value: 'None on your sheets yet',
          mastered: 0,
          studied: 0,
          next: sheetNext(c, singular, plural));
    }
    return CoreSkillRow(
      skill: skill,
      value: '${c.mastered} Mastered · ${c.studied} of ${c.total} studied',
      mastered: (c.mastered / c.total).clamp(0.0, 1.0),
      studied: (c.studied / c.total).clamp(0.0, 1.0),
      next: sheetNext(c, singular, plural),
    );
  }

  CoreSkillRow level(CoreSkill skill, SkillLevel l, List<LevelStep> ladder,
      String singular, String plural) {
    final fill = (l.level / kLevelTop).clamp(0.0, 1.0);
    return CoreSkillRow(
      skill: skill,
      value: '${l.level} of $kLevelTop · ${l.name}',
      mastered: fill,
      studied: fill,
      next: levelNext(l, ladder, singular, plural),
    );
  }

  return [
    sheet(CoreSkill.words, s.words, 'word', 'words'),
    sheet(CoreSkill.kanji, s.kanji, 'kanji', 'kanji'),
    sheet(CoreSkill.grammar, s.grammar, 'pattern', 'patterns'),
    level(CoreSkill.listening, s.listening, kListeningLevels,
        'Mastered item with a hear card', 'Mastered items with a hear card'),
    level(CoreSkill.conversation, s.conversation, kConversationLevels, 'can-do',
        'can-dos'),
  ];
}

/// The quest log's core skills panel (design update plan 2026-12-06, Task 7, board
/// MTQuestLog): per skill, its colour dot and name, its value in real units, one bar and a
/// "Next: …" line. Words, Kanji and Grammar draw Mastered solid over studied light. Listening and
/// Conversation draw their level out of [kLevelTop].
class CoreSkillBars extends StatelessWidget {
  const CoreSkillBars({super.key, required this.skills});

  final CoreSkills skills;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Column(
      key: const ValueKey('core-skills'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final r in coreSkillRows(skills)) _row(t, r)],
    );
  }

  Widget _row(QuietRoomTokens t, CoreSkillRow r) {
    final id = r.skill.name;
    final name = skillName(r.skill);
    final colour = skillColour(t, r.skill);
    Widget fill(double f, Color c) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: f,
          heightFactor: 1,
          child: DecoratedBox(
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(3))),
        );
    return Padding(
      key: ValueKey('core-$id'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkillDot(skill: r.skill),
              const SizedBox(width: 8),
              Text(name,
                  style: qrText(t,
                      size: 14, weight: FontWeight.w600, color: t.inkStrong)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(r.value,
                    key: ValueKey('core-value-$id'),
                    textAlign: TextAlign.right,
                    style: qrText(t, size: 13, color: t.inkMuted)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            key: ValueKey('core-bar-$id'),
            container: true,
            label: '$name: ${r.value}',
            child: ExcludeSemantics(
              // The track is the full row width, so an empty bar still draws its track. With
              // no width, the track would shrink to its widest fill.
              child: Container(
                width: double.infinity,
                height: 6,
                decoration: BoxDecoration(
                    color: t.canvasSunken,
                    borderRadius: BorderRadius.circular(3)),
                child: Stack(
                  children: [
                    fill(r.studied, colour.withValues(alpha: 0.35)),
                    fill(r.mastered, colour),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(r.next,
              key: ValueKey('core-next-$id'),
              style: qrText(t, size: 12, color: t.inkMuted)),
        ],
      ),
    );
  }
}

/// The four core skill lines Tonight shows: Words, Grammar, Listening, Conversation. Quiet text,
/// no bar and no percentage. The quest log draws [CoreSkillBars] instead.
class CoreSkillsPanel extends StatelessWidget {
  const CoreSkillsPanel({super.key, required this.skills});

  final CoreSkills skills;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    Widget line(String key, String text) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(text,
              key: ValueKey(key),
              style: qrText(t, size: 13, color: t.inkMuted)),
        );
    return Column(
      key: const ValueKey('core-skills'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line('core-words', wordsLine(skills.words)),
        line('core-grammar', grammarLine(skills.grammar)),
        line('core-listening', levelLine('Listening', skills.listening)),
        line('core-conversation',
            levelLine('Conversation', skills.conversation)),
      ],
    );
  }
}
