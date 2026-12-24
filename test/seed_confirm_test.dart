// Widget tests for the seed confirmation's Select all / Clear all toggles (operator request
// 2026-11-05, from the Phase 4 local test; plan 2026-11-02, Tasks 20 and 24, PIN-12).
//
// Beside each section heading (Vocabulary lessons, Grammar lessons) a toggle reads Select all
// unless every lesson of that section is ticked, then Clear all. Each toggle ticks or unticks
// only its own section; the ticked count follows; Confirm with no lesson ticked stays allowed
// and seeds nothing, not even the foundation items (seed.dart). The last test pins the same
// rule in the first-launch seed section of docs/japanese-lessons.md.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart'
    show kNoteCanUseIt;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed_confirm_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart'
    show kV2CanUseIt, kV2MigrationFlag, kV2ReviewNeeded, kV2SelfCheckPrefix;

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

final wordLessons = catalogLessons(catalog, ItemKind.word);
final grammarLessons = catalogLessons(catalog, ItemKind.grammar);

class Page {
  Page(this.tester, this.store);

  final WidgetTester tester;
  final JpStoreMemory store;
  int seeded = 0;

  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
  }

  /// Whether lesson [l] of section [key] (`word` or `grammar`) is ticked.
  bool ticked(String key, int l) =>
      tester.widget<QrPill>(find.byKey(ValueKey('seed-$key-$l'))).on;

  Set<int> tickedIn(String key, List<int> lessons) => {
        for (final l in lessons)
          if (ticked(key, l)) l
      };

  /// The label of section [key]'s toggle.
  String toggleLabel(String key) {
    final text = find.descendant(
        of: find.byKey(ValueKey('seed-$key-all')), matching: find.byType(Text));
    return tester.widget<Text>(text).data!;
  }

  Future<void> tapToggle(String key) async {
    final f = find.byKey(ValueKey('seed-$key-all'));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle();
  }

  Future<void> tapPill(String key, int l) async {
    final f = find.byKey(ValueKey('seed-$key-$l'));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle();
  }

  bool showsCount(int n) =>
      find.text('$n lessons ticked').evaluate().isNotEmpty;
}

/// [prefs] is what the device's `SharedPreferences` holds before the page opens.
Future<Page> pumpConfirm(WidgetTester tester,
    {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({...prefs});
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(JpGrammarData.load);
  final store = JpStoreMemory();
  final page = Page(tester, store);
  await tester.pumpWidget(MaterialApp(
    home: SeedConfirmWidget(
      store: store,
      catalog: catalog,
      clock: FixedClock(DateTime(2026, 11, 5, 10)),
      onSeeded: () => page.seeded++,
    ),
  ));
  await page.settle();
  return page;
}

void main() {
  setUpAll(holdHttpRequests);

  for (final (key, lessons, other, otherLessons) in [
    ('word', wordLessons, 'grammar', grammarLessons),
    ('grammar', grammarLessons, 'word', wordLessons),
  ]) {
    group('the $key section toggle', () {
      testWidgets(
          'Select all ticks every lesson of the section and reads Clear all; the count '
          'follows; the other section is untouched', (tester) async {
        final p = await pumpConfirm(tester);
        // Untick one first, so the toggle reads Select all whatever the defaults are.
        if (!p.ticked(key, lessons.first)) await p.tapPill(key, lessons.first);
        await p.tapPill(key, lessons.first);
        expect(p.toggleLabel(key), kSeedSelectAll);
        final otherBefore = p.tickedIn(other, otherLessons);

        await p.tapToggle(key);
        expect(p.tickedIn(key, lessons), lessons.toSet());
        expect(p.toggleLabel(key), kSeedClearAll);
        expect(p.tickedIn(other, otherLessons), otherBefore);
        expect(p.showsCount(lessons.length + otherBefore.length), isTrue);

        // Unticking any one lesson puts the toggle back to Select all.
        await p.tapPill(key, lessons.last);
        expect(p.toggleLabel(key), kSeedSelectAll);
      });

      testWidgets(
          'Clear all unticks every lesson of the section and reads Select all; the count '
          'follows; the other section is untouched', (tester) async {
        final p = await pumpConfirm(tester);
        if (p.toggleLabel(key) == kSeedSelectAll) await p.tapToggle(key);
        expect(p.toggleLabel(key), kSeedClearAll);
        final otherBefore = p.tickedIn(other, otherLessons);

        await p.tapToggle(key);
        expect(p.tickedIn(key, lessons), isEmpty);
        expect(p.toggleLabel(key), kSeedSelectAll);
        expect(p.tickedIn(other, otherLessons), otherBefore);
        expect(p.showsCount(otherBefore.length), isTrue);
      });
    });
  }

  // The default ticks and the seed Confirm writes, which the old Japanese home's test held
  // before plan 2026-12-19-navigation-and-journeys, Task 3 deleted the home and that test.
  // Today opens this page through the Review session (review_page.dart).
  group('the defaults and Confirm', () {
    testWidgets(
        'the default ticks are word lessons 2 to 30 and grammar lessons 26 to 31, '
        'and nothing is written before Confirm', (tester) async {
      final p = await pumpConfirm(tester);
      expect(find.text('Which lessons have you studied?'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      expect(wordLessons, containsAll([2, 30]));
      expect(grammarLessons, containsAll([26, 31, 32]));
      for (final l in wordLessons) {
        expect(p.ticked('word', l), l >= 2 && l <= 30,
            reason: 'word lesson $l');
      }
      for (final l in grammarLessons) {
        expect(p.ticked('grammar', l), l >= 26 && l <= 31,
            reason: 'grammar lesson $l');
      }
      expect(await p.store.seeds(), isEmpty);
      expect(await p.store.lastDay(), isNull);
    });

    testWidgets(
        'the last grammar lesson opened past 31 extends the grammar ticks to it',
        (tester) async {
      final p = await pumpConfirm(tester, prefs: {kLastGrammarLessonKey: 33});
      expect(p.ticked('grammar', 31), isTrue);
      expect(p.ticked('grammar', 32), isTrue);
      expect(p.ticked('grammar', 33), isTrue);
      expect(p.ticked('grammar', 34), isFalse);
    });

    test('a last grammar lesson inside the range never unticks one', () {
      final words = wordLessons.toSet();
      for (final last in [null, 20, 26, 28, 31]) {
        final ticks = defaultSeedLessons(catalog, lastGrammarLesson: last);
        expect(ticks.grammarLessons, {26, 27, 28, 29, 30, 31},
            reason: 'last $last');
        expect(ticks.wordLessons,
            {for (var l = 2; l <= 30; l++) l}.intersection(words));
      }
    });

    testWidgets(
        'Confirm seeds the ticked lessons only, imports the v2 keys and writes no '
        'attempt', (tester) async {
      final skipped = catalog.items
          .firstWhere((i) => i.kind == ItemKind.grammar && i.lesson == 27);
      final p = await pumpConfirm(tester,
          prefs: {'$kV2SelfCheckPrefix${skipped.id}': kV2CanUseIt});

      await p.tapPill('word', 5);
      await p.tapPill('grammar', 27);
      expect(p.ticked('word', 5), isFalse);
      expect(p.ticked('grammar', 27), isFalse);

      final confirm = find.text('Confirm');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await p.settle();
      await p.settle();

      expect(p.seeded, 1);
      final seeded = {for (final e in await p.store.seeds()) e.itemId};
      bool any(ItemKind kind, int lesson) => catalog.items.any(
          (i) => i.kind == kind && i.lesson == lesson && seeded.contains(i.id));
      expect(any(ItemKind.word, 5), isFalse,
          reason: 'an unticked lesson stays New');
      expect(any(ItemKind.grammar, 27), isFalse);
      expect(any(ItemKind.word, 6), isTrue);
      expect(any(ItemKind.grammar, 28), isTrue);
      // The v2 keys came in through the migration: prefs and the grammar went together.
      expect((await p.store.item(skipped.id))!.note, kNoteCanUseIt);
      // PIN-7: the seed is no answer.
      expect(await p.store.attempts(), isEmpty);
      expect(await p.store.allMastery(), isEmpty);
      expect(await p.store.allSrs(), isEmpty);
    });
  });

  testWidgets('Confirm with no lesson ticked is allowed and seeds nothing',
      (tester) async {
    final p = await pumpConfirm(tester);
    for (final key in ['word', 'grammar']) {
      if (p.toggleLabel(key) == kSeedSelectAll) await p.tapToggle(key);
      await p.tapToggle(key);
      expect(p.toggleLabel(key), kSeedSelectAll);
    }
    expect(p.showsCount(0), isTrue);

    final confirm = find.text('Confirm');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await p.settle();
    await p.settle();

    expect(p.seeded, 1);
    expect(await p.store.seeds(), isEmpty);
    expect(await p.store.attempts(), isEmpty, reason: 'PIN-7');
  });

  // A course account has course grammar (the fixture course, flutter_test_config.dart), so
  // Confirm passes the device's prefs and the grammar file to the seed, and the v2 keys
  // import. The account with sheets and no course is the other arm (home_sheets_only_test.dart).
  // No lesson is ticked here, so the seed itself writes nothing: every seed and note in the
  // store came from the v2 keys.
  testWidgets(
      'Confirm on a course account imports the v2 keys from the device prefs: '
      'review_needed is due today, can_use_it is a note, and the import flag is set',
      (tester) async {
    final points = catalog.ofKind(ItemKind.grammar).toList();
    final due = points.first;
    final noted = points.last;
    expect(due.id, isNot(noted.id));
    final p = await pumpConfirm(tester, prefs: {
      '$kV2SelfCheckPrefix${due.id}': kV2ReviewNeeded,
      '$kV2SelfCheckPrefix${noted.id}': kV2CanUseIt,
    });
    for (final key in ['word', 'grammar']) {
      if (p.toggleLabel(key) == kSeedSelectAll) await p.tapToggle(key);
      await p.tapToggle(key);
    }
    expect(p.showsCount(0), isTrue);
    expect(await p.store.meta(kV2MigrationFlag), isNull,
        reason: 'nothing imports before Confirm');

    final confirm = find.text('Confirm');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await p.settle();
    await p.settle();

    expect(find.textContaining('Could not save the lessons'), findsNothing);
    expect(p.seeded, 1);
    expect(await p.store.meta(kV2MigrationFlag), isNotNull);
    final seeds = await p.store.seeds();
    expect([for (final s in seeds) s.itemId], [due.id]);
    expect(seeds.single.dueDay, localDay(DateTime(2026, 11, 5, 10)));
    expect((await p.store.item(noted.id))!.note, kNoteCanUseIt);
    expect(await p.store.attempts(), isEmpty, reason: 'PIN-7');
  });

  testWidgets(
      'the copy says an unticked lesson stays out of the daily practice until it is ticked '
      'or a goal uses it, and that with no tick the lesson card on home is the way in',
      (tester) async {
    // buildPlan draws New and untouched Practice items from met items (plan 2026-11-30,
    // D14), so an unticked lesson's items never arrive on their own while another lesson is
    // ticked. Every app caller passes the course's lessons (operator ruling 2026-12-17), so
    // with none ticked New waits for a first lesson, which the lesson card on home opens.
    await pumpConfirm(tester);
    expect(
        find.text(
            'Untick a lesson you have not studied. Its items stay out of your '
            'daily practice until you tick the lesson or a goal uses them. With no '
            'lesson ticked, new items start with the lesson card on home.'),
        findsOneWidget);
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join('\n');
    expect(shown, isNot(contains('arrive later')));
    expect(shown, isNot(contains('a few new ones a day')));
    expect(shown, isNot(contains('start from the first lesson')));
    expect(shown, isNot(contains("teaches the course's first lessons")),
        reason: 'the first-course fallback no longer runs in the app');
  });

  test(
      'docs/japanese-lessons.md teaches the same rule in its first-launch seed section: '
      'an unticked lesson stays out, and Clear all seeds nothing', () {
    // The seed section runs from its heading to the next heading of the same level. Line
    // breaks are folded, so a rewrap of the prose does not move the assertions.
    final doc = File('docs/japanese-lessons.md').readAsStringSync();
    const heading = '### The first-launch seed';
    final start = doc.indexOf(heading);
    expect(start, isNonNegative, reason: 'the seed section heading');
    final end = doc.indexOf('\n### ', start + heading.length);
    expect(end, greaterThan(start),
        reason: 'the heading after the seed section');
    final section = doc.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');

    expect(
        section,
        contains(
            'its items stay New and out of the daily practice until the lesson '
            'is ticked or a goal uses them'));
    expect(section, contains('**Clear all seeds nothing.**'));
    // With no lesson ticked, New waits for a first lesson from the lesson card on home
    // (operator ruling 2026-12-17).
    expect(section, contains('the lesson card on home'));
    // The old rules: unticked items arriving on their own, Clear all opening on a lesson, and
    // the first-course fallback.
    for (final stale in [
      "teaches the course's first lessons",
      "from the course's first lessons",
      'daily intake',
      'through the intake',
      'skip it for now',
      'from the first lesson',
      'opens on the first word lesson',
      'kFoundationNewPerDay',
    ]) {
      expect(section, isNot(contains(stale)), reason: stale);
    }
  });
}
