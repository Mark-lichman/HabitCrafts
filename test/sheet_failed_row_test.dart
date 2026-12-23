// A failed sheet keeps a row on Your tree (plan 2026-12-19-navigation-and-journeys, Task 18,
// #565, End state 13).
//
// The extraction marks a sheet it could not read `failed`. Before this fix the failed line
// and Try again showed only on the upload's job view, which the learner had left with Done,
// so Try again could not be reached. Your tree now reads the failed sheets with the sheets
// that wait for a check (`SheetReviewer.jobs`), and draws a row for each with the job
// view's failed line and Try again. Try again starts the extraction once more and the row
// leaves. A retry that does not start keeps the row and says so.
//
// Firestore is fake_cloud_firestore.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show
        kSheetFailedLine,
        kSheetRetryFailedLine,
        kSheetRetryFailedReason,
        kSheetTryAgainLabel;
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

import 'caught_capture.dart';

const _uid = 'u1';
const _failedId = 'tutor01';
const _waitingId = 'sheetB';
final DateTime _t0 = DateTime.utc(2026, 12, 23, 9);

/// An uploader whose retry fails, as with no connection.
class _OfflineUploader extends SheetUploader {
  _OfflineUploader(FakeFirebaseFirestore firestore)
      : super(
            uid: _uid,
            firestore: firestore,
            putPage: (_, __, ___) async {},
            pick: () async => null,
            now: () => _t0);

  @override
  Future<void> retry(String sheetId) async => throw StateError('offline');
}

class _Harness {
  final firestore = FakeFirebaseFirestore();

  late final SheetReviewer reviewer = SheetReviewer(
    uid: _uid,
    firestore: firestore,
    read: (_) async => null,
    write: (_, __, ___) async {},
    now: () => _t0,
  );

  late final SheetUploader uploader = SheetUploader(
    uid: _uid,
    firestore: firestore,
    putPage: (_, __, ___) async {},
    pick: () async => null,
    now: () => _t0,
  );

  Future<void> material(String id, String status) =>
      firestore.doc('users/$_uid/jp_materials/$id').set({
        'kind': 'sheet',
        'status': status,
        'addedAt': _t0,
        if (status == kSheetFailed) 'failure': 'invalid',
      });

  Future<Object?> status(String id) async =>
      (await firestore.doc('users/$_uid/jp_materials/$id').get())
          .data()?['status'];
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _pumpTree(WidgetTester tester, _Harness h,
    {bool uploadReady = true, SheetUploader? uploader}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: YourTree(
        store: JpStoreMemory(clock: () => _t0),
        sheets: const [],
        lookup: (_) => null,
        goals: const EmptyGoalSource(),
        clock: FixedClock(_t0),
        uploadReady: uploadReady,
        reviewer: h.reviewer,
        uploader: uploader ?? h.uploader,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, Finder f) {
  final button = tester.widget<ButtonStyleButton>(
      find.descendant(of: f, matching: find.bySubtype<ButtonStyleButton>()));
  return button.onPressed != null;
}

void main() {
  group('A failed sheet keeps its row on Your tree (#565)', () {
    test('the reviewer reads the failed sheets beside the waiting ones',
        () async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await h.material(_waitingId, kSheetReview);
      await h.material('sheetC', kSheetReady);
      await h.material('sheetD', kSheetExtracting);

      final jobs = await h.reviewer.jobs();
      expect(jobs.failed, [_failedId]);
      expect(jobs.waiting, [_waitingId]);
      expect(await h.reviewer.failed(), [_failedId]);
      expect(await h.reviewer.waiting(), [_waitingId]);
    });

    testWidgets(
        'Your tree draws the failed row with the failed line and Try again',
        (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await h.material(_waitingId, kSheetReview);
      await _pumpTree(tester, h);

      final row = _key('tree-sheet-failed $_failedId');
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.text(kSheetFailedLine)),
          findsOneWidget);
      final retry = _key('tree-sheet-retry $_failedId');
      expect(find.descendant(of: row, matching: retry), findsOneWidget);
      expect(
          find.descendant(of: retry, matching: find.text(kSheetTryAgainLabel)),
          findsOneWidget);
      expect(_enabled(tester, retry), isTrue);
      // The waiting sheet keeps its own row, and the failed one is not drawn as waiting.
      expect(_key('tree-sheet-waiting $_waitingId'), findsOneWidget);
      expect(_key('tree-sheet-waiting $_failedId'), findsNothing);
      expect(_key('tree-sheet-failed $_waitingId'), findsNothing);
    });

    testWidgets('Try again starts the extraction once more and the row leaves',
        (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpTree(tester, h);

      await tester.tap(_key('tree-sheet-retry $_failedId'));
      await tester.pumpAndSettle();

      expect(await h.status(_failedId), kSheetExtracting);
      expect(_key('tree-sheet-failed $_failedId'), findsNothing);
    });

    testWidgets(
        'a retry that does not start keeps the row, says so, and is reported',
        (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpTree(tester, h, uploader: _OfflineUploader(h.firestore));

      await tester.tap(_key('tree-sheet-retry $_failedId'));
      await tester.pumpAndSettle();

      expect(await h.status(_failedId), kSheetFailed);
      final row = _key('tree-sheet-failed $_failedId');
      expect(row, findsOneWidget);
      expect(
          find.descendant(of: row, matching: find.text(kSheetRetryFailedLine)),
          findsOneWidget);
      expect(_enabled(tester, _key('tree-sheet-retry $_failedId')), isTrue);
      expect(caught.reasons, [kSheetRetryFailedReason]);
    });

    testWidgets('with upload off, no failed row shows', (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpTree(tester, h, uploadReady: false);

      expect(_key('tree-sheet-failed $_failedId'), findsNothing);
    });

    testWidgets(
        'the view keeps Try again off while a retry runs or with no retry',
        (tester) async {
      final tapped = <String>[];
      Future<void> pumpView(
          {ValueChanged<String>? onRetry, Set<String> retrying = const {}}) {
        return tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: YourTreeView(
              tree: learningTreeOf(
                  sheets: const [], mastery: const {}, formatsOf: (_) => null),
              onOpenLesson: (_) {},
              onAddSheet: () {},
              failed: const [_failedId],
              onRetry: onRetry,
              retrying: retrying,
            ),
          ),
        ));
      }

      final retry = _key('tree-sheet-retry $_failedId');
      await pumpView(onRetry: tapped.add);
      expect(_enabled(tester, retry), isTrue);
      await tester.tap(retry);
      expect(tapped, [_failedId]);

      await pumpView(onRetry: tapped.add, retrying: {_failedId});
      expect(_enabled(tester, retry), isFalse);

      await pumpView();
      expect(_key('tree-sheet-failed $_failedId'), findsOneWidget);
      expect(_enabled(tester, retry), isFalse);
    });
  });
}
