// Tests for the item page's path (design update plan 2026-12-06, Task 5, End state 3; the
// FFItemPath board).
//
// The item page shows no review date and no "Seen clear". In Learning it shows the tick dots
// per format and the tick rule with the ticks to go. While the item waits for a surprise check
// its tree shows the checks still to come and that the next one comes on a day the learner
// does not know (board LTItem, plan 2026-12-16-sheet-upload-and-extraction, Task 11).
// Once Mastered it says the learner knows the word for good. When the item is a tool of an
// open skill, "Part of: <skill>" links to that skill's detail. The Practice now result card
// shows no "Next review in N days." and no date on early practice (#324). `nextReviewLine`
// names no date, so the topic page, the lesson page and the topics rows show none.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/topic_page_widget.dart'
    show kNotQueuedShort, nextReviewLine;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';
import 'package:habit_craft/quiet_room/tree/item_tree_widget.dart'
    show StageChip;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;

import 'jp_screen_harness.dart'
    show ReportCapture, holdHttpRequests, kReportCaughtLibrary;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

ItemDef firstWord() => catalog.ofKind(ItemKind.word).first;

const int today = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// A right due answer on [item] on [day] with [probe].
Attempt clear(ItemDef item, int day, ProbeDef probe) => Attempt(
      itemId: item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: probe.selfGraded,
      atUtc: at(day).toUtc(),
      localDay: day,
      grade: Grade.clear,
      rating: fsrsRatingFor(Grade.clear),
      hintLevel: 0,
      wasDue: true,
      source: Source.review,
      sessionId: 'test',
    );

ProbeDef probeIn(ItemDef item, AttemptFormat format) =>
    item.scoredProbes.firstWhere((p) => formatOfTemplate(p.template) == format);

Future<void> record(JpStore store, Attempt a) => store.recordAnswer(a,
    item: catalog.byId(a.itemId), scheduler: const FsrsScheduler());

/// Records every tick [item] needs, so it leaves Learning and waits for its checks.
Future<void> learnAll(JpStore store, ItemDef item, int from) async {
  for (final f in AttemptFormat.values) {
    if (!item.formats.contains(f)) continue;
    for (var k = 0; k < kFormatCreditsNeeded[f]!; k++) {
      await record(store, clear(item, from + k, probeIn(item, f)));
    }
  }
}

/// Records the log of [item] up to Mastered with all its checks.
Future<void> masterAll(JpStore store, ItemDef item, int from) async {
  await learnAll(store, item, from);
  final write = probeIn(item, AttemptFormat.write);
  for (final day in [from + 4, from + 9, from + 21]) {
    await record(store, clear(item, day, write));
  }
}

/// The fake probe: the item id and one right answer.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  return TextButton(
    onPressed: () => r.onAnswer(DrillAnswer(
        itemId: r.item.id,
        probeId: probe.id,
        template: probe.template,
        production: probe.production,
        selfGraded: probe.selfGraded,
        grade: Grade.clear,
        hintLevel: 0)),
    child: Text('answer ${r.item.id}'),
  );
}

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// A goal source whose load fails.
class FailingGoals extends GoalSource {
  const FailingGoals();
  @override
  Future<GoalSnapshot> load() async => throw StateError('goals are offline');
}

const bigGoal = BigGoal(
  id: 'coffee',
  why: 'Why.',
  endState: 'Coffee with Takako-san.',
  startDay: 1,
  dueDay: 400,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

SmallGoal skill(String id, List<String> items,
        {List<String> gate = const [], int? doneDay, int endDay = 350}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigGoal.id,
      canDo: 'I can $id.',
      itemIds: items,
      gate: gate,
      startDay: 1,
      endDay: endDay,
      milestoneDay: endDay - 2,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> pumpItem(WidgetTester tester, JpStore store, ItemDef item,
    {GoalSource goals = const EmptyGoalSource()}) async {
  tester.view.physicalSize = const Size(1000, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: ItemDetailWidget(
      itemId: item.id,
      store: store,
      catalog: catalog,
      clock: FixedClock(at(today)),
      probeBuilder: fakeProbe,
      goals: goals,
    ),
  ));
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

bool shows(String text) => find.text(text).evaluate().isNotEmpty;

/// The tick dots of [format] on screen, with [ticks] ticks and [lacks] as given.
Finder tickDots(AttemptFormat format, int ticks, {bool lacks = false}) =>
    find.byWidgetPredicate((w) =>
        w is FormatTickDots &&
        w.format == format &&
        w.ticks == ticks &&
        w.lacks == lacks);

/// The item tree's check marks (board LTItem, plan 2026-12-16-sheet-upload-and-extraction,
/// Task 11): [passed] filled, the rest dashed, of [kChecksToMaster].
void expectChecks(int passed) {
  for (var n = 1; n <= kChecksToMaster; n++) {
    expect(find.byKey(ValueKey('item-tree-check-passed $n')),
        n <= passed ? findsOneWidget : findsNothing,
        reason: 'check $n');
    expect(find.byKey(ValueKey('item-tree-check-ahead $n')),
        n <= passed ? findsNothing : findsOneWidget,
        reason: 'check $n');
  }
}

/// The stage the page's chip names.
ItemStage chipStage(WidgetTester tester) =>
    tester.widget<StageChip>(find.byType(StageChip)).stage;

/// No review date, no countdown and no "Seen clear" anywhere on screen.
void expectNoDates() {
  expect(find.textContaining('Next review'), findsNothing);
  expect(find.textContaining('Seen clear'), findsNothing);
  expect(find.textContaining('counts on'), findsNothing);
  expect(find.textContaining('in 1 day'), findsNothing);
  expect(find.textContaining(' days.'), findsNothing);
}

void main() {
  setUpAll(holdHttpRequests);

  group('the path while Learning', () {
    testWidgets(
        'shows the tick dots per format and the tick rule, with no review date and no '
        'Seen clear', (tester) async {
      final store = JpStoreMemory();
      final word = firstWord();
      await record(
          store, clear(word, today - 3, probeIn(word, AttemptFormat.pick)));
      await record(
          store, clear(word, today - 2, probeIn(word, AttemptFormat.write)));
      expect(await store.srs(word.id), isNotNull,
          reason: 'a due day exists, so only the new rule hides it');
      await pumpItem(tester, store, word);

      expectNoDates();
      expect(tickDots(AttemptFormat.pick, 1), findsOneWidget);
      expect(tickDots(AttemptFormat.write, 1), findsOneWidget);
      expect(tickDots(AttemptFormat.say, 0), findsOneWidget);
      expect(tickDots(AttemptFormat.hear, 0), findsOneWidget);
      expect(find.byType(StageChip), findsOneWidget);
      expect(chipStage(tester), ItemStage.leaves);
      // A word needs 1 pick, 3 hear, 3 say and 3 write ticks: 10, and 2 are done.
      expect(
          shows('One tick a day per format, only when you answer without '
              'help. 8 to go.'),
          isTrue);
      expect(
          tickRuleLine(8),
          'One tick a day per format, only when you '
          'answer without help. 8 to go.');
      expectChecks(0);
    });

    testWidgets('a format the item lacks draws dashed dots', (tester) async {
      final store = JpStoreMemory();
      final item = catalog.items.firstWhere((i) =>
          i.scoredProbes.isNotEmpty &&
          AttemptFormat.values.any((f) => !i.formats.contains(f)));
      await pumpItem(tester, store, item);
      for (final f in AttemptFormat.values) {
        expect(tickDots(f, 0, lacks: !item.formats.contains(f)), findsOneWidget,
            reason: f.name);
      }
    });

    testWidgets('a seeded New item shows no review date', (tester) async {
      final store = JpStoreMemory();
      final word = firstWord();
      await store.appendSeed(word.id, today + 2, atUtc: at(today).toUtc());
      await pumpItem(tester, store, word);
      expectNoDates();
      expect(shows(tickRuleLine(10)), isTrue);
    });
  });

  testWidgets(
      'while the item waits for a check its tree shows the checks still to come and no day',
      (tester) async {
    final store = JpStoreMemory();
    final word = firstWord();
    await learnAll(store, word, today - 30);
    expect((await store.mastery(word.id))!.status, MasteryStatus.waiting);
    await pumpItem(tester, store, word);

    expectNoDates();
    expectChecks(0);
    expect(shows(kNextCheckLine), isTrue);
    expect(kNextCheckLine, 'The next comes on a day you do not know.');
    // Past Learning every format pill is full.
    for (final f in word.formats) {
      expect(tickDots(f, kFormatCreditsNeeded[f]!), findsOneWidget,
          reason: f.name);
    }
    expect(chipStage(tester), ItemStage.bud);
  });

  testWidgets('once Mastered it says the learner knows the word for good',
      (tester) async {
    final store = JpStoreMemory();
    final word = firstWord();
    await masterAll(store, word, today - 60);
    final m = (await store.mastery(word.id))!;
    expect([m.status, m.checks], [MasteryStatus.mastered, 3]);
    await pumpItem(tester, store, word);

    expectNoDates();
    expect(shows('You know ${itemHeading(word)} for good.'), isTrue);
    expectChecks(kChecksToMaster);
    expect(shows(kNextCheckLine), isFalse);
    expect(chipStage(tester), ItemStage.blossom);
  });

  group('Part of: <skill>', () {
    testWidgets(
        'names each open skill the item is a tool of and opens its detail',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstWord();
      final goals = FakeGoals(GoalSnapshot(bigGoals: const [
        bigGoal
      ], smallGoals: [
        skill('order', [word.id]),
        // Locked behind 'order', done, or without the item: none of these is named.
        skill('pay', [word.id], gate: ['order']),
        skill('greet', [word.id], doneDay: 200),
        skill('count', ['other.item']),
      ]));
      await pumpItem(tester, store, word, goals: goals);

      expect(shows('Part of: I can order.'), isTrue);
      expect(find.textContaining('I can pay.'), findsNothing);
      expect(find.textContaining('I can greet.'), findsNothing);
      expect(find.textContaining('I can count.'), findsNothing);

      await tapText(tester, 'Part of: I can order.');
      expect(find.byType(SkillDetailWidget), findsOneWidget);
      expect(
          tester
              .widget<SkillDetailWidget>(find.byType(SkillDetailWidget))
              .skillId,
          'order');
    });

    test('openSkillsOf reads only the open skills that hold the item', () {
      final snapshot = GoalSnapshot(bigGoals: const [
        bigGoal
      ], smallGoals: [
        skill('later', ['w'], endDay: 380),
        skill('sooner', ['w'], endDay: 320),
        skill('locked', ['w'], gate: ['later']),
        skill('other', ['x']),
      ]);
      expect([for (final s in openSkillsOf('w', snapshot)) s.id],
          ['sooner', 'later']);
      expect(openSkillsOf('w', GoalSnapshot.empty), isEmpty);
    });

    testWidgets('a goal load that fails leaves the page whole, with no Part of',
        (tester) async {
      final capture = ReportCapture();
      final store = JpStoreMemory();
      final word = firstWord();
      await pumpItem(tester, store, word, goals: const FailingGoals());
      expect(shows(kPracticeNow), isTrue);
      expect(find.textContaining('Part of'), findsNothing);
      expect(shows(tickRuleLine(10)), isTrue);
      expect(
          capture.reports.where((r) =>
              r.library == kReportCaughtLibrary &&
              '${r.exception}'.contains('goals are offline')),
          hasLength(1),
          reason: 'the failed goal load is reported once');
    });
  });

  group('the Practice now result card (#324)', () {
    testWidgets('a due right answer on a Learning item names no next review',
        (tester) async {
      final store = JpStoreMemory();
      final word = firstWord();
      await store.appendSeed(word.id, today, atUtc: at(today - 1).toUtc());
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer ${word.id}');
      expect(shows(kRightTitle), isTrue);
      expect(find.textContaining(kTowardLearning), findsOneWidget);
      expectNoDates();
    });

    testWidgets('an early right answer names no day', (tester) async {
      final store = JpStoreMemory();
      final word = firstWord();
      await record(
          store, clear(word, today - 1, probeIn(word, AttemptFormat.pick)));
      final due = (await store.srs(word.id))!.dueDay;
      expect(due, greaterThan(today));
      await pumpItem(tester, store, word);
      await tapText(tester, kPracticeNow);
      await tapText(tester, 'answer ${word.id}');
      expect(shows(kRightTitle), isTrue);
      expect(shows(earlyCountsLine(due)), isTrue);
      expectNoDates();
    });
  });

  group('nextReviewLine names no date', () {
    const base = MasteryState.initial('w');
    test('a queued item in any state has no line', () {
      for (final s in MasteryStatus.values) {
        for (var checks = 0; checks <= kChecksToMaster; checks++) {
          final state = base.copyWith(status: s, checks: checks);
          expect(nextReviewLine(today, today, state), isNull);
          expect(nextReviewLine(today + 5, today, state), isNull);
        }
      }
    });

    test('an item not queued still says so, unless it waits for a check', () {
      expect(nextReviewLine(null, today, base), kNotQueuedShort);
      expect(
          nextReviewLine(
              null, today, base.copyWith(status: MasteryStatus.waiting)),
          isNull);
    });
  });
}
