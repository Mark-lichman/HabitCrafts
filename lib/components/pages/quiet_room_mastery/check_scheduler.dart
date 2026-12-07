// The surprise check scheduler (plan 2026-11-30, Task 4). Pure: nothing here reads the clock,
// the store or a random source, so every device that replays the same log gets the same days.
//
//   * A check day is derived, never stored (D8). Each check picks one day inside its window
//     ([kCheckWindows]: 2 to 5, 5 to 12, 12 to 21 days), counted from the step before it
//     ([MasteryState.checkFrom]). The pick is seeded from the item id, the day the item left
//     Learning and the check's index ([checkOffset]). A new Learning run gives new days.
//   * At least 2 of the 3 checks use write or say, where the item has either ([checkFormats]).
//   * At most [kChecksPerDay] checks a day (D17). An extra check moves to the next day with
//     room, never earlier ([spreadCheckDays]). A check already answered keeps its place on its
//     day ([checksAskedByDay]), so a second build of a day adds none past the cap.
//   * FSRS spaces only a Mastered item with all its checks, when it resurfaces (D9,
//     [resurfacesByFsrs], [keepDay]). It no longer decides Learning or Mastery.
//
// The rule that reads the answers stays in mastery_rule.dart: a miss before Mastered returns
// the item to Learning from zero, 3 right checks make it Mastered, and a miss after Mastered
// resets its checks to 0. This file only says when each check is asked, and in which format.
//
// 🚨 A check day is a surprise: no screen may show it (Commander's Intent, binding guardrail).
//
// 🚨 The seed is part of the replay. Changing [checkSeed] moves every waiting item's check days
// and makes two app versions disagree on the same log; check_scheduler_test.dart pins it.

import 'dart:convert';

import 'attempt.dart';
import 'mastery_rule.dart';
import 'scheduler.dart';

/// The most surprise checks one day holds (D17).
const int kChecksPerDay = 3;

/// The checks that use write or say, out of [kChecksToMaster], where the item has either.
const int kProductionChecks = 2;

/// The formats that count toward [kProductionChecks].
const Set<AttemptFormat> kProductionFormats = {
  AttemptFormat.write,
  AttemptFormat.say,
};

const int _mask32 = 0xFFFFFFFF;

/// A 32-bit hash of the item id, the day it left Learning and [salt]: FNV-1a over the UTF-8
/// bytes, then a xorshift round to spread the low bits. Only shifts, xors, small products and
/// a 32-bit mask, so the web build and the phone give the same number.
int checkSeed(String itemId, int leftLearningOn, String salt) {
  var h = 0x811C9DC5;
  for (final b in utf8.encode('$itemId|$leftLearningOn|$salt')) {
    h = (h ^ b) & _mask32;
    // h * 16777619, mod 2^32, as h * 403 + h << 24 so no product passes 2^53.
    h = (h * 403 + ((h << 24) & _mask32)) & _mask32;
  }
  h ^= (h << 13) & _mask32;
  h ^= h >> 17;
  h ^= (h << 5) & _mask32;
  return h & _mask32;
}

/// The days after the step before it that check [index] (0, 1 or 2) of [itemId] is asked:
/// one day inside its window ([kCheckWindows]), seeded from the item and the day it left
/// Learning (D8).
int checkOffset(String itemId, int leftLearningOn, int index) {
  final w = kCheckWindows[index];
  final span = w.max - w.min + 1;
  return w.min + checkSeed(itemId, leftLearningOn, 'day$index') % span;
}

/// The format of each of the item's [kChecksToMaster] checks, seeded like [checkOffset].
///
/// Where [formats] holds write or say, one seeded check may use any format the item has and
/// the other two use write or say, so at least [kProductionChecks] do. An item with neither
/// uses the formats it has. An item with no format gets none (it never leaves Learning).
List<AttemptFormat> checkFormats(
    String itemId, int leftLearningOn, Set<AttemptFormat> formats) {
  final has = [
    for (final f in AttemptFormat.values)
      if (formats.contains(f)) f
  ];
  if (has.isEmpty) return const [];
  final production = [
    for (final f in has)
      if (kProductionFormats.contains(f)) f
  ];
  AttemptFormat pickFrom(List<AttemptFormat> from, int index) =>
      from[checkSeed(itemId, leftLearningOn, 'format$index') % from.length];
  if (production.isEmpty) {
    return [for (var i = 0; i < kChecksToMaster; i++) pickFrom(has, i)];
  }
  // 3 checks, 2 kept for write or say: one seeded slot is free.
  final freeSlot = checkSeed(itemId, leftLearningOn, 'free') % kChecksToMaster;
  return [
    for (var i = 0; i < kChecksToMaster; i++)
      i == freeSlot ? pickFrom(has, i) : pickFrom(production, i)
  ];
}

/// One check an item waits for: its index (0, 1 or 2), its seeded day before the daily cap,
/// and its format. Never shown: a check date is a surprise.
class CheckDue {
  const CheckDue(
      {required this.itemId,
      required this.index,
      required this.day,
      this.format});

  final String itemId;

  /// 0 for the first check, up to [kChecksToMaster] - 1.
  final int index;

  /// The local day the seed picked, before [spreadCheckDays] applies the daily cap.
  final int day;

  /// The format the check asks in; null for an item with no format.
  final AttemptFormat? format;

  @override
  bool operator ==(Object other) =>
      other is CheckDue &&
      other.itemId == itemId &&
      other.index == index &&
      other.day == day &&
      other.format == format;

  @override
  int get hashCode => Object.hash(itemId, index, day, format);

  @override
  String toString() => 'CheckDue($itemId #$index day $day ${format?.name})';
}

/// The next check [state] waits for, or null when it waits for none: an item that is New, in
/// Learning, or Mastered with all its checks (FSRS spaces it then, [resurfacesByFsrs]).
CheckDue? nextCheck(MasteryState state, ItemDefLike item) {
  final waits = state.status == MasteryStatus.waiting ||
      state.status == MasteryStatus.mastered ||
      state.status == MasteryStatus.shaky;
  if (!waits || state.checks >= kChecksToMaster) return null;
  final left = state.leftLearningOn;
  if (left == null) return null;
  final from = state.checkFrom ?? left;
  final formats = checkFormats(item.id, left, item.formats);
  return CheckDue(
    itemId: item.id,
    index: state.checks,
    day: from + checkOffset(item.id, left, state.checks),
    format: formats.isEmpty ? null : formats[state.checks],
  );
}

/// The day each check is asked, by item id, at most [cap] a day (D17).
///
/// Checks are placed in order of their seeded day, then item id, so the result does not
/// depend on the input order. Each takes the first day on or after its seeded day, and on or
/// after [fromDay] when given, that holds fewer than [cap]. A check never moves earlier.
///
/// [asked] holds the checks already answered, by day ([checksAskedByDay]). Each one takes a
/// place on its day, so a day that answered its [cap] checks gets no more on a second build.
Map<String, int> spreadCheckDays(Iterable<CheckDue> checks,
    {int? fromDay, int cap = kChecksPerDay, Map<int, int> asked = const {}}) {
  int start(CheckDue c) => fromDay != null && c.day < fromDay ? fromDay : c.day;
  final ordered = checks.toList()
    ..sort((a, b) {
      final byDay = start(a).compareTo(start(b));
      return byDay != 0 ? byDay : a.itemId.compareTo(b.itemId);
    });
  final load = Map<int, int>.of(asked);
  final days = <String, int>{};
  for (final c in ordered) {
    var day = start(c);
    while ((load[day] ?? 0) >= cap) {
      day++;
    }
    load[day] = (load[day] ?? 0) + 1;
    days[c.itemId] = day;
  }
  return days;
}

/// The capped check day of every item in [states] that waits for a check, by item id. An
/// item missing from [items] is skipped. [asked] is passed to [spreadCheckDays].
Map<String, int> checkDays(
    Map<String, MasteryState> states, Map<String, ItemDefLike> items,
    {int? fromDay, Map<int, int> asked = const {}}) {
  final due = <CheckDue>[];
  for (final e in states.entries) {
    final item = items[e.key];
    if (item == null) continue;
    final next = nextCheck(e.value, item);
    if (next != null) due.add(next);
  }
  return spreadCheckDays(due, fromDay: fromDay, asked: asked);
}

/// The surprise checks already answered, as a count of items by local day, on or after
/// [fromDay] when given. Pure: it replays each item's attempts through [masteryAfter], so two
/// devices with the same log get the same counts.
///
/// [attempts] must be in the canonical replay order (`canonicalAttempts`). An answer is a
/// check when its item waited for one and the answer moved it: a right check, a miss that
/// returns it to Learning, or a miss after Mastered that resets its checks. An item counts
/// once a day. An item missing from [items] is skipped.
Map<int, int> checksAskedByDay(
    Iterable<Attempt> attempts, Map<String, ItemDefLike> items,
    {int? fromDay}) {
  final states = <String, MasteryState>{};
  final seen = <String>{};
  final asked = <int, int>{};
  for (final a in attempts) {
    final item = items[a.itemId];
    if (item == null) continue;
    final before = states[a.itemId] ?? MasteryState.initial(a.itemId);
    final after = masteryAfter(before, a, item);
    states[a.itemId] = after;
    final waited = (before.status == MasteryStatus.waiting ||
            before.status == MasteryStatus.mastered ||
            before.status == MasteryStatus.shaky) &&
        before.checks < kChecksToMaster;
    // A cached old-rule Shaky item folds as Mastered: that relabel alone is no check.
    final was = before.status == MasteryStatus.shaky
        ? MasteryStatus.mastered
        : before.status;
    final moved = after.status != was ||
        after.checks != before.checks ||
        after.checkFrom != before.checkFrom;
    final day = a.localDay;
    if (!waited || !moved || (fromDay != null && day < fromDay)) continue;
    if (seen.add('${a.itemId}|$day')) asked[day] = (asked[day] ?? 0) + 1;
  }
  return asked;
}

/// Whether FSRS spaces [state] (D9): a Mastered item with all its checks, which resurfaces to
/// keep it sharp. A Mastered item whose checks a miss reset waits for checks instead.
bool resurfacesByFsrs(MasteryState state) =>
    state.status == MasteryStatus.mastered && state.checks >= kChecksToMaster;

/// The day [state] next comes back past Learning, before the daily cap: its seeded check day
/// while it waits for a check, else its FSRS due day when FSRS spaces it ([resurfacesByFsrs]).
/// Null in Learning or New, and for a resurfacing item with no schedule yet.
int? keepDay(MasteryState state, ItemDefLike item, SrsState? srs) {
  final check = nextCheck(state, item);
  if (check != null) return check.day;
  if (resurfacesByFsrs(state)) return srs?.dueDay;
  return null;
}
