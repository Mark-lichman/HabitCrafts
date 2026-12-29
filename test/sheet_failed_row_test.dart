// A failed sheet keeps a row in the Library's sheet jobs (plan
// 2026-12-19-navigation-and-journeys, Task 18, #565, End state 13; plan 2026-12-26, Task 3.1).
//
// The extraction marks a sheet it could not read `failed`. Before this fix the failed line
// and Try again showed only on the upload's job view, which the learner had left with Done,
// so Try again could not be reached. The sheet jobs (SheetJobsPanel, on the Library's Lessons
// view since the Library's tree page retired) read the failed sheets with the sheets that wait
// for a check (`SheetReviewer.jobs`), and draw a row for each with the job view's failed line
// and Try again. Try again starts the extraction once more and the row leaves. A retry that
// does not start keeps the row and says so.
//
// Firestore is fake_cloud_firestore.

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show
        SheetJobsPanel,
        kSheetFailedLine,
        kSheetRetryFailedLine,
        kSheetRetryFailedReason,
        kSheetTryAgainLabel;
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';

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

/// An uploader whose retry waits for [gate], so a test can look at the row while it runs.
class _SlowUploader extends SheetUploader {
  _SlowUploader(FakeFirebaseFirestore firestore)
      : super(
            uid: _uid,
            firestore: firestore,
            putPage: (_, __, ___) async {},
            pick: () async => null,
            now: () => _t0);

  final Completer<void> gate = Completer<void>();
  final List<String> retried = [];

  @override
  Future<void> retry(String sheetId) async {
    retried.add(sheetId);
    await gate.future;
  }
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

Future<void> _pumpJobs(WidgetTester tester, _Harness h,
    {bool uploadReady = true,
    SheetUploader? uploader,
    bool noUploader = false}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SheetJobsPanel(
        goals: const EmptyGoalSource(),
        uploadReady: uploadReady,
        reviewer: h.reviewer,
        uploader: noUploader ? null : uploader ?? h.uploader,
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
  group("A failed sheet keeps its row in the Library's sheet jobs (#565)", () {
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
        'the sheet jobs draw the failed row with the failed line and Try again',
        (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await h.material(_waitingId, kSheetReview);
      await _pumpJobs(tester, h);

      final row = _key('sheets-failed $_failedId');
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.text(kSheetFailedLine)),
          findsOneWidget);
      final retry = _key('sheets-retry $_failedId');
      expect(find.descendant(of: row, matching: retry), findsOneWidget);
      expect(
          find.descendant(of: retry, matching: find.text(kSheetTryAgainLabel)),
          findsOneWidget);
      expect(_enabled(tester, retry), isTrue);
      // The waiting sheet keeps its own row, and the failed one is not drawn as waiting.
      expect(_key('sheets-waiting $_waitingId'), findsOneWidget);
      expect(_key('sheets-waiting $_failedId'), findsNothing);
      expect(_key('sheets-failed $_waitingId'), findsNothing);
    });

    testWidgets('Try again starts the extraction once more and the row leaves',
        (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpJobs(tester, h);

      await tester.tap(_key('sheets-retry $_failedId'));
      await tester.pumpAndSettle();

      expect(await h.status(_failedId), kSheetExtracting);
      expect(_key('sheets-failed $_failedId'), findsNothing);
    });

    testWidgets(
        'a retry that does not start keeps the row, says so, and is reported',
        (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpJobs(tester, h, uploader: _OfflineUploader(h.firestore));

      await tester.tap(_key('sheets-retry $_failedId'));
      await tester.pumpAndSettle();

      expect(await h.status(_failedId), kSheetFailed);
      final row = _key('sheets-failed $_failedId');
      expect(row, findsOneWidget);
      expect(
          find.descendant(of: row, matching: find.text(kSheetRetryFailedLine)),
          findsOneWidget);
      expect(_key('sheets-retry-failed $_failedId'), findsOneWidget);
      expect(_enabled(tester, _key('sheets-retry $_failedId')), isTrue);
      expect(caught.reasons, [kSheetRetryFailedReason]);
    });

    testWidgets('with upload off, no failed row shows', (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpJobs(tester, h, uploadReady: false);

      expect(_key('sheets-failed $_failedId'), findsNothing);
    });

    testWidgets('Try again stays off while a retry runs', (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      final slow = _SlowUploader(h.firestore);
      await _pumpJobs(tester, h, uploader: slow);

      final retry = _key('sheets-retry $_failedId');
      expect(_enabled(tester, retry), isTrue);
      await tester.tap(retry);
      await tester.pump();
      expect(slow.retried, [_failedId]);
      expect(_enabled(tester, retry), isFalse);
      // A second tap while it runs starts no second retry.
      await tester.tap(retry, warnIfMissed: false);
      await tester.pump();
      expect(slow.retried, [_failedId]);

      slow.gate.complete();
      await tester.pumpAndSettle();
      expect(_enabled(tester, retry), isTrue,
          reason:
              'the sheet is still failed in the store, so its row offers Try '
              'again once the retry ends');
    });

    testWidgets('with no account to retry for, Try again is off',
        (tester) async {
      final h = _Harness();
      await h.material(_failedId, kSheetFailed);
      await _pumpJobs(tester, h, noUploader: true);

      expect(_key('sheets-failed $_failedId'), findsOneWidget);
      expect(_enabled(tester, _key('sheets-retry $_failedId')), isFalse);
    });
  });
}
