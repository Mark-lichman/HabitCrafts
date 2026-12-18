// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Daily choosing (plan 2026-12-16-lessons-and-learning-tree, Task 7, D10, D11; pathways doc,
// Daily practice rules 8 and 10).
//
// Two choices read the same standing of the lessons:
// * daily practice takes new items only from unfinished lessons added in the recent window,
//   [kRecentLessonDays] (PIN-10). Every source of New passes this filter: the studied
//   lessons, the goal items and the first-course fallback. A foundation item
//   (`ItemDef.isFoundation`) sits on no lesson, so plan_builder.dart's mayBeNew lets it
//   through apart from the scope set (operator ruling 2026-12-17). plan_builder.dart applies the
//   filter through [LessonStanding.newItemScope].
//   Its daily numbers stay as they were;
// * home shows one lesson: the oldest unfinished lesson ([LessonStanding.oldestUnfinished]).
//   The rest follow it, oldest first, for "Choose another" ([LessonStanding.unfinished]).
//
// When a lesson was added. The record holds no upload time for a sheet, so a lesson is added
// on the earlier of two days ([lessonAddedDays]):
// * the day its sheet was marked studied: the latest `studied` event that turns the sheet's
//   word lesson or grammar lesson on. A sheet marked off has no such day;
// * the day of the lesson's first lesson answer (`Source.lesson` or `Source.lessonRepeat`)
//   on any of its items: the learner took the lesson up.
// A lesson with neither was never added.
//
// Unfinished: no `lesson_done` event names the lesson (`JpStore.lessonsDone`, PIN-4).
//
// Pure, apart from [readLessonStanding], which reads the store once. The order of the
// events and the attempts does not change the result.

import '../../components/pages/quiet_room_mastery/attempt.dart';
import '../../components/pages/quiet_room_mastery/jp_event.dart';
import '../../components/pages/quiet_room_mastery/jp_store.dart';
import '../../components/pages/quiet_room_mastery/local_day.dart';
import 'lesson_model.dart';

/// The days a lesson stays a source of new items for daily practice, counted from the day it
/// was added (D10). Today is the first of them.
const int kRecentLessonDays = 14;

/// Whether a lesson added on [addedDay] is still in the recent window on [today].
bool addedRecently(int addedDay, int today) =>
    today - addedDay < kRecentLessonDays;

/// The local day each lesson of [sheets] was added, by lesson id (see the file comment). A
/// lesson never added has no entry. [studiedEvents] may hold events of other kinds: they are
/// ignored. A practice answer, and an answer with a value a later build wrote, adds nothing.
Map<String, int> lessonAddedDays(
  List<LessonSheet> sheets, {
  Iterable<JpEvent> studiedEvents = const [],
  Iterable<Attempt> attempts = const [],
}) {
  // The day each sheet number was marked studied, by the latest event per lesson and kind.
  final studiedDay = <int, int>{};
  final latest = latestBySubject([
    for (final e in studiedEvents)
      if (e.kind == JpEventKind.studied && e.body['on'] is bool) e
  ], JpEventKind.studied);
  for (final e in latest.values) {
    if (e.body['on'] != true) continue;
    final number = e.body['lesson'] as int;
    final day = localDay(e.atUtc);
    final held = studiedDay[number];
    if (held == null || day < held) studiedDay[number] = day;
  }

  // The lesson each item belongs to: its first lesson in sheet order.
  final lessonOf = <String, String>{};
  for (final s in sheets) {
    for (final l in s.lessons) {
      for (final i in l.items) {
        lessonOf.putIfAbsent(i.id, () => l.id);
      }
    }
  }

  final added = <String, int>{};
  void take(String lessonId, int day) {
    final held = added[lessonId];
    if (held == null || day < held) added[lessonId] = day;
  }

  for (final s in sheets) {
    final day = s.number == null ? null : studiedDay[s.number!];
    if (day == null) continue;
    for (final l in s.lessons) {
      take(l.id, day);
    }
  }
  for (final a in attempts) {
    if (a.hasUnknownValue) continue;
    if (a.source != Source.lesson && a.source != Source.lessonRepeat) continue;
    final lessonId = lessonOf[a.itemId];
    if (lessonId != null) take(lessonId, a.localDay);
  }
  return added;
}

/// The lessons of the course with the day each was added and which are finished.
class LessonStanding {
  LessonStanding({
    required this.sheets,
    required this.addedDays,
    required this.done,
  });

  /// [lessonAddedDays] over [studiedEvents] and [attempts], with [done] the finished
  /// lessons' ids.
  factory LessonStanding.fromRecord(
    List<LessonSheet> sheets, {
    Iterable<JpEvent> studiedEvents = const [],
    Iterable<Attempt> attempts = const [],
    Set<String> done = const {},
  }) =>
      LessonStanding(
        sheets: sheets,
        addedDays: lessonAddedDays(sheets,
            studiedEvents: studiedEvents, attempts: attempts),
        done: done,
      );

  /// The course's sheets, each cut into lessons, in sheet order.
  final List<LessonSheet> sheets;

  /// The day each lesson was added, by lesson id. A lesson never added has no entry.
  final Map<String, int> addedDays;

  /// The ids of every finished lesson.
  final Set<String> done;

  /// Every unfinished lesson, oldest first: by added day, then in sheet order. A lesson never
  /// added follows every added lesson, in sheet order.
  late final List<Lesson> unfinished = () {
    final out = <(int, Lesson)>[];
    for (final s in sheets) {
      for (final l in s.lessons) {
        if (!done.contains(l.id)) out.add((out.length, l));
      }
    }
    out.sort((a, b) {
      final da = addedDays[a.$2.id];
      final db = addedDays[b.$2.id];
      if (da != null && db != null && da != db) return da.compareTo(db);
      if (da != null && db == null) return -1;
      if (da == null && db != null) return 1;
      return a.$1.compareTo(b.$1);
    });
    return List<Lesson>.unmodifiable([for (final e in out) e.$2]);
  }();

  /// Home's one lesson: the oldest unfinished lesson, or null when every lesson is finished.
  Lesson? get oldestUnfinished => unfinished.isEmpty ? null : unfinished.first;

  /// The unfinished lessons added in the recent window on [today], in sheet order.
  List<Lesson> recentUnfinished(int today) => [
        for (final s in sheets)
          for (final l in s.lessons)
            if (!done.contains(l.id) &&
                addedDays[l.id] != null &&
                addedRecently(addedDays[l.id]!, today))
              l
      ];

  /// The ids of the lesson items daily practice may take as new on [today]: the items of the
  /// recent unfinished lessons. Foundation items sit on no lesson and pass in plan_builder.dart
  /// (mayBeNew) apart from this set, so they are not in it (operator ruling 2026-12-17).
  Set<String> newItemScope(int today) => {
        for (final l in recentUnfinished(today))
          for (final i in l.items) i.id
      };
}

/// [store]'s standing of the lessons of [sheets]: its `studied` events, its attempts and its
/// `lesson_done` events.
Future<LessonStanding> readLessonStanding(
        JpStore store, List<LessonSheet> sheets) async =>
    LessonStanding.fromRecord(
      sheets,
      studiedEvents: await store.eventsOfKind(JpEventKind.studied),
      attempts: await store.attempts(),
      done: await store.lessonsDone(),
    );
