// The daily practice builder (plan 2026-11-30, Task 6; docs/learning-and-mastery-pathways.md,
// "Daily practice"). `buildPlan` reads the study record and the learner's goals and returns one
// local day's `DayPlan`: ordered `QueueEntry` rows in three parts. It writes nothing; the caller
// serialises the plan into the day's `DayRecord` (jp_store.dart), so the record keeps the part
// of each card ([DayRecordParts]).
//
// The parts, in the order the session shows them:
//   * New: at most [kNewPerLesson] items the learner has not practiced. With a goal, they come
//     from the goal's open small goals, nearest due date first, and an item not on a studied
//     lesson opens with a teach card, then a pick ([QueueEntry.teach]). With no goal, they come
//     from the studied lessons in lesson order (`newIntakeOrder`). With no goal and no studied
//     lesson (a new learner, or one after a reset), they come from the first lessons of the
//     course ([firstLessonsIntake], operator ruling 2026-12-06, #322): words and grammar taken
//     in turn, lowest lesson first, each opened with a teach card. Once a lesson is studied or a
//     goal supplies items, the rules above take over.
//     Given the course's lesson cut (`lessons`), every one of these sources passes one more
//     filter: an item is new only while it is on an unfinished lesson added in the recent
//     window (`kRecentLessonDays`, daily_choosing.dart; plan 2026-12-16, Task 7, D10). A goal
//     item or a first-course item outside that window waits. A foundation item
//     (`ItemDef.isFoundation`) sits on no lesson and passes the filter, so a grammar point
//     still opens after its conjugation ideas (operator ruling 2026-12-17). A build with no
//     lesson cut keeps the sources above unfiltered.
//   * Practice: items in Learning. Goal items from studied lessons first, then goal items a
//     lesson taught, with [kStudiedWordPlaces] places kept for studied words no goal uses,
//     latest lesson first. When goal items run short, studied items fill the rest, then any
//     other item in Learning. An untouched item on a studied lesson is new to Learning: it may
//     fill a place too, it counts toward the day's cap of new items, and it pauses with New.
//     With the lesson cut, it must also pass the recent-lesson filter New passes, which a
//     foundation item passes too.
//     In New and Practice, a goal's merged-away word gives its place to its partner, the word
//     it joined (`mergedWordsOf`, lesson_builder.dart), when the lesson cut is given.
//   * Keep: today's surprise checks, at most [kChecksPerDay] (check_scheduler.dart), and about
//     1 day in [kResurfaceEvery] one Mastered item that FSRS says is due ([resurfacesByFsrs]).
//
// The size: [kLessonSize] items, fewer only when the pools run short. Keep fills first, so it
// keeps its places when space is short; New comes next; Practice takes what is left, so
// Practice shrinks before Keep does. New pauses when:
//   * two or more days were missed (return mode, the Welcome back plan, D9);
//   * Keep and Practice already pass the target, about 15 minutes ([kTargetSeconds]);
//   * the day's cap of new items is spent: [kNewPerDay], or [kNewPerDayFinished] when the
//     previous day's practice was answered to its end. The cap counts every item first answered
//     today, extra practice included, and at most [kTeachPerDay] of them may be new to the
//     learner (not on a studied lesson).
//
// Extra practice (`extra: true`): New and Practice only, never a surprise check, and each entry
// lists only the formats the item has not earned a credit in today ([QueueEntry.formats]): a
// format earns once a day. Its new items count toward the same daily cap.
//
// 🚨 A SURPRISE CHECK DAY IS NEVER SHOWN. A Keep entry is marked [QueueEntry.check] for the
// session's own use; no screen may name it as a check or give its date.
//
// 🚨 NOTHING HERE RESETS AN ITEM. A break changes what the plan asks, never an item's state.

import 'dart:convert';

import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/lessons/daily_choosing.dart';
import '/quiet_room/lessons/lesson_builder.dart' show mergedWordsOf;
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet;
import '/quiet_room/report_caught.dart';
import 'attempt.dart';
import 'check_scheduler.dart';
import 'fsrs.dart';
import 'item_catalog.dart';
import 'jp_event.dart' show JpEventKind;
import 'jp_store.dart';
import 'local_day.dart';
import 'mastery_rule.dart';
import 'scheduler.dart';
import 'studied.dart';

/// The daily target and ceiling, in seconds. New pauses once Keep and Practice pass the
/// target; the session stops before an entry that would pass the ceiling.
const int kTargetSeconds = 15 * 60;
const int kCeilingSeconds = 20 * 60;

/// The estimated seconds per answer by kind, verdict included (A2). A teach card doubles its
/// item's cost: the teach card, then the pick.
const Map<ItemKind, int> kCostSeconds = {
  ItemKind.word: 10,
  ItemKind.conjugation: 12,
  ItemKind.pair: 15,
  ItemKind.tableRow: 15,
  ItemKind.grammar: 25,
  ItemKind.particle: 25,
};

/// The items in one daily practice (Daily practice rule 1).
const int kLessonSize = 10;

/// The most New items in one daily practice.
const int kNewPerLesson = 2;

/// New items a day, and the cap when the previous day's practice was answered to its end
/// (Learning rule 9). Both kinds of new count: new to the learner and new to Learning.
const int kNewPerDay = 8;
const int kNewPerDayFinished = 12;

/// The most items new to the learner (not on a studied lesson) a day (Daily practice rule 5).
const int kTeachPerDay = 2;

/// Practice places kept for studied words no goal uses (Daily practice rule 4).
const int kStudiedWordPlaces = 2;

/// A Mastered item resurfaces about 1 day in this many.
const int kResurfaceEvery = 3;

/// Missed days that make the Welcome back plan, with New paused (D9).
const int kReturnModeDaysMissed = 2;

/// Level-0 items (particles, forms, pairs, table rows) first in the intake order.
const int kFoundationNewPerDay = 2;

/// The numbers one daily practice is built with. Tests and the simulator pass smaller ones.
class PlanBudget {
  const PlanBudget({
    this.targetSeconds = kTargetSeconds,
    this.ceilingSeconds = kCeilingSeconds,
    this.costSeconds = kCostSeconds,
    this.lessonSize = kLessonSize,
    this.newPerDay = kNewPerDay,
    this.newPerDayFinished = kNewPerDayFinished,
  });

  static const PlanBudget standard = PlanBudget();

  final int targetSeconds;
  final int ceilingSeconds;
  final Map<ItemKind, int> costSeconds;
  final int lessonSize;
  final int newPerDay;
  final int newPerDayFinished;

  int costOf(ItemKind kind) => costSeconds[kind] ?? 15;
}

/// The parts of the daily practice, in display order. `newItems` because `new` is a keyword.
enum PlanSection {
  newItems,
  practice,
  keep;

  /// The part named [name]. A plan stored before the daily practice names the old sections:
  /// `'keepSharp'` reads as Keep, `'newItems'` as New, and every other old section name as
  /// Practice. Any other name reads as Practice too, so a stored plan never throws.
  static PlanSection fromName(Object? name) => switch (name) {
        'newItems' => newItems,
        'keep' || 'keepSharp' => keep,
        _ => practice,
      };

  /// The old section name a Phase 0 build decodes this part as, with `values.byName`: Practice
  /// writes as `'due'` and Keep as `'keepSharp'`. [fromName] reads each back as this part.
  String get legacyName => switch (this) {
        newItems => 'newItems',
        practice => 'due',
        keep => 'keepSharp',
      };
}

/// Why New is empty today.
enum NewSkip {
  none,
  daysMissed,
  targetSpent,
  capReached;

  /// The reason named [name]; a name this build does not know reads as [none].
  static NewSkip fromName(Object? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => none);

  /// The reason a Phase 0 build decodes this one as, with `values.byName`. Phase 0 has no
  /// [capReached]: it writes as targetSpent, the other reason New paused for the day.
  String get legacyName => this == capReached ? targetSpent.name : name;
}

/// One row of the practice: one item, asked once (unless re-asked or requeued).
class QueueEntry {
  const QueueEntry({
    required this.itemId,
    required this.kind,
    required this.section,
    required this.costSeconds,
    required this.wasDue,
    this.teach = false,
    this.fresh = false,
    this.check = false,
    this.formats = const [],
    this.lesson,
    this.requeued = false,
    this.reask = false,
    this.secondTry = false,
  });

  final String itemId;
  final ItemKind kind;
  final PlanSection section;
  final int costSeconds;

  /// Whether an answer on this entry is written as due. Every planned entry is: a New entry is
  /// the item's introduction, a Practice entry is its turn, and a Keep entry is its surprise
  /// check or its resurfacing. A same-session re-ask is not, and neither is an entry on its
  /// second try ([DayPlan.asSecondTry]), so neither is ever a check.
  final bool wasDue;

  /// The item is new to the learner (not on a studied lesson): a teach card opens it, then a
  /// pick. The teach card earns nothing.
  final bool teach;

  /// The item had no answer when the practice was built: it counts toward the day's new cap.
  final bool fresh;

  /// A surprise check. Never shown as one, and never with a date.
  final bool check;

  /// The formats this entry may ask, in [AttemptFormat] order; empty asks any. A New entry
  /// asks a pick, a check asks its seeded format, and extra practice asks only the formats
  /// the item has not earned today.
  final List<AttemptFormat> formats;
  final int? lesson;

  /// Moved to the end of its part once after an unscored answer. Set on the entry that was
  /// skipped, never on a copy of it: [DayPlan.afterWrong] clears it on the re-ask.
  final bool requeued;

  /// A same-session re-ask of a wrong answer, at the end of its part.
  final bool reask;

  /// The entry is on its second try after a first wrong ([DayPlan.asSecondTry]). The mark is
  /// stored, so a relaunch or an unscored move asks it as the second try again: a right answer
  /// earns nothing and a wrong adds no return. It is its own flag because a Phase 0 build stored
  /// a not-due entry that was no re-ask (an entry of its `'keepSharp'` section), and that
  /// entry is a first try.
  final bool secondTry;

  /// The attempt source an answer on this entry is written with.
  Source get source => Source.review;

  QueueEntry copyWith(
          {PlanSection? section,
          bool? wasDue,
          bool? teach,
          bool? check,
          bool? requeued,
          bool? reask,
          bool? secondTry,
          List<AttemptFormat>? formats}) =>
      QueueEntry(
        itemId: itemId,
        kind: kind,
        section: section ?? this.section,
        costSeconds: costSeconds,
        wasDue: wasDue ?? this.wasDue,
        teach: teach ?? this.teach,
        fresh: fresh,
        check: check ?? this.check,
        formats: formats ?? this.formats,
        lesson: lesson,
        requeued: requeued ?? this.requeued,
        reask: reask ?? this.reask,
        secondTry: secondTry ?? this.secondTry,
      );

  /// The part writes twice: `part` holds it, and `section` holds the old section name a
  /// Phase 0 build decodes ([PlanSection.legacyName]), because sync hands this plan to such a
  /// build unchanged (operator ruling, 2026-12-02).
  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'kind': kind.name,
        'part': section.name,
        'section': section.legacyName,
        'costSeconds': costSeconds,
        'wasDue': wasDue,
        'teach': teach,
        'fresh': fresh,
        'check': check,
        'formats': [for (final f in formats) f.name],
        'lesson': lesson,
        'requeued': requeued,
        'reask': reask,
        'secondTry': secondTry,
      };

  /// Reads [toJson]'s form, `part` first, and an entry with no `part`: its section reads as
  /// its part ([PlanSection.fromName]), a missing flag reads false, and a format name this
  /// build does not know is left out.
  factory QueueEntry.fromJson(Map<String, dynamic> j) => QueueEntry(
        itemId: j['itemId'] as String,
        kind: ItemKind.values.byName(j['kind'] as String),
        section: PlanSection.fromName(j['part'] ?? j['section']),
        costSeconds: j['costSeconds'] as int,
        wasDue: j['wasDue'] as bool,
        teach: (j['teach'] as bool?) ?? false,
        fresh: (j['fresh'] as bool?) ?? false,
        check: (j['check'] as bool?) ?? false,
        formats: [
          for (final name in (j['formats'] as List? ?? const []))
            for (final f in AttemptFormat.values)
              if (f.name == name) f
        ],
        lesson: j['lesson'] as int?,
        requeued: (j['requeued'] as bool?) ?? false,
        reask: (j['reask'] as bool?) ?? false,
        secondTry: (j['secondTry'] as bool?) ?? false,
      );

  @override
  bool operator ==(Object other) {
    if (other is! QueueEntry) return false;
    if (other.formats.length != formats.length) return false;
    for (var i = 0; i < formats.length; i++) {
      if (other.formats[i] != formats[i]) return false;
    }
    return other.itemId == itemId &&
        other.kind == kind &&
        other.section == section &&
        other.costSeconds == costSeconds &&
        other.wasDue == wasDue &&
        other.teach == teach &&
        other.fresh == fresh &&
        other.check == check &&
        other.lesson == lesson &&
        other.requeued == requeued &&
        other.reask == reask &&
        other.secondTry == secondTry;
  }

  @override
  int get hashCode => Object.hash(
      itemId,
      kind,
      section,
      costSeconds,
      wasDue,
      teach,
      fresh,
      check,
      Object.hashAll(formats),
      lesson,
      requeued,
      reask,
      secondTry);

  @override
  String toString() => 'QueueEntry($itemId ${section.name}'
      '${teach ? ' teach' : ''}${reask ? ' reask' : ''}'
      '${secondTry ? ' secondTry' : ''})';
}

/// The Phase 0 gate factor and repair slot, written only as placeholders a Phase 0 build
/// requires ([DayPlan.toJson]). This build plans by neither.
const double _kLegacyGateFactor = 1.5;
const int _kLegacyRepairSlotSeconds = 90;

/// One local day's practice, or one extra practice.
class DayPlan {
  const DayPlan({
    required this.day,
    required this.builtAtUtc,
    required this.entries,
    required this.daysMissed,
    required this.targetSeconds,
    required this.ceilingSeconds,
    required this.newSkip,
    this.newCap = kNewPerDay,
    this.extra = false,
    this.stretchOffer = false,
    this.stretchEntries = const [],
    this.catchUpOffer = false,
    this.catchUpEntries = const [],
  });

  final int day;
  final DateTime builtAtUtc;

  /// The session's rows, in order.
  final List<QueueEntry> entries;
  final int daysMissed;
  final int targetSeconds;
  final int ceilingSeconds;
  final NewSkip newSkip;

  /// The day's cap of new items this plan was built under.
  final int newCap;

  /// Extra practice: New and Practice only, no surprise check.
  final bool extra;

  /// The old end card's offers. The daily practice never makes one: extra practice replaces
  /// them (plan 2026-11-30, Task 11 shows it). Kept so a stored plan and the session still
  /// read them.
  final bool stretchOffer;
  final List<QueueEntry> stretchEntries;
  final bool catchUpOffer;
  final List<QueueEntry> catchUpEntries;

  bool get returnMode => daysMissed >= kReturnModeDaysMissed;

  /// The estimated cost of the planned entries.
  int get plannedSeconds => entries.fold(0, (sum, e) => sum + e.costSeconds);

  List<QueueEntry> section(PlanSection s) => [
        for (final e in entries)
          if (e.section == s) e
      ];

  /// The part of each entry, in order.
  List<PlanSection> get parts => [for (final e in entries) e.section];

  /// Entries per part, for the Today screen's counts.
  Map<PlanSection, int> get counts => {
        for (final s in PlanSection.values) s: section(s).length,
      };

  DayPlan _withEntries(List<QueueEntry> next) => DayPlan(
        day: day,
        builtAtUtc: builtAtUtc,
        entries: List.unmodifiable(next),
        daysMissed: daysMissed,
        targetSeconds: targetSeconds,
        ceilingSeconds: ceilingSeconds,
        newSkip: newSkip,
        newCap: newCap,
        extra: extra,
        stretchOffer: stretchOffer,
        stretchEntries: stretchEntries,
        catchUpOffer: catchUpOffer,
        catchUpEntries: catchUpEntries,
      );

  /// The index after the last entry of [section] in [list], or [from] when none sits at or
  /// after it.
  static int _sectionEnd(List<QueueEntry> list, PlanSection section, int from) {
    final last = list.lastIndexWhere((e) => e.section == section);
    return last < from ? from : last + 1;
  }

  /// The plan after the entry at [index] was answered unscored: the entry moves to the end of
  /// its part, after any re-ask there, once. An entry already requeued stays where it is.
  /// [formats], when given, replaces the moved entry's formats: a say card that could not be
  /// scored comes back in another format the same day (plan 2026-11-30, Task 9,
  /// [formatsAfterUnscoredSay]).
  DayPlan afterUnscored(int index, {List<AttemptFormat>? formats}) {
    final entry = entries[index];
    if (entry.requeued) return this;
    final next = [...entries]..removeAt(index);
    next.insert(_sectionEnd(next, entry.section, index),
        entry.copyWith(requeued: true, formats: formats));
    return _withEntries(next);
  }

  /// The plan after the entry at [index] was answered wrong: a re-ask of the item goes to the
  /// end of the part it was answered in, after every entry and re-ask already there. The
  /// re-ask is not due and not a check, so it is never a surprise check. It opens with no
  /// teach card: the teach card opens an item once. An item returns at most [maxReturns]
  /// times in one plan: once the plan holds that many re-asks of it, a wrong adds none. The
  /// default 1 means a re-ask is not re-asked again; the Review session passes
  /// `kMaxReturns` (2, Learning rule 5, plan 2026-11-30 Task 8). The re-ask starts
  /// unrequeued: `requeued` means the entry itself was skipped once.
  DayPlan afterWrong(int index, {int maxReturns = 1}) {
    final entry = entries[index];
    final returns =
        entries.where((e) => e.reask && e.itemId == entry.itemId).length;
    if (returns >= maxReturns) return this;
    final next = [...entries]..insert(
        _sectionEnd(entries, entry.section, index + 1),
        entry.copyWith(
            wasDue: false,
            teach: false,
            check: false,
            requeued: false,
            reask: true,
            secondTry: false));
    return _withEntries(next);
  }

  /// The plan after the entry at [index] got a second try: the entry is no longer due, a
  /// check or a teach entry, and it carries [QueueEntry.secondTry]. Its first try already
  /// wrote the due attempt, so a relaunch or an unscored move asks it again as the second try,
  /// not due, and never writes the check twice.
  DayPlan asSecondTry(int index) {
    final next = [...entries];
    next[index] = entries[index]
        .copyWith(wasDue: false, check: false, teach: false, secondTry: true);
    return _withEntries(next);
  }

  /// Also writes the fields a Phase 0 build's `DayPlan.fromJson` requires, because sync hands
  /// this plan to such a build unchanged (operator ruling, 2026-12-02): `newSkip` holds the
  /// reason it knows ([NewSkip.legacyName]) and `newSkipReason` this build's, and
  /// backlogSeconds, gateSeconds, repairSlotSeconds, keepSharpRan and dueLeft hold placeholders
  /// this build never reads. A zero backlog under the gate reads as a held gate there.
  Map<String, dynamic> toJson() => {
        'day': day,
        'builtAtUtc': builtAtUtc.toUtc().toIso8601String(),
        'entries': [for (final e in entries) e.toJson()],
        'daysMissed': daysMissed,
        'targetSeconds': targetSeconds,
        'ceilingSeconds': ceilingSeconds,
        'newSkipReason': newSkip.name,
        'newSkip': newSkip.legacyName,
        'backlogSeconds': 0,
        'gateSeconds': (targetSeconds * _kLegacyGateFactor).round(),
        'repairSlotSeconds': _kLegacyRepairSlotSeconds,
        'keepSharpRan': false,
        'dueLeft': 0,
        'newCap': newCap,
        'extra': extra,
        'stretchOffer': stretchOffer,
        'stretchEntries': [for (final e in stretchEntries) e.toJson()],
        'catchUpOffer': catchUpOffer,
        'catchUpEntries': [for (final e in catchUpEntries) e.toJson()],
      };

  static List<QueueEntry> _entries(Object? list) => [
        for (final e in (list as List? ?? const []))
          QueueEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];

  /// Reads [toJson]'s form, `newSkipReason` before `newSkip`. A plan stored before daily
  /// practice reads too: its sections read as parts, its old fields are ignored, and a missing
  /// new field takes its default.
  factory DayPlan.fromJson(Map<String, dynamic> j) => DayPlan(
        day: j['day'] as int,
        builtAtUtc: DateTime.parse(j['builtAtUtc'] as String).toUtc(),
        entries: List.unmodifiable(_entries(j['entries'])),
        daysMissed: j['daysMissed'] as int,
        targetSeconds: j['targetSeconds'] as int,
        ceilingSeconds: j['ceilingSeconds'] as int,
        newSkip: NewSkip.fromName(j['newSkipReason'] ?? j['newSkip']),
        newCap: (j['newCap'] as int?) ?? kNewPerDay,
        extra: (j['extra'] as bool?) ?? false,
        stretchOffer: (j['stretchOffer'] as bool?) ?? false,
        stretchEntries: _entries(j['stretchEntries']),
        catchUpOffer: (j['catchUpOffer'] as bool?) ?? false,
        catchUpEntries: _entries(j['catchUpEntries']),
      );

  /// The JSON a `DayRecord.plan` holds.
  String encode() => json.encode(toJson());

  static DayPlan decode(String plan) =>
      DayPlan.fromJson(json.decode(plan) as Map<String, dynamic>);
}

/// The part of each card a `DayRecord` holds, through its stored plan.
extension DayRecordParts on DayRecord {
  /// The part of each entry of the stored plan, in order. A plan that does not decode is
  /// reported and reads as no parts (S4).
  List<PlanSection> get parts {
    try {
      return DayPlan.decode(plan).parts;
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while reading the parts of day $day');
      return const [];
    }
  }

  /// Whether the stored plan was answered to its end: every entry, re-asks included.
  bool get finished {
    try {
      final p = DayPlan.decode(plan);
      return completed && position >= p.entries.length;
    } on Object catch (e, s) {
      reportCaught(e, s, reason: 'while reading the plan of day $day');
      return false;
    }
  }
}

/// The next new items in intake order: up to [kFoundationNewPerDay] foundation items first
/// (`ItemDef.isFoundation`, in catalog order), then lessons in ascending order, each lesson's
/// words before its grammar points and the particles it teaches, and each grammar point after
/// the conjugation ideas it uses; then the rest of the foundation items. [introduced] holds
/// every item to leave out. Returns at most [limit] items.
List<ItemDef> newIntakeOrder(
    ItemCatalog catalog, Set<String> introduced, int limit) {
  final taken = {...introduced};
  final out = <ItemDef>[];
  bool add(ItemDef item) {
    if (out.length >= limit || taken.contains(item.id)) return false;
    taken.add(item.id);
    out.add(item);
    return true;
  }

  final foundations = [
    for (final i in catalog.items)
      if (i.isFoundation && !taken.contains(i.id)) i
  ];
  for (final f in foundations.take(kFoundationNewPerDay)) {
    add(f);
  }

  final lessons = <int>{
    for (final i in catalog.items)
      if (i.lesson != null) i.lesson!
  }.toList()
    ..sort();
  for (final lesson in lessons) {
    if (out.length >= limit) break;
    final ofLesson = [
      for (final i in catalog.items)
        if (i.lesson == lesson) i
    ];
    for (final w in ofLesson.where((i) => i.kind == ItemKind.word)) {
      add(w);
    }
    for (final g in ofLesson.where((i) => i.kind != ItemKind.word)) {
      if (out.length >= limit) break;
      for (final p in g.prereqs) {
        final pre = catalog.byId(p);
        if (pre != null) add(pre);
      }
      // A point waits for a day with room after its forms.
      if (g.prereqs.every(taken.contains)) add(g);
    }
  }
  for (final f in foundations) {
    add(f);
  }
  return out;
}

/// The first new items for a learner with no goal and no studied lesson (operator ruling
/// 2026-12-06, #322): words and grammar from the first lessons of the course, taken in turn, a
/// word then a grammar point or particle, so the day is not all words. Each kind runs in the
/// catalog's lesson order, lowest lesson first, catalog order within a lesson; words and grammar
/// count their lessons apart, as the Studied sheets do. Only items with a lesson join: the
/// lesson-free foundation items stay out. [leaveOut] holds every item to leave out. Returns at
/// most [limit] items. None of them is on a studied lesson, so each opens with a teach card,
/// under the day's teach cap ([kTeachPerDay]).
List<ItemDef> firstLessonsIntake(
    ItemCatalog catalog, Set<String> leaveOut, int limit) {
  List<ItemDef> byLesson(bool Function(ItemDef) keep) {
    final list = [
      for (final i in catalog.items)
        if (i.lesson != null &&
            !i.isFoundation &&
            keep(i) &&
            !leaveOut.contains(i.id))
          i
    ];
    _stableSort(list, (a, b) => a.lesson!.compareTo(b.lesson!));
    return list;
  }

  final words = byLesson((i) => i.kind == ItemKind.word);
  final grammar = byLesson((i) => i.kind != ItemKind.word);
  final out = <ItemDef>[];
  for (var n = 0;
      out.length < limit && (n < words.length || n < grammar.length);
      n++) {
    if (n < words.length) out.add(words[n]);
    if (out.length < limit && n < grammar.length) out.add(grammar[n]);
  }
  return out;
}

/// Whether [catalog] holds no item the daily practice can ask: an empty course.
bool courseIsEmpty(ItemCatalog catalog) =>
    !catalog.items.any((i) => i.scoredProbes.isNotEmpty);

/// Whether a Mastered item resurfaces on [day]: about 1 day in [kResurfaceEvery], seeded by
/// the day so every device agrees.
bool resurfaceDay(int day) =>
    checkSeed('resurface', day, 'keep') % kResurfaceEvery == 0;

/// The formats [item] has not earned a credit in on [day], in [AttemptFormat] order.
List<AttemptFormat> formatsNotEarned(
    ItemDef item, MasteryState? state, int day) {
  final earned = {
    for (final c in state?.credits ?? const <ClearRef>[])
      if (c.day == day) c.format
  };
  return [
    for (final f in AttemptFormat.values)
      if (item.formats.contains(f) && !earned.contains(f)) f
  ];
}

/// The formats [entry] of [item] asks after its say card went unscored (plan 2026-11-30,
/// Task 9): a failed Azure call, a failed sign-in or silence earns nothing and is no miss, so
/// the item comes back the same day in another format. That is the entry's own formats
/// without say, else every format the item has without say, in [AttemptFormat] order. A
/// surprise check takes write when the item has it, so the check stays a production check.
/// Null when the item has no other format: the entry comes back as it was.
List<AttemptFormat>? formatsAfterUnscoredSay(ItemDef item, QueueEntry entry) {
  if (entry.check && item.formats.contains(AttemptFormat.write)) {
    return const [AttemptFormat.write];
  }
  List<AttemptFormat> without(Iterable<AttemptFormat> fs) => [
        for (final f in AttemptFormat.values)
          if (f != AttemptFormat.say && fs.contains(f)) f
      ];
  final own = without(entry.formats);
  if (own.isNotEmpty) return own;
  final any = without(item.formats);
  return any.isEmpty ? null : any;
}

/// Builds [day]'s daily practice from the record and [goals] (see the file comment), or with
/// [extra] an extra practice. [day] defaults to [clock]'s today. [daysMissed] is the number of
/// local days with no session since the last one; two or more pauses New (D9). [lessons] is
/// the course cut into lessons (lesson_builder.dart): given, New and the untouched items of
/// Practice come only from the unfinished lessons added in the recent window
/// ([LessonStanding.newItemScope]), apart from the lesson-free foundation items, which pass.
/// Null keeps the New sources unfiltered. Given, a goal's merged-away word also gives its
/// place to its partner ([mergedWordsOf]).
Future<DayPlan> buildPlan({
  int? day,
  PlanBudget budget = PlanBudget.standard,
  int daysMissed = 0,
  required JpStore store,
  required ItemCatalog catalog,
  GoalSnapshot goals = GoalSnapshot.empty,
  bool extra = false,
  Clock clock = const SystemClock(),
  Scheduler scheduler = const FsrsScheduler(),
  List<LessonSheet>? lessons,
}) async {
  final today = day ?? clock.today();
  final returnMode = daysMissed >= kReturnModeDaysMissed;
  final states = await store.allMastery();
  final srs = await store.allSrs();
  final attempts = canonicalAttempts(await store.attempts());
  final studiedSet = await studiedLessons(store);
  final met = metItems(catalog.items, studiedSet);
  final items = <String, ItemDef>{for (final i in catalog.items) i.id: i};

  MasteryStatus statusOf(String id) => states[id]?.status ?? MasteryStatus.neu;
  bool untouched(String id) => statusOf(id) == MasteryStatus.neu;
  bool learning(String id) => statusOf(id) == MasteryStatus.learning;
  bool askable(String id) => items[id]?.scoredProbes.isNotEmpty ?? false;

  // The items that may be new today: those of the unfinished lessons added in the recent
  // window (D10). Null, with no lesson cut, lets every item through. A foundation item
  // (`ItemDef.isFoundation`) sits on no lesson, so the filter lets it through too, and a
  // grammar point still opens after its conjugation ideas (operator ruling 2026-12-17).
  final Set<String>? newScope = lessons == null
      ? null
      : LessonStanding.fromRecord(
          lessons,
          studiedEvents: await store.eventsOfKind(JpEventKind.studied),
          attempts: attempts,
          done: await store.lessonsDone(),
        ).newItemScope(today);
  bool mayBeNew(String id) =>
      newScope == null ||
      newScope.contains(id) ||
      (items[id]?.isFoundation ?? false);

  // The day's new items so far: each item's first answer, and whether it was on a sheet. A
  // later build's grade, source or template (D3) moves nothing, so it is no first answer.
  final firstDay = <String, int>{};
  for (final a in attempts) {
    if (a.hasUnknownValue) continue;
    firstDay.putIfAbsent(a.itemId, () => a.localDay);
  }
  final newToday = [
    for (final e in firstDay.entries)
      if (e.value == today) e.key
  ];
  final teachToday = newToday.where((id) => !met.contains(id)).length;
  final yesterday = await store.day(today - 1);
  final cap = yesterday != null && yesterday.finished
      ? budget.newPerDayFinished
      : budget.newPerDay;
  var newLeft = cap - newToday.length;
  var teachLeft = kTeachPerDay - teachToday;

  List<AttemptFormat> formatsFor(ItemDef item) =>
      extra ? formatsNotEarned(item, states[item.id], today) : const [];
  // Extra practice asks only formats not earned today, so an item with none left is out.
  bool fits(ItemDef item) => !extra || formatsFor(item).isNotEmpty;

  QueueEntry entryFor(ItemDef item, PlanSection section,
          {bool teach = false,
          bool check = false,
          List<AttemptFormat>? formats}) =>
      QueueEntry(
        itemId: item.id,
        kind: item.kind,
        section: section,
        costSeconds: budget.costOf(item.kind) * (teach ? 2 : 1),
        wasDue: true,
        teach: teach,
        fresh: untouched(item.id),
        check: check,
        formats: formats ?? formatsFor(item),
        lesson: item.lesson,
      );

  final planned = <String>{};

  // Keep: today's surprise checks (capped per day by the scheduler), then a resurfacing
  // Mastered item about 1 day in 3. Extra practice has none. A check already answered today
  // keeps its place, so a second build of today adds none past the cap.
  final keep = <QueueEntry>[];
  if (!extra) {
    final days = checkDays(states, items,
        fromDay: today,
        asked: checksAskedByDay(attempts, items, fromDay: today));
    final ids = [
      for (final e in days.entries)
        if (e.value == today && askable(e.key)) e.key
    ]..sort();
    for (final id in ids) {
      final item = items[id]!;
      final next = nextCheck(states[id]!, item);
      keep.add(entryFor(item, PlanSection.keep,
          check: true,
          formats: next?.format == null ? const [] : [next!.format!]));
    }
    if (resurfaceDay(today)) {
      final due = [
        for (final s in states.values)
          if (resurfacesByFsrs(s) &&
              askable(s.itemId) &&
              (srs[s.itemId]?.dueDay ?? today + 1) <= today)
            s.itemId
      ]..sort((a, b) {
          final byDay = srs[a]!.dueDay.compareTo(srs[b]!.dueDay);
          return byDay != 0 ? byDay : a.compareTo(b);
        });
      if (due.isNotEmpty)
        keep.add(entryFor(items[due.first]!, PlanSection.keep));
    }
  }
  final keepTaken = keep.take(budget.lessonSize).toList();
  planned.addAll(keepTaken.map((e) => e.itemId));

  // The open goals' items, nearest due date first. A closed small goal (paused, dropped,
  // locked or done) uses none, so its studied items stay in the studied pool. A merged-away
  // word gives its place to its partner, the word whose state the skill reads
  // (`goalItemState`, goal_model.dart), each partner once. With no lesson cut there is no
  // pair, so each id stands for itself.
  final merged = mergedWordsOf(lessons);
  final goalIds = [
    for (final id in {for (final g in goals.goalItemIds()) merged[g] ?? g})
      if (items.containsKey(id)) id
  ];
  final hasGoals = goalIds.isNotEmpty;
  final anyGoal = goalIds.toSet();

  // Practice candidates, in tiers. An untouched item may join only when it is on a sheet and
  // may be new today.
  bool practiceable(String id) =>
      askable(id) &&
      (learning(id) || (untouched(id) && met.contains(id) && mayBeNew(id)));
  final goalTier = [
    for (final id in goalIds)
      if (met.contains(id) && practiceable(id)) id,
    for (final id in goalIds)
      if (!met.contains(id) && learning(id) && askable(id)) id,
  ];
  int latestFirst(ItemDef a, ItemDef b) {
    final byLearning =
        (learning(a.id) ? 0 : 1).compareTo(learning(b.id) ? 0 : 1);
    if (byLearning != 0) return byLearning;
    return (b.lesson ?? -1).compareTo(a.lesson ?? -1);
  }

  final studied = [
    for (final i in catalog.items)
      if (met.contains(i.id) && !anyGoal.contains(i.id) && practiceable(i.id)) i
  ];
  _stableSort(studied, latestFirst);
  final studiedWords = [
    for (final i in studied)
      if (i.kind == ItemKind.word) i.id
  ];
  final otherLearning = [
    for (final i in catalog.items)
      if (learning(i.id) && askable(i.id)) i.id
  ];

  // Practice for [room] places, under [freshLeft] new items.
  List<String> practiceFor(int room, int freshLeft) {
    final out = <String>[];
    final taken = {...planned};
    var fresh = freshLeft;
    bool take(String id) {
      if (out.length >= room || taken.contains(id)) return false;
      final item = items[id]!;
      if (!fits(item)) return false;
      if (untouched(id)) {
        if (fresh <= 0 || !mayBeNew(id)) return false;
        fresh--;
      }
      taken.add(id);
      out.add(id);
      return true;
    }

    final places = [kStudiedWordPlaces, studiedWords.length, room]
        .reduce((a, b) => a < b ? a : b);
    for (final id in goalTier) {
      if (out.length >= room - places) break;
      take(id);
    }
    var kept = 0;
    for (final id in studiedWords) {
      if (kept >= places) break;
      if (take(id)) kept++;
    }
    for (final id in [
      ...goalTier,
      for (final i in studied) i.id,
      ...otherLearning,
    ]) {
      if (out.length >= room) break;
      take(id);
    }
    return out;
  }

  final room = budget.lessonSize - keepTaken.length;
  final keepCost = keepTaken.fold<int>(0, (s, e) => s + e.costSeconds);
  // The reviews: Keep and the items already in Learning, with no new item.
  final reviews = practiceFor(room, 0);
  final reviewSeconds = keepCost +
      reviews.fold<int>(0, (s, id) => s + budget.costOf(items[id]!.kind));

  // New: paused on a return, past the target, or with the cap spent. A pause holds both kinds
  // of new, so Practice then takes no untouched item either.
  final NewSkip newSkip;
  if (returnMode) {
    newSkip = NewSkip.daysMissed;
  } else if (reviewSeconds >= budget.targetSeconds) {
    newSkip = NewSkip.targetSpent;
  } else if (newLeft <= 0) {
    newSkip = NewSkip.capReached;
  } else {
    newSkip = NewSkip.none;
  }
  final newEntries = <QueueEntry>[];
  if (newSkip == NewSkip.none && room > 0) {
    final most = [kNewPerLesson, room, newLeft].reduce((a, b) => a < b ? a : b);
    final Iterable<ItemDef> candidates;
    // Every source passes the recent-lesson filter ([mayBeNew], D10).
    if (hasGoals) {
      // The goal's open small goals, nearest due date first: items not on a sheet, taught.
      candidates = [
        for (final id in goalIds)
          if (untouched(id) && !met.contains(id) && askable(id) && mayBeNew(id))
            items[id]!
      ];
    } else if (studiedSet.isEmpty) {
      // No goal and no studied lesson: the first lessons' untouched items, words and grammar
      // in turn, each taught (#322).
      candidates = firstLessonsIntake(
          catalog,
          {
            for (final i in catalog.items)
              if (!untouched(i.id) || !askable(i.id) || !mayBeNew(i.id)) i.id
          },
          budget.lessonSize * 4);
    } else {
      // No goal: the studied lessons' untouched items, in lesson order.
      candidates = newIntakeOrder(
          catalog,
          {
            for (final i in catalog.items)
              if (!met.contains(i.id) ||
                  !untouched(i.id) ||
                  !askable(i.id) ||
                  !mayBeNew(i.id))
                i.id
          },
          budget.lessonSize * 4);
    }
    for (final item in candidates) {
      if (newEntries.length >= most) break;
      if (planned.contains(item.id) || !fits(item) || !mayBeNew(item.id)) {
        continue;
      }
      final teach = !met.contains(item.id);
      if (teach) {
        if (teachLeft <= 0) continue;
        teachLeft--;
      }
      planned.add(item.id);
      newLeft--;
      final pick = item.formats.contains(AttemptFormat.pick) &&
              (!extra || formatsFor(item).contains(AttemptFormat.pick))
          ? const [AttemptFormat.pick]
          : null;
      newEntries.add(
          entryFor(item, PlanSection.newItems, teach: teach, formats: pick));
    }
  }

  final practice = newSkip == NewSkip.none
      ? practiceFor(room - newEntries.length, newLeft)
      : reviews;

  return DayPlan(
    day: today,
    builtAtUtc: clock.now().toUtc(),
    entries: List.unmodifiable([
      ...newEntries,
      for (final id in practice) entryFor(items[id]!, PlanSection.practice),
      ...keepTaken,
    ]),
    daysMissed: daysMissed,
    targetSeconds: budget.targetSeconds,
    ceilingSeconds: budget.ceilingSeconds,
    newSkip: newSkip,
    newCap: cap,
    extra: extra,
  );
}

/// A stable sort: [list] in [compare] order, ties kept in their order.
void _stableSort<T>(List<T> list, int Function(T a, T b) compare) {
  if (list.length < 2) return;
  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  for (var i = 0; i < list.length; i++) {
    list[i] = indexed[i].$2;
  }
}
