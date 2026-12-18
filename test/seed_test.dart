// The first-launch seed (Task 15, D7, D21, D26, PIN-7, PIN-12). Every case seeds a memory
// store from the test course: the default set re-counted from the catalog (A6), zero
// attempts and no state, every seeded item unmastered with zero credits, the 20-day spread in
// lesson order, an unticked lesson seeding nothing with `newIntakeOrder` still ordering its
// items, Clear all seeding nothing, the first real clear on a seeded item as its first
// credit, still in Learning, the seed running once, an item with a
// schedule keeping it, the v2 keys coming in through the migration, and a rebuild restoring
// the seeded due days. The ticked lessons stay stored as `studied` events (plan 2026-11-30,
// Task 5): the default set on a first launch, only the changed ticks over a synced set, and a
// backfill for a store an older build seeded, or an account switch emptied, that waits for the
// new account's first pull.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart'
    show SrsState;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed_confirm_widget.dart'
    show catalogLessons, defaultSeedLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart'
    show kV2MigrationFlag;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammarDoc = _read('test/fixtures/course/jp_grammar.json');
final catalog = ItemCatalog.fromDocs(
    grammarDoc, _read('test/fixtures/course/jp_lessons.json'));
const scheduler = FsrsScheduler();

/// The test course cut into lessons, as the app cuts it.
final List<LessonSheet> courseSheets = buildCourseSheets(
    JpLessonsDoc.fromJson(_read('test/fixtures/course/jp_lessons.json')),
    JpGrammarDoc.fromJson(grammarDoc));

/// An SRS state an answer leaves on an item.
const SrsState _known = SrsState(
    stability: 4, difficulty: 5, lastReviewDay: 10, dueDay: 14, interval: 4);

const int day = 300;
final DateTime nowUtc = dayStart(day).add(const Duration(hours: 6)).toUtc();

Future<SeedReport> seedDefault(JpStore store, {SeedLessons? lessons}) =>
    seedFromLessons(day, store, catalog, lessons: lessons, nowUtc: nowUtc);

/// The default seed set, counted straight from the catalog (A6).
Set<String> defaultSet() => {
      for (final i in catalog.items)
        if (i.isFoundation ||
            (i.kind == ItemKind.word && i.lesson! >= 2 && i.lesson! <= 30) ||
            ((i.kind == ItemKind.grammar || i.kind == ItemKind.particle) &&
                i.lesson! >= 26 &&
                i.lesson! <= 31))
          i.id
    };

Attempt clearOn(ItemDef item, int on) {
  final p = item.scoredProbes.first;
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: dayStart(on).add(const Duration(hours: 8)).toUtc(),
    localDay: on,
    grade: Grade.clear,
    rating: fsrsRatingFor(Grade.clear),
    wasDue: true,
    source: Source.review,
    sessionId: 's$on',
  );
}

void main() {
  test(
      'the default set is every word of lessons 2 to 30, every grammar point of '
      '26 to 31 with their particles, and every foundation item, re-counted from the '
      'catalog (A6)', () async {
    final store = JpStoreMemory();
    final report = await seedDefault(store);
    final seeded = {for (final s in await store.seeds()) s.itemId};
    final expected = defaultSet();
    expect(seeded, expected);
    expect(report.seeded, expected.length);
    expect(report.alreadyRan, isFalse);
    // Every level-0 kind is in, and the grammar outside 26 to 31 is not.
    for (final kind in [
      ItemKind.particle,
      ItemKind.conjugation,
      ItemKind.pair,
      ItemKind.tableRow,
    ]) {
      expect(
          catalog
              .ofKind(kind)
              .where((i) => i.isFoundation)
              .every((i) => seeded.contains(i.id)),
          isTrue,
          reason: '$kind');
    }
    expect(
        catalog
            .ofKind(ItemKind.grammar)
            .where((g) => g.lesson! > 31)
            .any((g) => seeded.contains(g.id)),
        isFalse);
    final byKind = <ItemKind, int>{};
    for (final id in seeded) {
      final k = catalog.byId(id)!.kind;
      byKind[k] = (byKind[k] ?? 0) + 1;
    }
    // ignore: avoid_print
    print('seed set: ${seeded.length} items, $byKind');
  });

  test(
      'the seed writes no attempt, no FSRS state and no clear: every seeded item is '
      'unmastered with zero credits (PIN-7)', () async {
    final store = JpStoreMemory();
    await seedDefault(store);
    expect(await store.attempts(), isEmpty);
    expect(await store.allSrs(), isEmpty);
    expect(await store.allMastery(), isEmpty);
    for (final s in await store.seeds()) {
      final m = await store.mastery(s.itemId) ?? MasteryState.initial(s.itemId);
      expect(m.status, isNot(MasteryStatus.mastered));
      expect(m.credits, isEmpty);
    }
    // The same holds after a rebuild from the log.
    final replay = await store.rebuild(catalog.byId, scheduler);
    expect(replay.srs, isEmpty);
    expect(replay.mastery, isEmpty);
  });

  test('the due days spread over 20 days from the seed day, in lesson order',
      () async {
    final store = JpStoreMemory();
    await seedDefault(store);
    final due = {for (final s in await store.seeds()) s.itemId: s.dueDay};
    final days = due.values.toSet();
    expect(days.length, kSeedSpreadDays);
    expect(days.reduce((a, b) => a < b ? a : b), day);
    expect(days.reduce((a, b) => a > b ? a : b), day + kSeedSpreadDays - 1);

    // Lesson order: a later lesson is never due before an earlier one, and a lesson's words
    // are never due after its grammar.
    final order = seedOrder(catalog, SeedLessons.standard()).lessonItems;
    for (var i = 1; i < order.length; i++) {
      expect(due[order[i].id]!, greaterThanOrEqualTo(due[order[i - 1].id]!),
          reason: '${order[i].id} after ${order[i - 1].id}');
      expect(order[i].lesson!, greaterThanOrEqualTo(order[i - 1].lesson!));
    }
    // No day carries much more than its share of the seed.
    final load = <int, int>{};
    for (final d in due.values) {
      load[d] = (load[d] ?? 0) + 1;
    }
    final share = (due.length / kSeedSpreadDays).ceil();
    for (final n in load.values) {
      expect(n, lessThanOrEqualTo(share + 2));
    }
    // Day one's queue holds the first lessons' words, not the last ones.
    final first = await store.dueOnOrBefore(day);
    final lessonsDueFirst = {
      for (final d in first)
        if (catalog.byId(d.itemId)!.lesson != null)
          catalog.byId(d.itemId)!.lesson!
    };
    expect(lessonsDueFirst, contains(2));
    expect(lessonsDueFirst, isNot(contains(30)));
  });

  test(
      'an unticked lesson seeds nothing; its items stay New, and the intake helper '
      'newIntakeOrder still orders them by lesson (PIN-12)', () async {
    final store = JpStoreMemory();
    final lessons =
        SeedLessons.standard().without(wordLesson: 10, grammarLesson: 27);
    await seedDefault(store, lessons: lessons);
    final seeded = {for (final s in await store.seeds()) s.itemId};
    final words10 = [
      for (final w in catalog.ofKind(ItemKind.word))
        if (w.lesson == 10) w.id
    ];
    // Lesson 27's grammar points and the particle it teaches (しか〜ません), in catalog order.
    final grammar27 = [
      for (final g in catalog.items)
        if (g.kind != ItemKind.word && g.lesson == 27) g.id
    ];
    expect(words10, isNotEmpty);
    expect(grammar27, isNotEmpty);
    for (final id in [...words10, ...grammar27]) {
      expect(seeded.contains(id), isFalse, reason: id);
      expect(await store.srs(id), isNull);
      expect(await store.mastery(id), isNull);
    }
    // The word lesson 27 stays ticked: its words are seeded though grammar 27 is not.
    expect(
        catalog
            .ofKind(ItemKind.word)
            .where((w) => w.lesson == 27)
            .every((w) => seeded.contains(w.id)),
        isTrue);
    expect(
        seeded.length, defaultSet().length - words10.length - grammar27.length);

    // The intake helper orders them first, in lesson order: lesson 10's words, then 27's
    // points. The daily practice draws them only through a goal or a tick (seed_confirm_widget).
    final introduced = {...(await store.allSrs()).keys, ...seeded};
    final intake =
        newIntakeOrder(catalog, introduced, words10.length + grammar27.length);
    expect([for (final i in intake) i.id], [...words10, ...grammar27]);
  });

  test(
      'a first real clear on a seeded item is its first credit, still in Learning',
      () async {
    final store = JpStoreMemory();
    await seedDefault(store);
    final dueToday = await store.dueOnOrBefore(day);
    final word = catalog.byId(dueToday
        .firstWhere((d) => catalog.byId(d.itemId)!.kind == ItemKind.word)
        .itemId)!;
    final outcome = await store.recordAnswer(clearOn(word, day),
        item: word, scheduler: scheduler);
    expect(outcome.mastery!.status, MasteryStatus.learning);
    expect(outcome.mastery!.credits.length, 1);
    // The answer is FSRS review one: the item now has a state, first reviewed today.
    expect(outcome.srs, isNotNull);
    expect(outcome.srs!.lastReviewDay, day);
    expect((await store.attempts()).length, 1);
  });

  test('the seed runs once per store', () async {
    final store = JpStoreMemory();
    final first = await seedDefault(store);
    final again = await seedDefault(store);
    expect(again.alreadyRan, isTrue);
    expect(again.seeded, 0);
    expect((await store.seeds()).length, first.seeded);
    expect(await store.meta(kSeedFlag), isNotNull);
  });

  group(
      'a particle a Mari lesson teaches follows that lesson (ruling 2026-11-05)',
      () {
    ItemDef particle(String expression) => catalog
        .ofKind(ItemKind.particle)
        .firstWhere((p) => p.title == expression);

    test('the catalog gives it its first taught_in lesson', () {
      expect(particle('ために').lesson, 42);
      expect(particle('のに').lesson, 42);
      expect(particle('ながら').lesson, 28);
      expect(particle('によって').lesson, isNull);
      expect(particle('ために').isFoundation, isFalse);
      expect(particle('によって').isFoundation, isTrue);
    });

    test('the default seed takes lesson 28 and the lesson-free ones, not 42',
        () async {
      final store = JpStoreMemory();
      await seedDefault(store);
      final seeded = {for (final s in await store.seeds()) s.itemId};
      expect(seeded, contains(particle('ながら').id));
      expect(seeded, contains(particle('によって').id));
      expect(seeded, isNot(contains(particle('ために').id)));
      expect(seeded, isNot(contains(particle('ばかり').id)));
    });

    test(
        'with no lesson ticked nothing is seeded, not even the lesson-free particles',
        () async {
      final store = JpStoreMemory();
      final report = await seedDefault(store,
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      expect(await store.seeds(), isEmpty);
      expect(report.seeded, 0);
      // The seed still counts as run, so the confirmation is not asked again.
      expect(await store.meta(kSeedFlag), isNotNull);
    });

    test('the intake brings it with its lesson, after the earlier lessons', () {
      final order = newIntakeOrder(catalog, const {}, 100000);
      final at = {for (var i = 0; i < order.length; i++) order[i].id: i};
      final tameni = at[particle('ために').id]!;
      final lesson41 = catalog.items
          .where((i) => i.kind == ItemKind.grammar && i.lesson == 41)
          .map((i) => at[i.id]!);
      expect(lesson41.every((i) => i < tameni), isTrue);
      expect(order.take(kFoundationNewPerDay).map((i) => i.id),
          isNot(contains(particle('ために').id)));
    });
  });

  test('an item already practised keeps its schedule and gets no seed',
      () async {
    final store = JpStoreMemory();
    final word = catalog.ofKind(ItemKind.word).first;
    await store.recordAnswer(clearOn(word, day - 3),
        item: word, scheduler: scheduler);
    final before = await store.srs(word.id);
    final report = await seedDefault(store);
    expect(report.keptSchedule, 1);
    expect(report.seeded, defaultSet().length - 1);
    expect((await store.seeds()).any((s) => s.itemId == word.id), isFalse);
    expect(await store.srs(word.id), before);
  });

  test(
      'the v2 keys come in through the migration: review_needed is due today, '
      'can_use_it is a note, and no attempt is written', () async {
    final unticked =
        catalog.ofKind(ItemKind.grammar).firstWhere((g) => g.lesson! > 31);
    final ticked =
        catalog.ofKind(ItemKind.grammar).lastWhere((g) => g.lesson == 31);
    final noted =
        catalog.ofKind(ItemKind.grammar).firstWhere((g) => g.lesson == 26);
    SharedPreferences.setMockInitialValues({
      'jp.selfcheck.${unticked.id}': 'review_needed',
      'jp.selfcheck.${ticked.id}': 'review_needed',
      'jp.selfcheck.${noted.id}': 'can_use_it',
    });
    final store = JpStoreMemory();
    final report = await seedFromLessons(day, store, catalog,
        prefs: await SharedPreferences.getInstance(),
        grammar: grammarDoc,
        nowUtc: nowUtc);
    expect(report.migration, isNotNull);
    expect(report.migration!.dueToday, 2);
    expect(await store.meta(kV2MigrationFlag), isNotNull);
    expect((await store.item(unticked.id))!.seedDueDay, day);
    // A ticked point the lesson spread would place later keeps the earlier day.
    expect((await store.item(ticked.id))!.seedDueDay, day);
    expect((await store.item(noted.id))!.note, 'can_use_it');
    expect(await store.attempts(), isEmpty);
    expect(await store.allMastery(), isEmpty);
  });

  test(
      'prefs without the grammar document is refused before anything is written',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = JpStoreMemory();
    await expectLater(
        seedFromLessons(day, store, catalog,
            prefs: await SharedPreferences.getInstance(), nowUtc: nowUtc),
        throwsArgumentError);
    expect(await store.seeds(), isEmpty);
    expect(await store.meta(kSeedFlag), isNull);
  });

  test(
      'Clear all with no goal teaches the first lessons; a ticked lesson then '
      'takes over (plan 2026-11-30, Task 6, D14; #322)', () async {
    final store = JpStoreMemory();
    await seedDefault(store,
        lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
    final plan = await buildPlan(
        day: day,
        store: store,
        catalog: catalog,
        clock: FixedClock(dayStart(day).add(const Duration(hours: 6))));
    // Nothing studied: New teaches the course's first lessons, each with a teach card (#322).
    final fresh = plan.section(PlanSection.newItems);
    expect(fresh, isNotEmpty);
    expect(fresh.every((e) => e.teach), isTrue);
    // Ticking the first word lesson brings its words in, New first.
    final firstWordLesson = catalog
        .ofKind(ItemKind.word)
        .map((w) => w.lesson!)
        .reduce((a, b) => a < b ? a : b);
    await setStudied(store, StudiedKind.words, firstWordLesson, true,
        atUtc: DateTime.utc(2026, 1, 2));
    final ticked = await buildPlan(
        day: day,
        store: store,
        catalog: catalog,
        clock: FixedClock(dayStart(day).add(const Duration(hours: 6))));
    expect(ticked.section(PlanSection.newItems), isNotEmpty);
    final words = ticked.entries.where((e) => e.kind == ItemKind.word).toList();
    expect(words, isNotEmpty);
    // Each is met: on the ticked lesson, or the same word taught again later (studied.dart).
    final met = metItems(catalog.items, await studiedLessons(store));
    expect(ticked.entries.every((e) => met.contains(e.itemId)), isTrue);
    expect(words.where((e) => e.lesson == firstWordLesson), isNotEmpty);
  });

  test(
      'Clear all with no goal, as the app builds the day with the course lessons passed: '
      'New waits for a first lesson, and Practice still takes an item in Learning '
      '(seed.dart, isEmpty; operator ruling 2026-12-17)', () async {
    final store = JpStoreMemory();
    final word = catalog.ofKind(ItemKind.word).first;
    await store.putMastery(
        MasteryState(itemId: word.id, status: MasteryStatus.learning));
    const none = SeedLessons(wordLessons: {}, grammarLessons: {});
    expect(none.isEmpty, isTrue);
    await seedDefault(store, lessons: none);
    expect(await store.seeds(), isEmpty);
    final plan = await buildPlan(
        day: day,
        store: store,
        catalog: catalog,
        clock: FixedClock(dayStart(day).add(const Duration(hours: 6))),
        lessons: courseSheets);
    // No New item sits on a lesson: the store holds no studied tick and no lesson answer.
    final onALesson = [
      for (final e in plan.section(PlanSection.newItems))
        if (catalog.byId(e.itemId)!.lesson != null) e.itemId
    ];
    expect(onALesson, isEmpty);
    expect([for (final e in plan.section(PlanSection.practice)) e.itemId],
        contains(word.id));
  });

  test(
      'the isEmpty comment in seed.dart names the lesson card on home, and not the '
      'first-course fallback', () {
    // A Windows checkout ends each line with CR LF, so the line ends are folded first.
    final source = File('lib/components/pages/quiet_room_mastery/seed.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final getter = source.indexOf('bool get isEmpty');
    expect(getter, isNonNegative, reason: 'the isEmpty getter');
    final start = source.lastIndexOf('\n\n', getter);
    expect(start, isNonNegative, reason: 'the blank line over the comment');
    final comment =
        source.substring(start, getter).replaceAll(RegExp(r'\s*///\s*'), ' ');
    expect(comment, contains('nothing is seeded'));
    expect(comment, contains('a first lesson from the lesson card on home'));
    // The whole file: the header states the same rule.
    final folded = source.replaceAll(RegExp(r'\s*//+\s*'), ' ');
    for (final stale in [
      "course's first lessons",
      'firstLessonsIntake',
      'ticked on the sheets',
    ]) {
      expect(folded, isNot(contains(stale)), reason: stale);
    }
  });

  test(
      'Clear all with no goal, for a caller that passes no lessons, on a store with an item '
      'in Learning teaches the first lessons as New, and Practice still takes that item '
      '(firstLessonsIntake, #322)', () async {
    final store = JpStoreMemory();
    final word = catalog.ofKind(ItemKind.word).first;
    await store.putMastery(
        MasteryState(itemId: word.id, status: MasteryStatus.learning));
    const none = SeedLessons(wordLessons: {}, grammarLessons: {});
    expect(none.isEmpty, isTrue);
    await seedDefault(store, lessons: none);
    expect(await store.seeds(), isEmpty);
    final plan = await buildPlan(
        day: day,
        store: store,
        catalog: catalog,
        clock: FixedClock(dayStart(day).add(const Duration(hours: 6))));
    expect(plan.section(PlanSection.newItems), isNotEmpty);
    expect(plan.section(PlanSection.newItems).every((e) => e.teach), isTrue);
    expect([for (final e in plan.section(PlanSection.practice)) e.itemId],
        contains(word.id));
  });

  group('the studied lessons stay a stored fact (plan 2026-11-30, Task 5, D10)',
      () {
    test(
        'the first launch writes the default set as studied events: word lessons '
        '2 to 30 and grammar lessons 26 to 31', () async {
      final store = JpStoreMemory();
      await seedDefault(store);
      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {for (var l = 2; l <= 30; l++) l});
      expect(studied.grammarLessons, {for (var l = 26; l <= 31; l++) l});
      final events = await store.eventsOfKind(JpEventKind.studied);
      expect(events, hasLength(29 + 6));
      expect(events.every((e) => e.body['on'] == true), isTrue);
      expect(await store.meta(kStudiedFlag), isNotNull);
      // The events wait to be pushed like any other change.
      expect(
          (await store.unpushedEvents())
              .where((e) => e.kind == JpEventKind.studied),
          hasLength(events.length));
    });

    test('the lessons ticked at the confirmation are the ones stored',
        () async {
      final store = JpStoreMemory();
      await seedDefault(store,
          lessons:
              SeedLessons.standard().without(wordLesson: 7, grammarLesson: 31));
      final studied = await studiedLessons(store);
      expect(studied.wordLessons, isNot(contains(7)));
      expect(studied.wordLessons, contains(8));
      expect(studied.grammarLessons, {26, 27, 28, 29, 30});
    });

    test('Clear all writes no studied event', () async {
      final store = JpStoreMemory();
      await seedDefault(store,
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);
      expect((await studiedLessons(store)).isEmpty, isTrue);
    });

    test(
        'a set synced from another device is not written twice: the seed writes '
        'only the lessons whose tick differs', () async {
      final store = JpStoreMemory();
      await store.appendRemoteEvents([
        for (final (i, l) in [2, 3].indexed)
          JpEvent(
              eventId: 'remote-$i',
              deviceId: 'web',
              atUtc: nowUtc.subtract(const Duration(days: 1)),
              kind: JpEventKind.studied,
              body: studiedBody(StudiedKind.words, l, true)),
      ]);
      final synced = await studiedLessons(store);
      expect(defaultSeedLessons(catalog, studied: synced).wordLessons, {2, 3});
      await seedDefault(store,
          lessons: const SeedLessons(wordLessons: {3, 4}, grammarLessons: {}));
      final written = [
        for (final e in await store.eventsOfKind(JpEventKind.studied))
          if (e.deviceId != 'web') e.subject
      ];
      expect(written, unorderedEquals(['words:2', 'words:4']));
      expect((await studiedLessons(store)).wordLessons, {3, 4});
    });

    test(
        'a store an older build seeded records the lessons of its seeded items on '
        'its first launch, once', () async {
      final store = JpStoreMemory();
      // An older build: seed events and the seed flag, no studied event and no flag.
      final order = seedOrder(catalog,
          const SeedLessons(wordLessons: {2, 5}, grammarLessons: {26}));
      await store.appendSeeds([
        for (final i in [...order.lessonItems, ...order.foundations])
          SeedEvent(itemId: i.id, dueDay: day, atUtc: nowUtc),
      ]);
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);

      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {2, 5});
      expect(studied.grammarLessons, {26});
      expect(await store.meta(kStudiedFlag), isNotNull);
      final count = (await store.eventsOfKind(JpEventKind.studied)).length;

      await onLaunch(
          dayStart(day + 2).add(const Duration(hours: 8)), store, catalog);
      expect(await store.eventsOfKind(JpEventKind.studied), hasLength(count));
    });

    test(
        'a synced studied lesson the catalog lacks gets no off event at the '
        'confirmation and stays studied', () async {
      final store = JpStoreMemory();
      final lastWord = catalogLessons(catalog, ItemKind.word).last;
      final lastGrammar = catalogLessons(catalog, ItemKind.grammar).last;
      // A newer build's catalog on another device holds these lessons; this one does not.
      final newWord = lastWord + 10;
      final newGrammar = lastGrammar + 10;
      await store.appendRemoteEvents([
        for (final (i, (kind, l)) in [
          (StudiedKind.words, 2),
          (StudiedKind.words, newWord),
          (StudiedKind.grammar, newGrammar),
        ].indexed)
          JpEvent(
              eventId: 'remote-$i',
              deviceId: 'web',
              atUtc: nowUtc.subtract(const Duration(days: 1)),
              kind: JpEventKind.studied,
              body: studiedBody(kind, l, true)),
      ]);
      // The screen shows only the catalog's lessons, so its ticks leave the new ones out.
      final ticks =
          defaultSeedLessons(catalog, studied: await studiedLessons(store));
      expect(ticks.wordLessons, {2});
      expect(ticks.grammarLessons, isEmpty);

      await seedDefault(store, lessons: ticks);

      final written = [
        for (final e in await store.eventsOfKind(JpEventKind.studied))
          if (e.deviceId != 'web') e
      ];
      expect(written, isEmpty);
      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {2, newWord});
      expect(studied.grammarLessons, {newGrammar});
    });

    test(
        'with no lesson ticked the seed writes nothing, and a held lesson the '
        'catalog lacks stays studied', () async {
      final store = JpStoreMemory();
      final newWord = catalogLessons(catalog, ItemKind.word).last + 10;
      await store.appendRemoteEvents([
        JpEvent(
            eventId: 'remote-held',
            deviceId: 'web',
            atUtc: nowUtc.subtract(const Duration(days: 1)),
            kind: JpEventKind.studied,
            body: studiedBody(StudiedKind.words, newWord, true)),
      ]);
      const none = SeedLessons(wordLessons: {}, grammarLessons: {});
      expect(none.isEmpty, isTrue);

      final report = await seedDefault(store, lessons: none);

      expect(report.seeded, 0);
      expect(await store.seeds(), isEmpty);
      expect([
        for (final e in await store.eventsOfKind(JpEventKind.studied))
          if (e.deviceId != 'web') e
      ], isEmpty);
      // An empty tick set does not mean no lesson is studied (seed.dart, isEmpty).
      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {newWord});
      expect(studied.isEmpty, isFalse);
    });

    test('a confirmation still unticks a synced lesson the screen showed',
        () async {
      final store = JpStoreMemory();
      await store.appendRemoteEvents([
        for (final (i, l) in [2, 3].indexed)
          JpEvent(
              eventId: 'remote-$i',
              deviceId: 'web',
              atUtc: nowUtc.subtract(const Duration(days: 1)),
              kind: JpEventKind.studied,
              body: studiedBody(StudiedKind.words, l, true)),
      ]);
      await seedDefault(store,
          lessons: const SeedLessons(wordLessons: {2}, grammarLessons: {}));
      expect((await studiedLessons(store)).wordLessons, {2});
    });

    test(
        'the backfill stamps its events at the old seed time, so a later change '
        'from another device still wins after the pull', () async {
      final store = JpStoreMemory();
      final seedTime = nowUtc;
      final order = seedOrder(
          catalog, const SeedLessons(wordLessons: {2, 5}, grammarLessons: {}));
      await store.appendSeeds([
        for (final i in order.lessonItems)
          SeedEvent(itemId: i.id, dueDay: day, atUtc: seedTime),
      ]);
      await store.putMeta(kSeedFlag, seedTime.toIso8601String());

      // The first launch on this build, before its first pull.
      final launch = dayStart(day + 5).add(const Duration(hours: 8));
      await onLaunch(launch, store, catalog);
      final backfill = await store.eventsOfKind(JpEventKind.studied);
      expect(backfill, isNotEmpty);
      expect(backfill.every((e) => e.atUtc.isAtSameMomentAs(seedTime)), isTrue);

      // Another device unticked lesson 5 after the seed and before this launch.
      await store.appendRemoteEvents([
        JpEvent(
            eventId: 'remote-off',
            deviceId: 'web',
            atUtc: seedTime.add(const Duration(days: 1)),
            kind: JpEventKind.studied,
            body: studiedBody(StudiedKind.words, 5, false)),
      ]);
      expect((await studiedLessons(store)).wordLessons, {2});
    });

    test(
        'with a seed flag that is no time, the backfill stamps the earliest seed '
        'time', () async {
      final store = JpStoreMemory();
      final seedTime = nowUtc;
      final first = catalog.ofKind(ItemKind.word).first;
      await store.appendSeeds([
        SeedEvent(itemId: first.id, dueDay: day, atUtc: seedTime),
        SeedEvent(
            itemId: first.id,
            dueDay: day,
            atUtc: seedTime.add(const Duration(days: 2))),
      ]);
      await store.putMeta(kSeedFlag, '1');
      await onLaunch(
          dayStart(day + 5).add(const Duration(hours: 8)), store, catalog);
      final backfill = await store.eventsOfKind(JpEventKind.studied);
      expect(backfill, hasLength(1));
      expect(backfill.single.atUtc.isAtSameMomentAs(seedTime), isTrue);
    });

    test('a cleared studied flag (an account switch) lets the backfill run',
        () async {
      final store = JpStoreMemory();
      final order = seedOrder(
          catalog, const SeedLessons(wordLessons: {4}, grammarLessons: {}));
      await store.appendSeeds([
        for (final i in order.lessonItems)
          SeedEvent(itemId: i.id, dueDay: day, atUtc: nowUtc),
      ]);
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      await store.putMeta(kStudiedFlag, '');
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      expect((await studiedLessons(store)).wordLessons, {4});
      expect(await store.meta(kStudiedFlag), isNotEmpty);
    });

    test(
        'a launch after an account switch and before the first pull leaves the '
        'studied flag empty, so the launch after the pull backfills', () async {
      // Operator ruling 2026-12-02 (final): the backfill retries until the account's first
      // pull completes.
      final store = JpStoreMemory();
      final lesson4 =
          catalog.ofKind(ItemKind.word).where((w) => w.lesson == 4).toList();
      // The switch kept the seed flag, cleared the studied flag and marked the first pull
      // pending (jp_sync_host_service.dart). An answer on this device since then left an SRS
      // state, and the pull has not landed.
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      await store.putMeta(kStudiedFlag, '');
      await store.putMeta(kSyncFirstPullPendingMetaKey, '1');
      await store.putSrs(lesson4.first.id, _known);
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      expect(await store.meta(kStudiedFlag) ?? '', isEmpty);
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);

      // A second launch before the pull still waits.
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 9)), store, catalog);
      expect(await store.meta(kStudiedFlag) ?? '', isEmpty);
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);

      // The pull brings the new account's seeds and completes (JpSync clears the marker).
      await store.appendSeeds([
        SeedEvent(itemId: lesson4.last.id, dueDay: day, atUtc: nowUtc),
      ]);
      await store.putMeta(kSyncFirstPullPendingMetaKey, '0');
      await onLaunch(
          dayStart(day + 2).add(const Duration(hours: 8)), store, catalog);
      expect((await studiedLessons(store)).wordLessons, {4});
      expect(await store.meta(kStudiedFlag), isNotEmpty);
    });

    test(
        'after the first pull of a switched account with nothing to rebuild, the '
        'backfill writes the studied flag, so later SRS states never trigger it',
        () async {
      // Operator ruling 2026-12-02 (final), the other side: the retry ends at the first pull.
      final store = JpStoreMemory();
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      await store.putMeta(kStudiedFlag, '');
      // The first pull completed and brought no seed and no SRS state.
      await store.putMeta(kSyncFirstPullPendingMetaKey, '0');
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      expect(await store.meta(kStudiedFlag), isNotEmpty);
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);

      // Later learning leaves an SRS state on a word lesson 5 item.
      final word5 =
          catalog.ofKind(ItemKind.word).firstWhere((w) => w.lesson == 5);
      await store.putSrs(word5.id, _known);
      await onLaunch(
          dayStart(day + 2).add(const Duration(hours: 8)), store, catalog);
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);
      expect((await studiedLessons(store)).wordLessons, isEmpty);
    });

    test(
        'a store that never switched accounts and holds nothing to rebuild '
        'writes the studied flag on its first launch', () async {
      final store = JpStoreMemory();
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      expect(await store.meta(kStudiedFlag), isNotEmpty);

      final word5 =
          catalog.ofKind(ItemKind.word).firstWhere((w) => w.lesson == 5);
      await store.putSrs(word5.id, _known);
      await onLaunch(
          dayStart(day + 2).add(const Duration(hours: 8)), store, catalog);
      expect(await store.eventsOfKind(JpEventKind.studied), isEmpty);
    });

    test('an older seed with a studied event already synced takes no backfill',
        () async {
      final store = JpStoreMemory();
      await store.appendSeeds([
        SeedEvent(
            itemId: catalog.ofKind(ItemKind.word).first.id,
            dueDay: day,
            atUtc: nowUtc),
      ]);
      await store.putMeta(kSeedFlag, nowUtc.toIso8601String());
      await setStudied(store, StudiedKind.grammar, 40, true, atUtc: nowUtc);
      await onLaunch(
          dayStart(day + 1).add(const Duration(hours: 8)), store, catalog);
      expect(await store.eventsOfKind(JpEventKind.studied), hasLength(1));
      expect((await studiedLessons(store)).grammarLessons, {40});
    });

    test(
        'a change on the store changes what counts as met: the next read of the '
        'set meets a lesson\'s words, and an off un-meets them', () async {
      final store = JpStoreMemory();
      await seedDefault(store);
      // The first word lesson past the default range.
      final later = catalog
          .ofKind(ItemKind.word)
          .map((w) => w.lesson!)
          .where((l) => l > 30)
          .reduce((a, b) => a < b ? a : b);
      final laterWords = catalog
          .ofKind(ItemKind.word)
          .where((w) => w.lesson == later)
          .map((w) => w.id)
          .toSet();
      expect(laterWords, isNotEmpty);
      expect(metItems(catalog.items, await studiedLessons(store)),
          isNot(containsAll(laterWords)));
      await setStudied(store, StudiedKind.words, later, true,
          atUtc: nowUtc.add(const Duration(hours: 1)));
      expect(metItems(catalog.items, await studiedLessons(store)),
          containsAll(laterWords));
      await setStudied(store, StudiedKind.words, later, false,
          atUtc: nowUtc.add(const Duration(hours: 2)));
      final met = metItems(catalog.items, await studiedLessons(store));
      // A word of that lesson is still met only when a studied lesson teaches the same word.
      for (final id in laterWords) {
        final w = catalog.byId(id)!;
        final twin = catalog.ofKind(ItemKind.word).any((o) =>
            o.id != id &&
            o.lesson! >= 2 &&
            o.lesson! <= 30 &&
            o.title == w.title &&
            o.probes.first.text.toLowerCase() ==
                w.probes.first.text.toLowerCase());
        expect(met.contains(id), twin, reason: id);
      }
    });
  });

  test('a rebuild from the log restores every seeded due day (D26)', () async {
    final store = JpStoreMemory();
    await seedDefault(store);
    final before = await store.dueOnOrBefore(day + kSeedSpreadDays);
    await store.rebuild(catalog.byId, scheduler);
    expect(await store.dueOnOrBefore(day + kSeedSpreadDays), before);
    expect(before.length, defaultSet().length);
    expect(before.every((d) => d.seeded), isTrue);
  });
}
