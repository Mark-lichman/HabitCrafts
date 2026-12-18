// The shared goal source (plan 2026-11-30, Task 26): one default in goal_source.dart gives the
// signed-in learner's goal store (Task 14), else no goals. Every reader that took
// `EmptyGoalSource` as its default now takes `SharedGoalSource`, so the daily practice draws
// from stored goals and the Studied notice names goal words. Runs on a fake Firestore with a
// fake signed-in user.

import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/lesson_page_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final ItemCatalog course = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// An auth user with a fixed uid and sign-in state. An anonymous user has a uid but is not
/// logged in.
class _AuthUser extends BaseAuthUser {
  _AuthUser({required this.uid, required this.loggedIn});

  @override
  final String uid;
  @override
  final bool loggedIn;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: uid);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String newPassword) => null;
  @override
  Future? sendEmailVerification() => null;
}

/// A goal source that names [id] in its one big goal, so a test can tell sources apart.
class _Named extends GoalSource {
  const _Named(this.id);
  final String id;
  @override
  Future<GoalSnapshot> load() async => GoalSnapshot(bigGoals: [_big(id)]);
}

BigGoal _big(String id) => BigGoal(
      id: id,
      why: 'To talk with a friend.',
      endState: 'A coffee with little English.',
      startDay: day0,
      dueDay: day0 + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'I feel tired', action: 'do the lesson first'),
    );

SmallGoal _small(String bigGoalId, List<String> itemIds) => SmallGoal(
      id: 'small',
      bigGoalId: bigGoalId,
      canDo: 'I can say a few things.',
      itemIds: itemIds,
      startDay: day0,
      endDay: day0 + 30,
      milestoneDay: day0 + 28,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

/// Signs in [uid] (or an anonymous user), and undoes it after the test.
void signIn(String uid, {bool loggedIn = true}) {
  currentUser = _AuthUser(uid: uid, loggedIn: loggedIn);
  addTearDown(() => currentUser = null);
}

void main() {
  late FakeFirebaseFirestore db;

  setUp(() {
    db = FakeFirebaseFirestore();
    debugSetGoalFirestore(db);
  });

  tearDown(() {
    debugSetGoalFirestore(null);
    debugSetSharedGoalSource(null);
    currentUser = null;
  });

  group('sharedGoalSource', () {
    test('signed out: no goals', () async {
      expect(sharedGoalSource(), isA<EmptyGoalSource>());
      expect((await const SharedGoalSource().load()).isEmpty, isTrue);
    });

    test('anonymous: no goals, and the goal store is never read', () async {
      await GoalStore(firestore: db, uid: 'anon')
          .saveBigGoal(_big('anon-goal'));
      signIn('anon', loggedIn: false);
      expect(sharedGoalSource(), isA<EmptyGoalSource>());
      expect((await const SharedGoalSource().load()).isEmpty, isTrue);
    });

    test('a signed-in user with an empty uid: no goals', () async {
      signIn('');
      expect(sharedGoalSource(), isA<EmptyGoalSource>());
    });

    test('signed in: the goal store of that user', () async {
      await GoalStore(firestore: db, uid: 'learner-1')
          .saveBigGoal(_big('coffee'));
      signIn('learner-1');
      final source = sharedGoalSource();
      expect(source, isA<GoalStore>());
      expect((source as GoalStore).uid, 'learner-1');
      final snap = await const SharedGoalSource().load();
      expect([for (final b in snap.bigGoals) b.id], ['coffee']);
    });

    test(
        'each load follows the signed-in user: an account switch reads the new '
        'account', () async {
      await GoalStore(firestore: db, uid: 'learner-1').saveBigGoal(_big('one'));
      await GoalStore(firestore: db, uid: 'learner-2').saveBigGoal(_big('two'));
      const shared = SharedGoalSource();
      signIn('learner-1');
      expect([for (final b in (await shared.load()).bigGoals) b.id], ['one']);
      signIn('learner-2');
      expect([for (final b in (await shared.load()).bigGoals) b.id], ['two']);
      currentUser = null;
      expect((await shared.load()).isEmpty, isTrue);
    });

    test('a source set for tests wins, and null forgets it', () async {
      signIn('learner-1');
      debugSetSharedGoalSource(const _Named('set'));
      final snap = await const SharedGoalSource().load();
      expect([for (final b in snap.bigGoals) b.id], ['set']);
      debugSetSharedGoalSource(null);
      expect(sharedGoalSource(), isA<GoalStore>());
    });
  });

  group('every reader defaults to the shared source', () {
    test('the daily practice, the Japanese home, Today and the Studied toggles',
        () {
      final defaults = <String, GoalSource>{
        'LaunchSettings': const LaunchSettings().goals,
        'QuietRoomJapaneseWidget': const QuietRoomJapaneseWidget().goals,
        'QuietRoomTodayWidget': const QuietRoomTodayWidget().goals,
        'DailyPracticeCard': const DailyPracticeCard().goals,
        'TonightPanel': const TonightPanel().goals,
        'StudiedLessonToggle':
            const StudiedLessonToggle(kind: StudiedKind.words, lesson: 2).goals,
        'StudiedSheetsList': const StudiedSheetsList().goals,
        'SheetStudiedSwitch': const SheetStudiedSwitch(lesson: 2).goals,
        'LessonPageWidget': const LessonPageWidget(lesson: 2).goals,
        'QuietRoomGrammarWidget': const QuietRoomGrammarWidget().goals,
      };
      for (final e in defaults.entries) {
        expect(e.value, isA<SharedGoalSource>(), reason: e.key);
      }
    });

    test(
        'a studied change with no source passed names the signed-in user\'s goal '
        'items', () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true,
          atUtc: DateTime.utc(2026, 11, 1));
      final before = metItems(course.items, await studiedLessons(store));
      final after = metItems(course.items,
          const SeedLessons(wordLessons: {2, 3}, grammarLessons: <int>{}));
      final moving = [
        for (final i in course.items)
          if (after.contains(i.id) && !before.contains(i.id)) i.id
      ];
      expect(moving.length, greaterThan(3));
      final goalIds = moving.take(3).toList();
      final goals = GoalStore(firestore: db, uid: 'learner-1');
      await goals.saveBigGoal(_big('coffee'));
      await goals.saveSmallGoal(_small('coffee', goalIds));
      signIn('learner-1');

      final m = await changeStudied(store, course, StudiedKind.words, 2, true);
      expect([for (final i in m.goalItems) i.id]..sort(), [...goalIds]..sort());
      expect(studiedMoveNotice(m),
          startsWith('3 goal words and ${moving.length - 3} other words move'));
    });

    test(
        'a sheet preview and a sheet change with no source passed name the '
        'signed-in user\'s goal items', () async {
      final store = JpStoreMemory();
      final before = await studiedLessons(store);
      final after =
          withSheetStudied(before, 2, sheetStudiedKinds(course, 2), true);
      final held = metItems(course.items, before);
      final met = metItems(course.items, after);
      final moving = [
        for (final i in course.items)
          if (met.contains(i.id) && !held.contains(i.id)) i.id
      ];
      expect(moving.length, greaterThan(3));
      final goalIds = moving.take(3).toList()..sort();
      final goals = GoalStore(firestore: db, uid: 'learner-1');
      await goals.saveBigGoal(_big('coffee'));
      await goals.saveSmallGoal(_small('coffee', goalIds));

      final signedOut = await previewSheetStudied(store, course, 2, true);
      expect(signedOut.goalItems, isEmpty);

      signIn('learner-1');
      final preview = await previewSheetStudied(store, course, 2, true);
      expect([for (final i in preview.goalItems) i.id]..sort(), goalIds);
      final unchanged = await studiedLessons(store);
      expect(unchanged.wordLessons, before.wordLessons,
          reason: 'a preview writes nothing');
      expect(unchanged.grammarLessons, before.grammarLessons,
          reason: 'a preview writes nothing');

      final change = await changeSheetStudied(store, course, 2, true);
      expect([for (final i in change.goalItems) i.id]..sort(), goalIds);
    });

    test('the daily practice with default settings draws New from stored goals',
        () async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, course, nowUtc: at(day0).toUtc());
      final met = metItems(course.items, await studiedLessons(store));
      final offSheets = [
        for (final w in course.ofKind(ItemKind.word))
          if (!met.contains(w.id) && w.scoredProbes.isNotEmpty) w.id
      ].take(3).toList();
      final goals = GoalStore(firestore: db, uid: 'learner-1');
      await goals.saveBigGoal(_big('b'));
      await goals.saveSmallGoal(_small('b', offSheets));
      signIn('learner-1');

      final launch = await onLaunch(at(day0), store, course);
      final fresh = launch.plan!.section(PlanSection.newItems);
      expect([for (final e in fresh) e.itemId], offSheets.take(2));
    });

    test(
        'signed out, the daily practice with default settings has no goal items',
        () async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, course, nowUtc: at(day0).toUtc());
      final met = metItems(course.items, await studiedLessons(store));
      final launch = await onLaunch(at(day0), store, course);
      final fresh = launch.plan!.section(PlanSection.newItems);
      expect(fresh.every((e) => met.contains(e.itemId)), isTrue);
    });
  });
}
