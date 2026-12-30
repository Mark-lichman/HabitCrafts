// Add a sheet asks which goal first, and a goal gap skips the picker (plan 2026-12-26 two
// trees and design gaps, Task 3.1, #638, PIN-3, End state 10).
//
// Add a sheet on the Library's Lessons view (SheetJobsPanel) and on a goal's Little tree
// (GoalTreeWidget) first asks which goal the sheet is for (pickSheetGoal). The picker lists
// the small goals the goal offer lists (treeGoalsOf). A goal gap's Add a sheet for this goal
// skips the picker, because its goal is known. The picked goal goes on the sheet's material
// (kSheetPickedGoalField), a retry keeps it, and the goal offer after Looks right starts with
// it chosen, so Link still saves the links and runs the AI sort. With no goal to offer the
// picker does not open, and None of these goes on with no goal, so an upload is never
// blocked.
//
// Firestore is fake_cloud_firestore. The page store, the file picker and Storage are fakes.

import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show sheetLeanPath;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart'
    show kNextUpdateOnlyLine, kNextUpdateTrySample, kSheetUploadReady;
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

const _uid = 'u1';
final DateTime _t0 = DateTime.utc(2026, 12, 28, 9);

const _big = BigGoal(
  id: 'big',
  why: 'to travel',
  endState: 'Order in a cafe in Japanese',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

SmallGoal _skill(String id, String canDo,
        {GoalStatus status = GoalStatus.active}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'big',
      canDo: canDo,
      itemIds: const [],
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '',
      successQuestions: const [],
      status: status,
    );

class _Goals extends GoalSource {
  const _Goals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

final _goals = _Goals(GoalSnapshot(bigGoals: const [
  _big
], smallGoals: [
  _skill('k1', 'Order a drink'),
  _skill('k2', 'Ask for the bill'),
  _skill('k3', 'Talk about the weather', status: GoalStatus.paused),
]));

/// A course with no item, so the Little tree loads no shipped catalog.
final _catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': <Map<String, dynamic>>[],
});

class _Harness {
  final firestore = FakeFirebaseFirestore();
  final files = <String, Uint8List>{};
  final pages = <String>[];

  late final SheetUploader uploader = SheetUploader(
    uid: _uid,
    firestore: firestore,
    putPage: (path, bytes, type) async => pages.add(path),
    pick: () async => [
      SheetFile(name: 'menu.pdf', bytes: Uint8List.fromList(List.filled(8, 1)))
    ],
    now: () => _t0,
  );

  /// The sort calls the review's goal offer made: the goal ids of each call.
  final sorts = <List<String>>[];

  late final SheetReviewer reviewer = SheetReviewer(
    uid: _uid,
    firestore: firestore,
    read: (path) async => files[path],
    write: (path, bytes, type) async => files[path] = bytes,
    now: () => _t0,
    sort: (goals, items) async {
      sorts.add([for (final g in goals) g.id]);
      return [for (final _ in items) null];
    },
  );

  Future<List<Map<String, dynamic>>> materials() async => [
        for (final d
            in (await firestore.collection('users/$_uid/jp_materials').get())
                .docs)
          d.data()
      ];

  Future<Map<String, dynamic>?> data(String id) async =>
      (await firestore.doc('users/$_uid/jp_materials/$id').get()).data();
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3000);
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

/// The Library's sheet jobs with Add a sheet, on its own.
Future<void> _pumpPanel(WidgetTester tester, _Harness h,
    {GoalSource? goals, bool uploadReady = true}) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SheetJobsPanel(
        goals: goals ?? _goals,
        uploader: h.uploader,
        reviewer: h.reviewer,
        uploadReady: uploadReady,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// The goal's Little tree with no lesson, so each active skill is a goal gap.
Future<void> _pumpLittle(WidgetTester tester, _Harness h) async {
  _tall(tester);
  final store = await tester.runAsync(() async => JpStoreMemory());
  await tester.pumpWidget(MaterialApp(
    home: GoalTreeWidget(
      goalId: 'big',
      goals: _goals,
      store: store,
      catalog: _catalog,
      loadSheets: () async => const [],
      loadSheetGoals: () async => const {},
      uploadReady: true,
      uploader: h.uploader,
      reviewer: h.reviewer,
    ),
  ));
  await _settleLittle(tester);
}

/// Waits for the Little tree to load its goal and then its sheets. The tree reads its store in
/// real async work, so a slow machine needs more turns. Skill k2 has no sheet in every test,
/// and a gap shows only once the sheets have loaded, so its gap marks the end of the load.
Future<void> _settleLittle(WidgetTester tester) async {
  for (var i = 0; i < 200 && _key('tree-gap k2').evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
  expect(_key('tree-gap k2'), findsOneWidget,
      reason: 'the Little tree did not load its sheets');
}

/// Picks the sheet's file on the upload screen, which uploads it and adds its material.
Future<void> _upload(WidgetTester tester) async {
  expect(find.text(kSheetUploadTitle), findsOneWidget);
  await _tap(tester, find.text(kSheetPickLabel));
}

void main() {
  // The Little tree's runAsync turns would let a Google Fonts fetch fail into a test.
  setUpAll(holdHttpRequests);

  group('Add a sheet asks which goal first (#638)', () {
    testWidgets(
        'on the Library, Add a sheet opens the goal picker, and the picked '
        'goal goes on the sheet', (tester) async {
      final h = _Harness();
      await _pumpPanel(tester, h);

      await _tap(tester, _key('sheets-add'));
      expect(find.text(kSheetGoalPickTitle), findsOneWidget);
      expect(find.text(kSheetUploadTitle), findsNothing);
      // The goals the goal offer lists: the active small goals of active big goals.
      expect(_key('sheet-goal-pick k1'), findsOneWidget);
      expect(_key('sheet-goal-pick k2'), findsOneWidget);
      expect(_key('sheet-goal-pick k3'), findsNothing);

      await _tap(tester, _key('sheet-goal-pick k2'));
      expect(find.text(kSheetGoalPickTitle), findsNothing);
      await _upload(tester);

      final added = await h.materials();
      expect(added, hasLength(1));
      expect(added.single['kind'], 'sheet');
      expect(added.single[kSheetPickedGoalField], 'k2');
    });

    testWidgets('on the Little tree, Add a sheet opens the goal picker',
        (tester) async {
      final h = _Harness();
      await _pumpLittle(tester, h);

      await _tap(tester, _key('tree-add-sheet'));
      expect(find.text(kSheetGoalPickTitle), findsOneWidget);
      await _tap(tester, _key('sheet-goal-pick k1'));
      await _upload(tester);
      expect((await h.materials()).single[kSheetPickedGoalField], 'k1');
    });

    testWidgets(
        "a goal gap's Add a sheet for this goal skips the picker, and its goal "
        'goes on the sheet', (tester) async {
      final h = _Harness();
      await _pumpLittle(tester, h);

      // Each active skill with no lesson and no sheet is a gap. A paused skill is none.
      expect(_key('tree-gap k1'), findsOneWidget);
      expect(_key('tree-gap k2'), findsOneWidget);
      expect(_key('tree-gap k3'), findsNothing);
      expect(
          find.descendant(
              of: _key('tree-gap k2'), matching: find.text(kGapAddSheet)),
          findsOneWidget);

      await _tap(tester, _key('tree-gap-add k2'));
      expect(find.text(kSheetGoalPickTitle), findsNothing);
      await _upload(tester);
      expect((await h.materials()).single[kSheetPickedGoalField], 'k2');
    });

    testWidgets('a skill with a linked sheet is no gap', (tester) async {
      final h = _Harness();
      _tall(tester);
      final store = await tester.runAsync(() async => JpStoreMemory());
      await tester.pumpWidget(MaterialApp(
        home: GoalTreeWidget(
          goalId: 'big',
          goals: _goals,
          store: store,
          catalog: _catalog,
          loadSheets: () async => const [],
          loadSheetGoals: () async => {
            'sheetA': {'k1'}
          },
          uploadReady: true,
          uploader: h.uploader,
        ),
      ));
      await _settleLittle(tester);
      expect(_key('tree-gap k1'), findsNothing);
      expect(_key('tree-gap k2'), findsOneWidget);
    });

    testWidgets('None of these goes on to the upload with no goal',
        (tester) async {
      final h = _Harness();
      await _pumpPanel(tester, h);

      await _tap(tester, _key('sheets-add'));
      await _tap(tester, _key('sheet-goal-pick-none'));
      await _upload(tester);
      final added = await h.materials();
      expect(added, hasLength(1));
      expect(added.single.containsKey(kSheetPickedGoalField), isFalse);
    });

    testWidgets('with no goal to offer, the upload opens with no picker',
        (tester) async {
      final h = _Harness();
      await _pumpPanel(tester, h, goals: const EmptyGoalSource());

      await _tap(tester, _key('sheets-add'));
      expect(find.text(kSheetGoalPickTitle), findsNothing);
      await _upload(tester);
      expect((await h.materials()).single.containsKey(kSheetPickedGoalField),
          isFalse);
    });

    testWidgets(
        'a goal read that fails is reported, and the upload still opens',
        (tester) async {
      final h = _Harness();
      final caught = CaughtCapture();
      await _pumpPanel(tester, h, goals: const _FailingGoals());

      await _tap(tester, _key('sheets-add'));
      expect(find.text(kSheetGoalPickTitle), findsNothing);
      expect(find.text(kSheetUploadTitle), findsOneWidget);
      expect(caught.reasons, contains(kSheetGoalPickLoadReason));
    });

    testWidgets('Back on the picker opens no upload', (tester) async {
      final h = _Harness();
      await _pumpPanel(tester, h);

      await _tap(tester, _key('sheets-add'));
      expect(find.text(kSheetGoalPickTitle), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(kSheetGoalPickTitle), findsNothing);
      expect(find.text(kSheetUploadTitle), findsNothing);
      expect(await h.materials(), isEmpty);
    });
  });

  group('The picked goal pre-selects the goal offer (PIN-3)', () {
    test('a retry keeps the picked goal on the sheet', () async {
      final h = _Harness();
      await h.uploader.addForGoal('s1', 'k1');
      await h.uploader.retry('s1');
      expect((await h.data('s1'))?[kSheetPickedGoalField], 'k1');
      await h.uploader.addForGoal('s2', null);
      await h.uploader.retry('s2');
      expect((await h.data('s2'))?.containsKey(kSheetPickedGoalField), isFalse);
    });

    testWidgets(
        'after Looks right the offer starts with the picked goal chosen, and '
        'Link saves it and runs the sort', (tester) async {
      final h = _Harness();
      const id = 'sheetA';
      h.files[sheetLeanPath(_uid, id)] =
          Uint8List.fromList(utf8.encode(json.encode({
        'sheets': [
          {
            'id': id,
            'title': 'At the cafe',
            'items': [
              {
                'kind': 'vocabulary',
                'surface': '水',
                'kana': 'みず',
                'en': 'water'
              },
            ],
            'examples': [],
          },
        ],
      })));
      await h.firestore.doc('users/$_uid/jp_materials/$id').set({
        'kind': 'sheet',
        'status': kSheetReview,
        'addedAt': _t0,
        kSheetPickedGoalField: 'k2',
      });
      await _pumpPanel(tester, h);

      await _tap(tester, _key('sheets-check $id'));
      await _tap(tester, _key('sheet-review-looks-right'));
      expect(find.text(kGoalOfferTitle), findsOneWidget);
      expect(
          tester.widget<CheckboxListTile>(_key('goal-offer k2')).value, isTrue);
      expect(tester.widget<CheckboxListTile>(_key('goal-offer k1')).value,
          isFalse);

      await _tap(tester, _key('goal-offer-link'));
      expect(find.text(kGoalOfferTitle), findsNothing);
      final data = await h.data(id);
      expect(data?['status'], kSheetReady);
      expect(data?[kGoalIdsField], ['k2']);
      expect(h.sorts, [
        ['k2']
      ]);
    });

    testWidgets('a picked goal the offer does not list starts nothing chosen',
        (tester) async {
      final h = _Harness();
      await h.firestore.doc('users/$_uid/jp_materials/m1').set({
        'kind': 'sheet',
        'status': kSheetReady,
        kSheetPickedGoalField: 'k3',
      });
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openGoalOffer(context,
                links: SheetGoalLinks(uid: _uid, firestore: h.firestore),
                materialId: 'm1',
                leanSheetIds: const ['m1'],
                goals: _goals),
            child: const Text('open'),
          ),
        ),
      ));
      await _tap(tester, find.text('open'));
      expect(find.text(kGoalOfferTitle), findsOneWidget);
      for (final k in ['k1', 'k2']) {
        expect(tester.widget<CheckboxListTile>(_key('goal-offer $k')).value,
            isFalse,
            reason: k);
      }
    });
  });

  // Moved from the retired Library tree page's tests (PIN-7, D20): the switch decides whether
  // Add a sheet opens the picker and the upload, or the next-update sheet.
  group('Add a sheet follows the upload switch (PIN-7)', () {
    testWidgets(
        'with upload off (an eval miss, D20), Add a sheet opens the next-update sheet with '
        'no picker and no button that leads nowhere', (tester) async {
      final h = _Harness();
      await _pumpPanel(tester, h, uploadReady: false);

      await _tap(tester, find.text(kAddASheet));
      expect(find.text(kNextUpdateOnlyLine), findsOneWidget);
      expect(find.text(kNextUpdateTrySample), findsNothing);
      expect(_key('sheet-goal-picker'), findsNothing);
      await _tap(tester, find.text('Close'));
      expect(find.text(kNextUpdateOnlyLine), findsNothing);
      expect(_key('sheet-upload'), findsNothing);
      expect(await h.materials(), isEmpty);
    });

    testWidgets('the committed switch decides which one Add a sheet opens',
        (tester) async {
      final h = _Harness();
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SheetJobsPanel(
              goals: _goals, uploader: h.uploader, reviewer: h.reviewer),
        ),
      ));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kAddASheet));
      expect(_key('sheet-goal-picker'),
          kSheetUploadReady ? findsOneWidget : findsNothing);
      expect(find.text(kNextUpdateOnlyLine),
          kSheetUploadReady ? findsNothing : findsOneWidget);
    });
  });
}

/// A goal source whose read fails.
class _FailingGoals extends GoalSource {
  const _FailingGoals();
  @override
  Future<GoalSnapshot> load() async => throw StateError('offline');
}
