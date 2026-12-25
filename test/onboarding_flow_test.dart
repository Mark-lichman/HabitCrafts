// The onboarding question, What will you study? (plan 2026-12-11-onboarding, Task 14, D2, D3,
// D4; the one-screen start, plan 2026-12-19-navigation-and-journeys, Task 13, D9). A new
// account opens on it, with no welcome before it and no level step after it. It offers, in
// this order, "Add your study sheet", "Try a sample sheet" and "I am new to Japanese". The
// study sheet opens the sheet upload while upload is on (plan
// 2026-12-16-sheet-upload-and-extraction, Task 3, D12), and the next-update sheet, which
// uploads nothing, while it is off (D20). The committed switch, `kSheetUploadReady`, follows
// the eval (test/sheet_upload_test.dart). A sample comes from `samples/jp/index.json`, and a
// tap shows what it holds before it is added. A choice saves `done` to
// `users/{uid}/jp_profile/onboarding` and opens the first practice. On a wide web window the
// screen sits in one centered column no wider than `QuietRoomMetrics.readMax`.
//
// Firestore is fake_cloud_firestore. A second widget on the same fake is a restart or a second
// device. The account's materials, the sample files, the first practice and Today are fakes of
// the widget's seams.

import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

/// The account's materials, kept in memory.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> added = [];
  Object? failAdd;

  @override
  Future<List<CourseMaterial>> materials() async => [...added];

  @override
  Future<void> add(CourseMaterial material) async {
    final fail = failAdd;
    if (fail != null) throw fail;
    added.removeWhere((m) => m.id == material.id);
    added.add(material);
  }

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError(
          'the onboarding reads samples through its shelf');
}

Uint8List _json(Object value) =>
    Uint8List.fromList(utf8.encode(json.encode(value)));

const _index = {
  'samples': [
    {'id': 'cafe', 'title': 'At the cafe', 'sheetCount': 3},
    {'id': 'verb-pairs', 'title': 'Verb pairs', 'sheetCount': 2},
  ],
};

const _cafeLessons = {
  'course': 'At the cafe',
  'lessonCount': 2,
  'itemCount': 3,
  'lessons': [
    {
      'lesson': 1,
      'items': [
        {
          'id': 'w1',
          'kana': 'みず',
          'kanji': ['水'],
          'gloss': 'water',
        },
        {'id': 'w2', 'kana': 'おちゃ', 'gloss': 'tea'},
      ],
    },
    {
      'lesson': 2,
      'items': [
        {'id': 'w3', 'kana': 'パン', 'gloss': 'bread'},
      ],
    },
  ],
};

/// The sample files under `samples/jp/`, and every path read.
class _Storage {
  _Storage([Map<String, Object>? files])
      : files = files ??
            {
              kSampleIndexFile: _index,
              'cafe/$kCourseLessonsFile': _cafeLessons,
            };

  final Map<String, Object> files;
  final List<String> reads = [];

  Future<Uint8List> read(String path) async {
    reads.add(path);
    final f = files[path];
    if (f == null) throw CourseUnavailable('no $path');
    return _json(f);
  }

  SampleShelf get shelf => SampleShelf(
        readIndex: () => read(kSampleIndexFile),
        readSample: (id, name) => read('$id/$name'),
      );
}

class _Harness {
  _Harness() : firestore = FakeFirebaseFirestore();

  final FakeFirebaseFirestore firestore;
  final materials = _Materials();
  final storage = _Storage();
  int refreshed = 0;
  int practiceOpened = 0;
  int todayOpened = 0;

  OnboardingStore get store => OnboardingStore(firestore: firestore, uid: 'u1');

  Future<Map<String, dynamic>?> doc() async =>
      (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();

  /// The sheet pages uploaded, by path.
  final Map<String, Uint8List> pages = {};

  /// What the file picker returns.
  List<SheetFile>? picked = [
    SheetFile(name: 'class.pdf', bytes: Uint8List.fromList([1, 2, 3])),
  ];

  late final SheetUploader uploader = SheetUploader(
    uid: 'u1',
    firestore: firestore,
    putPage: (path, bytes, type) async => pages[path] = bytes,
    pick: () async => picked,
  );

  Widget widget({bool uploadReady = kSheetUploadReady, OnboardingStore? on}) =>
      OnboardingWidget(
        store: on ?? store,
        materials: materials,
        shelf: storage.shelf,
        sheetUploader: uploader,
        sheetUploadReady: uploadReady,
        onMaterialAdded: () => refreshed++,
        openFirstPractice: (_) async => practiceOpened++,
        openToday: (_) => todayOpened++,
      );

  /// The choice ended onboarding: done saved, the first practice opened, then Today.
  Future<void> expectEnded() async {
    final doc = (await this.doc())!;
    expect(doc['step'], kOnboardingStepFirstDay);
    expect(doc['done'], isTrue);
    expect(doc.containsKey('level'), isFalse);
    expect(practiceOpened, 1);
    expect(todayOpened, 1);
  }
}

Future<void> _pump(WidgetTester tester, Widget child, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  // A new key each time, so a second pump is a fresh start of the screen.
  await tester.pumpWidget(
      MaterialApp(home: KeyedSubtree(key: UniqueKey(), child: child)));
  await tester.pumpAndSettle();
}

/// Every text on screen, joined.
String _screenText(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        t.data ?? t.textSpan?.toPlainText() ?? '',
    ].join('\n');

/// D4: no onboarding line names the writing systems or a test level.
final RegExp _notPlain =
    RegExp(r'kana|hiragana|katakana|jlpt|\bN[1-5]\b', caseSensitive: false);

void _expectPlainWords(WidgetTester tester) {
  final text = _screenText(tester);
  expect(_notPlain.hasMatch(text), isFalse, reason: text);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'a new account opens on What will you study?, in plain words, with no Back',
      (tester) async {
    final h = _Harness();
    await _pump(tester, h.widget());

    expect(find.byKey(const ValueKey('onboarding-material')), findsOneWidget);
    expect(find.text(kOnboardingQuestion), findsOneWidget);
    expect(find.text('Welcome'), findsNothing);
    expect(find.text('Back'), findsNothing, reason: 'nothing comes before it');
    _expectPlainWords(tester);
    expect(await h.doc(), isNull, reason: 'opening saves nothing');
    expect(h.practiceOpened, 0);
  });

  testWidgets('the material step offers the three choices in the D2 order',
      (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget());

    final sheet = tester.getTopLeft(find.text(kAddSheetLabel)).dy;
    final sample = tester.getTopLeft(find.text(kTrySampleLabel)).dy;
    final starter = tester.getTopLeft(find.text(kNewToJapaneseLabel)).dy;
    expect(sheet, lessThan(sample));
    expect(sample, lessThan(starter));
    _expectPlainWords(tester);
  });

  testWidgets(
      'Add your study sheet opens the upload, which adds the sheet, and the '
      'first practice opens with it (D12, PIN-12)', (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget(uploadReady: true));

    await _tap(tester, find.text(kAddSheetLabel));

    expect(find.text(kNextUpdateLine), findsNothing);
    expect(find.byKey(const ValueKey('sheet-upload')), findsOneWidget);
    _expectPlainWords(tester);

    await _tap(tester, find.text(kSheetPickLabel));
    final sheets =
        (await h.firestore.collection('users/u1/jp_materials').get()).docs;
    expect(sheets, hasLength(1));
    final id = sheets.single.id;
    expect(sheets.single.data()['kind'], 'sheet');
    expect(sheets.single.data()['status'], kSheetExtracting);
    expect(h.pages.keys, ['users/u1/sheets/$id/page-1.pdf']);
    expect(find.text(kSheetExtractingLine), findsOneWidget);
    _expectPlainWords(tester);

    await _tap(tester, find.text(kSheetDoneLabel));
    await h.expectEnded();
    expect((await h.doc())!['material'], 'sheet');
    expect(h.refreshed, 1);
    expect(h.materials.added, isEmpty,
        reason: 'the upload added the sheet, so the step adds nothing');
  });

  testWidgets(
      'while upload is off (an eval miss, D20), Add your study sheet opens the '
      'next-update sheet and uploads nothing (D3)', (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget(uploadReady: false));

    await _tap(tester, find.text(kAddSheetLabel));

    expect(find.text(kNextUpdateLine), findsOneWidget);
    _expectPlainWords(tester);
    expect(h.materials.added, isEmpty);
    expect(h.pages, isEmpty);
    expect(h.storage.reads, isEmpty);
    expect((await h.doc())!['step'], kOnboardingStepMaterial);
    expect((await h.doc())!.containsKey('material'), isFalse);

    // The sheet's own button leads to the samples.
    await _tap(tester, find.text(kNextUpdateTrySample));
    expect(find.text(kNextUpdateLine), findsNothing);
    expect(find.text('At the cafe'), findsOneWidget);
    expect(h.materials.added, isEmpty);
  });

  testWidgets(
      'Try a sample lists the index, a tap shows what the sample holds, and Add saves it',
      (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kTrySampleLabel));
    expect(h.storage.reads, [kSampleIndexFile]);
    expect(find.text('At the cafe'), findsOneWidget);
    expect(find.text('Verb pairs'), findsOneWidget);
    expect(find.text('3 sheets'), findsOneWidget);
    _expectPlainWords(tester);

    await _tap(tester, find.text('At the cafe'));
    expect(h.storage.reads.last, 'cafe/$kCourseLessonsFile');
    // What it holds: its sheets, lessons and words, and a few of the words.
    expect(find.text('3 sheets · 2 lessons · 3 words'), findsOneWidget);
    expect(find.textContaining('みず'), findsOneWidget);
    // The example shows the kana, never the kanji list.
    expect(find.textContaining('水'), findsNothing);
    expect(find.textContaining('water'), findsOneWidget);
    expect(h.materials.added, isEmpty, reason: 'a look adds nothing');
    _expectPlainWords(tester);

    await _tap(tester, find.text(kAddSampleLabel));

    expect(h.materials.added.single.id, 'sample-cafe');
    expect(h.materials.added.single.kind, MaterialKind.sample);
    expect(h.materials.added.single.sampleId, 'cafe');
    expect(h.refreshed, 1, reason: 'the catalog loads the new material');
    await h.expectEnded();
    final doc = (await h.doc())!;
    expect(doc['material'], 'sample');
    expect(doc['sampleId'], 'cafe');
  });

  testWidgets('a sample index that does not load says so and offers a retry',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    h.storage.files.remove(kSampleIndexFile);
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kTrySampleLabel));
    expect(find.text(kSamplesFailedLine), findsOneWidget);
    expect(capture.reasons, contains(kSamplesFailedReason));

    h.storage.files[kSampleIndexFile] = _index;
    await _tap(tester, find.text(kTryAgainLabel));
    expect(find.text('At the cafe'), findsOneWidget);
  });

  testWidgets(
      'I am new to Japanese adds the starter course and opens the first practice',
      (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kNewToJapaneseLabel));

    expect(h.materials.added.single.kind, MaterialKind.starter);
    expect(h.materials.added.single.id, kStarterMaterialId);
    expect(h.refreshed, 1);
    await h.expectEnded();
    final doc = (await h.doc())!;
    expect(doc['material'], 'starter');
    expect(doc.containsKey('sampleId'), isFalse);
  });

  testWidgets('a material that does not save keeps the step and says why',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    h.materials.failAdd = StateError('offline');
    await h.store.save(const OnboardingState(step: kOnboardingStepMaterial));
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kNewToJapaneseLabel));

    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect(capture.reasons, contains(kOnboardingSaveFailedReason));
    expect((await h.doc())!['step'], kOnboardingStepMaterial);
    expect((await h.doc())!['done'], isFalse);
    expect(find.byKey(const ValueKey('onboarding-material')), findsOneWidget);
    expect(h.practiceOpened, 0);
  });

  testWidgets(
      'a restart, or another device, after the choice finds onboarding done',
      (tester) async {
    final h = _Harness();
    await _pump(tester, h.widget());
    await _tap(tester, find.text(kNewToJapaneseLabel));
    await h.expectEnded();

    // A fresh screen on the same account: the store reads the same document.
    await _pump(tester, h.widget());
    expect(find.byKey(const ValueKey('onboarding-material')), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-first-day')), findsOneWidget);
    final back = await h.store.load();
    expect(back!.done, isTrue);
    expect(back.material, 'starter');
    expect(await h.store.isOnboarded(), isTrue);
  });

  testWidgets('a document that does not load says so and offers a retry',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    var fail = true;
    await _pump(tester, h.widget(on: _FlakyStore(h.firestore, () => fail)));
    expect(find.text(kOnboardingLoadFailedLine), findsOneWidget);
    expect(capture.reasons, contains(kOnboardingLoadFailedReason));

    fail = false;
    await _tap(tester, find.text(kTryAgainLabel));
    expect(find.byKey(const ValueKey('onboarding-material')), findsOneWidget);
  });

  testWidgets(
      'a choice whose save fails keeps the question, opens nothing, and says why',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    var fail = true;
    await _pump(
        tester,
        h.widget(
            on: _FlakyStore(h.firestore, () => false,
                failingSave: () => fail)));

    await _tap(tester, find.text(kNewToJapaneseLabel));
    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect(capture.reasons, contains(kOnboardingSaveFailedReason));
    expect(find.byKey(const ValueKey('onboarding-material')), findsOneWidget);
    expect(await h.doc(), isNull);
    expect(h.practiceOpened, 0);

    // The store recovers, and a second tap ends onboarding.
    fail = false;
    await _tap(tester, find.text(kNewToJapaneseLabel));
    expect(find.text(kOnboardingSaveFailedLine), findsNothing);
    await h.expectEnded();
  });

  group('on a wide web window', () {
    for (final state in [
      const OnboardingState(),
      const OnboardingState(step: kOnboardingStepFirstDay, done: true),
    ]) {
      testWidgets(
          'the ${state.done ? 'done' : 'question'} screen sits in one centered '
          'reading column', (tester) async {
        final h = _Harness();
        await h.store.save(state);
        await _pump(tester, h.widget(), size: const Size(1280, 900));

        final column = find.byKey(const ValueKey('onboarding-column'));
        expect(column, findsOneWidget);
        final rect = tester.getRect(column);
        expect(rect.width, lessThanOrEqualTo(QuietRoomMetrics.readMax));
        expect(rect.center.dx, closeTo(640, 1));
      });
    }
  });
}

/// A store whose load throws while [failing] is true, and whose save throws while
/// [failingSave] is true.
class _FlakyStore extends OnboardingStore {
  _FlakyStore(FakeFirebaseFirestore firestore, this.failing,
      {bool Function()? failingSave})
      : failingSave = failingSave ?? (() => false),
        super(firestore: firestore, uid: 'u1');

  final bool Function() failing;
  final bool Function() failingSave;

  @override
  Future<OnboardingState?> load() {
    if (failing()) throw StateError('offline');
    return super.load();
  }

  @override
  Future<void> save(OnboardingState state) {
    if (failingSave()) throw StateError('offline');
    return super.save(state);
  }
}
