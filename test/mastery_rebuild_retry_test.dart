// The mastery rule rebuild retries in the same app run once the course loads (plan
// 2026-11-30-learning-mastery-build, Task 31, #303).
//
// The shared store opens once per run. When its first open finds no course (signed out, or
// offline before the first load), the rebuild fails and the store opens with the old states.
// These tests prove the rebuild then runs again in the same run: when a later caller asks
// for the shared store, or when the retry wait ends, and the course has loaded by then.

import 'package:flutter/painting.dart' show ImageProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';

/// The test course, or [CourseUnavailable] while [available] is false.
class _SwitchedSource implements CourseSource {
  bool available = true;
  int reads = 0;
  final _course = const BundleCourseSource();

  @override
  Object? get owner => 'test';

  @override
  Future<String> readFile(String name) async {
    reads++;
    if (!available) {
      throw const CourseUnavailable('sign in to load your course material');
    }
    return _course.readFile(name);
  }

  @override
  ImageProvider picture(String file) => _course.picture(file);
}

const _scheduler = FsrsScheduler();

/// Polls in real time until [done] holds, up to two seconds.
Future<void> _until(Future<bool> Function() done) async {
  for (var i = 0; i < 200; i++) {
    if (await done()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  // The test course reads through the asset bundle, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  late _SwitchedSource source;
  late JpStoreMemory store;
  late List<String> reports;
  late int opens;

  Future<JpStore> openOnce() async {
    opens++;
    return store;
  }

  Future<bool> upgraded() async =>
      await store.meta(kMasteryRuleMetaKey) == kMasteryRuleVersion;

  setUp(() async {
    source = _SwitchedSource();
    LessonCatalog.useSourceForTest(source);
    reports = [];
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (e, st, {required reason, required fatal}) async => reports.add(reason);
    debugSetSharedJpStore(null);
    opens = 0;

    // A learner with one answer, so the rebuild needs the course to replay the log.
    final item = (await ItemCatalog.load()).items.first;
    final p = item.scoredProbes.first;
    store = JpStoreMemory();
    await store.recordAnswer(
        Attempt(
          itemId: item.id,
          probeId: p.id,
          template: p.template,
          production: p.production,
          selfGraded: p.selfGraded,
          atUtc: DateTime.utc(2026, 3, 2, 12),
          localDay: 0,
          grade: Grade.clear,
          rating: fsrsRatingFor(Grade.clear),
          wasDue: true,
          source: Source.review,
          sessionId: 's0',
        ),
        item: item,
        scheduler: _scheduler);
    // The answer wrote states under the current rule. Clear the flag so the store reads as
    // one an older build wrote, and the next open must rebuild it.
    await store.putMeta(kMasteryRuleMetaKey, '');

    // The course is gone (signed out, or offline before the first load).
    source.available = false;
    LessonCatalog.resetForTest();
  });

  tearDown(() {
    debugSetSharedJpStore(null);
    debugCrashRecorderOverride = null;
    debugIsWebOverride = null;
    LessonCatalog.useSourceForTest(const BundleCourseSource());
  });

  test(
      'a rebuild that failed for want of the course runs when a later caller asks for '
      'the store after the course loads, without a second open', () async {
    expect(
        await sharedJpStore(
            open: openOnce, retryAfter: (_) => const Duration(hours: 1)),
        same(store));
    expect(await upgraded(), isFalse,
        reason: 'the first open found no course, so the flag waits');
    expect(reports, ['jp store: mastery rule rebuild failed']);

    // The learner signs in and a screen loads the course.
    source.available = true;
    await ItemCatalog.load();

    expect(await sharedJpStore(open: openOnce), same(store));
    await _until(upgraded);
    expect(await upgraded(), isTrue,
        reason: 'the rebuild ran again in the same app run');
    expect(opens, 1, reason: 'the store opened once');
    expect(reports, hasLength(1),
        reason: 'the retry that worked reports nothing');
  });

  test('the retry wait ending runs the rebuild once the course can load',
      () async {
    await sharedJpStore(
        open: openOnce, retryAfter: (_) => const Duration(milliseconds: 20));
    expect(await upgraded(), isFalse);

    // Retries while the course is still gone fail quietly: the open already reported it.
    await _until(() async => source.reads >= 3);
    expect(await upgraded(), isFalse);
    expect(reports, hasLength(1),
        reason: 'a retry that still finds no course is not reported again');

    source.available = true;
    await _until(upgraded);
    expect(await upgraded(), isTrue,
        reason: 'no caller asked again, and the retry still ran');
    expect(opens, 1);

    // The retry stops once the rebuild finished.
    final reads = source.reads;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(source.reads, reads, reason: 'a finished rebuild retries no more');
  });

  test('replacing the shared store stops the retry for the old one', () async {
    await sharedJpStore(
        open: openOnce, retryAfter: (_) => const Duration(milliseconds: 20));
    expect(await upgraded(), isFalse);

    debugSetSharedJpStore(null);
    source.available = true;
    final reads = source.reads;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(source.reads, reads, reason: 'the stale retry stopped');
    expect(await upgraded(), isFalse);
  });

  test('a store whose first open rebuilt starts no retry', () async {
    source.available = true;
    await sharedJpStore(
        open: openOnce, retryAfter: (_) => const Duration(milliseconds: 20));
    expect(await upgraded(), isTrue);
    final reads = source.reads;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(source.reads, reads);
    expect(reports, isEmpty);
  });
}
