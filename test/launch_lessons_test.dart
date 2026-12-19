// The launch passes the course's lessons to daily practice (plan
// 2026-12-16-lessons-and-learning-tree, Task 20, operator ruling 2026-12-17 on #453, End
// state 4).
//
// `onLaunch` builds and stores today's plan with the lessons `LaunchSettings.lessons` holds,
// so the stored plan takes New only from unfinished lessons added in the recent window, the
// same rule as extra practice. A foundation item sits on no lesson, so the filter lets it
// through (operator ruling 2026-12-17). A test injects the lessons, so no case loads the
// course. Without lessons the New sources stay unfiltered, as the older relaunch cases expect.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/daily_choosing.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';

import 'jp_screen_harness.dart' show ReportCapture, kReportCaughtLibrary;

Map<String, Object?> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, Object?>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// The test course cut into lessons, as the app cuts it.
final List<LessonSheet> sheets = buildCourseSheets(
    JpLessonsDoc.fromJson(_read('test/fixtures/course/jp_lessons.json')),
    JpGrammarDoc.fromJson(_read('test/fixtures/course/jp_grammar.json')));

const int today = 500;

/// 10:00 local on [day].
DateTime atDay(int day) => dayStart(day).add(const Duration(hours: 6));

/// The ids of every scored catalog item in [lessons].
Set<String> scoredIn(Iterable<Lesson> lessons) => {
      for (final l in lessons)
        for (final i in l.items)
          if (catalog.byId(i.id)?.scoredProbes.isNotEmpty ?? false) i.id
    };

/// The item ids the plan asks as new: New entries and untouched Practice entries.
Set<String> newIds(DayPlan p) => {
      for (final e in p.entries)
        if (e.section == PlanSection.newItems || e.fresh) e.itemId
    };

/// [newIds] without the foundation items: the New that a lesson scopes. A foundation item sits
/// on no lesson, so the recent-lesson filter lets it through (operator ruling 2026-12-17).
Set<String> lessonNewIds(DayPlan p) => {
      for (final id in newIds(p))
        if (!(catalog.byId(id)?.isFoundation ?? false)) id
    };

/// The first word sheet of the test course, outside [skip], with at least [lessons] lessons
/// that each hold 3 or more scored items.
LessonSheet wordSheet({int lessons = 1, Set<int> skip = const {}}) =>
    sheets.firstWhere((s) =>
        s.number != null &&
        !skip.contains(s.number) &&
        s.lessons.where((l) => scoredIn([l]).length >= 3).length >= lessons);

/// A store seeded long ago with no seed items, whose studied sheets are [recent], marked
/// on the day before [today], and [old], marked outside the recent window. The first
/// lesson of [recent] is done.
Future<JpStoreMemory> storeWith(LessonSheet recent, LessonSheet old) async {
  final store = JpStoreMemory();
  final seeded = atDay(today - 40).toUtc().toIso8601String();
  await store.putMeta(kStudiedFlag, seeded);
  await store.putMeta(kSeedFlag, seeded);
  await recordStudiedSet(
      store, SeedLessons(wordLessons: {old.number!}, grammarLessons: const {}),
      atUtc: atDay(today - kRecentLessonDays - 5).toUtc());
  await recordStudiedSet(
      store,
      SeedLessons(
          wordLessons: {old.number!, recent.number!}, grammarLessons: const {}),
      atUtc: atDay(today - 1).toUtc());
  await store.markLessonDone(recent.lessons.first.id,
      atUtc: atDay(today - 1).toUtc());
  return store;
}

void main() {
  late LessonSheet recent;
  late LessonSheet old;

  setUp(() {
    recent = wordSheet(lessons: 2);
    old = wordSheet(skip: {recent.number!});
  });

  test(
      'a launch with lessons takes lesson New only from recent unfinished '
      'lessons, and foundation New passes', () async {
    final store = await storeWith(recent, old);
    final launch = await onLaunch(atDay(today), store, catalog,
        LaunchSettings(goals: const EmptyGoalSource(), lessons: sheets));
    expect(launch.decision, LaunchDecision.today);

    final allowed = scoredIn(recent.lessons.skip(1));
    final plan = launch.plan!;
    expect(lessonNewIds(plan), isNotEmpty, reason: '${plan.entries}');
    // Outside the recent unfinished lessons, only a foundation item may be New.
    expect(allowed.containsAll(lessonNewIds(plan)), isTrue,
        reason: 'lesson New outside the recent unfinished lessons: '
            '${lessonNewIds(plan).difference(allowed)}');
    expect(newIds(plan).intersection(scoredIn([recent.lessons.first])), isEmpty,
        reason: 'a finished lesson gives no New');
    expect(newIds(plan).intersection(scoredIn(old.lessons)), isEmpty,
        reason: 'a lesson added before the window gives no New');
    expect(newIds(plan).difference(lessonNewIds(plan)), isNotEmpty,
        reason: 'foundation items pass the filter');

    // The stored plan is the one built: a resume reads the same New.
    final stored = DayPlan.decode((await store.day(today))!.plan);
    expect(newIds(stored), newIds(plan));
  });

  test('without lessons the launch keeps the New sources unfiltered', () async {
    final store = await storeWith(recent, old);
    final launch = await onLaunch(atDay(today), store, catalog,
        const LaunchSettings(goals: EmptyGoalSource()));
    final allowed = scoredIn(recent.lessons.skip(1));
    expect(lessonNewIds(launch.plan!).difference(allowed), isNotEmpty,
        reason: 'unfiltered, a finished or old lesson still gives New');
  });

  test('the launch lessons load the course, and a failed load gives none',
      () async {
    expect(const LaunchSettings().lessons, isNull);
    final loaded = await launchLessons();
    expect(loaded, isNotNull);
    expect([for (final s in loaded!) s.id], [for (final s in sheets) s.id]);

    final capture = ReportCapture();
    final none = await launchLessons(
        () => Future<List<LessonSheet>>.error(StateError('no course')));
    final reports = capture.stop();
    expect(none, isNull);
    // S4: the failed load is reported once, and the launch builds with no lesson filter.
    expect(reports, hasLength(1));
    expect(reports.single.library, kReportCaughtLibrary);
    expect(reports.single.context.toString(),
        contains('while loading the lessons'));
  });
}
