// The sheet upload and its job view (plan 2026-12-16-sheet-upload-and-extraction, Task 3, D8,
// D12, D20, PIN-12, End state 12). Both entries are covered: the upload screen on its own, and
// onboarding's "Add your study sheet", which opens the same screen while the switch is on and
// the next-update sheet while it is off. The switch follows the committed eval report.
//
// The upload puts the pages under `users/{uid}/sheets/{id}/` and adds the `sheet` material,
// and the job view reads the material's `status`, `cutPages`, `failure` and
// `extractionStartedAt`. A material still extracting past the function's timeout shows as
// failed and offers the same retry, which deletes the material and adds it again. The
// timeout reads on one clock: the gap between `addedAt` and `addedServerAt` moves the
// server's start onto the device clock, so a fast device clock does not fail a run early.
//
// Firestore is fake_cloud_firestore. The page store and the file picker are fakes.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

final DateTime _t0 = DateTime.utc(2026, 12, 19, 9);

Uint8List _bytes(int n) => Uint8List.fromList(List.filled(n, 7));

/// The pages stored, by path, with their types.
class _Pages {
  final Map<String, ({Uint8List bytes, String type})> stored = {};
  Object? fail;

  Future<void> put(String path, Uint8List bytes, String type) async {
    final f = fail;
    if (f != null) throw f;
    stored[path] = (bytes: bytes, type: type);
  }
}

class _Harness {
  _Harness({List<SheetFile>? picked, _Pages? pages})
      : pages = pages ?? _Pages(),
        picked = picked ??
            [
              SheetFile(name: 'Lesson 3.PDF', bytes: _bytes(10)),
              SheetFile(name: 'board.jpg', bytes: _bytes(5)),
            ];

  final firestore = FakeFirebaseFirestore();
  final _Pages pages;
  List<SheetFile>? picked;
  DateTime clock = _t0;
  int picks = 0;

  late final SheetUploader uploader = SheetUploader(
    uid: 'u1',
    firestore: firestore,
    putPage: pages.put,
    pick: () async {
      picks++;
      return picked;
    },
    now: () => clock,
  );

  DocumentReference<Map<String, dynamic>> material(String id) =>
      firestore.doc('users/u1/jp_materials/$id');

  Future<List<String>> materialIds() async => [
        for (final d
            in (await firestore.collection('users/u1/jp_materials').get()).docs)
          d.id
      ];
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// The job view of [id] alone on a screen.
Future<void> _pumpJob(WidgetTester tester, _Harness h, String id) async {
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: SingleChildScrollView(
              child: SheetJobView(uploader: h.uploader, sheetId: id)))));
  await tester.pumpAndSettle();
}

/// A button whose label is [label], with its onPressed set.
bool _enabled(WidgetTester tester, String label) {
  final button = tester.widget<ButtonStyleButton>(find.ancestor(
      of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()));
  return button.onPressed != null;
}

/// An uploader whose retry fails before it writes, as offline.
class _FailingRetry extends SheetUploader {
  _FailingRetry(_Harness h)
      : super(
            uid: 'u1',
            firestore: h.firestore,
            putPage: h.pages.put,
            now: () => h.clock);

  @override
  Future<void> retry(String sheetId) async => throw StateError('offline');
}

/// An uploader whose add throws while [failAdd] is true, so a retry deletes the material and
/// then fails to add it, as a server rejection after the delete.
class _AddFailsAfterDelete extends SheetUploader {
  _AddFailsAfterDelete(_Harness h)
      : super(
            uid: 'u1',
            firestore: h.firestore,
            putPage: h.pages.put,
            now: () => h.clock);

  bool failAdd = true;

  @override
  Future<void> add(String sheetId) async {
    if (failAdd) throw StateError('rejected');
    return super.add(sheetId);
  }
}

/// A page store that holds each put until [release] completes.
class _HeldPages extends _Pages {
  final Completer<void> release = Completer<void>();

  @override
  Future<void> put(String path, Uint8List bytes, String type) async {
    await release.future;
    return super.put(path, bytes, type);
  }
}

/// An onboarding store whose save throws while [failSave] is true.
class _FlakySave extends OnboardingStore {
  _FlakySave(FakeFirebaseFirestore firestore)
      : super(firestore: firestore, uid: 'u1');

  bool failSave = false;

  @override
  Future<void> save(OnboardingState state) {
    if (failSave) throw StateError('offline');
    return super.save(state);
  }
}

/// The account's materials, kept in memory, for the onboarding screen.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> added = [];

  @override
  Future<List<CourseMaterial>> materials() async => [...added];

  @override
  Future<void> add(CourseMaterial material) async => added.add(material);

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError();
}

SampleShelf _shelf() => SampleShelf(
      readIndex: () async =>
          Uint8List.fromList(utf8.encode(json.encode({'samples': <Object>[]}))),
      readSample: (id, name) async => throw UnimplementedError(),
    );

void main() {
  setUpAll(holdHttpRequests);

  group('the switch', () {
    test('kSheetUploadReady is on only while the committed eval records a pass',
        () {
      final report = json.decode(
          File('pipeline/jp/tests/fixtures/sheets/eval_report.json')
              .readAsStringSync()) as Map<String, dynamic>;
      expect(report['bar'], anyOf('pass', 'miss'));
      // A switch that is on means a pass. A pass does not turn the switch on by itself.
      expect(!kSheetUploadReady || report['bar'] == 'pass', isTrue,
          reason: 'D20: a recorded miss keeps upload off');
    });

    test('the timeout, page cap and file size match the sheet function', () {
      final index =
          File('firebase/sheet_functions/index.js').readAsStringSync();
      final timeout =
          RegExp(r'timeoutSeconds:\s*(\d+)').firstMatch(index)!.group(1);
      expect(kExtractionTimeout, Duration(seconds: int.parse(timeout!)));

      final config =
          File('firebase/sheet_functions/config.js').readAsStringSync();
      final cap = RegExp(r'PAGE_CAP:\s*(\d+)').firstMatch(config)!.group(1);
      expect(kSheetPageCap, int.parse(cap!));
      final size = RegExp(r'MAX_PAGE_BYTES:\s*(\d+)\s*\*\s*(\d+)\s*\*\s*(\d+)')
          .firstMatch(config)!;
      expect(
          kSheetMaxFileBytes,
          int.parse(size.group(1)!) *
              int.parse(size.group(2)!) *
              int.parse(size.group(3)!));
    });
  });

  group('the material', () {
    test('a sheet material adds with kind sheet and status extracting', () {
      final m = CourseMaterial.sheet('s1', addedAt: _t0);
      expect(m.toMap(),
          {'kind': 'sheet', 'status': kSheetExtracting, 'addedAt': _t0});
      expect(m.loadable, isFalse, reason: 'nothing joins practice yet');
      expect(CourseMaterial.fromMap('s1', m.toMap()), m);
    });

    test('a kind a later build writes reads as unknown and stays unchanged',
        () async {
      final h = _Harness();
      final later = {'kind': 'video', 'url': 'x', 'status': 'cutting'};
      await h.material('v1').set(later);

      final read = CourseMaterial.fromMap('v1', later);
      expect(read.kind, isNull);
      expect(read.loadable, isFalse);

      final id = await h.uploader.upload(h.picked!);
      await h.uploader.add(id);
      await h.uploader.retry(id);
      expect((await h.material('v1').get()).data(), later);
    });
  });

  group('the job', () {
    test('reads each status, the pages read and the failure', () {
      expect(SheetJob.fromMap('s', const {}).status, SheetStage.extracting);
      expect(SheetJob.fromMap('s', const {'status': 'review'}).status,
          SheetStage.review);
      expect(SheetJob.fromMap('s', const {'status': 'ready'}).status,
          SheetStage.ready);
      expect(SheetJob.fromMap('s', const {'status': 'later-status'}).status,
          SheetStage.extracting);
      final failed = SheetJob.fromMap('s', {
        'status': 'failed',
        'failure': 'cap',
        'cutPages': const {'read': 4},
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      expect(failed.status, SheetStage.failed);
      expect(failed.failure, 'cap');
      expect(failed.pagesRead, 4);
      expect(failed.startedAt, _t0);
    });

    test(
        'a fresh extraction still shows as extracting on a device clock '
        '2 minutes fast', () {
      // The device wrote addedAt by its own clock, 2 minutes ahead of the server. The
      // server stamped addedServerAt and, 5 s later, extractionStartedAt.
      const fast = Duration(minutes: 2);
      final job = SheetJob.fromMap('s', {
        'status': 'extracting',
        'addedAt': Timestamp.fromDate(_t0.add(fast)),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
        'extractionStartedAt':
            Timestamp.fromDate(_t0.add(const Duration(seconds: 5))),
      });
      // 4 minutes after the add by both clocks: the run has had 3 m 55 s of its 5 minutes.
      final deviceNow = _t0.add(fast + const Duration(minutes: 4));
      expect(job.stage(deviceNow), SheetStage.extracting);
      expect(job.timedOut(deviceNow), isFalse);
      // The deadline sits 5 minutes after the start on the server, read on the device.
      final end =
          _t0.add(fast + const Duration(seconds: 5) + kExtractionTimeout);
      expect(job.deadline, end);
      expect(job.stage(end), SheetStage.extracting);
      expect(job.stage(end.add(const Duration(seconds: 1))), SheetStage.failed);
    });

    test('a device clock that runs slow does not hold a stuck run open', () {
      const slow = Duration(minutes: 2);
      final job = SheetJob.fromMap('s', {
        'status': 'extracting',
        'addedAt': Timestamp.fromDate(_t0.subtract(slow)),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      final deviceEnd = _t0.subtract(slow).add(kExtractionTimeout);
      expect(job.stage(deviceEnd), SheetStage.extracting);
      expect(job.stage(deviceEnd.add(const Duration(seconds: 1))),
          SheetStage.failed);
    });

    test(
        'a claimed sheet with no server stamp beside its device time has no '
        'deadline, since its start reads on the server clock only', () {
      final job = SheetJob.fromMap('s', {
        'status': 'extracting',
        'addedAt': Timestamp.fromDate(_t0),
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      expect(job.deadline, isNull);
      expect(
          job.stage(_t0.add(const Duration(days: 1))), SheetStage.extracting);
    });

    test('an extraction still running past the timeout shows as failed', () {
      final job = SheetJob.fromMap('s', {
        'status': 'extracting',
        'addedAt': Timestamp.fromDate(_t0),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      expect(job.stage(_t0.add(kExtractionTimeout)), SheetStage.extracting);
      expect(
          job.stage(_t0.add(kExtractionTimeout + const Duration(seconds: 1))),
          SheetStage.failed);
      // A review or failed sheet keeps its status however old its start.
      final review = SheetJob.fromMap('s', {
        'status': 'review',
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      expect(review.stage(_t0.add(const Duration(days: 1))), SheetStage.review);
      // A sheet the function never claimed times out from when it was added.
      final unclaimed = SheetJob.fromMap(
          's', {'status': 'extracting', 'addedAt': Timestamp.fromDate(_t0)});
      expect(unclaimed.stage(_t0.add(const Duration(minutes: 6))),
          SheetStage.failed);
    });
  });

  group('the upload', () {
    test('puts the pages under the sheet folder in order and adds no material',
        () async {
      final h = _Harness();
      final id = await h.uploader.upload(h.picked!);

      expect(h.pages.stored.keys, [
        'users/u1/sheets/$id/page-1.pdf',
        'users/u1/sheets/$id/page-2.jpg',
      ]);
      expect(h.pages.stored['users/u1/sheets/$id/page-1.pdf']!.type,
          'application/pdf');
      expect(
          h.pages.stored['users/u1/sheets/$id/page-2.jpg']!.type, 'image/jpeg');
      expect(await h.materialIds(), isEmpty);

      await h.uploader.add(id);
      final data = (await h.material(id).get()).data()!;
      expect(data['kind'], 'sheet');
      expect(data['status'], kSheetExtracting);
      expect(data.containsKey('extractionStartedAt'), isFalse,
          reason: 'the function claims the sheet, never the app');
      expect(data['addedAt'], Timestamp.fromDate(_t0),
          reason: 'addedAt is the device clock');
      expect(data[kSheetAddedServerAtField], isA<Timestamp>(),
          reason: 'the server stamps its own time beside it in the same write');
    });

    test('refuses no files, another file type and a file over the size limit',
        () async {
      expect(sheetFilesProblem(const []), kSheetNoFilesLine);
      expect(
          sheetFilesProblem([SheetFile(name: 'notes.docx', bytes: _bytes(1))]),
          kSheetFileTypeLine);
      expect(
          sheetFilesProblem([
            SheetFile(name: 'big.png', bytes: _bytes(kSheetMaxFileBytes + 1))
          ]),
          kSheetFileSizeLine);
      final h = _Harness();
      await expectLater(
          h.uploader.upload([SheetFile(name: 'a.heic', bytes: _bytes(1))]),
          throwsArgumentError);
      expect(h.pages.stored, isEmpty);
    });

    testWidgets(
        'the upload screen picks, uploads, adds the sheet and follows its status',
        (tester) async {
      final h = _Harness();
      String? added = 'not closed';
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                added = await openSheetUpload(context, uploader: h.uploader),
            child: const Text('open'),
          ),
        ),
      ));
      await _tap(tester, find.text('open'));
      expect(find.text(kSheetUploadLine), findsOneWidget);

      await _tap(tester, find.text(kSheetPickLabel));
      final ids = await h.materialIds();
      expect(ids, hasLength(1));
      final id = ids.single;
      expect(
          h.pages.stored.keys
              .every((p) => p.startsWith('users/u1/sheets/$id/')),
          isTrue);
      expect(find.text(kSheetExtractingLine), findsOneWidget);

      await h.material(id).update({
        'extractionStartedAt': Timestamp.fromDate(_t0),
        'status': kSheetReview,
      });
      await tester.pumpAndSettle();
      expect(find.text(kSheetReviewLine), findsOneWidget);
      expect(find.text(kSheetTryAgainLabel), findsNothing);

      await h.material(id).update({'status': kSheetReady});
      await tester.pumpAndSettle();
      expect(find.text(kSheetReadyLine), findsOneWidget);

      await _tap(tester, find.text(kSheetDoneLabel));
      expect(added, id);
    });

    testWidgets('a picked file the extraction cannot read uploads nothing',
        (tester) async {
      final h =
          _Harness(picked: [SheetFile(name: 'notes.docx', bytes: _bytes(3))]);
      await tester
          .pumpWidget(MaterialApp(home: SheetUploadPage(uploader: h.uploader)));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kSheetPickLabel));
      expect(find.text(kSheetFileTypeLine), findsOneWidget);
      expect(h.pages.stored, isEmpty);
      expect(await h.materialIds(), isEmpty);
    });

    testWidgets('a failed upload says so and lets the learner pick again',
        (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      h.pages.fail = StateError('offline');
      await tester
          .pumpWidget(MaterialApp(home: SheetUploadPage(uploader: h.uploader)));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kSheetPickLabel));
      expect(find.text(kSheetUploadFailedLine), findsOneWidget);
      expect(caught.reasons, [kSheetUploadFailedReason]);
      expect(await h.materialIds(), isEmpty);

      h.pages.fail = null;
      expect(_enabled(tester, kSheetPickLabel), isTrue);
      await _tap(tester, find.text(kSheetPickLabel));
      expect(await h.materialIds(), hasLength(1));
      expect(find.text(kSheetExtractingLine), findsOneWidget);
    });

    testWidgets(
        'back waits while the upload runs, so the opener learns the sheet it added',
        (tester) async {
      final held = _HeldPages();
      final h = _Harness(pages: held);
      String? added = 'not closed';
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                added = await openSheetUpload(context, uploader: h.uploader),
            child: const Text('open'),
          ),
        ),
      ));
      await _tap(tester, find.text('open'));
      await _tap(tester, find.text(kSheetPickLabel));
      expect(find.text(kSheetUploadingLine), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-upload')), findsOneWidget,
          reason: 'the upload is in flight, so back does not close the screen');
      expect(added, 'not closed');

      held.release.complete();
      await tester.pumpAndSettle();
      final id = (await h.materialIds()).single;
      expect(find.text(kSheetExtractingLine), findsOneWidget);

      // With nothing in flight, back closes the screen and hands over the id.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-upload')), findsNothing);
      expect(added, id);
    });
  });

  group('the job view', () {
    testWidgets('a cut upload names the pages the extraction read',
        (tester) async {
      final h = _Harness();
      await h.material('s1').set({
        'kind': 'sheet',
        'status': kSheetReview,
        'cutPages': {'read': 4},
      });
      await _pumpJob(tester, h, 's1');
      expect(find.text(sheetPagesReadLine(4)), findsOneWidget);
      expect(sheetPagesReadLine(4), contains('pages 1 to 4'));
      expect(sheetPagesReadLine(1), contains('page 1 only'));

      await h.material('s2').set({'kind': 'sheet', 'status': kSheetReview});
      await _pumpJob(tester, h, 's2');
      expect(find.byKey(const ValueKey('sheet-pages-read')), findsNothing);
    });

    testWidgets('a failed sheet says why, and Try again starts it once more',
        (tester) async {
      final h = _Harness();
      await h.material('s1').set({
        'kind': 'sheet',
        'status': kSheetFailed,
        'failure': 'no-pages',
        'extractionStartedAt': Timestamp.fromDate(_t0),
        'addedAt': Timestamp.fromDate(_t0),
      });
      await _pumpJob(tester, h, 's1');
      expect(find.text(kSheetFailedLine), findsOneWidget);
      expect(find.text(kSheetNoPagesLine), findsOneWidget);

      await _tap(tester, find.text(kSheetTryAgainLabel));
      final data = (await h.material('s1').get()).data()!;
      expect(data['kind'], 'sheet');
      expect(data['status'], kSheetExtracting);
      expect(data.containsKey('failure'), isFalse);
      expect(data.containsKey('extractionStartedAt'), isFalse);
      expect(find.text(kSheetExtractingLine), findsOneWidget);
    });

    testWidgets(
        'a sheet stuck in extracting past the function timeout shows as failed '
        'and offers the same retry', (tester) async {
      final h = _Harness();
      h.clock = _t0.add(kExtractionTimeout + const Duration(seconds: 1));
      await h.material('s1').set({
        'kind': 'sheet',
        'status': kSheetExtracting,
        'extractionStartedAt': Timestamp.fromDate(_t0),
        'addedAt': Timestamp.fromDate(_t0),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
      });
      await _pumpJob(tester, h, 's1');
      expect(find.text(kSheetExtractingLine), findsNothing);
      expect(find.text(kSheetTimedOutLine), findsOneWidget);
      expect(find.text(kSheetTryAgainLabel), findsOneWidget);

      await _tap(tester, find.text(kSheetTryAgainLabel));
      final data = (await h.material('s1').get()).data()!;
      expect(data['status'], kSheetExtracting);
      expect(data.containsKey('extractionStartedAt'), isFalse,
          reason: 'a new material, so the function claims it again');
      expect(find.text(kSheetExtractingLine), findsOneWidget);
    });

    testWidgets('a sheet turns failed on screen when the timeout passes',
        (tester) async {
      final h = _Harness();
      h.clock = _t0.add(kExtractionTimeout - const Duration(seconds: 2));
      await h.material('s1').set({
        'kind': 'sheet',
        'status': kSheetExtracting,
        'extractionStartedAt': Timestamp.fromDate(_t0),
        'addedAt': Timestamp.fromDate(_t0),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
      });
      await _pumpJob(tester, h, 's1');
      expect(find.text(kSheetExtractingLine), findsOneWidget);

      h.clock = h.clock.add(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text(kSheetTimedOutLine), findsOneWidget);
      expect(find.text(kSheetTryAgainLabel), findsOneWidget);
    });

    testWidgets(
        'a fresh sheet still shows as extracting on a device clock 2 minutes '
        'fast', (tester) async {
      const fast = Duration(minutes: 2);
      final h = _Harness();
      // 4 minutes after the add: past the start plus the timeout by the fast device
      // clock, but 1 minute inside it by the server clock.
      h.clock = _t0.add(fast + const Duration(minutes: 4));
      await h.material('s1').set({
        'kind': 'sheet',
        'status': kSheetExtracting,
        'addedAt': Timestamp.fromDate(_t0.add(fast)),
        kSheetAddedServerAtField: Timestamp.fromDate(_t0),
        'extractionStartedAt': Timestamp.fromDate(_t0),
      });
      await _pumpJob(tester, h, 's1');
      expect(find.text(kSheetExtractingLine), findsOneWidget);
      expect(find.text(kSheetTimedOutLine), findsNothing);
      expect(find.text(kSheetTryAgainLabel), findsNothing);

      h.clock = h.clock.add(const Duration(minutes: 1, seconds: 1));
      await tester.pump(const Duration(minutes: 1, seconds: 1));
      expect(find.text(kSheetTimedOutLine), findsOneWidget);
    });

    testWidgets('a failed retry says so and keeps Try again', (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      await h.material('s1').set({'kind': 'sheet', 'status': kSheetFailed});
      final broken = _FailingRetry(h);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SheetJobView(uploader: broken, sheetId: 's1'))));
      await tester.pumpAndSettle();
      expect(find.text(kSheetFailedLine), findsOneWidget);

      await _tap(tester, find.text(kSheetTryAgainLabel));
      expect(find.text(kSheetRetryFailedLine), findsOneWidget);
      expect(caught.reasons, [kSheetRetryFailedReason]);
      expect(_enabled(tester, kSheetTryAgainLabel), isTrue);
      expect((await h.material('s1').get()).data()!['status'], kSheetFailed);
    });

    testWidgets(
        'a retry that deletes the sheet and fails to add it keeps Try again, '
        'and the next tap adds it', (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      await h.material('s1').set({'kind': 'sheet', 'status': kSheetFailed});
      final flaky = _AddFailsAfterDelete(h);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SheetJobView(uploader: flaky, sheetId: 's1'))));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kSheetTryAgainLabel));
      expect((await h.material('s1').get()).exists, isFalse,
          reason: 'the delete landed and the add did not');
      expect(find.text(kSheetStartingLine), findsOneWidget);
      expect(find.text(kSheetRetryFailedLine), findsOneWidget);
      expect(caught.reasons, [kSheetRetryFailedReason]);
      expect(_enabled(tester, kSheetTryAgainLabel), isTrue);

      flaky.failAdd = false;
      await _tap(tester, find.text(kSheetTryAgainLabel));
      final data = (await h.material('s1').get()).data()!;
      expect(data['kind'], 'sheet');
      expect(data['status'], kSheetExtracting);
      expect(find.text(kSheetExtractingLine), findsOneWidget);
      expect(find.text(kSheetRetryFailedLine), findsNothing);
      expect(find.text(kSheetTryAgainLabel), findsNothing);
    });

    testWidgets('a material not yet seen shows no Try again before any retry',
        (tester) async {
      final h = _Harness();
      await _pumpJob(tester, h, 'absent');
      expect(find.text(kSheetStartingLine), findsOneWidget);
      expect(find.text(kSheetTryAgainLabel), findsNothing);
    });
  });

  group('onboarding', () {
    Future<(_Harness, _Materials)> pumpOnboarding(
        WidgetTester tester, bool ready) async {
      final h = _Harness();
      final materials = _Materials();
      final store = OnboardingStore(firestore: h.firestore, uid: 'u1');
      await store.save(const OnboardingState(step: kOnboardingStepMaterial));
      await tester.pumpWidget(MaterialApp(
        home: OnboardingWidget(
          store: store,
          materials: materials,
          shelf: _shelf(),
          sheetUploader: h.uploader,
          sheetUploadReady: ready,
          onMaterialAdded: () {},
          openFirstPractice: (_) async {},
          openToday: (_) {},
        ),
      ));
      await tester.pumpAndSettle();
      return (h, materials);
    }

    testWidgets(
        'with the switch on, Add your study sheet opens the same upload and ends '
        'onboarding with the sheet it added', (tester) async {
      final (h, materials) = await pumpOnboarding(tester, true);

      await _tap(tester, find.text(kAddSheetLabel));
      expect(find.text(kNextUpdateLine), findsNothing);
      expect(find.byKey(const ValueKey('sheet-upload')), findsOneWidget);

      await _tap(tester, find.text(kSheetPickLabel));
      final id = (await h.materialIds()).single;
      expect(find.text(kSheetExtractingLine), findsOneWidget);

      await _tap(tester, find.text(kSheetDoneLabel));
      final doc =
          (await h.firestore.doc('users/u1/jp_profile/onboarding').get())
              .data()!;
      expect(doc['step'], kOnboardingStepFirstDay);
      expect(doc['done'], isTrue);
      expect(doc['material'], 'sheet');
      expect(materials.added, isEmpty,
          reason: 'the upload added the sheet, so the step adds nothing');
      final data = (await h.material(id).get()).data()!;
      expect(data['status'], kSheetExtracting);
    });

    testWidgets(
        'with the switch on, closing the upload before a sheet stays put',
        (tester) async {
      final (h, _) = await pumpOnboarding(tester, true);
      h.picked = null;

      await _tap(tester, find.text(kAddSheetLabel));
      await _tap(tester, find.text(kSheetPickLabel));
      expect(h.picks, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text(kAddSheetLabel), findsOneWidget);
      final doc =
          (await h.firestore.doc('users/u1/jp_profile/onboarding').get())
              .data()!;
      expect(doc['step'], kOnboardingStepMaterial);
      expect(await h.materialIds(), isEmpty);
    });

    testWidgets(
        'a failed step save after the upload keeps the sheet, and the next tap '
        'saves the step without a second upload', (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      final materials = _Materials();
      final store = _FlakySave(h.firestore);
      await store.save(const OnboardingState(step: kOnboardingStepMaterial));
      store.failSave = true;
      await tester.pumpWidget(MaterialApp(
        home: OnboardingWidget(
          store: store,
          materials: materials,
          shelf: _shelf(),
          sheetUploader: h.uploader,
          sheetUploadReady: true,
          onMaterialAdded: () {},
          openFirstPractice: (_) async {},
          openToday: (_) {},
        ),
      ));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kAddSheetLabel));
      await _tap(tester, find.text(kSheetPickLabel));
      final id = (await h.materialIds()).single;
      await _tap(tester, find.text(kSheetDoneLabel));
      expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
      expect(caught.reasons, contains(kOnboardingSaveFailedReason));
      expect(find.text(kAddSheetLabel), findsOneWidget);

      store.failSave = false;
      await _tap(tester, find.text(kAddSheetLabel));
      expect(find.byKey(const ValueKey('sheet-upload')), findsNothing,
          reason: 'the sheet is on the account, so no upload opens');
      expect(h.picks, 1);
      expect(await h.materialIds(), [id]);
      final doc =
          (await h.firestore.doc('users/u1/jp_profile/onboarding').get())
              .data()!;
      expect(doc['step'], kOnboardingStepFirstDay);
      expect(doc['done'], isTrue);
      expect(doc['material'], 'sheet');
      expect(materials.added, isEmpty);
    });

    testWidgets(
        'with the switch off, Add your study sheet opens the next-update sheet '
        'and uploads nothing', (tester) async {
      final (h, materials) = await pumpOnboarding(tester, false);

      await _tap(tester, find.text(kAddSheetLabel));
      expect(find.text(kNextUpdateLine), findsOneWidget);
      expect(find.byKey(const ValueKey('sheet-upload')), findsNothing);
      expect(h.picks, 0);
      expect(h.pages.stored, isEmpty);
      expect(materials.added, isEmpty);
    });

    testWidgets('the committed switch decides which one onboarding opens',
        (tester) async {
      final h = _Harness();
      final store = OnboardingStore(firestore: h.firestore, uid: 'u1');
      await store.save(const OnboardingState(step: kOnboardingStepMaterial));
      await tester.pumpWidget(MaterialApp(
        home: OnboardingWidget(
          store: store,
          materials: _Materials(),
          shelf: _shelf(),
          sheetUploader: h.uploader,
          onMaterialAdded: () {},
          openFirstPractice: (_) async {},
          openToday: (_) {},
        ),
      ));
      await tester.pumpAndSettle();

      await _tap(tester, find.text(kAddSheetLabel));
      expect(find.byKey(const ValueKey('sheet-upload')),
          kSheetUploadReady ? findsOneWidget : findsNothing);
      expect(find.text(kNextUpdateLine),
          kSheetUploadReady ? findsNothing : findsOneWidget);
    });
  });
}
