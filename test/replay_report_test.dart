// The real-record report (tool/replay_report.dart, plan 2026-11-30, Task 3, A1): an export
// replayed through the Learning and Mastery fold prints the event count and each item's
// state. The course here is made up, so no course material is read.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';

import '../tool/replay_report.dart' show itemStateLine, replayReport;

class _Item implements ItemDefLike {
  const _Item(this.id, this.formats);
  @override
  final String id;
  @override
  final Set<AttemptFormat> formats;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => formats.length;
  @override
  bool get hasProductionProbe => false;
  @override
  int get probeCount => 1;
  @override
  Set<ProbeMode> get modes => const {};
}

const pickOnly = _Item('made.pick', {AttemptFormat.pick});
const writeAndSay =
    _Item('made.write', {AttemptFormat.write, AttemptFormat.say});

ItemDefLike? lookup(String id) => switch (id) {
      'made.pick' => pickOnly,
      'made.write' => writeAndSay,
      _ => null,
    };

final t0 = DateTime.utc(2026, 3, 2, 12);

Attempt right(String itemId, int day, String template, {bool due = true}) =>
    Attempt(
      itemId: itemId,
      probeId: template,
      template: template,
      production: false,
      selfGraded: false,
      atUtc: t0.add(Duration(days: day)),
      localDay: day,
      grade: Grade.clear,
      rating: kRatingGood,
      wasDue: due,
      source: Source.review,
      sessionId: 's$day',
      eventId: 'e-$itemId-$day-$template',
      deviceId: 'phone',
    );

String exportOf(List<Attempt> attempts, {List<SeedEvent> seeds = const []}) =>
    encodeStudyExport(
        StudyLog(
          attempts: attempts,
          seeds: seeds,
          events: [
            JpEvent(
                eventId: 'later-1',
                kind: JpEventKind.unknown,
                deviceId: 'phone',
                atUtc: t0,
                body: const {'x': 1},
                wire: 'laterKind'),
          ],
        ),
        exportedAt: t0.add(const Duration(days: 40)));

void main() {
  test('prints the event count, the count per state and each item\'s state',
      () {
    final text = exportOf([
      // A pick-only item: one right pick ends Learning; checks on days 2 and 7.
      right('made.pick', 0, 'choose'),
      right('made.pick', 2, 'choose'),
      right('made.pick', 7, 'choose'),
      // A write and say item with 2 write ticks and 1 say tick.
      right('made.write', 0, 'cloze'),
      right('made.write', 1, 'cloze'),
      right('made.write', 1, 'sayCard'),
      // An item the catalog does not know.
      right('gone', 0, 'cloze'),
    ], seeds: [
      SeedEvent(itemId: 'made.write', dueDay: 0, atUtc: t0, eventId: 'seed-1'),
    ]);
    expect(
        replayReport(text, lookup),
        [
          'events: 9 (attempts 7, seeds 1, other 1)',
          'items: 2 · learning 1 · waiting 1',
          'items the catalog does not know: 1',
          'made.pick  waiting  ticks [pick 1/1]  checks 2/3',
          'made.write  learning  ticks [say 1/3 write 2/3]  checks 0/3',
        ].join('\n'));
  });

  test('an item Mastered under the old rule reads as the new fold has it (A1)',
      () {
    // Four clears, the last 21 days after the one before: Mastered under the old rule.
    final text = exportOf([
      for (final d in [0, 2, 8, 29]) right('made.write', d, 'cloze'),
    ]);
    final report = replayReport(text, lookup);
    // Four write ticks, and no say tick: it is still in Learning.
    expect(
        report,
        endsWith(
            'made.write  learning  ticks [say 0/3 write 4/3]  checks 0/3'));
    expect(report, isNot(contains('mastered')));
  });

  test('an item line names every format the item has, and no check date', () {
    final s = masteryFromAttempts(pickOnly, [
      right('made.pick', 0, 'choose'),
      right('made.pick', 2, 'choose'),
      right('made.pick', 7, 'choose'),
      right('made.pick', 19, 'choose'),
    ]);
    expect(s.status, MasteryStatus.mastered);
    expect(itemStateLine(pickOnly, s),
        'made.pick  mastered  ticks [pick 1/1]  checks 3/3');
    expect(itemStateLine(writeAndSay, MasteryState.initial(writeAndSay.id)),
        'made.write  neu  ticks [say 0/3 write 0/3]  checks 0/3');
  });

  // The report runs under `flutter test`, because the export reader imports Flutter. The test
  // plan must teach that command, not a `dart run` that cannot load the tool.
  test('the test plan runs the report the way the tool header says', () {
    final plan =
        File('docs/testing/learning-mastery-test-plan.md').readAsStringSync();
    final tool = File('tool/replay_report.dart').readAsStringSync();
    expect(tool, contains('flutter test tool/replay_report.dart'));
    expect(tool, contains('--dart-define=EXPORT='));
    expect(plan, isNot(contains('dart run tool/replay_report.dart')));
    expect(
        plan,
        contains('`/c/src/flutter/bin/flutter test tool/replay_report.dart '
            '--dart-define=EXPORT=<path to the export file>`'));
  });
}
