// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The core skill counts (plan 2026-11-30, Task 12, End state 15; spec
// docs/learning-and-mastery-pathways.md, "Points"). Tonight shows them under the lesson card
// (quiet_room_japanese_widget.dart), and the All goals screen can reuse [CoreSkillsPanel].
//
// - Words and Grammar show two numbers, out of everything on the learner's sheets: Mastered (the
//   points) and studied. "Words: 4 Mastered. Studied: 547 of the 632 words on your sheets."
//   A word is on a sheet when it has a word lesson. A grammar point or a particle is on a sheet
//   when it has a grammar lesson. Loading more sheets raises the totals. Studying a lesson moves
//   studied ([metItems], studied.dart) and never adds a point.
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
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart' show AttemptFormat, ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'mastery_rule.dart';
import 'seed.dart' show SeedLessons;
import 'studied.dart' show metItems, studiedLessons;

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

/// Words or Grammar: the Mastered points and the studied items, out of the [total] on the sheets.
class SheetCount {
  const SheetCount(
      {required this.mastered, required this.studied, required this.total});

  final int mastered;
  final int studied;
  final int total;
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

/// The four core skills Tonight shows.
class CoreSkills {
  const CoreSkills({
    required this.words,
    required this.grammar,
    required this.listening,
    required this.conversation,
  });

  final SheetCount words;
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

/// The core skills over [items], the mastery states [mastery], the studied lessons [studied]
/// and the learner's [goals]. Pure.
CoreSkills coreSkillsOf({
  required Iterable<ItemDef> items,
  required Map<String, MasteryState> mastery,
  required SeedLessons studied,
  GoalSnapshot goals = GoalSnapshot.empty,
}) {
  final all = items.toList();
  final points = {for (final p in masteredPoints(mastery)) p.unit};
  final met = metItems(all, studied);

  SheetCount count(bool Function(ItemDef) onSheet) {
    var mastered = 0, studiedCount = 0, total = 0;
    for (final i in all) {
      if (!onSheet(i)) continue;
      total++;
      if (points.contains(i.id)) mastered++;
      if (met.contains(i.id)) studiedCount++;
    }
    return SheetCount(mastered: mastered, studied: studiedCount, total: total);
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
    words: count(onWordSheet),
    grammar: count(onGrammarSheet),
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
      studied: await studiedLessons(store),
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

/// The four core skill lines: Words, Grammar, Listening, Conversation. Quiet text, no bar and no
/// percentage.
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
