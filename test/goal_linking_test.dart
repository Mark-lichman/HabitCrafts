// Linking a learner's own sheet to a goal (plan 2026-12-16-sheet-upload-and-extraction, Task 5,
// D4, PIN-4, End state 5).
//
// After Looks right, the review screen opens the goal offer. The offer reads the goals through
// the app's shared goal source and stores the chosen goal ids in the material's `goalIds`,
// never on the goal document. The Little tree reads the links: a linked goal is no gap, and
// the goal's Little tree shows the sheet's skill. A goal with no linked sheet stays a gap. The
// review opens from Check it in the Library's sheet jobs (SheetJobsPanel), where the retired
// Library tree page once held it (plan 2026-12-26, Task 3.1).
//
// Firestore is fake_cloud_firestore. Storage is a map of files.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show GoalTreeWidget;
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show SheetJobsPanel;

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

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

/// The Library's sheet jobs, where a sheet waiting for review shows its Check it.
Future<void> _pumpJobs(
    WidgetTester tester, _Harness h, GoalSource goals) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SheetJobsPanel(
        goals: goals,
        reviewer: h.reviewer,
        uploadReady: true,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// A course with no item, so the Little tree loads no shipped catalog.
final _catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': <Map<String, dynamic>>[],
});

/// The goal's Little tree over the ready sheets and the links stored on their materials.
Future<void> _pumpLittle(
    WidgetTester tester, _Harness h, GoalSource goals) async {
  _tall(tester);
  final store = await tester.runAsync(() async => JpStoreMemory());
  await tester.pumpWidget(MaterialApp(
    home: GoalTreeWidget(
      goalId: 'big',
      goals: goals,
      store: store,
      catalog: _catalog,
      loadSheets: () =>
          withReadySheets(() async => const [], ready: h.ready.sheets),
      loadSheetGoals: SheetGoalLinks(uid: _uid, firestore: h.firestore).bySheet,
      clock: FixedClock(_t0),
      uploadReady: true,
      reviewer: h.reviewer,
    ),
  ));
  // The tree reads its store, its sheets and their links in real async work. Skill k2 is
  // linked to no sheet in these tests, so its gap marks the end of the load.
  for (var i = 0; i < 200 && _key('tree-gap k2').evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
  expect(_key('tree-gap k2'), findsOneWidget,
      reason: 'the Little tree did not load its sheets');
}

/// A sheet skill branch on the Little tree.
final Finder _sheetSkill = find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('tree-sheet-skill '));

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

void main() {
  // The Little tree's runAsync turns would let a Google Fonts fetch fail into a test.
  setUpAll(holdHttpRequests);

  group('The goal links (PIN-4)', () {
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
        "stores the chosen goal on the sheet, and the goal's Little tree shows the sheet "
        'with no gap for that goal', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final goals = _Goals(_snapshot);
      await _pumpJobs(tester, h, goals);

      await _tap(tester, _key('sheets-check $_id'));
      await _tap(tester, _key('sheet-review-looks-right'));

      // The review opened the offer over itself, with the goals the tree shows: a paused goal
      // is left out.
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

      // The Little tree reads the link: no gap for the linked goal, the sheet's skill shows,
      // and a paused goal shows no gap.
      await _pumpLittle(tester, h, goals);
      expect(_key('tree-gap k1'), findsNothing);
      expect(_key('tree-gap k2'), findsOneWidget);
      expect(_key('tree-gap k3'), findsNothing);
      expect(_sheetSkill, findsOneWidget);
    });

    testWidgets('before a link, each active goal is a gap and no sheet shows',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      await _pumpLittle(tester, h, _Goals(_snapshot));
      expect(_key('tree-gap k1'), findsOneWidget);
      expect(_key('tree-gap k2'), findsOneWidget);
      expect(_key('tree-gap k3'), findsNothing);
      expect(_sheetSkill, findsNothing);
    });

    testWidgets('Not now links nothing, and the goal stays a gap',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final goals = _Goals(_snapshot);
      await _pumpJobs(tester, h, goals);

      await _tap(tester, _key('sheets-check $_id'));
      await _tap(tester, _key('sheet-review-looks-right'));
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-not-now'));

      final data = await h.data(_id);
      expect(data?['status'], kSheetReady);
      expect(data?[kGoalIdsField], isNull);
      await _pumpLittle(tester, h, goals);
      expect(_key('tree-gap k1'), findsOneWidget);
      expect(_sheetSkill, findsNothing);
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

  // The goal tree and the lesson session page both read the links here.
  group('signedInSheetGoals', () {
    test('gives the links of the load it is given', () async {
      final caught = CaughtCapture();
      expect(
          await signedInSheetGoals(
              load: () async => {
                    _id: {'k1'}
                  }),
          {
            _id: {'k1'}
          });
      expect(caught.stop(), isEmpty);
    });

    test('gives none when nobody is signed in, with no report', () async {
      final caught = CaughtCapture();
      expect(await signedInSheetGoals(), isEmpty);
      expect(caught.stop(), isEmpty);
    });

    test('gives none when the load fails, and reports it', () async {
      final caught = CaughtCapture();
      final failure = StateError('no links');
      expect(
          await signedInSheetGoals(load: () => Future.error(failure)), isEmpty);
      final report = caught.stop().single;
      expect(report.error, same(failure));
      expect(report.reason, kGoalLinksReadReason);
    });
  });
}
