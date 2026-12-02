// Tests for the surprise check scheduler (plan 2026-11-30, Task 4, End states 3 and 4): a
// seeded check day inside each window (D8), at least 2 of the 3 checks in write or say, at
// most 3 checks a day (D17), and FSRS only for Mastered items that resurface (D9). The fold
// cases drive `masteryAfter` with answers on the scheduled days, so the scheduler and the
// rule are pinned together.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/check_scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart'
    show kSayCardTemplate;
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';

class _Item implements ItemDefLike {
  const _Item(this.id, {this.formats = const {AttemptFormat.write}});
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 1;
  @override
  bool get hasProductionProbe => true;
  @override
  int get probeCount => 1;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  final Set<AttemptFormat> formats;
}

const Map<AttemptFormat, String> _templateOf = {
  AttemptFormat.write: 'cloze',
  AttemptFormat.pick: 'choose',
  AttemptFormat.say: kSayCardTemplate,
  AttemptFormat.hear: 'hear',
};

const _all = {
  AttemptFormat.pick,
  AttemptFormat.hear,
  AttemptFormat.say,
  AttemptFormat.write,
};

const word = _Item('L30_02', formats: _all);

var _seq = 0;

Attempt _att(int day, Grade grade, AttemptFormat format,
    {ItemDefLike item = word, bool due = true}) {
  _seq++;
  return Attempt(
    itemId: item.id,
    probeId: 'p1',
    template: _templateOf[format]!,
    production: false,
    selfGraded: false,
    atUtc: DateTime.utc(2026, 1, 1, 12).add(Duration(days: day)),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: 0,
    revealed: false,
    wasDue: due,
    source: Source.review,
    durationMs: 8000,
    sessionId: 's$_seq',
  );
}

/// The right answers that finish Learning for [item], from day [from]. Learning ends on
/// day [from] + 2.
List<Attempt> _learn(ItemDefLike item, {int from = 0}) => [
      for (final f in AttemptFormat.values)
        if (item.formats.contains(f))
          for (var k = 0; k < kFormatCreditsNeeded[f]!; k++)
            _att(from + k, Grade.clear, f, item: item),
    ];

/// Answers every scheduled check of [item] right, on its scheduled day, from [state].
MasteryState _answerChecks(MasteryState state, ItemDefLike item,
    {int count = kChecksToMaster}) {
  var s = state;
  for (var i = 0; i < count; i++) {
    final next = nextCheck(s, item)!;
    s = masteryAfter(
        s, _att(next.day, Grade.clear, next.format!, item: item), item);
  }
  return s;
}

List<String> _ids(int n) => [for (var i = 0; i < n; i++) 'item.$i'];

void main() {
  group('check days: a seeded pick inside each window (D8)', () {
    test('every offset falls inside its window', () {
      for (final id in _ids(300)) {
        for (final left in [0, 17, 20123]) {
          for (var k = 0; k < kChecksToMaster; k++) {
            final offset = checkOffset(id, left, k);
            expect(offset, greaterThanOrEqualTo(kCheckWindows[k].min));
            expect(offset, lessThanOrEqualTo(kCheckWindows[k].max));
          }
        }
      }
    });

    test('the pick is random: every day of each window is used', () {
      for (var k = 0; k < kChecksToMaster; k++) {
        final w = kCheckWindows[k];
        final used = {for (final id in _ids(400)) checkOffset(id, 100, k)};
        expect(used, {for (var d = w.min; d <= w.max; d++) d},
            reason: 'window ${k + 1}');
      }
    });

    test('the pick depends on the item id and the day it left Learning', () {
      final byId = {for (final id in _ids(50)) checkOffset(id, 40, 0)};
      final byDay = {for (var d = 0; d < 50; d++) checkOffset('L30_02', d, 0)};
      expect(byId.length, greaterThan(1));
      expect(byDay.length, greaterThan(1));
    });

    test('the seed is pinned: a changed hash would move every device\'s days',
        () {
      // Golden values. If the seeded function changes, two app versions would disagree on
      // the check days of the same log (End state 4). The values match a plain FNV-1a 32-bit
      // hash with full products, then the xorshift round, computed outside Dart.
      expect(checkSeed('L30_02', 20000, 'day0'), 942283714);
      expect([for (var k = 0; k < 3; k++) checkOffset('L30_02', 20000, k)],
          [4, 12, 19]);
    });

    test('two devices replaying the same log get the same check days', () {
      final log = [
        ..._learn(word, from: 10),
        _att(30, Grade.clear, AttemptFormat.write),
      ];
      // Two replays of one log, as two devices would run them.
      final a = masteryFromAttempts(word, List.of(log));
      final b = masteryFromAttempts(word, List.of(log));
      expect(nextCheck(a, word), nextCheck(b, word));
      final states = {
        for (final id in _ids(40))
          id: masteryFromAttempts(
              _Item(id, formats: _all), _learn(_Item(id, formats: _all))),
      };
      final items = {for (final id in _ids(40)) id: _Item(id, formats: _all)};
      expect(
          checkDays(states, items), checkDays(Map.of(states), Map.of(items)));
    });

    test('a check day counts from the step before it', () {
      final s = masteryFromAttempts(word, _learn(word));
      expect(s.status, MasteryStatus.waiting);
      final first = nextCheck(s, word)!;
      expect(first.index, 0);
      expect(first.day, 2 + checkOffset(word.id, 2, 0));
      // A check answered late: the next window counts from the answer's day.
      final after = masteryAfter(
          s, _att(first.day + 6, Grade.clear, AttemptFormat.write), word);
      expect(after.checks, 1);
      final second = nextCheck(after, word)!;
      expect(second.index, 1);
      expect(second.day, first.day + 6 + checkOffset(word.id, 2, 1));
    });

    test('no item reaches Mastered sooner than 19 days after it left Learning',
        () {
      for (final id in _ids(60)) {
        final item = _Item(id, formats: _all);
        final s = _answerChecks(masteryFromAttempts(item, _learn(item)), item);
        expect(s.status, MasteryStatus.mastered, reason: id);
        expect(s.masteredOn! - s.leftLearningOn!, greaterThanOrEqualTo(19));
        expect(s.masteredOn! - s.leftLearningOn!, lessThanOrEqualTo(38));
      }
    });

    test('an item in Learning or New has no check', () {
      expect(nextCheck(MasteryState.initial(word.id), word), isNull);
      final learning =
          masteryFromAttempts(word, [_att(0, Grade.clear, AttemptFormat.pick)]);
      expect(learning.status, MasteryStatus.learning);
      expect(nextCheck(learning, word), isNull);
    });
  });

  group('check formats: at least 2 of 3 in write or say', () {
    const production = {AttemptFormat.write, AttemptFormat.say};

    test('an item with write or say gets at least 2 of its 3 checks there', () {
      for (final formats in [
        _all,
        {AttemptFormat.pick, AttemptFormat.write},
        {AttemptFormat.hear, AttemptFormat.say},
        {AttemptFormat.pick, AttemptFormat.hear, AttemptFormat.say},
        {AttemptFormat.write},
      ]) {
        for (final id in _ids(200)) {
          final picked = checkFormats(id, 9, formats);
          expect(picked, hasLength(kChecksToMaster));
          expect(picked.every(formats.contains), isTrue,
              reason: '$id $formats $picked');
          expect(
              picked.where(production.contains).length, greaterThanOrEqualTo(2),
              reason: '$id $formats $picked');
        }
      }
    });

    test('the third check can use pick or hear', () {
      final loose = <AttemptFormat>{
        for (final id in _ids(200))
          ...checkFormats(id, 9, _all).where((f) => !production.contains(f))
      };
      expect(loose, {AttemptFormat.pick, AttemptFormat.hear});
    });

    test('an item with neither write nor say uses the formats it has', () {
      const pickOnly = {AttemptFormat.pick};
      expect(checkFormats('pair.1', 3, pickOnly),
          [AttemptFormat.pick, AttemptFormat.pick, AttemptFormat.pick]);
      expect(checkFormats('none', 3, const {}), isEmpty);
      final s = masteryFromAttempts(const _Item('pair.1', formats: pickOnly), [
        _att(0, Grade.clear, AttemptFormat.pick,
            item: const _Item('pair.1', formats: pickOnly))
      ]);
      expect(s.status, MasteryStatus.waiting);
      expect(nextCheck(s, const _Item('pair.1', formats: pickOnly))!.format,
          AttemptFormat.pick);
    });

    test('the formats are the same on every replay', () {
      expect(checkFormats('L30_02', 7, _all), checkFormats('L30_02', 7, _all));
    });
  });

  group('at most 3 checks a day (D17)', () {
    test('extra checks move to the next free day', () {
      final checks = [
        for (final id in _ids(7)) CheckDue(itemId: id, index: 0, day: 10),
        const CheckDue(itemId: 'later', index: 0, day: 11),
        const CheckDue(itemId: 'later2', index: 0, day: 11),
      ];
      final days = spreadCheckDays(checks);
      final load = <int, int>{};
      for (final d in days.values) {
        load[d] = (load[d] ?? 0) + 1;
      }
      expect(load, {10: 3, 11: 3, 12: 3});
      // Day 10's extras came first and filled day 11, so the day-11 checks move to day 12.
      expect([days['later'], days['later2']], [12, 12]);
      for (final c in checks) {
        expect(days[c.itemId], greaterThanOrEqualTo(c.day),
            reason: 'a check never moves earlier');
      }
    });

    test(
        'the earlier check keeps its day; the order of the input does not matter',
        () {
      final checks = [
        for (var i = 0; i < 3; i++) CheckDue(itemId: 'b$i', index: 1, day: 7),
        for (var i = 0; i < 4; i++) CheckDue(itemId: 'a$i', index: 0, day: 6),
      ];
      final days = spreadCheckDays(checks);
      expect(days, spreadCheckDays(checks.reversed));
      // Day 6's extra check takes day 7, so one of day 7's own moves to day 8.
      expect([for (var i = 0; i < 4; i++) days['a$i']], [6, 6, 6, 7]);
      expect([for (var i = 0; i < 3; i++) days['b$i']], [7, 7, 8]);
    });

    test('an overdue check moves to the from day, under the same cap', () {
      final days = spreadCheckDays([
        for (final id in _ids(5)) CheckDue(itemId: id, index: 2, day: 3),
      ], fromDay: 20);
      expect(days.values.toList()..sort(), [20, 20, 20, 21, 21]);
    });

    test('a check already asked on a day takes one of its places', () {
      final checks = [
        for (final id in _ids(3)) CheckDue(itemId: id, index: 0, day: 18),
      ];
      expect(
          spreadCheckDays(checks, fromDay: 20, asked: {20: 3}).values.toSet(),
          {21});
      final days = spreadCheckDays(checks, fromDay: 20, asked: {20: 2, 21: 1});
      expect(days.values.toList()..sort(), [20, 21, 21]);
      // A day before the from day, or one with no asked check, is not touched.
      expect(spreadCheckDays(checks, asked: {17: 3}).values.toSet(), {18});
    });

    test('a recompute after a day answered its 3 checks adds no fourth', () {
      // The carried defect of Task 4: the cap counted only waiting checks, so a second build
      // on the same day put a fourth check on it.
      final items = {
        for (final id in _ids(4)) id: _Item(id, formats: _all),
      };
      final log = <Attempt>[
        for (final item in items.values) ..._learn(item),
      ];
      const day = 30;
      var states = {
        for (final item in items.values)
          item.id:
              masteryFromAttempts(item, log.where((a) => a.itemId == item.id)),
      };
      // Every check is overdue on day 30, so the first build asks 3 of the 4.
      final first = checkDays(states, items, fromDay: day);
      final asked = [
        for (final e in first.entries)
          if (e.value == day) e.key
      ]..sort();
      expect(asked, hasLength(kChecksPerDay));
      for (final id in asked) {
        final next = nextCheck(states[id]!, items[id]!)!;
        log.add(_att(day, Grade.clear, next.format!, item: items[id]!));
      }
      states = {
        for (final item in items.values)
          item.id:
              masteryFromAttempts(item, log.where((a) => a.itemId == item.id)),
      };
      expect(checksAskedByDay(log, items, fromDay: day), {day: kChecksPerDay});
      final again = checkDays(states, items,
          fromDay: day, asked: checksAskedByDay(log, items, fromDay: day));
      final left = items.keys.singleWhere((id) => !asked.contains(id));
      expect(again[left], day + 1, reason: 'day $day already asked 3 checks');
      expect(again.values.where((d) => d == day), isEmpty);
    });

    test('only a moved check counts as asked', () {
      const item = _Item('only', formats: _all);
      final learned = _learn(item);
      final waiting = masteryFromAttempts(item, learned);
      final first = nextCheck(waiting, item)!;
      // A due answer before the window opens, an answer that was not due, and a Learning
      // credit move no check.
      final log = [
        ...learned,
        _att(waiting.leftLearningOn! + 1, Grade.clear, AttemptFormat.write,
            item: item),
        _att(first.day, Grade.clear, AttemptFormat.write,
            item: item, due: false),
      ];
      expect(checksAskedByDay(log, {item.id: item}), isEmpty);
      // A right check, and on a later day a miss that returns the item to Learning, count.
      final right = _att(first.day, Grade.clear, first.format!, item: item);
      final afterRight = masteryFromAttempts(item, [...log, right]);
      expect(afterRight.checks, 1);
      final second = nextCheck(afterRight, item)!;
      final miss = _att(second.day, Grade.wrong, second.format!, item: item);
      expect(checksAskedByDay([...log, right, miss], {item.id: item}),
          {first.day: 1, second.day: 1});
      // The from day drops the days before it.
      expect(
          checksAskedByDay([...log, right, miss], {item.id: item},
              fromDay: second.day),
          {second.day: 1});
    });

    test('no day holds more than 3 checks across many items', () {
      final states = <String, MasteryState>{};
      final items = <String, ItemDefLike>{};
      for (var i = 0; i < 150; i++) {
        final id = 'item.$i';
        final item = _Item(id, formats: _all);
        items[id] = item;
        // Items leave Learning on a handful of days, so their checks crowd.
        final from = i % 4;
        var s = masteryFromAttempts(item, _learn(item, from: from));
        if (id.endsWith('3')) s = _answerChecks(s, item, count: 1);
        states[id] = s;
      }
      final days = checkDays(states, items);
      expect(days, hasLength(150));
      final load = <int, int>{};
      for (final d in days.values) {
        load[d] = (load[d] ?? 0) + 1;
      }
      expect(load.values.every((n) => n <= kChecksPerDay), isTrue);
      expect(load.values.reduce((a, b) => a > b ? a : b), kChecksPerDay);
      for (final e in days.entries) {
        expect(
            e.value,
            greaterThanOrEqualTo(
                nextCheck(states[e.key]!, items[e.key]!)!.day));
      }
    });
  });

  group('the fold on the scheduled days (End state 3)', () {
    test('3 right checks make the item Mastered', () {
      final s = _answerChecks(masteryFromAttempts(word, _learn(word)), word);
      expect(s.status, MasteryStatus.mastered);
      expect(s.checks, kChecksToMaster);
      expect(nextCheck(s, word), isNull, reason: 'FSRS spaces it now');
    });

    test('a miss before Mastered returns the item to Learning from zero', () {
      var s = _answerChecks(masteryFromAttempts(word, _learn(word)), word,
          count: 2);
      final third = nextCheck(s, word)!;
      s = masteryAfter(s, _att(third.day, Grade.wrong, third.format!), word);
      expect(s.status, MasteryStatus.learning);
      expect(s.checks, 0);
      expect(s.ticksByFormat, isEmpty);
      expect(nextCheck(s, word), isNull);
      // Learning again gives new check days, seeded from the new day it left Learning.
      final relearned = _learn(word, from: third.day + 1);
      for (final a in relearned) {
        s = masteryAfter(s, a, word);
      }
      expect(s.leftLearningOn, third.day + 3);
      expect(nextCheck(s, word)!.day,
          third.day + 3 + checkOffset(word.id, third.day + 3, 0));
    });

    test('a miss after Mastered resets the checks to 0 and schedules again',
        () {
      var s = _answerChecks(masteryFromAttempts(word, _learn(word)), word);
      final at = s.masteredOn! + 30;
      s = masteryAfter(s, _att(at, Grade.wrong, AttemptFormat.write), word);
      expect(s.status, MasteryStatus.mastered);
      expect(s.checks, 0);
      expect(resurfacesByFsrs(s), isFalse);
      final next = nextCheck(s, word)!;
      expect(next.index, 0);
      expect(next.day, at + checkOffset(word.id, s.leftLearningOn!, 0));
      s = _answerChecks(s, word);
      expect([s.status, s.checks], [MasteryStatus.mastered, kChecksToMaster]);
      expect(resurfacesByFsrs(s), isTrue);
    });
  });

  group('FSRS spaces only Mastered items that resurface (D9)', () {
    const srs = SrsState(
        stability: 30,
        difficulty: 5,
        lastReviewDay: 40,
        dueDay: 70,
        interval: 30);

    test('only a Mastered item with all its checks resurfaces by FSRS', () {
      final waiting = masteryFromAttempts(word, _learn(word));
      final mastered = _answerChecks(waiting, word);
      expect(resurfacesByFsrs(MasteryState.initial(word.id)), isFalse);
      expect(resurfacesByFsrs(waiting), isFalse);
      expect(resurfacesByFsrs(mastered), isTrue);
    });

    test('the keep day: the check day while checks remain, else the FSRS due',
        () {
      final waiting = masteryFromAttempts(word, _learn(word));
      final mastered = _answerChecks(waiting, word);
      expect(keepDay(waiting, word, srs), nextCheck(waiting, word)!.day);
      expect(keepDay(mastered, word, srs), 70);
      expect(keepDay(mastered, word, null), isNull);
      // Learning has no keep day: FSRS no longer decides Learning.
      final learning =
          masteryFromAttempts(word, [_att(0, Grade.clear, AttemptFormat.pick)]);
      expect(keepDay(learning, word, srs), isNull);
    });
  });
}
