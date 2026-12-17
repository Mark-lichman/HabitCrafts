// Daily choosing (plan 2026-12-16-lessons-and-learning-tree, Task 7, End state 4, D10, D11).
//
// Daily practice takes new items only from unfinished lessons added in the recent window
// (kRecentLessonDays, PIN-10). Every source of New passes this filter: the studied lessons,
// the goal items and the first-course fallback (pathways doc, Daily practice rules 8 and
// 10). A foundation item sits on no lesson, so the filter lets it through, and a grammar
// point still opens after its conjugation ideas (operator ruling 2026-12-17). The numbers
// of plan 2026-11-30 D17 stay. Home's one lesson is the oldest unfinished
// lesson, and the rest follow it for "Choose another" (PIN-11).
//
// A lesson is added on the day its sheet was marked studied, or on the day of its first
// lesson answer, whichever is earlier. The pure cases build their own small sheets. The
// practice cases build from a memory store, the test course and its lesson cut.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show SeedLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/daily_choosing.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';

Map<String, Object?> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, Object?>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// The test course cut into lessons, as the app cuts it.
final List<LessonSheet> sheets = buildCourseSheets(
    JpLessonsDoc.fromJson(_read('test/fixtures/course/jp_lessons.json')),
    JpGrammarDoc.fromJson(_read('test/fixtures/course/jp_grammar.json')));

const scheduler = FsrsScheduler();
const int today = 400;

/// 10:00 local on [day].
DateTime atDay(int day) => dayStart(day).add(const Duration(hours: 6));

// ---------------------------------------------------------------------------
// Small sheets for the pure cases

Lesson _lesson(String sheet, int n, List<String> items) => Lesson(
      sheetId: sheet,
      number: n,
      items: [
        for (final id in items)
          LessonItem(id: id, kind: LessonItemKind.word, label: id)
      ],
      tries: const [],
      minutes: 0,
    );

/// Sheet L01 (lessons L01.1, L01.2), L02 (L02.1) and L03 (L03.1).
final List<LessonSheet> small = [
  LessonSheet(id: 'L01', number: 1, title: '', lessons: [
    _lesson('L01', 1, ['a', 'b']),
    _lesson('L01', 2, ['c']),
  ]),
  LessonSheet(id: 'L02', number: 2, title: '', lessons: [
    _lesson('L02', 1, ['d']),
  ]),
  LessonSheet(id: 'L03', number: 3, title: '', lessons: [
    _lesson('L03', 1, ['e']),
  ]),
];

var _eventN = 0;

JpEvent studiedEvent(int lesson, bool on, int day,
        {StudiedKind kind = StudiedKind.words}) =>
    JpEvent(
      eventId: 'e${_eventN++}',
      deviceId: 'd',
      atUtc: atDay(day).toUtc().add(Duration(seconds: _eventN)),
      kind: JpEventKind.studied,
      body: studiedBody(kind, lesson, on),
    );

Attempt lessonAttempt(String itemId, int day,
        {Source source = Source.lesson}) =>
    Attempt(
      itemId: itemId,
      probeId: '$itemId.choose',
      template: AttemptTemplate.choose.name,
      production: false,
      selfGraded: false,
      atUtc: atDay(day).toUtc(),
      localDay: day,
      grade: Grade.clear,
      rating: fsrsRatingFor(Grade.clear),
      wasDue: false,
      source: source,
      sessionId: 'lesson',
    );

List<String> ids(Iterable<Lesson> lessons) => [for (final l in lessons) l.id];

// ---------------------------------------------------------------------------
// Store helpers for the practice cases

Future<void> studyOn(JpStore store, Set<int> words, int day,
        {Set<int> grammar = const {}}) =>
    recordStudiedSet(
        store, SeedLessons(wordLessons: words, grammarLessons: grammar),
        atUtc: atDay(day).toUtc());

var _tick = 0;

/// A right lesson answer on [item] on [day], written through the store.
Future<void> lessonAnswer(JpStore store, ItemDef item, int day,
    {Source source = Source.lesson}) async {
  final p = item.scoredProbes.first;
  await store.recordAnswer(
      Attempt(
        itemId: item.id,
        probeId: p.id,
        template: p.template,
        production: p.production,
        selfGraded: p.selfGraded,
        atUtc: dayStart(day).add(Duration(hours: 2, seconds: _tick++)).toUtc(),
        localDay: day,
        grade: Grade.clear,
        rating: fsrsRatingFor(Grade.clear),
        wasDue: false,
        source: source,
        sessionId: 'lesson$day',
      ),
      item: item,
      scheduler: scheduler);
}

Future<DayPlan> practice(JpStore store,
        {List<LessonSheet>? lessons,
        GoalSnapshot goals = GoalSnapshot.empty}) =>
    buildPlan(
      day: today,
      store: store,
      catalog: catalog,
      goals: goals,
      clock: FixedClock(atDay(today)),
      scheduler: scheduler,
      lessons: lessons ?? sheets,
    );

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

/// Whether every New of [p] outside the lessons is a foundation item.
bool onlyFoundationOutside(DayPlan p, Set<String> scope) => newIds(p)
    .where((id) => !scope.contains(id))
    .every((id) => catalog.byId(id)?.isFoundation ?? false);

/// The first sheet of the test course, outside [skip], with at least [lessons] lessons that
/// each hold 3 or more scored items.
LessonSheet wordSheet({int lessons = 1, Set<int> skip = const {}}) =>
    sheets.firstWhere((s) =>
        s.number != null &&
        !skip.contains(s.number) &&
        s.lessons.where((l) => scoredIn([l]).length >= 3).length >= lessons);

BigGoal bigGoal() => const BigGoal(
      id: 'coffee',
      why: 'To talk with a friend.',
      endState: 'A coffee with little English.',
      startDay: today - 10,
      dueDay: today + 200,
      checkInWeekday: DateTime.sunday,
      ifThen: IfThen(cue: 'I feel tired', action: 'do the lesson first'),
      status: GoalStatus.active,
    );

SmallGoal smallGoal(String id, Iterable<String> items) => SmallGoal(
      id: id,
      bigGoalId: 'coffee',
      canDo: 'I can say a few things.',
      itemIds: [...items],
      startDay: today - 10,
      endDay: today + 20,
      milestoneDay: today + 18,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

void main() {
  test('the recent window is 14 days, and the plan 2026-11-30 D17 numbers stay',
      () {
    expect(kRecentLessonDays, 14);
    expect(kLessonSize, 10);
    expect(kNewPerLesson, 2);
    expect(kNewPerDay, 8);
    expect(kNewPerDayFinished, 12);
    expect(kTeachPerDay, 2);
  });

  group('the day a lesson was added', () {
    test('is the day its sheet was marked studied, words or grammar', () {
      final added = lessonAddedDays(small, studiedEvents: [
        studiedEvent(1, true, 390),
        studiedEvent(2, true, 395, kind: StudiedKind.grammar),
      ]);
      expect(added, {'L01.1': 390, 'L01.2': 390, 'L02.1': 395});
    });

    test('a sheet marked off again has no added day', () {
      final added = lessonAddedDays(small, studiedEvents: [
        studiedEvent(1, true, 390),
        studiedEvent(1, false, 392),
      ]);
      expect(added, isEmpty);
    });

    test('a first lesson answer adds a lesson on its day, the earlier day wins',
        () {
      final added = lessonAddedDays(small, studiedEvents: [
        studiedEvent(1, true, 396),
      ], attempts: [
        lessonAttempt('c', 393),
        lessonAttempt('c', 398),
        lessonAttempt('a', 399),
        lessonAttempt('e', 397, source: Source.lessonRepeat),
      ]);
      expect(added, {'L01.1': 396, 'L01.2': 393, 'L03.1': 397});
    });

    test('a practice answer adds no lesson', () {
      final added = lessonAddedDays(small,
          attempts: [lessonAttempt('d', 390, source: Source.review)]);
      expect(added, isEmpty);
    });
  });

  group('the recent unfinished lessons', () {
    test('take a lesson added 13 days ago and leave one added 14 days ago', () {
      expect(addedRecently(today - (kRecentLessonDays - 1), today), isTrue);
      expect(addedRecently(today - kRecentLessonDays, today), isFalse);
      expect(addedRecently(today, today), isTrue);

      final standing = LessonStanding(
        sheets: small,
        addedDays: {
          'L01.1': today - 14,
          'L01.2': today - 13,
          'L02.1': today,
        },
        done: const {},
      );
      expect(ids(standing.recentUnfinished(today)), ['L01.2', 'L02.1']);
      expect(standing.newItemScope(today), {'c', 'd'});
    });

    test('leave out a finished lesson and a lesson never added', () {
      final standing = LessonStanding(
        sheets: small,
        addedDays: {'L01.1': today - 1, 'L01.2': today - 1},
        done: const {'L01.1'},
      );
      expect(ids(standing.recentUnfinished(today)), ['L01.2']);
      expect(standing.newItemScope(today), {'c'});
    });
  });

  group('home\'s one lesson', () {
    test(
        'is the oldest unfinished lesson, the others follow for Choose another',
        () {
      final standing = LessonStanding(
        sheets: small,
        addedDays: {'L01.1': 380, 'L01.2': 380, 'L02.1': 370},
        done: const {'L02.1'},
      );
      expect(standing.oldestUnfinished?.id, 'L01.1');
      expect(ids(standing.unfinished), ['L01.1', 'L01.2', 'L03.1']);
    });

    test(
        'ties by added day go in sheet order, and a lesson never added comes last',
        () {
      final standing = LessonStanding(
        sheets: small,
        addedDays: {'L03.1': 390, 'L01.2': 390},
        done: const {},
      );
      expect(ids(standing.unfinished), ['L01.2', 'L03.1', 'L01.1', 'L02.1']);
      expect(standing.oldestUnfinished?.id, 'L01.2');
    });

    test('a new learner gets the course\'s first lesson', () {
      final standing =
          LessonStanding(sheets: small, addedDays: const {}, done: const {});
      expect(standing.oldestUnfinished?.id, 'L01.1');
    });

    test('is none when every lesson is finished', () {
      final standing = LessonStanding(
        sheets: small,
        addedDays: const {},
        done: const {'L01.1', 'L01.2', 'L02.1', 'L03.1'},
      );
      expect(standing.oldestUnfinished, isNull);
      expect(standing.unfinished, isEmpty);
    });

    test(
        'reads the record: studied sheets, lesson answers and finished lessons',
        () async {
      final store = JpStoreMemory();
      final first = sheets.first;
      final second = sheets[1];
      await studyOn(store, {first.number!, second.number!}, today - 30);
      await store.markLessonDone(first.lessons.first.id,
          atUtc: atDay(today - 20).toUtc());
      final standing = await readLessonStanding(store, sheets);
      expect(standing.done, {first.lessons.first.id});
      expect(standing.addedDays[second.lessons.first.id], today - 30);
      final expected = first.lessons.length > 1
          ? first.lessons[1].id
          : second.lessons.first.id;
      expect(standing.oldestUnfinished?.id, expected);
    });
  });

  group('daily practice New', () {
    test('comes only from a sheet added in the window, never from an older one',
        () async {
      final old = wordSheet();
      final recent = wordSheet(skip: {old.number!});
      final store = JpStoreMemory();
      await studyOn(store, {old.number!}, today - 20);
      await studyOn(store, {old.number!, recent.number!}, today - 3);

      final plan = await practice(store);
      final scope = scoredIn(recent.lessons);
      expect(newIds(plan), isNotEmpty);
      expect(onlyFoundationOutside(plan, scope), isTrue,
          reason: '${plan.entries}');
      expect(newIds(plan).intersection(scoredIn(old.lessons)), isEmpty);
    });

    test(
        'a sheet added 13 days ago gives New, one added 14 days ago gives no '
        'lesson New', () async {
      final sheet = wordSheet();
      final inWindow = JpStoreMemory();
      await studyOn(inWindow, {sheet.number!}, today - 13);
      expect(lessonNewIds(await practice(inWindow)), isNotEmpty);

      final outside = JpStoreMemory();
      await studyOn(outside, {sheet.number!}, today - 14);
      final plan = await practice(outside);
      expect(lessonNewIds(plan), isEmpty, reason: '${plan.entries}');
      expect(
          plan
              .section(PlanSection.newItems)
              .every((e) => catalog.byId(e.itemId)?.isFoundation ?? false),
          isTrue,
          reason: '${plan.entries}');
    });

    test('a finished lesson gives no lesson New', () async {
      final sheet = wordSheet(lessons: 2);
      final store = JpStoreMemory();
      await studyOn(store, {sheet.number!}, today - 2);
      await store.markLessonDone(sheet.lessons.first.id,
          atUtc: atDay(today - 1).toUtc());

      final plan = await practice(store);
      expect(newIds(plan), isNotEmpty);
      expect(
          newIds(plan).intersection(scoredIn([sheet.lessons.first])), isEmpty);

      for (final l in sheet.lessons) {
        await store.markLessonDone(l.id, atUtc: atDay(today - 1).toUtc());
      }
      expect(lessonNewIds(await practice(store)), isEmpty);
    });

    test('a goal item outside the recent lessons waits', () async {
      final sheet = wordSheet();
      final lesson = sheet.lessons.firstWhere((l) => scoredIn([l]).length >= 3);
      final goalIds = scoredIn([lesson]).toList();
      final goals = GoalSnapshot(
          bigGoals: [bigGoal()], smallGoals: [smallGoal('s1', goalIds)]);
      final store = JpStoreMemory();

      final waiting = await practice(store, goals: goals);
      expect(newIds(waiting), isEmpty, reason: '${waiting.entries}');

      // A first lesson answer adds the lesson, so its goal items become New.
      await lessonAnswer(store, catalog.byId(goalIds.first)!, today - 1);
      final plan = await practice(store, goals: goals);
      expect(newIds(plan), isNotEmpty);
      expect(goalIds.toSet().containsAll(newIds(plan)), isTrue);
    });

    test('with nothing studied, the first-course fallback waits for a lesson',
        () async {
      final store = JpStoreMemory();
      final none = await practice(store);
      expect(newIds(none), isEmpty, reason: '${none.entries}');

      final sheet = wordSheet();
      final lesson = sheet.lessons.firstWhere((l) => scoredIn([l]).length >= 3);
      final first = catalog.byId(scoredIn([lesson]).first)!;
      await lessonAnswer(store, first, today - 1);

      final plan = await practice(store);
      expect(newIds(plan), isNotEmpty);
      expect(scoredIn([lesson]).containsAll(newIds(plan)), isTrue,
          reason: '${plan.entries}');
      expect(newIds(plan), isNot(contains(first.id)));
    });

    test('keeps the D17 numbers: 10 items, at most 2 New', () async {
      final store = JpStoreMemory();
      await studyOn(store, {for (final s in sheets) s.number!}, today - 1);
      final plan = await practice(store);
      expect(plan.entries.length, lessThanOrEqualTo(kLessonSize));
      expect(plan.section(PlanSection.newItems).length,
          inInclusiveRange(1, kNewPerLesson));
      expect(plan.newCap, kNewPerDay);
    });

    test(
        'a foundation item sits on no lesson, so a grammar point\'s conjugation '
        'idea still opens before it (operator ruling 2026-12-17)', () async {
      // A grammar point of a lesson whose prereqs are all askable foundation items.
      bool askableFoundation(String id) {
        final d = catalog.byId(id);
        return d != null && d.isFoundation && d.scoredProbes.isNotEmpty;
      }

      late final LessonSheet sheet;
      late final ItemDef point;
      search:
      for (final s in sheets) {
        for (final l in s.lessons) {
          for (final i in l.items) {
            final d = catalog.byId(i.id);
            if (d != null &&
                d.kind == ItemKind.grammar &&
                d.scoredProbes.isNotEmpty &&
                d.prereqs.isNotEmpty &&
                d.prereqs.every(askableFoundation)) {
              sheet = s;
              point = d;
              break search;
            }
          }
        }
      }
      final ideas = point.prereqs.toSet();
      // Foundation items sit on no lesson, so no lesson's scope holds them.
      for (final s in sheets) {
        for (final l in s.lessons) {
          expect(scoredIn([l]).intersection(ideas), isEmpty);
        }
      }

      // Every other item is already in Learning, from practice answers that add no lesson.
      final store = JpStoreMemory();
      for (final i in catalog.items) {
        if (i.scoredProbes.isEmpty ||
            i.id == point.id ||
            ideas.contains(i.id)) {
          continue;
        }
        await lessonAnswer(store, i, today - 1, source: Source.review);
      }
      await studyOn(store, {sheet.number!}, today - 1,
          grammar: {sheet.number!});

      final plan = await practice(store);
      final order = [for (final e in plan.entries) e.itemId];
      expect(newIds(plan).intersection(ideas), isNotEmpty,
          reason: 'the conjugation idea is New: ${plan.entries}');
      if (order.contains(point.id)) {
        for (final idea in ideas) {
          expect(order.indexOf(idea),
              inInclusiveRange(0, order.indexOf(point.id) - 1),
              reason: '$idea opens before ${point.id}: ${plan.entries}');
        }
      }
    });

    test('a learner with no lesson answer gets no lesson-scoped New', () async {
      final store = JpStoreMemory();
      final plan = await practice(store);
      expect(newIds(plan), isEmpty, reason: '${plan.entries}');
    });

    test('a build with no lesson cut keeps the older New sources', () async {
      final store = JpStoreMemory();
      await studyOn(store, {wordSheet().number!}, today - 60);
      final plan = await buildPlan(
        day: today,
        store: store,
        catalog: catalog,
        clock: FixedClock(atDay(today)),
        scheduler: scheduler,
      );
      expect(plan.section(PlanSection.newItems), isNotEmpty);
    });
  });
}
