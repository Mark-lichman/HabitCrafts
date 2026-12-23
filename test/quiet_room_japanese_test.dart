// Widget tests for the Japanese home, which is Tonight (plan 2026-11-02, Task 27, D20; plan
// 2026-11-30, Task 11, End state 15): the launch it resolves before it builds (the seed
// confirmation on a first launch, the daily practice card on today, resume and done), the launch
// it resolves again when a warm app meets a new local day, the card count and its parts read
// from a memory store, the done state ("Done. Close the app.", what the practice moved on the goal,
// and the Extra practice card), all drawn by the Tonight card it shares with the signed-in
// Today (tonight_card.dart, Task 25; quiet_room_today_tonight_test.dart), the mastered count,
// the kept rate and the study nights line (no session dots, D6), the core skills (Task 12:
// Words and Grammar as Mastered and studied out of everything on the sheets, Listening and
// Conversation at a named level), the quiet links, the bottom nav of Today, Lessons and Topics
// (a tab tap under the router is a `go` on the route the home is on, so the State and a
// dismissed Welcome back survive it, a tap on a home an errorBuilder serves lands on `/`, and
// nav.dart's named route reads the tab), and the absence of the old hub's
// hero, rows, number strip, search and use strip (search and By use live in Topics,
// topics_widget_test.dart).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget, kDiscussWithMari;
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart'
    show MasteryDebugWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/lessons_path_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed_confirm_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart'
    show StudiedKind, setStudied;
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart'
    show kV2CanUseIt, kV2SelfCheckPrefix;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightCard, kTonightLabel;
import 'package:habit_craft/components/pages/quiet_room_mastery/topics_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart'
    show ItemStage, stageOf;
import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/backend/push_notifications/push_notifications_handler.dart';
import 'package:habit_craft/components/pages/quiet_room_auth/quiet_room_login_widget.dart'
    show QuietRoomLoginWidget;
import 'package:habit_craft/flutter_flow/nav/nav.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart';

/// Nobody signed in, with the app's splash off: `createRouter` then builds the login for `/`
/// and the Japanese home only at its named route, instead of the splash image.
class _SignedOut extends BaseAuthUser {
  @override
  bool get loggedIn => false;
  @override
  bool get emailVerified => false;
  @override
  AuthUserInfo get authUserInfo => const AuthUserInfo();
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String password) => null;
  @override
  Future? sendEmailVerification() => null;
}

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// A store whose first-launch seed ran on [day0]. [into] is the store to seed, else a new one.
Future<JpStoreMemory> seededStore({JpStoreMemory? into}) async {
  final store = into ?? JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  return store;
}

/// A memory store that counts its day-record reads: every launch resolution reads today's
/// record first, so the count tells whether the hub resolved the launch again.
class DayReadsStore extends JpStoreMemory {
  int dayReads = 0;

  @override
  Future<DayRecord?> day(int day) {
    dayReads++;
    return super.day(day);
  }
}

/// A memory store whose day-record read fails once [failing] is set, so no launch can
/// resolve.
class _DayReadFailsStore extends JpStoreMemory {
  bool failing = false;

  @override
  Future<DayRecord?> day(int day) => failing
      ? Future.error(StateError('jp store: database is locked'))
      : super.day(day);
}

/// A memory store whose read of every item state fails for the core skills once [failing] is
/// set. The core skills read nothing else (studied counts the items past Seed, plan
/// 2026-12-16-sheet-upload-and-extraction, Task 14), so they cannot load. The launch and the
/// home lesson read the same states and still succeed: the read fails only when
/// `loadCoreSkills` makes it, which calls it before its first await.
class _CoreSkillsReadFailsStore extends JpStoreMemory {
  bool failing = false;

  @override
  Future<Map<String, MasteryState>> allMastery() =>
      failing && StackTrace.current.toString().contains('loadCoreSkills')
          ? Future.error(StateError('jp store: database is locked'))
          : super.allMastery();
}

/// Pumps the hub on [store] at [day], and lets the launch resolve. A test that moves the day
/// under the warm hub passes its own [clock] and sets it later.
Future<void> pumpHub(WidgetTester tester, JpStore store,
    {int day = day0,
    Map<String, Object> prefs = const {},
    FixedClock? clock,
    GoalSource goals = const EmptyGoalSource()}) async {
  await pumpStudyScreen(
      tester,
      QuietRoomJapaneseWidget(
          store: store,
          catalog: catalog,
          clock: clock ?? FixedClock(at(day)),
          goals: goals),
      prefs: prefs);
  await settle(tester);
}

/// A goal source that hands back one fixed snapshot.
class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// One active big goal with one small goal over [itemIds], started on [day0].
GoalSnapshot goalOver(List<String> itemIds, {String canDo = 'I can greet.'}) =>
    GoalSnapshot(bigGoals: const [
      BigGoal(
        id: 'b',
        why: 'To talk.',
        endState: 'A chat.',
        startDay: day0 - 30,
        dueDay: day0 + 100,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
      ),
    ], smallGoals: [
      SmallGoal(
        id: 's',
        bigGoalId: 'b',
        canDo: canDo,
        itemIds: itemIds,
        startDay: day0 - 30,
        endDay: day0 + 30,
        milestoneDay: day0 + 28,
        keyPhrase: 'こんにちは',
        successQuestions: const ['One?', 'Two?', 'Three?'],
      ),
    ]);

/// Sends one lifecycle event to the app, as the OS would, and lets the hub react.
Future<void> lifecycle(WidgetTester tester, AppLifecycleState state) async {
  tester.binding.handleAppLifecycleStateChanged(state);
  await settle(tester);
}

/// A store whose [day0] session is finished. [into] is the store to build it in.
Future<JpStoreMemory> doneStore({JpStoreMemory? into}) async {
  final store = await seededStore(into: into);
  final launch = await onLaunch(at(day0), store, catalog);
  await store.putDay(launch.record!.copyWith(position: 5, completed: true));
  return store;
}

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Finder seedPill(String kind, int lesson) =>
    find.byKey(ValueKey('seed-$kind-$lesson'));

bool pillOn(WidgetTester tester, String kind, int lesson) =>
    tester.widget<QrPill>(seedPill(kind, lesson)).on;

/// A queue entry of [section], for a hand-built plan. [teach] opens it with a teach card.
Map<String, dynamic> entryJson(String id, PlanSection section,
        {bool teach = false}) =>
    {
      'itemId': id,
      'kind': ItemKind.word.name,
      'part': section.name,
      'costSeconds': 15,
      'wasDue': true,
      'teach': teach,
    };

/// The cards the parts of a hero line name: a new part counts its "(N cards)" when it has
/// one, else its items; practice and surprise checks count as they read. A line with one part
/// names the count once (#323): that part is the whole count.
int cardParts(String line) {
  final parts = line.substring(line.indexOf(': ') + 2).split(', ');
  if (parts.length == 1) {
    return int.parse(RegExp(r'^(\d+)').firstMatch(line)!.group(1)!);
  }
  var sum = 0;
  for (final p in parts) {
    final cards = RegExp(r'\((\d+) cards?\)').firstMatch(p);
    sum += int.parse(
        cards?.group(1) ?? RegExp(r'^(\d+)').firstMatch(p)!.group(1)!);
  }
  return sum;
}

/// A plan with no entries, for the hero line's format.
DayPlan emptyPlan() => DayPlan(
      day: day0,
      builtAtUtc: at(day0).toUtc(),
      entries: const [],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.values.first,
      stretchOffer: true,
      catchUpOffer: false,
    );

void main() {
  setUpAll(holdHttpRequests);

  group('launch', () {
    testWidgets('a launch that fails is reported and the card says so',
        (tester) async {
      final store = _DayReadFailsStore();
      await seededStore(into: store);
      store.failing = true;
      final capture = CaughtCapture();
      await pumpHub(tester, store);
      final reports = capture.stop();

      expect(
          find.textContaining("Could not load today's plan"), findsOneWidget);
      expect(reports, isNotEmpty);
      expect(capture.reasons.toSet(), {kLaunchFailureReason});
      expect(reports.first.error, isA<StateError>());
      expect(reports.first.fatal, isFalse);
    });

    testWidgets(
        'first launch opens the seed confirmation with the default ticks, '
        'and nothing is written before Confirm', (tester) async {
      final store = JpStoreMemory();
      await pumpHub(tester, store);

      expect(find.text('Which lessons have you studied?'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      expect(find.byKey(const ValueKey('today-card')), findsNothing);

      final words = catalogLessons(catalog, ItemKind.word);
      final grammar = catalogLessons(catalog, ItemKind.grammar);
      expect(words, containsAll([2, 30]));
      expect(grammar, containsAll([26, 31, 32]));
      for (final l in words) {
        expect(pillOn(tester, 'word', l), l >= 2 && l <= 30,
            reason: 'word lesson $l');
      }
      for (final l in grammar) {
        expect(pillOn(tester, 'grammar', l), l >= 26 && l <= 31,
            reason: 'grammar lesson $l');
      }
      expect(await store.seeds(), isEmpty);
      expect(await store.meta(kSeedFlag), isNull);
      expect(await store.lastDay(), isNull);
    });

    testWidgets(
        'the last grammar lesson opened past 31 extends the grammar ticks to it',
        (tester) async {
      await pumpHub(tester, JpStoreMemory(),
          prefs: {kLastGrammarLessonKey: 33});
      expect(pillOn(tester, 'grammar', 31), isTrue);
      expect(pillOn(tester, 'grammar', 32), isTrue);
      expect(pillOn(tester, 'grammar', 33), isTrue);
      expect(pillOn(tester, 'grammar', 34), isFalse);
    });

    test('a last grammar lesson inside the range never unticks one', () {
      final words = catalogLessons(catalog, ItemKind.word).toSet();
      for (final last in [null, 20, 26, 28, 31]) {
        final ticks = defaultSeedLessons(catalog, lastGrammarLesson: last);
        expect(ticks.grammarLessons, {26, 27, 28, 29, 30, 31},
            reason: 'last $last');
        expect(ticks.wordLessons,
            {for (var l = 2; l <= 30; l++) l}.intersection(words));
      }
    });

    testWidgets(
        'Confirm seeds the ticked lessons only, imports the v2 keys, writes no '
        'attempt, and opens the hub', (tester) async {
      final store = JpStoreMemory();
      final skipped = catalog.items
          .firstWhere((i) => i.kind == ItemKind.grammar && i.lesson == 27);
      await pumpHub(tester, store,
          prefs: {'$kV2SelfCheckPrefix${skipped.id}': kV2CanUseIt});

      await tester.tap(seedPill('word', 5));
      await tester.tap(seedPill('grammar', 27));
      await tester.pump();
      expect(pillOn(tester, 'word', 5), isFalse);
      expect(pillOn(tester, 'grammar', 27), isFalse);

      await tester.tap(find.text('Confirm'));
      await settle(tester);

      final seeded = {for (final e in await store.seeds()) e.itemId};
      bool any(ItemKind kind, int lesson) => catalog.items.any(
          (i) => i.kind == kind && i.lesson == lesson && seeded.contains(i.id));
      expect(any(ItemKind.word, 5), isFalse,
          reason: 'an unticked lesson stays New');
      expect(any(ItemKind.grammar, 27), isFalse);
      expect(any(ItemKind.word, 6), isTrue);
      expect(any(ItemKind.grammar, 28), isTrue);
      // The v2 keys came in through the migration: prefs and the grammar went together.
      expect((await store.notes())[skipped.id], isNotNull);
      // PIN-7: the seed is no answer.
      expect(await store.attempts(), isEmpty);
      expect(await store.allMastery(), isEmpty);
      expect(await store.allSrs(), isEmpty);

      // Then Today, with today's plan.
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text(masteredLine(0)), findsOneWidget);
    });
  });

  group('Today card', () {
    testWidgets(
        'shows one card count, then its parts, from the plan in the memory store, '
        'and Start; no minutes', (tester) async {
      final store = await seededStore();
      await pumpHub(tester, store);

      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final line = todaySectionsLine(plan);
      final card = find.byKey(const ValueKey('today-card'));
      expect(
          find.descendant(of: card, matching: find.text(line)), findsOneWidget);
      // One card count, and parts that add up to it (End state 15).
      final total = RegExp(r'^(\d+) cards?: ').firstMatch(line);
      expect(total, isNotNull, reason: line);
      final cards =
          plan.entries.length + plan.entries.where((e) => e.teach).length;
      expect(int.parse(total!.group(1)!), cards);
      expect(cardParts(line), cards, reason: line);
      expect(find.descendant(of: card, matching: find.text('Start')),
          findsOneWidget);
      expect(find.text('Resume'), findsNothing);
      // The home lesson card prints "N min" (homeLessonMinutesLine), so the guard is scoped
      // to the practice card and matches the bare "min" form as well as "minute(s)".
      expect(
          find.descendant(
              of: card,
              matching: find.textContaining(RegExp(r'\bmin(ute)?s?\b'))),
          findsNothing,
          reason: 'the practice card shows no minutes');
    });

    test(
        'the hero line is one card count, then new (with its teach cards), practice '
        'and surprise checks, and the parts add up', () {
      var n = 0;
      List<Map<String, dynamic>> many(int count, PlanSection s,
              {bool teach = false}) =>
          [
            for (var i = 0; i < count; i++)
              entryJson('x${n++}', s, teach: teach)
          ];
      DayPlan planOf(List<Map<String, dynamic>> entries) =>
          DayPlan.fromJson({...emptyPlan().toJson(), 'entries': entries});

      final plan = planOf([
        ...many(2, PlanSection.newItems, teach: true),
        ...many(5, PlanSection.practice),
        ...many(3, PlanSection.keep),
      ]);
      expect(todaySectionsLine(plan),
          '12 cards: 2 new (4 cards), 5 practice, 3 surprise checks');
      // A stored stretch from before the daily practice adds no part: the count is the plan's.
      final stretched = DayPlan.fromJson({
        ...emptyPlan().toJson(),
        'entries': many(2, PlanSection.practice),
        'stretchEntries': many(4, PlanSection.newItems),
      });
      expect(stretched.stretchOffer, isTrue);
      expect(stretched.stretchEntries, hasLength(4));
      expect(todaySectionsLine(stretched), '2 cards: all practice');

      // New on a sheet opens with no teach card: its cards are its items.
      expect(
          todaySectionsLine(planOf([
            ...many(1, PlanSection.newItems, teach: true),
            ...many(1, PlanSection.newItems),
            ...many(1, PlanSection.keep),
          ])),
          '4 cards: 2 new (3 cards), 1 surprise check');
      expect(
          todaySectionsLine(planOf([
            ...many(2, PlanSection.newItems),
            ...many(6, PlanSection.practice),
          ])),
          '8 cards: 2 new, 6 practice');
      expect(
          todaySectionsLine(planOf(many(1, PlanSection.newItems, teach: true))),
          '2 cards: 1 new item to learn');
      expect(todaySectionsLine(emptyPlan()), '');

      for (final line in [
        todaySectionsLine(plan),
        '4 cards: 2 new (3 cards), 1 surprise check',
      ]) {
        final total = int.parse(RegExp(r'^(\d+)').firstMatch(line)!.group(1)!);
        expect(cardParts(line), total, reason: line);
      }
    });

    testWidgets('a session already under way shows Resume', (tester) async {
      final store = await seededStore();
      final launch = await onLaunch(at(day0), store, catalog);
      await store.putDay(launch.record!.copyWith(position: 3));
      await pumpHub(tester, store);

      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      final cards = launch.plan!.entries.length +
          launch.plan!.entries.where((e) => e.teach).length;
      final before = launch.plan!.entries.take(3);
      final answered = 3 + before.where((e) => e.teach).length;
      expect(find.text('$answered of $cards answered'), findsOneWidget);
    });

    testWidgets(
        'the resume line counts cards like the hero line: a teach entry passed is two',
        (tester) async {
      final store = await seededStore();
      final launch = await onLaunch(at(day0), store, catalog);
      final words =
          catalog.items.where((i) => i.kind == ItemKind.word).toList();
      final plan = DayPlan.fromJson({
        ...emptyPlan().toJson(),
        'entries': [
          entryJson(words[0].id, PlanSection.newItems, teach: true),
          entryJson(words[1].id, PlanSection.practice),
          entryJson(words[2].id, PlanSection.keep),
        ],
      });
      await store.putDay(launch.record!
          .copyWith(plan: jsonEncode(plan.toJson()), position: 1));
      await pumpHub(tester, store);

      final card = find.byKey(const ValueKey('today-card'));
      expect(
          find.descendant(
              of: card, matching: find.text(todaySectionsLine(plan))),
          findsOneWidget);
      expect(todaySectionsLine(plan), startsWith('4 cards: '));
      // The teach entry passed is its teach card and its pick: 2 of the 4 cards.
      expect(
          tester.widget<Text>(find.byKey(const ValueKey('home-answered'))).data,
          '2 of 4 answered');
      expect(find.text('1 of 3 answered'), findsNothing,
          reason: 'entries are no unit on the card');
      expect(find.text('Resume'), findsOneWidget);
    });

    test('the resume line counts the cards before the position', () {
      DayPlan planOf(List<Map<String, dynamic>> entries) =>
          DayPlan.fromJson({...emptyPlan().toJson(), 'entries': entries});
      final teachFirst = planOf([
        entryJson('a', PlanSection.newItems, teach: true),
        entryJson('b', PlanSection.newItems),
        entryJson('c', PlanSection.practice),
      ]);
      expect(answeredLine(teachFirst, 0), '0 of 4 answered');
      expect(answeredLine(teachFirst, 1), '2 of 4 answered');
      expect(answeredLine(teachFirst, 3), '4 of 4 answered');
      final teachLast = planOf([
        entryJson('a', PlanSection.newItems),
        entryJson('b', PlanSection.newItems, teach: true),
        entryJson('c', PlanSection.practice),
      ]);
      expect(answeredLine(teachLast, 1), '1 of 4 answered');
      expect(answeredLine(teachLast, 2), '3 of 4 answered');
      // A position past the end reads every card, never more.
      expect(answeredLine(teachLast, 9), '4 of 4 answered');
      expect(answeredLine(emptyPlan(), 0), '0 of 0 answered');
    });

    testWidgets(
        'a finished day shows "Done. Close the app.", what the practice moved, and the '
        'Extra practice card; no Start', (tester) async {
      await pumpHub(tester, await doneStore());

      final card = find.byKey(const ValueKey('today-card'));
      expect(find.descendant(of: card, matching: find.text(kDoneCloseApp)),
          findsOneWidget);
      expect(find.text('Done for today'), findsNothing);
      expect(
          find.descendant(
              of: card, matching: find.byKey(const ValueKey('home-moved'))),
          findsOneWidget);
      expect(find.text(movedLine(const LessonMoved())), findsOneWidget);
      final extra = find.byKey(const ValueKey('extra-card'));
      expect(extra, findsOneWidget);
      expect(find.descendant(of: extra, matching: find.text(kExtraPractice)),
          findsOneWidget);
      expect(
          find.descendant(of: extra, matching: find.text(kExtraPracticeStart)),
          findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.text('Resume'), findsNothing);
    });

    testWidgets(
        'the daily practice card and the Extra practice card are the shared Tonight card '
        '(Task 25)', (tester) async {
      await pumpHub(tester, await doneStore());
      final tonight = find.byType(TonightCard);
      expect(tonight, findsOneWidget);
      for (final key in ['today-card', 'extra-card']) {
        expect(
            find.descendant(of: tonight, matching: find.byKey(ValueKey(key))),
            findsOneWidget,
            reason: key);
      }
      expect(find.descendant(of: tonight, matching: find.text(kTonightLabel)),
          findsOneWidget);
    });

    testWidgets('a day under way shows no Extra practice card', (tester) async {
      await pumpHub(tester, await seededStore());
      expect(find.byKey(const ValueKey('extra-card')), findsNothing);
      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.byKey(const ValueKey('home-moved')), findsNothing);
    });

    testWidgets(
        'Extra practice opens a session on an extra plan, and the day keeps its '
        'finished daily practice', (tester) async {
      final store = await doneStore();
      final before = (await store.day(day0))!;
      await pumpHub(tester, store);

      await tester.tap(find.text(kExtraPracticeStart));
      await settle(tester);

      final session = find.byType(SessionWidget);
      expect(session, findsOneWidget);
      final plan = tester.widget<SessionWidget>(session).plan;
      expect(plan.extra, isTrue);
      expect(plan.entries, isNotEmpty);
      expect(plan.section(PlanSection.keep), isEmpty,
          reason: 'extra practice has no surprise checks');
      final after = (await store.day(day0))!;
      expect(after.plan, before.plan,
          reason: "the daily practice's plan stays");
      expect(after.completed, isTrue);
      expect(after.position, before.position);

      Navigator.of(tester.element(session)).pop();
      await settle(tester);
      expect(find.text(kDoneCloseApp), findsOneWidget);
    });

    testWidgets(
        'after a reset with nothing studied and one lesson taken, Extra practice '
        "opens that lesson's items, each taught (#322, #453)", (tester) async {
      // A seed with no studied lesson, then one lesson answer: New teaches that lesson.
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      final lesson = await takeFirstLesson(store);
      final launch = await onLaunch(at(day0), store, catalog);
      await store.putDay(launch.record!.copyWith(completed: true));
      await pumpHub(tester, store);

      await tester.ensureVisible(find.text(kExtraPracticeStart));
      await tester.tap(find.text(kExtraPracticeStart));
      await settle(tester);
      final session = find.byType(SessionWidget);
      expect(session, findsOneWidget);
      final plan = tester.widget<SessionWidget>(session).plan;
      expect(plan.extra, isTrue);
      final fresh = plan.section(PlanSection.newItems);
      expect(fresh, isNotEmpty);
      expect(fresh.every((e) => e.teach), isTrue);
      // Extra practice takes New by the daily rule: only from the lesson taken.
      expect(fresh.every((e) => lesson.contains(e.itemId)), isTrue,
          reason: '$fresh');
    });

    testWidgets(
        'with a stored goal, the done card says what the practice moved on it',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      final other = catalog.ofKind(ItemKind.word)[1];
      // Every scored probe right on 3 days ends Learning on day0 (plan 2026-11-30, Task 3).
      for (final it in [item, other]) {
        for (final d in [day0 - 2, day0 - 1, day0]) {
          for (final p in it.scoredProbes) {
            await record(store, answer(it, d, Grade.clear, probe: p));
          }
        }
      }
      expect((await store.mastery(item.id))!.status, MasteryStatus.waiting);
      await doneStore(into: store);
      await pumpHub(tester, store,
          goals: _FixedGoals(goalOver([item.id], canDo: 'I can say hi.')));

      // The other word left Learning too, but it is on no goal.
      expect(
          find.text(movedLine(const LessonMoved(
              onGoal: true, leftLearning: 1, ready: ['I can say hi.']))),
          findsOneWidget);
      expect(find.text('On your goal: 1 left Learning'), findsOneWidget);
      expect(find.text('Ready: I can say hi.'), findsOneWidget);
    });

    testWidgets("Start opens the Review session on today's plan",
        (tester) async {
      final store = await seededStore();
      await pumpHub(tester, store);

      await tester.tap(find.text('Start'));
      await settle(tester);

      expect(find.byType(SessionWidget), findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(find.text(sectionPosition(plan, 0)), findsOneWidget);
    });
  });

  // Each app caller of onLaunch passes the course lessons, so the stored plan takes New by
  // one rule whichever screen builds it first. With nothing studied and no lesson taken, a
  // caller that drops the lessons stores New from the old rule, and its case fails.
  group('every onLaunch caller passes the lessons (#453)', () {
    /// A seed with no studied lesson and no stored day plan.
    Future<JpStoreMemory> noLessonStore() async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      expect(await store.day(day0), isNull);
      return store;
    }

    Future<void> expectNoNew(JpStore store) async {
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(plan.section(PlanSection.newItems), isEmpty);
    }

    testWidgets('the Japanese home stores a plan with no New', (tester) async {
      final store = await noLessonStore();
      await pumpHub(tester, store);
      await expectNoNew(store);
    });

    testWidgets('the review page stores a plan with no New', (tester) async {
      final store = await noLessonStore();
      await pumpStudyScreen(
          tester,
          QuietRoomReviewPage(
              store: store, catalog: catalog, clock: FixedClock(at(day0))));
      await settle(tester);
      await expectNoNew(store);
    });

    testWidgets('Welcome back with no launch stores a plan with no New',
        (tester) async {
      final store = await noLessonStore();
      await pumpStudyScreen(
          tester,
          WelcomeBackWidget(
              store: store, catalog: catalog, clock: FixedClock(at(day0))));
      await settle(tester);
      await expectNoNew(store);
    });
  });

  // The hub is the app's home and stays warm overnight, so the launch resolved at start is
  // stale by morning. The store is the oracle: today's record exists only once the launch
  // ran again for the new day.
  group('a warm hub on a new day (End state 6)', () {
    testWidgets(
        'a resume on the next day replaces the end card with the new plan and Start; '
        'inactive, hidden and paused on that day change nothing',
        (tester) async {
      final store = await doneStore();
      final clock = FixedClock(at(day0));
      await pumpHub(tester, store, clock: clock);
      expect(find.text(kDoneCloseApp), findsOneWidget);

      clock.set(at(day0 + 1));
      // The states on the way to the background and back, in the order the framework
      // allows them. Only resumed is the app in front again.
      await lifecycle(tester, AppLifecycleState.inactive);
      await lifecycle(tester, AppLifecycleState.hidden);
      await lifecycle(tester, AppLifecycleState.paused);
      await lifecycle(tester, AppLifecycleState.hidden);
      await lifecycle(tester, AppLifecycleState.inactive);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(await store.day(day0 + 1), isNull);

      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0 + 1))!.plan);
      expect(plan.returnMode, isFalse);
      expect(find.text(todaySectionsLine(plan)), findsOneWidget);
      // Yesterday stays finished: a relaunch rewrites no earlier day (PIN-9).
      expect((await store.day(day0))!.completed, isTrue);
    });

    testWidgets('a resume on the same day leaves the launch alone',
        (tester) async {
      final store = DayReadsStore();
      await doneStore(into: store);
      await pumpHub(tester, store);
      final reads = store.dayReads;
      expect(reads, greaterThan(0), reason: 'the first launch read the record');

      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(store.dayReads, reads, reason: 'no second launch resolution');
    });

    testWidgets(
        'a resume behind the session waits: the new day resolves when the session '
        'returns, after its answers', (tester) async {
      final store = await seededStore();
      final clock = FixedClock(at(day0));
      await pumpHub(tester, store, clock: clock);
      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(find.byType(SessionWidget), findsOneWidget);

      clock.set(at(day0 + 1));
      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.byType(SessionWidget), findsOneWidget);
      expect(await store.day(day0 + 1), isNull,
          reason: 'tomorrow is not built under a session still under way');

      Navigator.of(tester.element(find.byType(SessionWidget))).pop();
      await settle(tester);
      expect(find.byType(SessionWidget), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(await store.day(day0 + 1), isNotNull);
    });

    testWidgets(
        'a study screen that returns on a new day brings the new plan with it',
        (tester) async {
      final store = await doneStore();
      final clock = FixedClock(at(day0));
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => QuietRoomJapaneseWidget(
                store: store, catalog: catalog, clock: clock)),
        // A quiet link opens a drill screen on top of Today.
        GoRoute(
          name: QuietRoomDrillsWidget.routeName,
          path: QuietRoomDrillsWidget.routePath,
          builder: (_, __) => const Text('the drills'),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      expect(find.text(kDoneCloseApp), findsOneWidget);

      await tester.tap(find.text('Conjugation'));
      await tester.pumpAndSettle();
      expect(find.text('the drills'), findsOneWidget);

      clock.set(at(day0 + 1));
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.text('the drills'), findsNothing);
      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(await store.day(day0 + 1), isNotNull);
    });
  });

  // The same day: a quiet link's screen can write attempts, so the done card reads the
  // record again when it returns, as Today's card does (quiet_room_today_tonight_test.dart).
  group('a quiet link reads the card again when its screen returns', () {
    for (final label in [
      'Conjugation',
      'Verb pairs',
      'Numbers and counters',
      kDiscussWithMari,
      'Study record',
      'Sign in to sync',
    ]) {
      testWidgets(
          '$label: an item that leaves Learning while it is up moves the done card',
          (tester) async {
        final store = JpStoreMemory();
        final item = catalog.ofKind(ItemKind.word).first;
        for (final d in [day0 - 2, day0 - 1]) {
          for (final p in item.scoredProbes) {
            await record(store, answer(item, d, Grade.clear, probe: p));
          }
        }
        await doneStore(into: store);

        GoRoute stub(String name, String path) => GoRoute(
            name: name, path: path, builder: (_, __) => Text('opened $name'));
        final router = GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (_, __) => QuietRoomJapaneseWidget(
                  store: store, catalog: catalog, clock: FixedClock(at(day0)))),
          stub(MasteryDebugWidget.routeName, MasteryDebugWidget.routePath),
          stub(DiscussListWidget.routeName, DiscussListWidget.routePath),
          stub(
              QuietRoomDrillsWidget.routeName, QuietRoomDrillsWidget.routePath),
          stub(kSignInRouteName, '/quietRoomLogin'),
        ]);
        addTearDown(router.dispose);
        await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
        await settle(tester);
        const before = 'Nothing left Learning today.';
        expect(movedLine(const LessonMoved()), before);
        expect(find.text(before), findsOneWidget);

        final link = find.widgetWithText(TextButton, label);
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(find.textContaining('opened '), findsOneWidget);

        for (final p in item.scoredProbes) {
          await record(store, answer(item, day0, Grade.clear, probe: p));
        }
        router.pop();
        await tester.pumpAndSettle();
        await settle(tester);

        const after = 'Today: 1 left Learning';
        expect(movedLine(const LessonMoved(leftLearning: 1)), after);
        expect(find.text(after), findsOneWidget);
        expect(find.text(before), findsNothing);
      });
    }
  });

  group('Today (D20)', () {
    testWidgets(
        'holds no number strip, hero, study rows, search box or use strip; '
        'the quiet links and the three tabs instead', (tester) async {
      await pumpHub(tester, await seededStore());

      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no search box');
      expect(find.byType(QrPill), findsNothing, reason: 'no strip of pills');
      expect(
          find.byWidgetPredicate(
              (w) => w is ListView && w.scrollDirection == Axis.horizontal),
          findsNothing,
          reason: 'no horizontal strip');
      // No lesson number on the home, but for the one lesson its lesson card suggests (plan
      // 2026-12-16-lessons-and-learning-tree, Task 13): no strip of numbers.
      final number = find.textContaining(RegExp(r'第\d+課'));
      final lessonCard = find.byKey(const ValueKey('home-lesson-card'));
      expect(
          find.descendant(of: lessonCard, matching: number).evaluate().length,
          number.evaluate().length,
          reason: 'no lesson number on the home outside the lesson card');
      expect(number.evaluate().length, lessThanOrEqualTo(1),
          reason: 'the lesson card names one lesson');
      for (final gone in [
        'START HERE',
        'CONTINUE',
        'Grammar lessons',
        'Vocabulary',
        'Verb pairs · が and を',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      for (final link in [
        'Conjugation',
        'Verb pairs',
        'Numbers and counters',
        'Study record',
        'Sign in to sync',
      ]) {
        expect(find.widgetWithText(TextButton, link), findsOneWidget,
            reason: link);
      }
      for (final tab in HomeTab.values) {
        final key = find.byKey(ValueKey('tab-${tab.name}'));
        expect(key, findsOneWidget, reason: tab.name);
        expect(find.descendant(of: key, matching: find.text(homeTabLabel(tab))),
            findsOneWidget);
      }
      // One loud object: Start is the only filled button.
      expect(find.byType(FilledButton), findsOneWidget);
    });

    testWidgets(
        'shows the mastered count and the kept rate over 30 days from the store',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      final probes = item.scoredProbes.toList();
      // Every scored probe right on 3 days ends Learning on day0 - 58 (plan 2026-11-30,
      // Task 3). Then 3 right surprise checks, one in each window: Mastered on day0 - 39.
      for (final d in [day0 - 60, day0 - 59, day0 - 58]) {
        for (final p in probes) {
          await record(store, answer(item, d, Grade.clear, probe: p));
        }
      }
      expect((await store.mastery(item.id))!.status, MasteryStatus.waiting);
      for (final d in [day0 - 56, day0 - 51, day0 - 39]) {
        await record(store, answer(item, d, Grade.clear, probe: probes.first));
      }
      expect((await store.mastery(item.id))!.status, MasteryStatus.mastered,
          reason: 'the 3 surprise checks master the word');
      // Two maintenance reviews in the window, one clear and one hinted; an early clear
      // and a Say-it answer are no review.
      await record(store, answer(item, day0 - 20, Grade.clear));
      await record(store, answer(item, day0 - 10, Grade.hinted));
      await record(
          store,
          answer(item, day0 - 5, Grade.clear,
              source: Source.early, wasDue: false));
      await seededStore(into: store);
      await pumpHub(tester, store);

      expect(
          keptRateOf(await store.attempts(), catalog.byId, day0),
          isA<KeptRate>()
              .having((r) => r.kept, 'kept', 1)
              .having((r) => r.reviews, 'reviews', 2));
      expect(find.text(masteredLine(1)), findsOneWidget);
      expect(find.text('Kept rate 50% over 30 days · 1 of 2'), findsOneWidget);
    });

    testWidgets('a record with no review of a Mastered item says so plainly',
        (tester) async {
      await pumpHub(tester, await seededStore());
      expect(find.text(masteredLine(0)), findsOneWidget);
      expect(find.text(keptRateLine(const KeptRate(kept: 0, reviews: 0))),
          findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets(
        'the habit line counts study nights from finished practices, and no session '
        'dots show (D6)', (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0 - 40, store, catalog,
          nowUtc: at(day0 - 40).toUtc());
      final plan = jsonEncode(emptyPlan().toJson());
      // Finished practices 38 days ago (past any 14-day window), 3 days ago and yesterday; a
      // practice left under way 2 days ago is no study night.
      await store
          .putDay(DayRecord(day: day0 - 38, plan: plan, completed: true));
      await store.putDay(DayRecord(day: day0 - 3, plan: plan, completed: true));
      await store.putDay(DayRecord(day: day0 - 2, plan: plan, position: 4));
      await store.putDay(DayRecord(day: day0 - 1, plan: plan, completed: true));
      await pumpHub(tester, store);

      expect((await loadHomeRecord(store, catalog.byId, day0)).studyNights, 3);
      expect(
          tester.widget<Text>(find.byKey(const ValueKey('home-nights'))).data,
          '3 study nights');
      expect(find.byKey(const ValueKey('home-dots')), findsNothing);
      expect(find.textContaining(RegExp(r'of \d+ days')), findsNothing,
          reason: 'no streak-like day count');
      expect(
          find.byWidgetPredicate((w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).shape == BoxShape.circle),
          findsNothing,
          reason: 'no dots');

      // Today's practice finished makes one more night.
      final launch = await onLaunch(at(day0), store, catalog);
      await store.putDay(launch.record!.copyWith(completed: true));
      expect((await loadHomeRecord(store, catalog.byId, day0)).studyNights, 4);
    });

    test('the study nights line', () {
      expect(studyNightsLine(0), 'No study nights yet');
      expect(studyNightsLine(1), '1 study night');
      expect(studyNightsLine(12), '12 study nights');
    });

    testWidgets(
        'shows Words and Grammar as Mastered and studied out of everything on the '
        'sheets, and Listening and Conversation at a named level (Task 12)',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      expect(item.formats, contains(AttemptFormat.hear));
      final probes = item.scoredProbes.toList();
      // Learning ends on day0 - 58, and 3 right surprise checks master the word on day0 - 39.
      for (final d in [day0 - 60, day0 - 59, day0 - 58]) {
        for (final p in probes) {
          await record(store, answer(item, d, Grade.clear, probe: p));
        }
      }
      for (final d in [day0 - 56, day0 - 51, day0 - 39]) {
        await record(store, answer(item, d, Grade.clear, probe: probes.first));
      }
      expect((await store.mastery(item.id))!.status, MasteryStatus.mastered);
      await seededStore(into: store);
      // One small goal marked done: its can-do is one Conversation point.
      final goal = goalOver([item.id]);
      final done = GoalSnapshot(
          bigGoals: goal.bigGoals,
          smallGoals: [goal.smallGoals.single.copyWith(doneDay: day0 - 1)]);
      await pumpHub(tester, store, goals: _FixedGoals(done));

      // Counted here from the catalog and the item states, not through core_skills: studied
      // is every item past Seed (plan 2026-12-16-sheet-upload-and-extraction, Task 14, #488).
      final wordSheet = [
        for (final i in catalog.items)
          if (i.kind == ItemKind.word && i.lesson != null) i
      ];
      final grammarSheet = [
        for (final i in catalog.items)
          if ((i.kind == ItemKind.grammar || i.kind == ItemKind.particle) &&
              i.lesson != null)
            i
      ];
      final mastery = (await tester.runAsync(store.allMastery))!;
      bool met(ItemDef i) => stageOf(mastery[i.id]) != ItemStage.seed;
      final wordsStudied = wordSheet.where(met).length;
      final grammarStudied = grammarSheet.where(met).length;
      expect(wordsStudied, greaterThan(0));
      expect(wordsStudied, lessThan(wordSheet.length));

      String text(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key))).data!;
      expect(
          text('core-words'),
          'Words: 1 Mastered. Studied: $wordsStudied of the '
          '${wordSheet.length} words on your sheets.');
      expect(
          text('core-grammar'),
          'Grammar: 0 Mastered. Studied: $grammarStudied of the '
          '${grammarSheet.length} patterns on your sheets.');
      expect(text('core-listening'), 'Listening 1 / 10: a first word');
      expect(
          text('core-conversation'), 'Conversation 1 / 10: a first exchange');
    });

    testWidgets(
        'marking a word sheet studied meets no item, and an answer on one of its words '
        'raises studied and adds no point (#488)', (tester) async {
      final store = await seededStore();
      final before = await loadCoreSkills(store, catalog);
      final word = catalog.items.firstWhere((i) =>
          i.kind == ItemKind.word &&
          i.lesson != null &&
          !SeedLessons.standard().wordLessons.contains(i.lesson));
      await setStudied(store, StudiedKind.words, word.lesson!, true,
          atUtc: at(day0).toUtc());
      final marked = await loadCoreSkills(store, catalog);
      expect(marked.words.studied, before.words.studied,
          reason: 'studied counts the items met, not the lessons marked');

      await record(store,
          answer(word, day0, Grade.clear, probe: word.scoredProbes.first));
      await pumpHub(tester, store);
      final after = await loadCoreSkills(store, catalog);

      expect(after.words.studied, before.words.studied + 1);
      expect(after.words.total, before.words.total);
      expect(after.words.mastered, 0);
      expect(tester.widget<Text>(find.byKey(const ValueKey('core-words'))).data,
          wordsLine(after.words));
    });

    testWidgets(
        'a core skills read that fails is reported and Tonight still shows',
        (tester) async {
      final store = _CoreSkillsReadFailsStore();
      await seededStore(into: store);
      await onLaunch(at(day0), store, catalog);
      store.failing = true;
      final capture = CaughtCapture();
      await pumpHub(tester, store);
      capture.stop();

      expect(capture.reasons, ['while loading the core skills for Tonight']);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('core-skills')), findsNothing);
    });

    testWidgets('a quiet link opens its screen over Today', (tester) async {
      final store = await seededStore();
      String? mode;
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => QuietRoomJapaneseWidget(
                store: store, catalog: catalog, clock: FixedClock(at(day0)))),
        GoRoute(
          name: QuietRoomDrillsWidget.routeName,
          path: QuietRoomDrillsWidget.routePath,
          builder: (_, state) {
            mode = state.uri.queryParameters['mode'];
            return const Text('the drills');
          },
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);

      await tester.tap(find.text('Verb pairs'));
      await tester.pumpAndSettle();
      expect(find.text('the drills'), findsOneWidget);
      expect(mode, 'pairs');
    });
  });

  group('the tabs', () {
    testWidgets(
        'Lessons and Topics replace Today in place, with no back button',
        (tester) async {
      await pumpHub(tester, await seededStore());

      await tester.tap(find.byKey(const ValueKey('tab-lessons')));
      await settle(tester);
      expect(
          find.byWidgetPredicate((w) => w is LessonsPathWidget && !w.showBack),
          findsOneWidget);
      expect(find.byKey(const ValueKey('path-current')), findsOneWidget);
      expect(find.byKey(const ValueKey('today-card')), findsNothing);
      expect(find.byTooltip('Back'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('tab-topics')));
      await settle(tester);
      expect(
          find.byWidgetPredicate(
              (w) => w is QuietRoomTopicsWidget && !w.showBack),
          findsOneWidget);
      expect(find.text(kTopicsSearchHint), findsOneWidget,
          reason: 'search lives in Topics');
      expect(find.byTooltip('Back'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('tab-today')));
      await settle(tester);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(find.byType(QuietRoomTopicsWidget), findsNothing);
    });

    testWidgets(
        'under the app router a tab is a go: the URL names it and '
        'the stack stays flat', (tester) async {
      final store = await seededStore();
      final router = GoRouter(routes: [
        GoRoute(
          name: QuietRoomJapaneseWidget.routeName,
          path: '/',
          builder: (_, state) => QuietRoomJapaneseWidget(
              store: store,
              catalog: catalog,
              clock: FixedClock(at(day0)),
              tab: homeTabOf(state.uri.queryParameters['tab'])),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      String? tabInUrl() =>
          router.routeInformationProvider.value.uri.queryParameters['tab'];

      await tester.tap(find.byKey(const ValueKey('tab-lessons')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(tabInUrl(), 'lessons');
      expect(find.byType(LessonsPathWidget), findsOneWidget);
      expect(router.canPop(), isFalse);

      await tester.tap(find.byKey(const ValueKey('tab-topics')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(tabInUrl(), 'topics');
      expect(find.byType(QuietRoomTopicsWidget), findsOneWidget);
      expect(router.canPop(), isFalse);

      await tester.tap(find.byKey(const ValueKey('tab-today')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(tabInUrl(), isNull);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets(
        'on the errorBuilder home a tab tap lands on /: Lessons shows on a real route',
        (tester) async {
      // A router whose errorBuilder serves the home for an unmatched URL (nav.dart's served
      // it signed out until Task 29 made it the login). go_router builds that page outside
      // its State registry, so `GoRouterState.of` throws there, and a `go` on the bogus path
      // would build a new State on every tap.
      final store = await seededStore();
      Widget home(GoRouterState state) => QuietRoomJapaneseWidget(
          store: store,
          catalog: catalog,
          clock: FixedClock(at(day0)),
          tab: homeTabOf(state.uri.queryParameters['tab']));
      final router = GoRouter(
        routes: [GoRoute(path: '/', builder: (_, state) => home(state))],
        errorBuilder: (_, state) => home(state),
      );
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      Uri location() => router.routeInformationProvider.value.uri;
      // Each step here crosses page keys, so a page transition runs, and the finders
      // wait for it to end.
      Future<void> transition() async {
        await settle(tester);
        await tester.pumpAndSettle();
        await settle(tester);
      }

      router.go('/nowhere');
      await transition();
      expect(location().path, '/nowhere');
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget,
          reason: 'the errorBuilder serves the home');

      await tester.tap(find.byKey(const ValueKey('tab-lessons')));
      await transition();
      expect(tester.takeException(), isNull);
      expect(find.byType(LessonsPathWidget), findsOneWidget);
      expect(location().path, '/',
          reason: 'the tap lands on a real route, not the bogus path');
      expect(location().queryParameters['tab'], 'lessons');
    });

    test('a tab parameter names its tab, and anything else is Today', () {
      expect(homeTabOf('lessons'), HomeTab.lessons);
      expect(homeTabOf('topics'), HomeTab.topics);
      expect(homeTabOf(null), HomeTab.today);
      expect(homeTabOf('nonsense'), HomeTab.today);
    });

    test('nav.dart gives each tab a URL on the home route', () {
      final router = createRouter(AppStateNotifier.instance);
      addTearDown(router.dispose);
      expect(
          router.namedLocation(QuietRoomJapaneseWidget.routeName,
              queryParameters: {'tab': HomeTab.topics.name}),
          '${QuietRoomJapaneseWidget.routePath}?tab=topics');
    });

    testWidgets(
        'from the root route, after Not now, a tab tap keeps the home: Lessons shows '
        'and Welcome back stays dismissed (End state 6)', (tester) async {
      // A home on `/` with a named route too. A
      // `goNamed` from `/` builds a second page and a fresh State, which asks Welcome back
      // again; a `go` on `/` keeps the one State.
      final store = DayReadsStore();
      await doneStore(into: store);
      const back = day0 + 4; // three local days missed: return mode
      final clock = FixedClock(at(back));
      Widget home(GoRouterState state) => QuietRoomJapaneseWidget(
          store: store,
          catalog: catalog,
          clock: clock,
          tab: homeTabOf(state.uri.queryParameters['tab']));
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, state) => home(state)),
        GoRoute(
          name: QuietRoomJapaneseWidget.routeName,
          path: QuietRoomJapaneseWidget.routePath,
          builder: (_, state) => home(state),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      expect(find.byType(WelcomeBackWidget), findsOneWidget);
      String path() => router.routeInformationProvider.value.uri.path;

      await tester.tap(find.text('Not now'));
      await settle(tester);
      expect(find.byType(WelcomeBackWidget), findsNothing);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      final readsAfterNotNow = store.dayReads;

      await tester.tap(find.byKey(const ValueKey('tab-lessons')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byType(LessonsPathWidget), findsOneWidget);
      expect(find.byType(WelcomeBackWidget), findsNothing);
      expect(find.byKey(const ValueKey('tab-today')), findsOneWidget,
          reason: 'the bottom nav stays under Lessons');
      expect(path(), '/',
          reason: 'the tab is a query on the route the home is on');
      expect(store.dayReads, readsAfterNotNow,
          reason: 'a tab tap resolves no launch: the State survived the tap');

      await tester.tap(find.byKey(const ValueKey('tab-topics')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byType(QuietRoomTopicsWidget), findsOneWidget);
      expect(find.byType(WelcomeBackWidget), findsNothing);
      expect(path(), '/');

      // Today again on the same day: the launch resolves to Welcome back once more, and
      // Not now still holds.
      await tester.tap(find.byKey(const ValueKey('tab-today')));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
      expect(find.byType(WelcomeBackWidget), findsNothing);
      expect(path(), '/');
    });

    testWidgets(
        'nav.dart serves the Japanese home by name, and its page reads the tab; '
        'signed out, / is the login (Task 29)', (tester) async {
      final router = createRouter(AppStateNotifier.instance);
      addTearDown(router.dispose);
      final config = router.configuration;
      RouteMatchList match(String location) => config.findMatch(location);
      final named = match('${QuietRoomJapaneseWidget.routePath}?tab=topics');
      expect(named.error, isNull);
      // The premise of the tab tap: `?tab=...` keeps the page of its path, so a `go` on
      // the current path keeps the State.
      expect(named.matches.single.pageKey,
          match(QuietRoomJapaneseWidget.routePath).matches.single.pageKey);

      // The page each route builds, with the splash off and nobody signed in.
      final app = AppStateNotifier.instance;
      app.user = _SignedOut();
      app.showSplashImage = false;
      addTearDown(() {
        app.user = null;
        app.showSplashImage = true;
      });
      Widget screen(RouteMatchList list) {
        final m = list.matches.single;
        final state = router.routerDelegate.builder.buildState(list, m);
        final context = tester.element(find.byType(SizedBox));
        final page = (m.route as GoRoute).pageBuilder!(context, state);
        final child = page is MaterialPage
            ? page.child
            : (page as CustomTransitionPage).child;
        return (child as PushNotificationsHandler).child;
      }

      HomeTab? built(RouteMatchList list) {
        final home = screen(list);
        return home is QuietRoomJapaneseWidget ? home.tab : null;
      }

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(built(named), HomeTab.topics);
      expect(built(match('${QuietRoomJapaneseWidget.routePath}?tab=lessons')),
          HomeTab.lessons);
      expect(built(match(QuietRoomJapaneseWidget.routePath)), HomeTab.today);
      // The course needs an account, so signed out `/` opens the login, not the home
      // (signed_out_start_test.dart).
      expect(screen(match('/?tab=lessons')), isA<QuietRoomLoginWidget>());
    });
  });

  group('keptRateOf (A1)', () {
    const w = _Word('w');
    Attempt bare(int day, Grade grade,
            {Source source = Source.review, String id = 'w'}) =>
        Attempt(
          itemId: id,
          probeId: 'p',
          // A word's self-graded card: a template this build writes (D3).
          template: 'card',
          production: false,
          selfGraded: true,
          atUtc: at(day).toUtc(),
          localDay: day,
          grade: grade,
          rating: source == Source.sayIt ? null : fsrsRatingFor(grade),
          hintLevel: grade == Grade.hinted ? 1 : 0,
          wasDue: source != Source.early,
          source: source,
          sessionId: 'test',
        );
    ItemDefLike? lookup(String id) => id == 'w' ? w : null;
    final log = [
      // A pick-only word: the pick on day 0 ends Learning, and the right checks on days 2,
      // 7 and 19 (one in each window) master it on day 19 (plan 2026-11-30, Task 3).
      for (final d in [0, 2, 7, 19]) bare(d, Grade.clear),
      bare(35, Grade.clear),
      bare(50, Grade.clear),
      bare(60, Grade.hinted),
      bare(65, Grade.clear, source: Source.early),
      bare(66, Grade.clear, source: Source.sayIt),
      bare(67, Grade.unscored),
      // A review of a Mastered item: kept no. It resets the checks and keeps the label.
      bare(68, Grade.wrong),
      bare(69, Grade.clear), // still Mastered, so still a kept review
      bare(55, Grade.clear, id: 'unknown'),
    ];

    test(
        'counts the scored reviews of a Mastered item in the 30 days, and the clear ones',
        () {
      final r = keptRateOf(log, lookup, 70);
      expect(r.reviews, 4, reason: 'days 50, 60, 68 and 69');
      expect(r.kept, 2, reason: 'days 50 and 69');
    });

    test('never counts the answer that masters, nor one past the window', () {
      final r = keptRateOf(log, lookup, 70, days: 100);
      expect(r.reviews, 5, reason: 'days 35, 50, 60, 68 and 69; not day 19');
      expect(r.kept, 3);
      expect(
          keptRateOf(log, lookup, 40),
          isA<KeptRate>()
              .having((r) => r.reviews, 'reviews', 1)
              .having((r) => r.kept, 'kept', 1));
    });

    test(
        'the log in reverse or mixed row order gives the counts of the time-ordered log: '
        'a synced store returns row order, not time order', () {
      // The literal counts are those of the time-ordered log in the cases above.
      final mixed = [...log.skip(5), ...log.take(5)];
      for (final rows in [log.reversed.toList(), mixed]) {
        final r = keptRateOf(rows, lookup, 70);
        expect(r.reviews, 4, reason: 'days 50, 60, 68 and 69');
        expect(r.kept, 2, reason: 'days 50 and 69');
        final wide = keptRateOf(rows, lookup, 70, days: 100);
        expect(wide.reviews, 5,
            reason: 'days 35, 50, 60, 68 and 69; not day 19');
        expect(wide.kept, 3);
      }
      expect(keptRateOf(const [], lookup, 70).rate, isNull);
    });

    test(
        'a keep-sharp answer on a Mastered item is a kept review though not due; a '
        'not-due re-ask is not', () {
      // The first 4 rows master the word on day 19, as in the log above.
      final mastered = log.take(4).toList();
      Attempt notDue(int day, Source source) {
        final a = bare(day, Grade.clear, source: source);
        return Attempt(
          itemId: a.itemId,
          probeId: a.probeId,
          template: a.template,
          production: a.production,
          selfGraded: a.selfGraded,
          atUtc: a.atUtc,
          localDay: a.localDay,
          grade: a.grade,
          rating: a.rating,
          hintLevel: a.hintLevel,
          wasDue: false,
          source: a.source,
          sessionId: a.sessionId,
        );
      }

      final sharp =
          keptRateOf([...mastered, notDue(30, Source.keepSharp)], lookup, 40);
      expect(sharp.reviews, 1, reason: 'the keep-sharp clear on day 30');
      expect(sharp.kept, 1);
      final reask =
          keptRateOf([...mastered, notDue(30, Source.review)], lookup, 40);
      expect(reask.reviews, 0,
          reason: 'a not-due review answer is no kept review');
    });

    test('the line reads as a whole percent with its counts, or plainly', () {
      expect(keptRateLine(const KeptRate(kept: 23, reviews: 25)),
          'Kept rate 92% over 30 days · 23 of 25');
      expect(const KeptRate(kept: 0, reviews: 0).rate, isNull);
      expect(keptRateLine(const KeptRate(kept: 0, reviews: 0)),
          'Kept rate: no reviews of mastered items in the last 30 days');
    });
  });

  group('lessonMovedOf (what the practice moved on the goal)', () {
    Attempt pick(int day, String id, {Grade grade = Grade.clear}) => Attempt(
          itemId: id,
          probeId: 'p',
          template: 'card',
          production: false,
          selfGraded: true,
          atUtc: at(day).toUtc(),
          localDay: day,
          grade: grade,
          rating: fsrsRatingFor(grade),
          hintLevel: 0,
          wasDue: true,
          source: Source.review,
          sessionId: 'test',
        );
    // Pick-only words: one right pick ends Learning, and right checks on days 2, 7 and 19
    // master it (plan 2026-11-30, Task 3).
    ItemDefLike? lookup(String id) => id == 'unknown' ? null : _Word(id);

    test('counts the items that left Learning today, and only today', () {
      final log = [pick(0, 'a'), pick(0, 'b'), pick(1, 'c')];
      final m = lessonMovedOf(log, lookup, 0);
      expect(m.leftLearning, 2);
      expect(m.checksPassed, 0);
      expect(m.mastered, 0);
      expect(m.onGoal, isFalse);
      expect(lessonMovedOf(log, lookup, 1).leftLearning, 1);
      expect(movedLine(m), 'Today: 2 left Learning');
      // Rows in reverse order fold the same (canonical replay order).
      expect(lessonMovedOf(log.reversed.toList(), lookup, 0).leftLearning, 2);
    });

    test('counts the checks passed today, and an item Mastered today', () {
      final log = [
        for (final d in [0, 2, 7, 19]) pick(d, 'a'),
        for (final d in [0, 2]) pick(d, 'b'),
        pick(19, 'unknown'),
      ];
      final day2 = lessonMovedOf(log, lookup, 2);
      expect(day2.checksPassed, 2);
      expect(day2.leftLearning, 0);
      expect(movedLine(day2), 'Today: 2 checks passed');

      final day19 = lessonMovedOf(log, lookup, 19);
      expect(day19.checksPassed, 1, reason: "a's third check");
      expect(day19.mastered, 1);
      expect(movedLine(day19), 'Today: 1 check passed · 1 Mastered');
    });

    test(
        'a missed check is no move, and an item back in Learning is not counted',
        () {
      final log = [pick(0, 'a'), pick(3, 'a', grade: Grade.wrong)];
      final m = lessonMovedOf(log, lookup, 3);
      expect(m.leftLearning, 0);
      expect(m.checksPassed, 0);
      expect(movedLine(m), 'Nothing left Learning today.');
    });

    test(
        'with a goal, only its items count, and a small goal that became ready today '
        'is named', () {
      final goals = goalOver(['a', 'b'], canDo: 'I can order food.');
      final log = [pick(day0 - 1, 'a'), pick(day0, 'b'), pick(day0, 'c')];
      final m = lessonMovedOf(log, lookup, day0, goals: goals);
      expect(m.onGoal, isTrue);
      expect(m.leftLearning, 1, reason: 'b only: c is on no goal');
      expect(m.ready, ['I can order food.']);
      expect(movedLine(m), 'On your goal: 1 left Learning');
      expect(readyLine(m.ready.single), 'Ready: I can order food.');

      // Ready yesterday already: not news today.
      final next = lessonMovedOf(
          [...log, pick(day0 + 1, 'c')], lookup, day0 + 1,
          goals: goals);
      expect(next.ready, isEmpty);
      expect(movedLine(next), 'On your goal: nothing left Learning today.');

      // A goal that is not ready names nothing.
      final partial =
          lessonMovedOf([pick(day0, 'a')], lookup, day0, goals: goals);
      expect(partial.ready, isEmpty);
      expect(partial.leftLearning, 1);
    });
  });
}

/// A word with one probe, for the kept rate's pure cases.
class _Word implements ItemDefLike {
  const _Word(this.id);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 1;
  @override
  bool get hasProductionProbe => false;
  @override
  int get probeCount => 1;

  @override
  Set<ProbeMode> get modes => const {};

  // One self-graded card: a pick, so one right pick ends Learning (plan 2026-11-30, Task 3).
  @override
  Set<AttemptFormat> get formats => const {AttemptFormat.pick};
}

/// An answer on [item] on [day], as the session writes it.
Attempt answer(ItemDef item, int day, Grade grade,
    {Source source = Source.review, ProbeDef? probe, bool wasDue = true}) {
  final p = probe ?? item.scoredProbes.first;
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: at(day).toUtc(),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: grade == Grade.hinted ? 1 : 0,
    wasDue: wasDue,
    source: source,
    sessionId: 'test',
  );
}

Future<void> record(JpStore store, Attempt a) => store.recordAnswer(a,
    item: catalog.byId(a.itemId), scheduler: const FsrsScheduler());

/// A right lesson answer on day0 on the first scored item of the course's first lesson that
/// holds two or more. It adds that lesson, so daily practice may take its other items as New
/// (daily_choosing.dart; plan 2026-12-16, Task 20). With nothing studied and no lesson taken,
/// New waits. Returns the item ids of the lesson.
Future<Set<String>> takeFirstLesson(JpStore store) async {
  final sheets = await courseLessonSheets();
  List<ItemDef> scored(Iterable<String> ids) => [
        for (final id in ids)
          if (catalog.byId(id)?.scoredProbes.isNotEmpty ?? false)
            catalog.byId(id)!
      ];
  final lesson = [
    for (final s in sheets)
      for (final l in s.lessons)
        if (scored(l.items.map((i) => i.id)).length >= 2) l
  ].first;
  final item = scored(lesson.items.map((i) => i.id)).first;
  await record(store, answer(item, day0, Grade.clear, source: Source.lesson));
  return {for (final i in lesson.items) i.id};
}
