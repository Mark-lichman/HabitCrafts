// Tests for the starter course on a new account (plan 2026-12-11-onboarding, Task 7, End
// state 3, A1, A3, #322, #327).
//
// A new account has no course manifest. Once it adds the starter course as material, the
// catalog loads the built-in words file (assets/jsons/starter_course/jp_lessons.json), the
// lesson card on home offers a first lesson that teaches the first sounds, and a right answer
// moves a sound into Learning by the rule in mastery_rule.dart, unchanged. Every app caller
// passes the course's lessons (operator ruling 2026-12-17), so daily practice offers no New
// until that first lesson is taken.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show readHomeLesson;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/materials.dart';

import 'course_fixture.dart';

/// A new account: no course manifest, nothing in Storage under it.
class _NoCourse implements CourseRemote {
  final List<String> downloads = [];

  @override
  Future<CourseManifest?> manifest() async => null;

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    downloads.add(path);
    throw StateError('a new account has no $path');
  }
}

/// The account's materials, in memory.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> list = [];

  @override
  Future<List<CourseMaterial>> materials() async => [...list];

  @override
  Future<void> add(CourseMaterial material) async {
    list.removeWhere((m) => m.id == material.id);
    list.add(material);
  }

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      Future.error(StateError('no sample $sampleId'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Materials materials;
  late AccountCourseSource source;

  setUp(() {
    materials = _Materials();
    source = AccountCourseSource(
      uid: () => 'newcomer',
      remote: (_) => _NoCourse(),
      cache: (_) async => MemoryCourseCache(),
      materials: (_) => materials,
    );
    LessonCatalog.useSourceForTest(source);
  });

  tearDown(() => LessonCatalog.useSourceForTest(const FixtureCourseSource()));

  test('the starter course asset is in the app bundle and decodes', () async {
    final doc = json.decode(await loadStarterLessons()) as Map<String, dynamic>;
    final lessons = JpLessonsDoc.fromJson(doc);
    expect(lessons.lessons, isNotEmpty);
    expect(lessons.lessons.every((l) => l.lesson < 1), isTrue,
        reason: 'the starter lessons sort before lesson 1 of any course');
  });

  test('a new account with no material has no course, and is told to pick one',
      () async {
    await expectLater(
        ItemCatalog.load(),
        throwsA(isA<CourseNoMaterial>()
            .having((e) => e.message, 'message', kPickMaterialLine)));
    expect(kPickMaterialLine, 'Pick a sample or the starter course to begin');
    expect(kPickMaterialLine, isNot(contains('connect once')));
  });

  test(
      'a new account with the starter course gets its first lesson from the lesson card '
      'on home, a right answer moves a sound into Learning, and daily practice then '
      "offers that lesson's sounds (A3, #322, operator ruling 2026-12-17)",
      () async {
    await materials
        .add(CourseMaterial.starter(addedAt: DateTime.utc(2026, 12, 11)));
    final catalog = await ItemCatalog.load();
    final starter = [
      for (final i in catalog.items)
        if (i.id.startsWith('starter_')) i
    ];
    expect(starter, isNotEmpty);
    expect(catalog.items.length, starter.length,
        reason: 'only the starter course: no grammar, no other words');
    expect(starter.every((i) => i.kind == ItemKind.word), isTrue);

    // The learner ticks no studied lesson: the start the new account takes.
    final store = JpStoreMemory();
    final now = dayStart(400).add(const Duration(hours: 9));
    await seedFromLessons(400, store, catalog,
        lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}),
        nowUtc: now.toUtc());
    // Every app caller passes the course cut into lessons (launchLessons), so daily practice
    // takes New only from a lesson the learner added: none yet.
    final lessons = await launchLessons();
    expect(lessons, isNotNull, reason: 'the starter course cuts into lessons');
    final launch = await onLaunch(now, store, catalog,
        LaunchSettings(goals: const EmptyGoalSource(), lessons: lessons));

    expect(launch.decision, LaunchDecision.today);
    expect(launch.plan!.section(PlanSection.newItems), isEmpty,
        reason: 'New waits for a first lesson');

    // The lesson card on home suggests the oldest unfinished lesson: the first row of sounds.
    final home = (await readHomeLesson(store, lessons, catalog.byId))!;
    final first = home.lesson!;
    final ids = [for (final i in first.items) i.id];
    expect(ids, isNotEmpty);
    expect(ids.every((id) => id.startsWith('starter_hira_')), isTrue,
        reason: 'the first lesson starts at the first row of sounds');
    final lowest =
        catalog.items.map((i) => i.lesson!).reduce((a, b) => a < b ? a : b);
    expect(catalog.byId(ids.first)!.lesson, lowest);

    // A right first-run answer in that lesson moves its sound into Learning.
    final item = catalog.byId(ids.first)!;
    final probe = item.scoredProbes.first;
    await store.recordAnswer(
        Attempt(
          itemId: item.id,
          probeId: probe.id,
          template: probe.template,
          production: probe.production,
          selfGraded: probe.selfGraded,
          atUtc: now.add(const Duration(minutes: 5)).toUtc(),
          localDay: 400,
          grade: Grade.clear,
          rating: fsrsRatingFor(Grade.clear),
          wasDue: true,
          source: Source.lesson,
          sessionId: 's400',
        ),
        item: item,
        scheduler: const FsrsScheduler());
    expect((await store.mastery(item.id))?.status, MasteryStatus.learning);

    // The lesson is added now, so the next day's practice offers its other sounds as New.
    final next = await onLaunch(
        now.add(const Duration(days: 1)),
        store,
        catalog,
        LaunchSettings(goals: const EmptyGoalSource(), lessons: lessons));
    final fresh = next.plan!.section(PlanSection.newItems);
    expect(fresh.every((e) => e.teach), isTrue);
    expect(fresh, isNotEmpty, reason: 'the lesson taken feeds daily practice');
    expect(fresh.every((e) => ids.contains(e.itemId)), isTrue,
        reason: '$fresh');
    expect(kMasteryRuleVersion, 'learning-mastery-3',
        reason: 'the rule in mastery_rule.dart stays as it is');
  });
}
