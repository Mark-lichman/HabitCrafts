// A day plan this build writes must decode on a Phase 0 phone (operator ruling at the Phase 1
// Checkpoint, 2026-12-02). Sync adopts the server's plan (`JpSync._syncDay`), so a plan this
// build stores reaches a Phase 0 build unchanged. That build decodes sections and the New skip
// reason with `values.byName` and reads backlogSeconds, gateSeconds, repairSlotSeconds,
// keepSharpRan and dueLeft as required fields. The decoder below copies the Phase 0
// `QueueEntry.fromJson` and `DayPlan.fromJson` at 65daea5, field for field, with the Phase 0
// enums. The new build still reads its own fields first, so its plan round-trips unchanged.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';

// The Phase 0 enums at 65daea5.
enum _P0ItemKind { grammar, particle, word, conjugation, pair, tableRow }

enum _P0Section { warmUp, repair, due, keepSharp, newItems }

enum _P0NewSkip { none, daysMissed, backlog, targetSpent }

class _P0Entry {
  const _P0Entry({
    required this.itemId,
    required this.kind,
    required this.section,
    required this.costSeconds,
    required this.wasDue,
    required this.seeded,
    required this.lesson,
    required this.retrievability,
    required this.requeued,
    required this.reask,
  });

  final String itemId;
  final _P0ItemKind kind;
  final _P0Section section;
  final int costSeconds;
  final bool wasDue;
  final bool seeded;
  final int? lesson;
  final double? retrievability;
  final bool requeued;
  final bool reask;

  // A copy of the Phase 0 QueueEntry.fromJson.
  factory _P0Entry.fromJson(Map<String, dynamic> j) => _P0Entry(
        itemId: j['itemId'] as String,
        kind: _P0ItemKind.values.byName(j['kind'] as String),
        section: _P0Section.values.byName(j['section'] as String),
        costSeconds: j['costSeconds'] as int,
        wasDue: j['wasDue'] as bool,
        seeded: (j['seeded'] as bool?) ?? false,
        lesson: j['lesson'] as int?,
        retrievability: (j['retrievability'] as num?)?.toDouble(),
        requeued: (j['requeued'] as bool?) ?? false,
        reask: (j['reask'] as bool?) ?? false,
      );
}

class _P0Plan {
  const _P0Plan({
    required this.day,
    required this.builtAtUtc,
    required this.entries,
    required this.daysMissed,
    required this.backlogSeconds,
    required this.targetSeconds,
    required this.ceilingSeconds,
    required this.gateSeconds,
    required this.repairSlotSeconds,
    required this.newSkip,
    required this.keepSharpRan,
    required this.dueLeft,
    required this.stretchOffer,
    required this.stretchEntries,
    required this.catchUpOffer,
    required this.catchUpEntries,
  });

  final int day;
  final DateTime builtAtUtc;
  final List<_P0Entry> entries;
  final int daysMissed;
  final int backlogSeconds;
  final int targetSeconds;
  final int ceilingSeconds;
  final int gateSeconds;
  final int repairSlotSeconds;
  final _P0NewSkip newSkip;
  final bool keepSharpRan;
  final int dueLeft;
  final bool stretchOffer;
  final List<_P0Entry> stretchEntries;
  final bool catchUpOffer;
  final List<_P0Entry> catchUpEntries;

  bool get gateHeld => backlogSeconds <= gateSeconds;

  static List<_P0Entry> _entries(Object? list) => [
        for (final e in (list as List? ?? const []))
          _P0Entry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];

  // A copy of the Phase 0 DayPlan.fromJson.
  factory _P0Plan.fromJson(Map<String, dynamic> j) => _P0Plan(
        day: j['day'] as int,
        builtAtUtc: DateTime.parse(j['builtAtUtc'] as String).toUtc(),
        entries: List.unmodifiable(_entries(j['entries'])),
        daysMissed: j['daysMissed'] as int,
        backlogSeconds: j['backlogSeconds'] as int,
        targetSeconds: j['targetSeconds'] as int,
        ceilingSeconds: j['ceilingSeconds'] as int,
        gateSeconds: j['gateSeconds'] as int,
        repairSlotSeconds: j['repairSlotSeconds'] as int,
        newSkip: _P0NewSkip.values.byName(j['newSkip'] as String),
        keepSharpRan: j['keepSharpRan'] as bool,
        dueLeft: j['dueLeft'] as int,
        stretchOffer: j['stretchOffer'] as bool,
        stretchEntries: _entries(j['stretchEntries']),
        catchUpOffer: j['catchUpOffer'] as bool,
        catchUpEntries: _entries(j['catchUpEntries']),
      );

  // A copy of the Phase 0 DayPlan.decode.
  static _P0Plan decode(String plan) =>
      _P0Plan.fromJson(json.decode(plan) as Map<String, dynamic>);
}

QueueEntry _entry(String id, PlanSection section,
        {bool teach = false, bool check = false}) =>
    QueueEntry(
      itemId: id,
      kind: ItemKind.word,
      section: section,
      costSeconds: 20,
      wasDue: true,
      teach: teach,
      fresh: teach,
      check: check,
      formats: teach ? const [AttemptFormat.pick] : const [],
      lesson: 3,
    );

DayPlan _plan({NewSkip newSkip = NewSkip.none, bool extra = false}) => DayPlan(
      day: 20400,
      builtAtUtc: DateTime.utc(2026, 12, 2, 8),
      entries: [
        _entry('new1', PlanSection.newItems, teach: true),
        _entry('practice1', PlanSection.practice),
        _entry('keep1', PlanSection.keep, check: true),
      ],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: newSkip,
      newCap: 12,
      extra: extra,
      stretchEntries: [_entry('stretch1', PlanSection.newItems)],
      catchUpEntries: [_entry('catch1', PlanSection.practice)],
    );

void main() {
  group('a day plan this build writes decodes on a Phase 0 build', () {
    test(
        'a plan with New, Practice and Keep entries decodes, each in an old section',
        () {
      final old = _P0Plan.decode(_plan().encode());
      expect(old.day, 20400);
      expect(old.builtAtUtc, DateTime.utc(2026, 12, 2, 8));
      expect([for (final e in old.entries) e.itemId],
          ['new1', 'practice1', 'keep1']);
      expect([for (final e in old.entries) e.section],
          [_P0Section.newItems, _P0Section.due, _P0Section.keepSharp]);
      expect(old.entries.every((e) => e.kind == _P0ItemKind.word), isTrue);
      expect(old.entries.every((e) => e.wasDue && e.costSeconds == 20), isTrue);
      expect(old.entries.every((e) => e.lesson == 3), isTrue);
      expect([for (final e in old.stretchEntries) e.section],
          [_P0Section.newItems]);
      expect([for (final e in old.catchUpEntries) e.section], [_P0Section.due]);
      expect(old.targetSeconds, kTargetSeconds);
      expect(old.ceilingSeconds, kCeilingSeconds);
      expect(old.newSkip, _P0NewSkip.none);
      expect(old.backlogSeconds, 0);
      expect(old.gateHeld, isTrue);
      expect(old.keepSharpRan, isFalse);
      expect(old.dueLeft, 0);
      expect(old.stretchOffer, isFalse);
      expect(old.catchUpOffer, isFalse);
    });

    test('every New skip reason this build writes decodes', () {
      for (final skip in NewSkip.values) {
        final old = _P0Plan.decode(_plan(newSkip: skip).encode());
        expect(_P0NewSkip.values, contains(old.newSkip), reason: skip.name);
      }
      expect(
          _P0Plan.decode(_plan(newSkip: NewSkip.daysMissed).encode()).newSkip,
          _P0NewSkip.daysMissed);
      expect(
          _P0Plan.decode(_plan(newSkip: NewSkip.targetSpent).encode()).newSkip,
          _P0NewSkip.targetSpent);
      expect(
          _P0Plan.decode(_plan(newSkip: NewSkip.capReached).encode()).newSkip,
          _P0NewSkip.targetSpent);
      expect(_P0Plan.decode(_plan(newSkip: NewSkip.none).encode()).newSkip,
          _P0NewSkip.none);
    });

    test('an extra practice plan decodes', () {
      final old = _P0Plan.decode(_plan(extra: true).encode());
      expect(old.entries, hasLength(3));
    });
  });

  group('this build still reads its own plan first', () {
    test('the plan round-trips with every part, flag and skip reason', () {
      for (final skip in NewSkip.values) {
        final p = _plan(newSkip: skip, extra: true);
        final back = DayPlan.decode(p.encode());
        expect(back.toJson(), p.toJson());
        expect(back.entries, p.entries);
        expect(back.stretchEntries, p.stretchEntries);
        expect(back.catchUpEntries, p.catchUpEntries);
        expect(back.parts,
            [PlanSection.newItems, PlanSection.practice, PlanSection.keep]);
        expect(back.newSkip, skip);
        expect(back.newCap, 12);
        expect(back.extra, isTrue);
      }
    });

    test('a plan this build wrote before the Phase 0 fields still reads', () {
      final p = DayPlan.fromJson({
        'day': 20400,
        'builtAtUtc': '2026-12-01T08:00:00.000Z',
        'entries': [
          for (final s in ['newItems', 'practice', 'keep'])
            {
              'itemId': 'x$s',
              'kind': 'word',
              'section': s,
              'costSeconds': 20,
              'wasDue': true,
              'teach': false,
              'fresh': false,
              'check': false,
              'formats': [],
              'lesson': null,
              'requeued': false,
              'reask': false,
            }
        ],
        'daysMissed': 0,
        'targetSeconds': 900,
        'ceilingSeconds': 1200,
        'newSkip': 'capReached',
        'newCap': 8,
        'extra': false,
        'stretchOffer': false,
        'stretchEntries': [],
        'catchUpOffer': false,
        'catchUpEntries': [],
      });
      expect(p.parts,
          [PlanSection.newItems, PlanSection.practice, PlanSection.keep]);
      expect(p.newSkip, NewSkip.capReached);
    });
  });
}
