// The real-record report (plan 2026-11-30, Task 3, A1): reads a study export, replays it
// through the Learning and Mastery fold, and prints the event count and each item's state.
//
// Run it on an export (Study record > Export) from the repo root:
//
//   /c/src/flutter/bin/flutter test tool/replay_report.dart \
//     --dart-define=EXPORT=<path to the .jsonl export> \
//     --dart-define=COURSE=<folder that holds jp_grammar.json and jp_lessons.json>
//
// It runs under `flutter test` because the export reader imports Flutter. The item catalog
// is read from the COURSE folder: an account's own course is never in the repo (plan
// 2026-11-30, D4), so pass the folder publish.py writes to report on a real export. With no
// COURSE it reads the made-up test course in test/fixtures/course, whose items a real
// export does not hold.
// With no EXPORT it skips. The report reads and prints only: it writes no file and no store.
//
// The report shows what A1 assumes: no item is Mastered under the new rule until it passes
// 3 surprise checks, so an item the old rule called Mastered reads as Learning or Waiting.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';

/// One item's line: its id, its state, its ticks per format it has (credits of needed), and
/// its checks. A check date is never printed: it is a surprise.
String itemStateLine(ItemDefLike item, MasteryState state) {
  final ticks = [
    for (final f in AttemptFormat.values)
      if (item.formats.contains(f))
        '${f.name} ${state.ticks(f)}/${kFormatCreditsNeeded[f]}'
  ].join(' ');
  return '${item.id}  ${state.status.name}  ticks [$ticks]  '
      'checks ${state.checks}/$kChecksToMaster';
}

/// The report of the export [text]: the event count, the count per state, then one line per
/// item the replay reached, by item id ([itemStateLine]). An item [lookup] does not know is
/// counted, never listed. Pure.
String replayReport(String text, ItemLookup lookup,
    {Scheduler scheduler = const FsrsScheduler()}) {
  final log = decodeStudyExport(text);
  final result = replayLog(log, lookup, scheduler);
  final events = log.attempts.length + log.seeds.length + log.events.length;
  final byStatus = {for (final s in MasteryStatus.values) s: 0};
  for (final m in result.mastery.values) {
    byStatus[m.status] = byStatus[m.status]! + 1;
  }
  final unknown = {
    for (final a in log.attempts)
      if (lookup(a.itemId) == null) a.itemId
  };
  final ids = result.mastery.keys.toList()..sort();
  return [
    'events: $events (attempts ${log.attempts.length}, seeds ${log.seeds.length}, '
        'other ${log.events.length})',
    'items: ${ids.length} · ${[
      for (final s in MasteryStatus.values)
        if (byStatus[s]! > 0) '${s.name} ${byStatus[s]}'
    ].join(' · ')}',
    if (unknown.isNotEmpty)
      'items the catalog does not know: ${unknown.length}',
    for (final id in ids) itemStateLine(lookup(id)!, result.mastery[id]!),
  ].join('\n');
}

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('replay report', () {
    const path = String.fromEnvironment('EXPORT');
    if (path.isEmpty) {
      markTestSkipped('pass --dart-define=EXPORT=<path to the export>');
      return;
    }
    const given = String.fromEnvironment('COURSE');
    const course = given == '' ? 'test/fixtures/course' : given;
    final catalog = ItemCatalog.fromDocs(_readJson('$course/jp_grammar.json'),
        _readJson('$course/jp_lessons.json'));
    // The report is the tool's output.
    // ignore: avoid_print
    print(replayReport(File(path).readAsStringSync(), catalog.byId));
  });
}
