// Linking a learner's own sheet to a goal (plan 2026-12-16-sheet-upload-and-extraction, Task 5,
// D4, PIN-4, End state 5).
//
// After Looks right, the review screen opens the goal offer. The offer reads the goals through
// the app's shared goal source and stores the chosen goal ids in the material's `goalIds`,
// never on the goal document. The tree model reads the links: a linked goal is no gap, and
// Your tree shows the sheet under that goal. A goal with no linked sheet stays a gap.
//
// Firestore is fake_cloud_firestore. Storage is a map of files.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

import 'caught_capture.dart';

const _uid = 'u1';
const _id = 'sheetA';
final DateTime _t0 = DateTime.utc(2026, 12, 20, 9);

Map<String, Object?> _lean({String id = _id, String title = 'At the cafe'}) => {
      'sheets': [
        {
          'id': id,
          'title': title,
          'items': [
            {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
            {'kind': 'vocabulary', 'surface': 'ねこ', 'kana': 'ねこ', 'en': 'cat'},
          ],
          'examples': [
            {'text': '水{みず}を ください。', 'en': 'Water, please.'},
          ],
        },
      ],
    };

Uint8List _encode(Object doc) =>
    Uint8List.fromList(utf8.encode(json.encode(doc)));

const _big = BigGoal(
  id: 'big',
  why: 'to travel',
  endState: 'Order in a cafe in Japanese',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

SmallGoal _skill(String id, String canDo, List<String> itemIds,
        {GoalStatus status = GoalStatus.active}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'big',
      canDo: canDo,
      itemIds: itemIds,
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '',
      successQuestions: const [],
      status: status,
    );

class _Goals extends GoalSource {
  _Goals(this.snapshot);
  final GoalSnapshot snapshot;
  int loads = 0;
  @override
  Future<GoalSnapshot> load() async {
    loads++;
    return snapshot;
  }
}

final _snapshot = GoalSnapshot(bigGoals: const [
  _big
], smallGoals: [
  _skill('k1', 'Order a drink', ['zz1']),
  _skill('k2', 'Ask for the bill', ['zz2']),
  _skill('k3', 'Talk about the weather', ['zz3'], status: GoalStatus.paused),
]);

class _Files {
  final Map<String, Uint8List> files = {};

  Future<Uint8List?> read(String path) async => files[path];

  Future<void> write(String path, Uint8List bytes, String type) async =>
      files[path] = bytes;
}

class _Harness {
  _Harness({this.sort}) {
    files.files[sheetLeanPath(_uid, _id)] = _encode(_lean());
  }

  final firestore = FakeFirebaseFirestore();
  final files = _Files();

  /// The reviewer's AI sort, or null for none.
  final SkillSort? sort;

  late final SheetReviewer reviewer = SheetReviewer(
    uid: _uid,
    firestore: firestore,
    read: files.read,
    write: files.write,
    now: () => _t0,
    sort: sort,
  );

  late final ReadySheets ready =
      ReadySheets(uid: _uid, firestore: firestore, read: files.read);

  Future<void> material(String id, String status,
          {Map<String, Object?> extra = const {}}) =>
      firestore.doc('users/$_uid/jp_materials/$id').set({
        'kind': 'sheet',
        'status': status,
        'addedAt': _t0,
        ...extra,
      });

  Future<Map<String, dynamic>?> data(String id) async =>
      (await firestore.doc('users/$_uid/jp_materials/$id').get()).data();
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _pumpTree(
    WidgetTester tester, _Harness h, GoalSource goals) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: YourTree(
        store: JpStoreMemory(clock: () => _t0),
        loadSheets: () =>
            withReadySheets(() async => const [], ready: h.ready.sheets),
        lookup: (_) => null,
        goals: goals,
        clock: FixedClock(_t0),
        uploadReady: true,
        reviewer: h.reviewer,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Opens the review of [_id] from a plain page, with no goal source passed.
Future<void> _pumpReview(WidgetTester tester, _Harness h,
    {GoalSource? goals, List<bool?>? popped}) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              final done = await openSheetReview(context,
                  reviewer: h.reviewer, sheetId: _id, goals: goals);
              popped?.add(done);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

LessonSheet _sheet(String id, List<String> itemIds) =>
    LessonSheet(id: id, number: null, title: id, lessons: [
      Lesson(
        sheetId: id,
        number: 1,
        items: [
          for (final i in itemIds)
            LessonItem(id: i, kind: LessonItemKind.word, label: i),
        ],
        tries: const [],
        minutes: 1,
      ),
    ]);

void main() {
  group('The tree model reads the links (PIN-4)', () {
    test(
        'a linked goal is no gap and its sheet carries it, and a goal with no linked '
        'sheet stays a gap', () {
      final goals = [
        _skill('k1', 'Order a drink', ['zz1']),
        _skill('k2', 'Ask for the bill', ['zz2']),
      ];
      final unlinked = learningTreeOf(
        sheets: [
          _sheet('sheetA', ['a1'])
        ],
        mastery: const {},
        formatsOf: (_) => null,
        smallGoals: goals,
      );
      expect([for (final g in unlinked.gaps) g.skill.id], ['k1', 'k2']);
      expect(unlinked.branches.single.goals, isEmpty);

      final tree = learningTreeOf(
        sheets: [
          _sheet('sheetA', ['a1'])
        ],
        mastery: const {},
        formatsOf: (_) => null,
        smallGoals: goals,
        sheetGoals: {
          'sheetA': {'k1'},
        },
      );
      expect([for (final g in tree.gaps) g.skill.id], ['k2']);
      expect([for (final g in tree.branches.single.goals) g.id], ['k1']);
    });

    test(
        'a link to a sheet that is not on the tree, or to a goal not shown, '
        'fills no gap', () {
      final tree = learningTreeOf(
        sheets: [
          _sheet('sheetA', ['a1'])
        ],
        mastery: const {},
        formatsOf: (_) => null,
        smallGoals: [
          _skill('k1', 'Order a drink', ['zz1'])
        ],
        sheetGoals: {
          'sheetB': {'k1'},
          'sheetA': {'gone'},
        },
      );
      expect([for (final g in tree.gaps) g.skill.id], ['k1']);
      expect(tree.branches.single.goals, isEmpty);
    });

    test('a goal whose items sit on a sheet is still no gap', () {
      final tree = learningTreeOf(
        sheets: [
          _sheet('L01', ['zz1'])
        ],
        mastery: const {},
        formatsOf: (_) => null,
        smallGoals: [
          _skill('k1', 'Order a drink', ['zz1'])
        ],
      );
      expect(tree.gaps, isEmpty);
    });

    test('the links come from ready sheet materials only', () {
      final links = goalLinksBySheet([
        CourseMaterial.fromMap('m1', const {
          'kind': 'sheet',
          'status': kSheetReady,
          kGoalIdsField: ['k1', 'k2'],
          kLeanSheetIdsField: ['sheetA'],
        }),
        CourseMaterial.fromMap('m2', const {
          'kind': 'sheet',
          'status': kSheetReview,
          kGoalIdsField: ['k3'],
          kLeanSheetIdsField: ['sheetB'],
        }),
        CourseMaterial.fromMap('m3', const {
          'kind': 'sheet',
          'status': kSheetReady,
          kGoalIdsField: ['k1', 7],
          kLeanSheetIdsField: ['sheetC', 'sheetA'],
        }),
      ]);
      expect(links, {
        'sheetA': {'k1', 'k2'},
        'sheetC': {'k1'},
      });
    });
  });

  group('After Looks right, the goal offer (End state 5)', () {
    testWidgets(
        'stores the chosen goal on the sheet, and Your tree shows the sheet under that '
        'goal with no gap', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final goals = _Goals(_snapshot);
      await _pumpTree(tester, h, goals);

      expect(_key('tree-gap k1'), findsOneWidget);
      expect(_key('tree-gap k2'), findsOneWidget);
      // A paused goal shows no gap, and the offer leaves it out.
      expect(_key('tree-gap k3'), findsNothing);

      await _tap(tester, _key('tree-sheet-check $_id'));
      await _tap(tester, _key('sheet-review-looks-right'));

      // The review opened the offer over itself, with the goals the tree shows.
      expect(find.text(kGoalOfferTitle), findsOneWidget);
      expect(_key('goal-offer k1'), findsOneWidget);
      expect(_key('goal-offer k2'), findsOneWidget);
      expect(_key('goal-offer k3'), findsNothing);
      // Nothing is linked before the learner picks.
      expect((await h.data(_id))?[kGoalIdsField], isNull);

      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      expect(find.text(kGoalOfferTitle), findsNothing);
      expect(_key('sheet-review $_id'), findsNothing);
      final data = await h.data(_id);
      expect(data?['status'], kSheetReady);
      expect(data?[kGoalIdsField], ['k1']);
      expect(data?[kLeanSheetIdsField], [_id]);

      // The tree read the link: no gap for the linked goal, and the sheet shows under it.
      expect(_key('tree-gap k1'), findsNothing);
      expect(_key('tree-gap k2'), findsOneWidget);
      final branch = _key('tree-branch $_id');
      expect(branch, findsOneWidget);
      expect(
          find.descendant(
              of: branch, matching: _key('tree-branch-goal $_id k1')),
          findsOneWidget);
      expect(
          find.descendant(
              of: _key('tree-branch-goal $_id k1'),
              matching: find.text('Order a drink'),
              matchRoot: true),
          findsOneWidget);
    });

    testWidgets('Not now links nothing, and the goal stays a gap',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await _pumpTree(tester, h, _Goals(_snapshot));

      await _tap(tester, _key('tree-sheet-check $_id'));
      await _tap(tester, _key('sheet-review-looks-right'));
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-not-now'));

      final data = await h.data(_id);
      expect(data?['status'], kSheetReady);
      expect(data?[kGoalIdsField], isNull);
      expect(_key('tree-branch $_id'), findsOneWidget);
      expect(_key('tree-gap k1'), findsOneWidget);
      expect(_key('tree-branch-goal $_id k1'), findsNothing);
    });

    testWidgets('with no goal source passed, the offer reads sharedGoalSource',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final shared = _Goals(_snapshot);
      debugSetSharedGoalSource(shared);
      addTearDown(() => debugSetSharedGoalSource(null));
      final popped = <bool?>[];
      await _pumpReview(tester, h, popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));
      expect(shared.loads, 1);
      expect(_key('goal-offer k2'), findsOneWidget);
      await _tap(tester, _key('goal-offer k2'));
      await _tap(tester, _key('goal-offer-link'));

      expect(popped, [true]);
      expect((await h.data(_id))?[kGoalIdsField], ['k2']);
    });

    testWidgets('with no goal to offer, Looks right goes straight back',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final popped = <bool?>[];
      await _pumpReview(tester, h,
          goals: const EmptyGoalSource(), popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));

      expect(find.text(kGoalOfferTitle), findsNothing);
      expect(popped, [true]);
      expect((await h.data(_id))?['status'], kSheetReady);
    });

    testWidgets(
        'a link that does not save says so and keeps the offer, and Not now still leaves',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      await _pumpReview(tester, h, goals: _Goals(_snapshot), popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));
      // The material is gone, so the update fails.
      await h.firestore.doc('users/$_uid/jp_materials/$_id').delete();
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      expect(find.text(kGoalOfferSaveFailedLine), findsOneWidget);
      expect(find.text(kGoalOfferTitle), findsOneWidget);
      expect(caught.reasons, [kGoalLinkSaveReason]);

      await _tap(tester, _key('goal-offer-not-now'));
      expect(popped, [true]);
    });

    testWidgets(
        'the offer receives the sheet\'s items, and Link saves the sort\'s skillOf '
        'beside the goal ids in one update (Task 2.1, D3)', (tester) async {
      final calls = <(List<String>, List<SheetSortItem>)>[];
      final h = _Harness(sort: (goals, items) async {
        calls.add(([for (final g in goals) g.id], items));
        return [
          for (final i in items) i.surface == '水' ? goals.first.id : null
        ];
      });
      await h.material(_id, kSheetReview);
      final updates = <Map<String, Object?>>[];
      final sub = h.firestore
          .doc('users/$_uid/jp_materials/$_id')
          .snapshots()
          .listen((s) => updates.add({...?s.data()}));
      addTearDown(sub.cancel);
      final popped = <bool?>[];
      await _pumpReview(tester, h, goals: _Goals(_snapshot), popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));
      final before = updates.length;
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      final expected =
          sheetSortItemsOf(buildLeanSheets(LeanDoc.fromJson(_lean())));
      expect(expected.map((i) => i.surface), containsAll(['水', 'ねこ']));
      expect(calls, hasLength(1));
      expect(calls.single.$1, ['k1']);
      expect(calls.single.$2, expected);
      expect(popped, [true]);
      final data = await h.data(_id);
      expect(data?[kGoalIdsField], ['k1']);
      expect(data?[kSkillOfField], {'$_id.水': 'k1'});
      // The links and the map land in one material update.
      final linked = updates.skip(before).toList();
      expect(linked, hasLength(1));
      expect(linked.single[kGoalIdsField], ['k1']);
      expect(linked.single[kSkillOfField], {'$_id.水': 'k1'});
    });

    testWidgets('a sort that fails still links, with an empty skillOf',
        (tester) async {
      final h = _Harness(sort: (goals, items) async => throw StateError('x'));
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      await _pumpReview(tester, h, goals: _Goals(_snapshot), popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));
      await _tap(tester, _key('goal-offer k2'));
      await _tap(tester, _key('goal-offer-link'));

      expect(popped, [true]);
      final data = await h.data(_id);
      expect(data?[kGoalIdsField], ['k2']);
      expect(data?[kSkillOfField], isEmpty);
      expect(caught.reasons, [kSkillSortReason]);
    });

    testWidgets(
        'a link save that never answers frees the offer after the bound',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      _tall(tester);
      final stalled = Completer<void>();
      final links = SheetGoalLinks(
        uid: _uid,
        firestore: h.firestore,
        timeout: const Duration(seconds: 5),
        update: (_, __) => stalled.future,
      );
      await tester.pumpWidget(MaterialApp(
        home: GoalOfferPage(
          links: links,
          materialId: _id,
          leanSheetIds: const [_id],
          goals: [
            _skill('k1', 'Order a drink', ['zz1'])
          ],
        ),
      ));
      await _tap(tester, _key('goal-offer k1'));
      await tester.tap(_key('goal-offer-link'));
      await tester.pump();
      expect(find.text(kGoalOfferSaveFailedLine), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(kGoalOfferSaveFailedLine), findsOneWidget);
      expect(caught.reports.single.error, isA<TimeoutException>());
    });
  });
}
