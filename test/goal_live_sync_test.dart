// Tests for live goal sync (plan 2026-12-09 starter tree, Task 2, End state 3, PIN-3).
//
// One account is open on the phone and the web. Each app holds its own goal store over the
// same `users/{uid}/jp_goals` collection. A goal one device saves shows on the other, open
// device with no restart and no resume: the goal store streams the account's goals from a
// snapshot listener, and Today's MAIN QUEST card, the quest tree and the quest log (All goals)
// reload when it emits. The one-time reads stay.
//
// Both devices share one fake Firestore here, which stands in for the server. The goals are
// made up.

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart'
    show JpStoreMemory;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart'
    show MainQuestCard;
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'goal_tree_test.dart' show catalog, pumpScreen, storeWith;
import 'jp_screen_harness.dart' show holdHttpRequests;

const _uid = 'learner-1';

BigGoal _big(String id, String endState, {int due = 450}) => BigGoal(
      id: id,
      why: 'Why $id.',
      endState: endState,
      startDay: 300,
      dueDay: due,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
    );

SmallGoal _small(String id, {String bigGoalId = 'coffee'}) => SmallGoal(
      id: id,
      bigGoalId: bigGoalId,
      canDo: 'I can $id.',
      itemIds: const [],
      startDay: 300,
      endDay: 340,
      milestoneDay: 338,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

/// A goal source whose changes a test drives by hand.
class _DrivenGoals extends GoalSource {
  _DrivenGoals(this.snapshot);

  GoalSnapshot snapshot;
  final controller = StreamController<GoalSnapshot>.broadcast();
  int loads = 0;

  @override
  Future<GoalSnapshot> load() async {
    loads++;
    return snapshot;
  }

  @override
  Stream<GoalSnapshot> changes() => controller.stream;
}

class _SignedIn extends BaseAuthUser {
  _SignedIn(this.uid);

  @override
  final String uid;
  @override
  bool get loggedIn => true;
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

/// Lets the snapshot listener deliver, then the reload finish and draw.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  setUpAll(holdHttpRequests);

  late FakeFirebaseFirestore db;
  late GoalStore phone;
  late GoalStore web;

  setUp(() {
    db = FakeFirebaseFirestore();
    phone = GoalStore(firestore: db, uid: _uid);
    web = GoalStore(firestore: db, uid: _uid);
  });

  tearDown(() {
    debugSetSharedGoalSource(null);
    debugSetGoalFirestore(null);
    debugCrashRecorderOverride = null;
    currentUser = null;
  });

  group('the goal store stream', () {
    test('emits the goals now, then each goal the other device saves',
        () async {
      await phone.saveBigGoal(_big('coffee', 'Coffee with Takako-san.'));
      final seen = <GoalSnapshot>[];
      final sub = phone.changes().listen(seen.add);
      await pumpEventQueue();
      expect(seen, hasLength(1));
      expect(seen.last.bigGoals.map((b) => b.id), ['coffee']);

      await web.saveSmallGoal(_small('food'));
      await pumpEventQueue();
      expect(seen.last.smallGoals.map((s) => s.id), ['food']);

      await web.saveBigGoal(_big('n4', 'Pass JLPT N4.'));
      await pumpEventQueue();
      expect(seen.last.bigGoals.map((b) => b.id).toSet(), {'coffee', 'n4'});
      await sub.cancel();
    });

    test(
        'carries only goals: a self-assessment and an unknown kind are skipped',
        () async {
      final seen = <GoalSnapshot>[];
      final sub = phone.changes().listen(seen.add);
      await web.saveAssessment(const SelfAssessment(
        smallGoalId: 'food',
        day: 341,
        answers: [SuccessAnswer.yes, SuccessAnswer.yes, SuccessAnswer.yes],
        help: HelpLevel.none,
        english: EnglishLevel.none,
        feeling: 'proud',
      ));
      await db
          .collection('users')
          .doc(_uid)
          .collection('jp_goals')
          .doc('later-kind')
          .set({'kind': 'futureKind'});
      await pumpEventQueue();
      expect(seen, isNotEmpty);
      expect(seen.every((s) => s.isEmpty), isTrue);
      await sub.cancel();
    });

    test('never carries another account\'s goals', () async {
      final seen = <GoalSnapshot>[];
      final sub = phone.changes().listen(seen.add);
      await GoalStore(firestore: db, uid: 'learner-2')
          .saveBigGoal(_big('other', 'Not mine.'));
      await pumpEventQueue();
      expect(seen.every((s) => s.isEmpty), isTrue);
      await sub.cancel();
    });

    test('the one-time read stays, and agrees with the stream', () async {
      await web.saveBigGoal(_big('coffee', 'Coffee with Takako-san.'));
      final once = await phone.load();
      final streamed = await phone.changes().first;
      expect(once.bigGoals.map((b) => b.toMap()).toList(),
          streamed.bigGoals.map((b) => b.toMap()).toList());
    });

    test('a source with no live goals emits nothing', () async {
      expect(await const EmptyGoalSource().changes().isEmpty, isTrue);
    });

    test('the shared source streams the signed-in user\'s goal store',
        () async {
      debugSetGoalFirestore(db);
      currentUser = _SignedIn(_uid);
      final seen = <GoalSnapshot>[];
      final sub = const SharedGoalSource().changes().listen(seen.add);
      await web.saveBigGoal(_big('coffee', 'Coffee with Takako-san.'));
      await pumpEventQueue();
      expect(seen.last.bigGoals.map((b) => b.id), ['coffee']);
      await sub.cancel();
    });

    test('signed out, the shared source emits nothing', () async {
      currentUser = null;
      expect(await const SharedGoalSource().changes().isEmpty, isTrue);
    });
  });

  group('an open screen shows a goal the other device saves', () {
    testWidgets('Today\'s MAIN QUEST card', (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, Scaffold(body: MainQuestCard(goals: phone, store: store)));
      await _settle(tester);
      expect(find.text('Coffee with Takako-san.'), findsNothing);

      await tester.runAsync(
          () => web.saveBigGoal(_big('coffee', 'Coffee with Takako-san.')));
      await _settle(tester);
      expect(find.text('Coffee with Takako-san.'), findsOneWidget);
    });

    testWidgets('the quest tree', (tester) async {
      await tester.runAsync(
          () => phone.saveBigGoal(_big('coffee', 'Coffee with Takako-san.')));
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, GoalTreeWidget(goals: phone, store: store, catalog: catalog));
      await _settle(tester);
      expect(find.text('I can order food.'), findsNothing);

      await tester.runAsync(() => web
          .saveSmallGoal(_small('food').copyWith(canDo: 'I can order food.')));
      await _settle(tester);
      expect(find.text('I can order food.'), findsOneWidget);
    });

    testWidgets('the quest log', (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, AllGoalsWidget(goals: phone, store: store, catalog: catalog));
      await _settle(tester);
      expect(find.text('Pass JLPT N4.'), findsNothing);

      await tester.runAsync(() => web.saveBigGoal(_big('n4', 'Pass JLPT N4.')));
      await _settle(tester);
      expect(find.text('Pass JLPT N4.'), findsOneWidget);
    });

    testWidgets('the quest log on the shared source of the signed-in user',
        (tester) async {
      debugSetGoalFirestore(db);
      currentUser = _SignedIn(_uid);
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(tester, AllGoalsWidget(store: store, catalog: catalog));
      await _settle(tester);
      expect(find.text('Pass JLPT N4.'), findsNothing);

      await tester.runAsync(() => web.saveBigGoal(_big('n4', 'Pass JLPT N4.')));
      await _settle(tester);
      expect(find.text('Pass JLPT N4.'), findsOneWidget);
    });
  });

  group('the listener', () {
    testWidgets('reloads each screen on an emit, and stops when it closes',
        (tester) async {
      final goals = _DrivenGoals(GoalSnapshot.empty);
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          Column(children: [
            Expanded(child: MainQuestCard(goals: goals, store: store)),
          ]));
      await _settle(tester);
      expect(goals.controller.hasListener, isTrue);
      final before = goals.loads;

      goals.snapshot =
          GoalSnapshot(bigGoals: [_big('coffee', 'Coffee with Takako-san.')]);
      goals.controller.add(goals.snapshot);
      await _settle(tester);
      expect(goals.loads, before + 1);
      expect(find.text('Coffee with Takako-san.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      expect(goals.controller.hasListener, isFalse);
    });

    testWidgets('the quest tree reloads on an emit, and stops when it closes',
        (tester) async {
      final goals = _DrivenGoals(GoalSnapshot.empty);
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, GoalTreeWidget(goals: goals, store: store, catalog: catalog));
      await _settle(tester);
      expect(goals.controller.hasListener, isTrue);
      final before = goals.loads;

      goals.controller.add(goals.snapshot);
      await _settle(tester);
      expect(goals.loads, greaterThanOrEqualTo(before + 1));

      await tester.pumpWidget(const SizedBox());
      expect(goals.controller.hasListener, isFalse);
    });

    testWidgets('the quest log reloads on an emit, and stops when it closes',
        (tester) async {
      final goals = _DrivenGoals(GoalSnapshot.empty);
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, AllGoalsWidget(goals: goals, store: store, catalog: catalog));
      await _settle(tester);
      expect(goals.controller.hasListener, isTrue);
      final before = goals.loads;

      goals.controller.add(goals.snapshot);
      await _settle(tester);
      expect(goals.loads, greaterThanOrEqualTo(before + 1));

      await tester.pumpWidget(const SizedBox());
      expect(goals.controller.hasListener, isFalse);
    });

    // Signed in with no Firebase app, `sharedGoalSource` throws. The load reports it as the
    // screen's error, and the listener must not throw it again out of initState.
    for (final screen in <(String, Widget Function(JpStoreMemory?), String)>[
      (
        'the quest tree',
        (store) => GoalTreeWidget(store: store, catalog: catalog),
        'Could not open the goal:'
      ),
      (
        'the quest log',
        (store) => AllGoalsWidget(store: store, catalog: catalog),
        'Could not open your goals:'
      ),
    ]) {
      testWidgets('${screen.$1} shows a source failure as its load error',
          (tester) async {
        final reported = <String>[];
        debugCrashRecorderOverride = (error, stack,
            {required String reason, required bool fatal}) async {
          reported.add(reason);
        };
        currentUser = _SignedIn(_uid);
        final store = await tester.runAsync(() => storeWith(const {}));
        await pumpScreen(tester, screen.$2(store));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining(screen.$3), findsOneWidget);
        expect(reported, isNotEmpty);
      });
    }

    testWidgets('a stream error is reported and the screen keeps its goals',
        (tester) async {
      final reported = <String>[];
      debugCrashRecorderOverride =
          (error, stack, {required String reason, required bool fatal}) async {
        reported.add(reason);
      };
      final goals = _DrivenGoals(
          GoalSnapshot(bigGoals: [_big('coffee', 'Coffee with Takako-san.')]));
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, AllGoalsWidget(goals: goals, store: store, catalog: catalog));
      await _settle(tester);

      goals.controller.addError(StateError('permission-denied'));
      await _settle(tester);
      expect(reported, contains(contains('live goals')));
      expect(find.text('Coffee with Takako-san.'), findsWidgets);
    });

    testWidgets('a new source is listened to in place of the old one',
        (tester) async {
      final first = _DrivenGoals(GoalSnapshot.empty);
      final second = _DrivenGoals(GoalSnapshot.empty);
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester, GoalTreeWidget(goals: first, store: store, catalog: catalog));
      await _settle(tester);
      expect(first.controller.hasListener, isTrue);

      await tester.pumpWidget(MaterialApp(
          home: GoalTreeWidget(goals: second, store: store, catalog: catalog)));
      await _settle(tester);
      expect(first.controller.hasListener, isFalse);
      expect(second.controller.hasListener, isTrue);
    });
  });
}
