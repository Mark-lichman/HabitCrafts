// The review of a learner's own sheet and Looks right (plan
// 2026-12-16-sheet-upload-and-extraction, Task 4, D3, D17, PIN-3, PIN-17, End states 4 and 15).
//
// The review screen shows the found items, the examples with their corrections, the sheet's
// tip boxes and the lesson cut. It marks each item and example from a picture or from romaji
// for a check. The learner fixes or removes an item, then Looks right writes the records back
// and moves the material from `review` to `ready`.
//
// Nothing from the sheet reaches the lessons before Looks right: the course source reads only
// a ready sheet's lean records, and the lesson building adds them after the course's own
// sheets. After Looks right, the Library's Lessons view lists the sheet's lessons (the
// Library's tree page that once drew them is retired: plan 2026-12-26, Task 3.1).
//
// Firestore is fake_cloud_firestore. Storage is a map of files.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart'
    show
        LibraryLessonsView,
        QuietRoomLibraryWidget,
        libraryLessonRowKey,
        libraryStudiedRowKey;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart'
    show ReadySheet;
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart'
    show
        SheetSortItem,
        SkillSort,
        kGoalOfferTitle,
        kSkillSortReason,
        sheetSortItemsOf;
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';

import 'caught_capture.dart';

const _uid = 'u1';
const _id = 'sheetA';
final DateTime _t0 = DateTime.utc(2026, 12, 20, 9);

/// A sheet as the extraction writes it: a word from the page, one from a picture, one from
/// romaji, a kanji item, a correction and a tip box.
Map<String, Object?> _lean({String id = _id, String title = 'At the cafe'}) => {
      'sheets': [
        {
          'id': id,
          'title': title,
          'notes': ['Say ください to ask for a thing politely.'],
          'items': [
            {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
            {
              'kind': 'vocabulary',
              'surface': 'お茶',
              'kana': 'おちゃ',
              'en': 'tea',
              'from': 'picture',
            },
            {
              'kind': 'vocabulary',
              'surface': 'パン',
              'kana': 'ぱん',
              'en': 'bread',
              'from': 'romaji',
            },
            {'kind': 'vocabulary', 'surface': 'ねこ', 'kana': 'ねこ', 'en': 'cat'},
          ],
          'examples': [
            {'text': '水{みず}を ください。', 'en': 'Water, please.'},
            {
              'text': 'お茶{ちゃ}を ください。',
              'en': 'Tea, please.',
              'from': 'picture',
            },
            {
              'text': 'パンを ください。',
              'en': 'Bread, please.',
              'wrong': 'パンが ください。',
              'why': 'ください takes を.',
            },
          ],
          'patterns': [
            {
              'pattern': '〜を ください',
              'explain': 'Asks for a thing.',
              'key': 'を',
            },
          ],
          'tables': [],
        },
      ],
    };

Uint8List _encode(Object doc) =>
    Uint8List.fromList(utf8.encode(json.encode(doc)));

/// Storage as a map of files, with the type each was written as.
class _Files {
  final Map<String, Uint8List> files = {};
  final Map<String, String> types = {};
  int reads = 0;
  bool offline = false;

  Future<Uint8List?> read(String path) async {
    reads++;
    if (offline) throw StateError('offline');
    return files[path];
  }

  Future<void> write(String path, Uint8List bytes, String type) async {
    if (offline) throw StateError('offline');
    files[path] = bytes;
    types[path] = type;
  }

  Map<String, Object?> doc(String path) =>
      json.decode(utf8.decode(files[path]!)) as Map<String, Object?>;
}

class _Harness {
  _Harness() {
    files.files[sheetLeanPath(_uid, _id)] = _encode(_lean());
  }

  final firestore = FakeFirebaseFirestore();
  final files = _Files();
  final cache = MemoryCourseCache();

  late final SheetReviewer reviewer = SheetReviewer(
    uid: _uid,
    firestore: firestore,
    read: files.read,
    write: files.write,
    now: () => _t0,
  );

  late final ReadySheets ready = ReadySheets(
    uid: _uid,
    firestore: firestore,
    read: files.read,
    cache: (_) async => cache,
  );

  Future<void> material(String id, String status, {DateTime? addedAt}) =>
      firestore.doc('users/$_uid/jp_materials/$id').set({
        'kind': 'sheet',
        'status': status,
        'addedAt': addedAt ?? _t0,
      });

  Future<Object?> status(String id) async =>
      (await firestore.doc('users/$_uid/jp_materials/$id').get())
          .data()?['status'];
}

/// A reviewer whose warnings read fails, as with no connection.
class _NoWarnings extends SheetReviewer {
  _NoWarnings(FirebaseFirestore firestore, _Files files)
      : super(
            uid: _uid,
            firestore: firestore,
            read: files.read,
            write: files.write,
            now: () => _t0);

  @override
  Future<List<String>> warnings(String sheetId) async =>
      throw StateError('offline');
}

/// A course of one sheet, as the account's own course gives it.
const List<LessonSheet> _course = [
  LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
    Lesson(
      sheetId: 'L01',
      number: 1,
      items: [
        LessonItem(id: 'w1', kind: LessonItemKind.word, label: 'おはよう'),
      ],
      tries: [
        LessonTry(
            kind: TryKind.newCard,
            itemId: 'w1',
            format: null,
            prompt: 'おはよう',
            answer: 'おはよう'),
      ],
      minutes: 1,
    ),
  ]),
];

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpReview(WidgetTester tester, _Harness h,
    {List<bool?>? popped,
    SheetReviewer? reviewer,
    GoalSource? goals,
    Duration saveTimeout = kSheetSaveTimeout}) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              final done = await openSheetReview(context,
                  reviewer: reviewer ?? h.reviewer,
                  sheetId: _id,
                  goals: goals,
                  saveTimeout: saveTimeout);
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

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _key(String k) => find.byKey(ValueKey(k));

bool _enabled(WidgetTester tester, Finder f) {
  final button = tester.widget<ButtonStyleButton>(
      find.descendant(of: f, matching: find.bySubtype<ButtonStyleButton>()));
  return button.onPressed != null;
}

void main() {
  group('The review screen (PIN-17)', () {
    testWidgets(
        'shows the found items, the corrections, the tips and the lesson cut, and marks '
        'each item and example from a picture or romaji for a check',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await _pumpReview(tester, h);

      expect(find.text(kSheetReviewTitle), findsOneWidget);
      expect(find.text('At the cafe'), findsOneWidget);
      // The found items, each with its kana and meaning.
      expect(find.text('水 · みず'), findsOneWidget);
      expect(find.text('water'), findsOneWidget);
      expect(find.text('お茶 · おちゃ'), findsOneWidget);
      expect(find.text('ねこ'), findsOneWidget);

      // A check mark on the picture and romaji items and on the picture example only.
      expect(find.text(kSheetReviewCheckLine), findsOneWidget);
      expect(
          find.descendant(
              of: _key('sheet-review-check item 0.1'),
              matching: find.text(kCheckPictureLabel)),
          findsOneWidget);
      expect(
          find.descendant(
              of: _key('sheet-review-check item 0.2'),
              matching: find.text(kCheckRomajiLabel)),
          findsOneWidget);
      expect(_key('sheet-review-check item 0.0'), findsNothing);
      expect(_key('sheet-review-check item 0.3'), findsNothing);
      expect(_key('sheet-review-check example 0.1'), findsOneWidget);
      expect(_key('sheet-review-check example 0.0'), findsNothing);
      expect(_key('sheet-review-check example 0.2'), findsNothing);

      // The correction shows its wrong sentence and its reason, braces dropped.
      expect(
          find.descendant(
              of: _key('sheet-review-wrong 0.2'),
              matching: find.text('$kWrongPrefixパンが ください。'),
              matchRoot: true),
          findsOneWidget);
      expect(
          find.descendant(
              of: _key('sheet-review-why 0.2'),
              matching: find.text('$kWhyPrefixください takes を.'),
              matchRoot: true),
          findsOneWidget);
      expect(find.text('お茶を ください。'), findsOneWidget);

      // The tip box and the pattern.
      expect(
          find.text('Say ください to ask for a thing politely.'), findsOneWidget);
      expect(find.text('〜を ください'), findsOneWidget);

      // The lesson cut is the lesson building's own cut of these records.
      final cut = buildLeanSheets(LeanDoc.fromJson(_lean()));
      expect(cut.single.lessons, isNotEmpty);
      for (final l in cut.single.lessons) {
        expect(
            find.descendant(
                of: _key('sheet-review-lesson ${l.id}'),
                matching: find.text(lessonCutLine(l)),
                matchRoot: true),
            findsOneWidget);
      }
      expect(_enabled(tester, _key('sheet-review-looks-right')), isTrue);
      // Nothing is written before Looks right.
      expect(await h.status(_id), kSheetReview);
      expect(h.files.types, isEmpty);
    });

    testWidgets(
        'a fix and a removal are saved at Looks right, which moves the sheet from review '
        'to ready', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final popped = <bool?>[];
      await _pumpReview(tester, h, popped: popped);

      // Fix the romaji item's kana and meaning.
      await _tap(tester, _key('sheet-review-fix 0.2'));
      expect(find.text(kFixItemTitle), findsOneWidget);
      await tester.enterText(_key('review-fix-kana'), 'ぱーん');
      await tester.enterText(_key('review-fix-en'), 'a loaf of bread');
      await _tap(tester, _key('review-fix-save'));
      expect(find.text('パン · ぱーん'), findsOneWidget);
      expect(find.text('a loaf of bread'), findsOneWidget);

      // A blank field cannot be saved.
      await _tap(tester, _key('sheet-review-fix 0.0'));
      await tester.enterText(_key('review-fix-en'), '  ');
      await tester.pump();
      expect(
          tester.widget<TextButton>(_key('review-fix-save')).onPressed, isNull);
      await _tap(tester, _key('review-fix-cancel'));
      expect(find.text('water'), findsOneWidget);

      // A kana field holding romaji or kanji cannot be saved, and kana with a slot mark can.
      await _tap(tester, _key('sheet-review-fix 0.0'));
      for (final (text, saves) in [
        ('mizu', false),
        ('水', false),
        ('みず', true),
        ('○を ください', true),
      ]) {
        await tester.enterText(_key('review-fix-kana'), text);
        await tester.pump();
        expect(
            tester.widget<TextButton>(_key('review-fix-save')).onPressed !=
                null,
            saves,
            reason: text);
      }
      await _tap(tester, _key('review-fix-cancel'));
      expect(find.text('水 · みず'), findsOneWidget);

      // Remove the cat and the picture example.
      await _tap(tester, _key('sheet-review-remove item 0.3'));
      expect(find.text('ねこ'), findsNothing);
      await _tap(tester, _key('sheet-review-remove example 0.1'));
      expect(find.text('お茶を ください。'), findsNothing);

      await _tap(tester, _key('sheet-review-looks-right'));

      expect(popped, [true]);
      expect(await h.status(_id), kSheetReady);
      final path = sheetLeanPath(_uid, _id);
      expect(h.files.types[path], 'application/json');
      final saved = h.files.doc(path);
      final sheet = (saved['sheets'] as List).single as Map;
      final items = sheet['items'] as List;
      expect([for (final i in items) (i as Map)['surface']], ['水', 'お茶', 'パン']);
      expect((items[2] as Map)['kana'], 'ぱーん');
      expect((items[2] as Map)['en'], 'a loaf of bread');
      // The fix keeps the record's other fields, such as where it came from.
      expect((items[2] as Map)['from'], 'romaji');
      expect([for (final e in sheet['examples'] as List) (e as Map)['en']],
          ['Water, please.', 'Bread, please.']);
      // The saved records still read as lean records.
      expect(LeanDoc.fromJson(saved).sheets.single.items, hasLength(3));
    });

    testWidgets(
        'Looks right on a sheet not in review writes nothing, and says so',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetExtracting);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      await _pumpReview(tester, h, popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));

      // A retry never saves a sheet that left review, so the line does not blame the
      // connection.
      expect(
          find.text(
              'This sheet is no longer waiting for your check. Go back to Library > Lessons.'),
          findsOneWidget);
      expect(find.text(kSheetReviewNotInReviewLine), findsOneWidget);
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(popped, isEmpty);
      expect(await h.status(_id), kSheetExtracting);
      expect(h.files.types, isEmpty);
      expect(caught.reasons, [kSheetReviewSaveReason]);
      expect(caught.reports.single.error, isA<SheetNotInReview>());
    });

    testWidgets(
        'Looks right that fails to write says to check the connection, '
        'and leaves the sheet in review', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      await _pumpReview(tester, h, popped: popped);

      h.files.offline = true;
      await _tap(tester, _key('sheet-review-looks-right'));

      expect(
          find.text('That did not save. Check the connection and try again.'),
          findsOneWidget);
      expect(find.text(kSheetReviewNotInReviewLine), findsNothing);
      expect(popped, isEmpty);
      expect(await h.status(_id), kSheetReview);
      expect(caught.reasons, [kSheetReviewSaveReason]);
      expect(caught.reports.single.error, isA<StateError>());

      // The failed save settled inside the bound, so Looks right comes back with no
      // still-saving line, and a retry once online saves the sheet.
      expect(_enabled(tester, _key('sheet-review-looks-right')), isTrue);
      expect(find.text(kSheetReviewStillSavingLine), findsNothing);
      h.files.offline = false;
      await _tap(tester, _key('sheet-review-looks-right'));
      expect(await h.status(_id), kSheetReady);
      expect(popped, [true]);
    });

    testWidgets(
        'Looks right whose save never answers says so after the bound and frees Back',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      final stalled = Completer<void>();
      final reviewer = SheetReviewer(
        uid: _uid,
        firestore: h.firestore,
        read: h.files.read,
        write: (_, __, ___) => stalled.future,
        now: () => _t0,
      );
      const bound = Duration(seconds: 5);
      await _pumpReview(tester, h,
          popped: popped, reviewer: reviewer, saveTimeout: bound);
      bool canPop() => tester.widget<PopScope>(find.byType(PopScope)).canPop;

      final looksRight = _key('sheet-review-looks-right');
      await tester.ensureVisible(looksRight);
      await tester.pumpAndSettle();
      await tester.tap(looksRight);
      await tester.pump();

      // While the save waits, the screen says so and holds Back.
      expect(find.text(kSheetReviewSavingLine), findsOneWidget);
      expect(canPop(), isFalse);
      expect(_enabled(tester, looksRight), isFalse);
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(find.text(kSheetReviewStillSavingLine), findsNothing);

      await tester.pump(bound);
      await tester.pumpAndSettle();

      expect(find.text(kSheetReviewSavingLine), findsNothing);
      expect(canPop(), isTrue);
      // The first save still runs, so Looks right waits for it to settle. A muted line
      // says why it is off, in place of the save-failed line.
      expect(_enabled(tester, looksRight), isFalse);
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(
          find.text(
              'Your last save is still going. Looks right comes back when it ends.'),
          findsOneWidget);
      expect(_key('sheet-review-still-saving'), findsOneWidget);
      expect(await h.status(_id), kSheetReview);
      expect(caught.reasons, [kSheetReviewSaveReason]);
      expect(caught.reports.single.error, isA<TimeoutException>());

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_key('sheet-review $_id'), findsNothing);
      expect(popped, [false]);
    });

    testWidgets(
        'after a timed-out save, Looks right stays off until the first save settles, '
        'so two writes of the lean file never overlap', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final popped = <bool?>[];
      final stalled = Completer<void>();
      var writes = 0;
      final reviewer = SheetReviewer(
        uid: _uid,
        firestore: h.firestore,
        read: h.files.read,
        write: (path, bytes, type) async {
          writes++;
          await stalled.future;
          await h.files.write(path, bytes, type);
        },
        now: () => _t0,
      );
      const bound = Duration(seconds: 5);
      await _pumpReview(tester, h,
          popped: popped, reviewer: reviewer, saveTimeout: bound);
      bool canPop() => tester.widget<PopScope>(find.byType(PopScope)).canPop;

      final looksRight = _key('sheet-review-looks-right');
      await tester.ensureVisible(looksRight);
      await tester.pumpAndSettle();
      await tester.tap(looksRight);
      await tester.pump();
      await tester.pump(bound);
      await tester.pumpAndSettle();

      // The first save timed out but still runs: Back is free, Looks right is off.
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(find.text(kSheetReviewStillSavingLine), findsOneWidget);
      expect(canPop(), isTrue);
      expect(_enabled(tester, looksRight), isFalse);

      // Fix and Remove are off too, so no edit can be lost to the late first write.
      final edits = [
        _key('sheet-review-fix 0.3'),
        _key('sheet-review-remove item 0.3'),
        _key('sheet-review-remove example 0.1'),
      ];
      for (final e in edits) {
        expect(_enabled(tester, e), isFalse, reason: '$e');
      }
      await tester.ensureVisible(edits[1]);
      await tester.pumpAndSettle();
      await tester.tap(edits[1], warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('ねこ'), findsOneWidget);
      // A tap on Looks right starts no second save.
      await tester.tap(looksRight, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(canPop(), isTrue);

      // The first save settles, and Looks right, Fix and Remove come back.
      stalled.complete();
      await tester.pumpAndSettle();
      expect(_enabled(tester, looksRight), isTrue);
      for (final e in edits) {
        expect(_enabled(tester, e), isTrue, reason: '$e');
      }
      expect(find.text(kSheetReviewStillSavingLine), findsNothing);
      // The late save landed, so no line says it failed.
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(await h.status(_id), kSheetReady);
      expect(writes, 1);

      // A retry then finds the sheet out of review and writes nothing.
      await _tap(tester, looksRight);
      expect(find.text(kSheetReviewNotInReviewLine), findsOneWidget);
      expect(writes, 1);
      expect(popped, isEmpty);
      expect([for (final r in caught.reports) r.error.runtimeType],
          [TimeoutException, SheetNotInReview]);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(popped, [false]);
    });

    for (final lands in [true, false]) {
      testWidgets(
          'Back then reopen during a timed-out save keeps Looks right, Fix and Remove off '
          'until the first save ${lands ? 'lands' : 'fails'}', (tester) async {
        final h = _Harness();
        await h.material(_id, kSheetReview);
        final caught = CaughtCapture();
        final popped = <bool?>[];
        final stalled = Completer<void>();
        var writes = 0;
        // Each open builds a fresh reviewer, as sheet_job_widget.dart's job view and sheet
        // jobs do.
        SheetReviewer fresh() => SheetReviewer(
              uid: _uid,
              firestore: h.firestore,
              read: h.files.read,
              write: (path, bytes, type) async {
                writes++;
                await stalled.future;
                await h.files.write(path, bytes, type);
              },
              now: () => _t0,
            );
        const bound = Duration(seconds: 5);
        await _pumpReview(tester, h,
            popped: popped, reviewer: fresh(), saveTimeout: bound);

        final looksRight = _key('sheet-review-looks-right');
        await tester.ensureVisible(looksRight);
        await tester.pumpAndSettle();
        await tester.tap(looksRight);
        await tester.pump();
        await tester.pump(bound);
        await tester.pumpAndSettle();
        expect(find.text(kSheetReviewStillSavingLine), findsOneWidget);

        // Back disposes the page while the first save still runs.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(_key('sheet-review $_id'), findsNothing);
        expect(popped, [false]);

        // The sheet is still in review, so a fresh reviewer and page open it again.
        await tester.pumpWidget(const SizedBox());
        await _pumpReview(tester, h,
            popped: popped, reviewer: fresh(), saveTimeout: bound);
        expect(_key('sheet-review $_id'), findsOneWidget);
        expect(find.text('ねこ'), findsOneWidget);

        final edits = [
          _key('sheet-review-fix 0.3'),
          _key('sheet-review-remove item 0.3'),
          _key('sheet-review-remove example 0.1'),
        ];
        expect(_enabled(tester, looksRight), isFalse);
        for (final e in edits) {
          expect(_enabled(tester, e), isFalse, reason: '$e');
        }
        expect(find.text(kSheetReviewStillSavingLine), findsOneWidget);
        expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
        await tester.ensureVisible(looksRight);
        await tester.pumpAndSettle();
        await tester.tap(looksRight, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(writes, 1);

        // The first save settles, and Looks right, Fix and Remove come back.
        if (lands) {
          stalled.complete();
        } else {
          stalled.completeError(StateError('offline'));
        }
        await tester.pumpAndSettle();
        expect(_enabled(tester, looksRight), isTrue);
        for (final e in edits) {
          expect(_enabled(tester, e), isTrue, reason: '$e');
        }
        expect(find.text(kSheetReviewStillSavingLine), findsNothing);
        expect(find.text(kSheetReviewSaveFailedLine),
            lands ? findsNothing : findsOneWidget);
        expect(await h.status(_id), lands ? kSheetReady : kSheetReview);
        expect(writes, 1);
        // Only the first page's timeout is reported, and the reopened page reports nothing.
        expect([for (final r in caught.reports) r.error.runtimeType],
            [TimeoutException]);
      });
    }

    testWidgets(
        'a page opened during a held save follows a confirm chained behind it, so Looks '
        'right comes back when the chained save lands', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final caught = CaughtCapture();
      final stalls = [Completer<void>(), Completer<void>()];
      var writes = 0;
      SheetReviewer fresh() => SheetReviewer(
            uid: _uid,
            firestore: h.firestore,
            read: h.files.read,
            write: (path, bytes, type) async {
              await stalls[writes++].future;
              await h.files.write(path, bytes, type);
            },
            now: () => _t0,
          );
      final first = fresh().confirm(_id, _lean());
      first.ignore();
      // The page opens on the first save, then a second confirm chains behind it.
      await _pumpReview(tester, h, reviewer: fresh());
      final second = fresh().confirm(_id, _lean());
      second.ignore();
      expect(fresh().saving(_id), same(second));
      final looksRight = _key('sheet-review-looks-right');
      expect(_enabled(tester, looksRight), isFalse);

      // The first save fails, so the sheet stays in review and the chained save runs.
      stalls[0].completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(writes, 2);
      expect(_enabled(tester, looksRight), isFalse);
      expect(find.text(kSheetReviewStillSavingLine), findsOneWidget);

      // The chained save lands, and the page follows it back to Looks right.
      stalls[1].complete();
      await tester.pumpAndSettle();
      expect(await h.status(_id), kSheetReady);
      expect(_enabled(tester, looksRight), isTrue);
      expect(find.text(kSheetReviewStillSavingLine), findsNothing);
      expect(find.text(kSheetReviewSaveFailedLine), findsNothing);
      expect(caught.reports, isEmpty);
    });

    test(
        'a confirm from a fresh reviewer waits for the held save, so the two writes '
        'never overlap', () async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final stalled = Completer<void>();
      final started = <int>[];
      var running = 0;
      SheetReviewer fresh() => SheetReviewer(
            uid: _uid,
            firestore: h.firestore,
            read: h.files.read,
            write: (path, bytes, type) async {
              started.add(running++);
              await stalled.future;
              await h.files.write(path, bytes, type);
              running--;
            },
            now: () => _t0,
          );
      final first = fresh().confirm(_id, _lean());
      expect(fresh().saving(_id), same(first));
      final second = fresh().confirm(_id, _lean());
      final secondDone = expectLater(second, throwsA(isA<SheetNotInReview>()));
      await pumpEventQueue();
      expect(started, [0]);
      stalled.complete();
      await first;
      await secondDone;
      // The second confirm ran after the first landed, so it found the sheet ready.
      expect(started, [0]);
      expect(await h.status(_id), kSheetReady);
      expect(fresh().saving(_id), isNull);
    });

    testWidgets('with every word and sentence removed, Looks right is off',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final bare = _lean();
      final sheet = (bare['sheets'] as List).single as Map<String, Object?>;
      sheet['patterns'] = [];
      h.files.files[sheetLeanPath(_uid, _id)] = _encode(bare);
      await _pumpReview(tester, h);

      for (var n = 3; n >= 0; n--) {
        await _tap(tester, _key('sheet-review-remove item 0.$n'));
      }
      for (var n = 2; n >= 0; n--) {
        await _tap(tester, _key('sheet-review-remove example 0.$n'));
      }

      expect(find.text(kSheetReviewNoLessonsLine), findsOneWidget);
      expect(_enabled(tester, _key('sheet-review-looks-right')), isFalse);
    });

    testWidgets('a sheet that does not load offers Try again', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      h.files.offline = true;
      final caught = CaughtCapture();
      await _pumpReview(tester, h);

      expect(find.text(kSheetReviewLoadFailedLine), findsOneWidget);
      expect(caught.reasons, [kSheetReviewLoadReason]);

      h.files.offline = false;
      await _tap(tester, find.text(kSheetReviewTryAgainLabel));
      expect(find.text('水 · みず'), findsOneWidget);
    });

    testWidgets("the job view's Check your sheet opens the review at review",
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final uploader = SheetUploader(
        uid: _uid,
        firestore: h.firestore,
        putPage: (_, __, ___) async {},
        now: () => _t0,
      );
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: SheetJobView(
                      uploader: uploader,
                      sheetId: _id,
                      reviewer: h.reviewer)))));
      await tester.pumpAndSettle();

      expect(_key('sheet-review $_id'), findsNothing);
      await _tap(tester, find.text(kCheckSheetLabel));
      expect(_key('sheet-review $_id'), findsOneWidget);
      await _tap(tester, _key('sheet-review-looks-right'));
      expect(await h.status(_id), kSheetReady);
      expect(find.text(kSheetReadyLine), findsOneWidget);
      expect(find.text(kCheckSheetLabel), findsNothing);
    });
  });

  group('The review warns when the extraction may have missed content (#567)',
      () {
    Future<void> warn(_Harness h, List<Object?> warnings) => h.firestore
        .doc('users/$_uid/jp_materials/$_id')
        .update({'warnings': warnings});

    testWidgets(
        'a count gap warning on the material shows the Something may be missing line',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await warn(h, [
        'sheets[0] title: missing',
        'count gap: sheets[0] examples: the page prints 6, the records hold 3',
      ]);
      await _pumpReview(tester, h);

      expect(find.text(kSheetReviewTitle), findsOneWidget);
      expect(
          find.descendant(
              of: _key('sheet-review-missing'),
              matching: find.text(kSheetReviewMissingLine),
              matchRoot: true),
          findsOneWidget);
      expect(kSheetReviewMissingLine, startsWith('Something may be missing'));
      // The line is a hint: Looks right stays on.
      expect(_enabled(tester, _key('sheet-review-looks-right')), isTrue);
    });

    testWidgets('warnings with no count gap, or none, show no line',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await warn(h, ['sheets[0] title: missing', 42, 'a count gap: inside']);
      await _pumpReview(tester, h);

      expect(find.text('At the cafe'), findsOneWidget);
      expect(_key('sheet-review-missing'), findsNothing);
      expect(await h.reviewer.warnings(_id),
          ['sheets[0] title: missing', 'a count gap: inside']);
    });

    testWidgets('a failed warnings read is reported and never holds the review',
        (tester) async {
      final caught = CaughtCapture();
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await _pumpReview(tester, h, reviewer: _NoWarnings(h.firestore, h.files));

      expect(find.text('At the cafe'), findsOneWidget);
      expect(_key('sheet-review-missing'), findsNothing);
      expect(_enabled(tester, _key('sheet-review-looks-right')), isTrue);
      expect(caught.reasons, [kSheetReviewWarningsReason]);
    });

    test('hasCountGap reads only warnings that start with count gap:', () {
      expect(hasCountGap(const []), isFalse);
      expect(hasCountGap(const ['sheets[0] title: missing']), isFalse);
      expect(hasCountGap(const ['count gap: sheets[0] items']), isTrue);
    });

    test('the count gap prefix equals lean.js', () {
      final src = File('firebase/sheet_functions/lean.js').readAsStringSync();
      final js =
          RegExp("const COUNT_GAP = '([^']*)';").firstMatch(src)!.group(1)!;
      expect(kCountGapPrefix, js);
    });
  });

  group('Nothing joins the lessons before Looks right (PIN-3, End state 4)',
      () {
    test('the course source reads a sheet only once it is ready', () async {
      final h = _Harness();
      for (final status in [kSheetExtracting, kSheetReview, kSheetFailed]) {
        await h.material(_id, status);
        expect(await h.ready.sheets(), isEmpty, reason: status);
        final sheets =
            await withReadySheets(() async => _course, ready: h.ready.sheets);
        expect([for (final s in sheets) s.id], ['L01'], reason: status);
      }
      // No lean file was read for a sheet that is not ready.
      expect(h.files.reads, 0);

      await h.material(_id, kSheetReview);
      await h.reviewer.confirm(_id, _lean());

      final sheets =
          await withReadySheets(() async => _course, ready: h.ready.sheets);
      expect([for (final s in sheets) s.id], ['L01', _id]);
      final own = sheets.last;
      // The lessons are plan 1's cut of the sheet's records.
      final cut = buildLeanSheets(LeanDoc.fromJson(_lean())).single;
      expect([for (final l in own.lessons) l.id],
          [for (final l in cut.lessons) l.id]);
      expect(own.title, 'At the cafe');
      // An uploaded sheet carries no course lesson number, though its id ends in a letter
      // or a digit.
      expect(own.number, isNull);
    });

    test(
        'an account whose only material is a sheet has no lessons before Looks right, '
        'and the sheet alone after', () async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      Future<List<LessonSheet>> none() async => throw const CourseNoMaterial();

      await expectLater(withReadySheets(none, ready: h.ready.sheets),
          throwsA(isA<CourseNoMaterial>()));

      await h.reviewer.confirm(_id, _lean());
      final sheets = await withReadySheets(none, ready: h.ready.sheets);
      expect([for (final s in sheets) s.id], [_id]);
      expect(sheets.single.lessons, isNotEmpty);
    });

    test(
        'ready sheets come oldest first, and a course sheet id is never replaced',
        () async {
      final h = _Harness();
      h.files.files[sheetLeanPath(_uid, 'sheetB')] =
          _encode(_lean(id: 'sheetB', title: 'At the shop'));
      h.files.files[sheetLeanPath(_uid, 'L01')] =
          _encode(_lean(id: 'L01', title: 'Not the course'));
      await h.material(_id, kSheetReady,
          addedAt: _t0.add(const Duration(days: 1)));
      await h.material('sheetB', kSheetReady, addedAt: _t0);
      await h.material('L01', kSheetReady, addedAt: _t0);
      // A starter material is no sheet, ready or not.
      await h.firestore
          .doc('users/$_uid/jp_materials/starter')
          .set({'kind': 'starter', 'status': kSheetReady});

      final sheets =
          await withReadySheets(() async => _course, ready: h.ready.sheets);
      expect([for (final s in sheets) s.id], ['L01', 'sheetB', _id]);
      expect(sheets.first.title, 'Greetings');
    });

    test('a ready sheet read once opens offline from the cache', () async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      expect(await h.ready.sheets(), hasLength(1));
      expect(h.cache.files.keys, contains(ReadySheets.cachePath(_id)));

      h.files.offline = true;
      final again = await h.ready.sheets();
      expect([for (final s in again) s.id], [_id]);
    });

    test('a ready sheet whose file does not read is reported and left out',
        () async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      await h.material('sheetB', kSheetReady);
      final caught = CaughtCapture();

      final sheets = await h.ready.sheets();
      expect([for (final s in sheets) s.id], [_id]);
      expect(caught.reasons, ['ready sheet read']);
    });
  });

  group(
      "The app's own lesson load adds a sheet only after Looks right "
      '(End states 4 and 15)', () {
    // courseLessonSheets is the one seam Home, the daily practice launch, the session page,
    // the Little tree and the Library's Lessons read ready sheets through. The override stands
    // in only for the Firebase read inside readySheets (the reader courseLessonSheets joins),
    // so these cases fail if the seam stops joining it.
    tearDown(() => debugReadySheetLeanOverride = null);

    /// The Library as the app builds it: no loadSheets, so its Lessons read
    /// courseLessonSheets.
    Future<void> pumpDefaultLibrary(WidgetTester tester, _Harness h) async {
      debugReadySheetLeanOverride = h.ready.sheets;
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: QuietRoomLibraryWidget(
          articles: Stream<List<ArticlesRecord>>.value(const []),
          goals: const EmptyGoalSource(),
          uploadReady: true,
          reviewer: h.reviewer,
        ),
      ));
      await tester.pumpAndSettle();
    }

    /// The lesson rows of the ready sheet [_id] in the Lessons view.
    List<Finder> sheetRows() => [
          for (final l
              in buildLeanSheets(LeanDoc.fromJson(_lean())).single.lessons)
            find.byKey(libraryLessonRowKey(l.id)),
        ];

    test(
        'courseLessonSheets lists the sheet after the course, and only once ready',
        () async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      debugReadySheetLeanOverride = h.ready.sheets;

      final before = [for (final s in await courseLessonSheets()) s.id];
      expect(before, isNotEmpty);
      expect(before, isNot(contains(_id)));

      await h.reviewer.confirm(_id, _lean());
      final after = [for (final s in await courseLessonSheets()) s.id];
      expect(after, [...before, _id]);
    });

    testWidgets(
        'the Library with no loadSheets lists the ready sheet\'s lessons',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      await pumpDefaultLibrary(tester, h);

      final rows = sheetRows();
      expect(rows, isNotEmpty);
      for (final row in rows) {
        // The course's own lessons come first, so the list scrolls to the sheet's rows.
        await tester.scrollUntilVisible(row, 400,
            scrollable: find
                .descendant(
                    of: find.byType(LibraryLessonsView),
                    matching: find.byType(Scrollable))
                .first);
        expect(row, findsOneWidget);
        expect(
            find.descendant(
                of: row, matching: find.textContaining('At the cafe')),
            findsOneWidget);
      }
    });

    testWidgets(
        'the Library with no loadSheets lists no lesson of a sheet in review',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await pumpDefaultLibrary(tester, h);
      // The sheet jobs at the top of the list show it as waiting for a check.
      expect(_key('sheets-waiting $_id'), findsOneWidget);

      // A ready sheet's rows would follow the course's last lesson, so scroll to the end.
      await tester.drag(
          find
              .descendant(
                  of: find.byType(LibraryLessonsView),
                  matching: find.byType(Scrollable))
              .first,
          const Offset(0, -100000));
      await tester.pumpAndSettle();
      for (final row in sheetRows()) {
        expect(row, findsNothing);
      }
    });
  });

  group("After Looks right, the Library's Lessons (End state 15)", () {
    Future<void> pumpLibrary(WidgetTester tester, _Harness h,
        {bool uploadReady = true}) async {
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: QuietRoomLibraryWidget(
          articles: Stream<List<ArticlesRecord>>.value(const []),
          loadSheets: () =>
              withReadySheets(() async => _course, ready: h.ready.sheets),
          goals: const EmptyGoalSource(),
          uploadReady: uploadReady,
          reviewer: h.reviewer,
        ),
      ));
      await tester.pumpAndSettle();
    }

    final cut = buildLeanSheets(LeanDoc.fromJson(_lean())).single;

    testWidgets(
        'a sheet in review shows as waiting, and after Looks right its lessons are '
        'listed', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await pumpLibrary(tester, h);

      expect(_key('sheets-waiting $_id'), findsOneWidget);
      for (final l in cut.lessons) {
        expect(find.byKey(libraryLessonRowKey(l.id)), findsNothing);
      }
      expect(find.byKey(libraryLessonRowKey(_course.first.lessons.first.id)),
          findsOneWidget);

      await _tap(tester, _key('sheets-check $_id'));
      expect(_key('sheet-review $_id'), findsOneWidget);
      await _tap(tester, _key('sheet-review-looks-right'));

      expect(_key('sheet-review $_id'), findsNothing);
      expect(_key('sheets-waiting $_id'), findsNothing);
      expect(cut.lessons, isNotEmpty);
      for (final l in cut.lessons) {
        final row = find.byKey(libraryLessonRowKey(l.id));
        expect(row, findsOneWidget);
        expect(
            find.descendant(
                of: row, matching: find.textContaining('At the cafe')),
            findsOneWidget);
      }
      // The sheet has no course lesson number, so it carries no Studied switch.
      expect(find.byKey(libraryStudiedRowKey(_id)), findsNothing);
    });

    testWidgets('with upload off, no sheet shows as waiting', (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await pumpLibrary(tester, h, uploadReady: false);

      expect(_key('sheets-waiting $_id'), findsNothing);
      for (final l in cut.lessons) {
        expect(find.byKey(libraryLessonRowKey(l.id)), findsNothing);
      }
    });
  });

  group('A stalled read never holds the lesson load', () {
    const short = Duration(milliseconds: 50);

    test('the bound defaults to the course source manifestTimeout', () {
      final ready = ReadySheets(
          uid: _uid, firestore: _StalledFirestore(), read: _Files().read);
      final course = AccountCourseSource(
        uid: () => null,
        remote: (_) => throw UnimplementedError(),
        cache: (_) async => MemoryCourseCache(),
      );
      expect(ready.timeout, course.manifestTimeout);
    });

    test('a materials read that never answers throws a timeout', () async {
      final ready = ReadySheets(
        uid: _uid,
        firestore: _StalledFirestore(),
        read: _Files().read,
        timeout: short,
      );
      await expectLater(ready.sheets(), throwsA(isA<TimeoutException>()));
    });

    test('a lean file read that never answers is reported and left out',
        () async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      await h.material('sheetB', kSheetReady);
      h.files.files[sheetLeanPath(_uid, 'sheetB')] =
          _encode(_lean(id: 'sheetB'));
      final ready = ReadySheets(
        uid: _uid,
        firestore: h.firestore,
        read: (path) => path == sheetLeanPath(_uid, _id)
            ? Completer<Uint8List?>().future
            : h.files.read(path),
        timeout: short,
      );
      final caught = CaughtCapture();

      final sheets = await ready.sheets();
      expect([for (final s in sheets) s.id], ['sheetB']);
      expect(caught.reasons, ['ready sheet read']);
      expect(caught.reports.single.error, isA<TimeoutException>());
    });

    test(
        'a strict read throws on a lean file that does not read, so a part of '
        'the ready sheets never stands for all of them', () async {
      final h = _Harness();
      await h.material(_id, kSheetReady);
      await h.material('sheetB', kSheetReady);
      h.files.files[sheetLeanPath(_uid, 'sheetB')] =
          _encode(_lean(id: 'sheetB'));
      ReadySheets ready(ReadSheetFile read) => ReadySheets(
          uid: _uid, firestore: h.firestore, read: read, timeout: short);
      final caught = CaughtCapture();

      // A lean file read that never answers.
      await expectLater(
          ready((path) => path == sheetLeanPath(_uid, _id)
              ? Completer<Uint8List?>().future
              : h.files.read(path)).sheets(strict: true),
          throwsA(isA<TimeoutException>()));
      // A lean file read that fails.
      await expectLater(
          ready((path) => path == sheetLeanPath(_uid, _id)
              ? Future.error(StateError('storage refused'))
              : h.files.read(path)).sheets(strict: true),
          throwsA(isA<StateError>()));
      expect(caught.reasons, isEmpty);

      // With every file read, the strict read gives each ready sheet, oldest first.
      final all = await ready(h.files.read).sheets(strict: true);
      expect({for (final s in all) s.id}, {_id, 'sheetB'});
    });

    test(
        'stalled lean reads run together, so they cost one bound, not one each',
        () async {
      // A wider bound than [short], so a slow machine still tells one bound from three.
      const bound = Duration(milliseconds: 300);
      final h = _Harness();
      for (final id in ['sheetA', 'sheetB', 'sheetC']) {
        await h.material(id, kSheetReady);
      }
      final ready = ReadySheets(
        uid: _uid,
        firestore: h.firestore,
        read: (_) => Completer<Uint8List?>().future,
        timeout: bound,
      );
      final caught = CaughtCapture();

      final clock = Stopwatch()..start();
      expect(await ready.sheets(), isEmpty);
      clock.stop();
      expect(clock.elapsed, lessThan(bound * 2));
      expect(caught.reasons, List.filled(3, 'ready sheet read'));
    });

    test('lean reads that end newest first still give the sheets oldest first',
        () async {
      final h = _Harness();
      const ids = ['sheetA', 'sheetB', 'sheetC'];
      for (final (n, id) in ids.indexed) {
        await h.material(id, kSheetReady, addedAt: _t0.add(Duration(days: n)));
        h.files.files[sheetLeanPath(_uid, id)] = _encode(_lean(id: id));
      }
      final ready = ReadySheets(
        uid: _uid,
        firestore: h.firestore,
        // The oldest sheet's read ends last.
        read: (path) async {
          final n = ids.indexWhere((id) => path == sheetLeanPath(_uid, id));
          await Future<void>.delayed(Duration(milliseconds: 30 * (3 - n)));
          return h.files.read(path);
        },
      );

      expect([for (final s in await ready.sheets()) s.id], ids);
    });

    testWidgets(
        'the sheet jobs show Add a sheet when the waiting-sheets read never answers',
        (tester) async {
      final files = _Files();
      final stalled = SheetReviewer(
        uid: _uid,
        firestore: _StalledFirestore(),
        read: files.read,
        write: files.write,
        now: () => _t0,
      );
      final caught = CaughtCapture();
      _tall(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SheetJobsPanel(
            goals: const EmptyGoalSource(),
            uploadReady: true,
            reviewer: stalled,
            waitingTimeout: short,
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(short * 2);
      await tester.pump();

      expect(_key('sheets-add'), findsOneWidget);
      expect(caught.reasons, [kSheetJobsReadReason]);
      for (final r in caught.reports) {
        expect(r.error, isA<TimeoutException>());
      }
    });

    test('the waiting-sheets bound of the sheet jobs is the ready-sheet bound',
        () {
      final ready = ReadySheets(
          uid: _uid, firestore: _StalledFirestore(), read: _Files().read);
      expect(const SheetJobsPanel().waitingTimeout, ready.timeout);
      expect(kSheetReadTimeout, const Duration(seconds: 10));
    });
  });

  group('One ready sheet the builder cannot read fails no lesson load', () {
    test(
        'the course and the other ready sheets still return, and it is reported',
        () async {
      final good = LeanDoc.fromJson(_lean()).sheets.single;
      final other = LeanDoc.fromJson(_lean(id: 'sheetB')).sheets.single;
      final caught = CaughtCapture();

      final sheets = await withReadySheets(() async => _course,
          ready: () async => [
                ReadySheet(good),
                ReadySheet(_UnbuildableSheet('sheetX')),
                ReadySheet(other)
              ]);
      expect([for (final s in sheets) s.id], ['L01', _id, 'sheetB']);
      expect(caught.reasons, ['ready sheet build']);
    });

    test('with no course and only an unbuildable sheet, no material stands',
        () async {
      final caught = CaughtCapture();
      await expectLater(
          withReadySheets(() async => throw const CourseNoMaterial(),
              ready: () async => [ReadySheet(_UnbuildableSheet('sheetX'))]),
          throwsA(isA<CourseNoMaterial>()));
      expect(caught.reasons, ['ready sheet build']);
    });
  });

  group(
      'After Looks right, the goal offer gets the items, the subject and the sort '
      '(plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3)', () {
    const big = BigGoal(
      id: 'big',
      why: 'to travel',
      endState: 'Order in a cafe in Japanese',
      startDay: 0,
      dueDay: 100,
      checkInWeekday: DateTime.sunday,
      ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
    );
    const k1 = SmallGoal(
      id: 'k1',
      bigGoalId: 'big',
      canDo: 'Order a drink',
      itemIds: [],
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '水をください',
      successQuestions: [],
    );

    const snapshot = GoalSnapshot(bigGoals: [big], smallGoals: [k1]);

    SheetReviewer sorting(_Harness h, SkillSort sort) => SheetReviewer(
          uid: _uid,
          firestore: h.firestore,
          read: h.files.read,
          write: h.files.write,
          now: () => _t0,
          sort: sort,
        );

    Future<Map<String, dynamic>?> data(_Harness h) async =>
        (await h.firestore.doc('users/$_uid/jp_materials/$_id').get()).data();

    testWidgets(
        'the offer gets each item of the edited cut, and Link saves its skillOf',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final sent = <List<SheetSortItem>>[];
      final reviewer = sorting(h, (goals, items) async {
        sent.add(items);
        return [for (final _ in items) goals.single.id];
      });
      final popped = <bool?>[];
      await _pumpReview(tester, h,
          reviewer: reviewer, goals: _GoalsOf(snapshot), popped: popped);

      // Remove ねこ, the fourth item, before Looks right: the sort never gets a removed
      // item.
      await _tap(tester, _key('sheet-review-remove item 0.3'));
      await _tap(tester, _key('sheet-review-looks-right'));
      expect(find.text(kGoalOfferTitle), findsOneWidget);
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      final edited = h.files.doc(sheetLeanPath(_uid, _id));
      final expected =
          sheetSortItemsOf(buildLeanSheets(LeanDoc.fromJson(edited)));
      expect(sent, [expected]);
      expect([for (final i in expected) i.surface], isNot(contains('ねこ')));
      expect(
          [for (final i in expected) i.kind], containsAll(['word', 'pattern']));
      expect(popped, [true]);
      final saved = await data(h);
      expect(saved?[kGoalIdsField], ['k1']);
      expect(saved?[kSkillOfField], {for (final i in expected) i.id: 'k1'});
    });

    testWidgets('a sheet in an unvetted subject links with no sort call',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      await h.firestore
          .doc('users/$_uid/jp_materials/$_id')
          .update({kSubjectField: 'French'});
      var calls = 0;
      final reviewer = sorting(h, (goals, items) async {
        calls++;
        return [for (final _ in items) goals.single.id];
      });
      final caught = CaughtCapture();
      await _pumpReview(tester, h,
          reviewer: reviewer, goals: _GoalsOf(snapshot));

      expect(await reviewer.subject(_id), 'French');
      await _tap(tester, _key('sheet-review-looks-right'));
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      expect(calls, 0);
      final saved = await data(h);
      expect(saved?[kGoalIdsField], ['k1']);
      expect(saved?[kSkillOfField], isEmpty);
      expect(caught.reasons, isEmpty);
    });

    testWidgets('a sort that fails saves the link with an empty skillOf',
        (tester) async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      final reviewer =
          sorting(h, (goals, items) async => throw StateError('offline'));
      final caught = CaughtCapture();
      final popped = <bool?>[];
      await _pumpReview(tester, h,
          reviewer: reviewer, goals: _GoalsOf(snapshot), popped: popped);

      await _tap(tester, _key('sheet-review-looks-right'));
      await _tap(tester, _key('goal-offer k1'));
      await _tap(tester, _key('goal-offer-link'));

      expect(popped, [true]);
      final saved = await data(h);
      expect(saved?[kGoalIdsField], ['k1']);
      expect(saved?[kSkillOfField], isEmpty);
      expect(caught.reasons, [kSkillSortReason]);
    });

    test('a material with no subject reads as Japanese', () async {
      final h = _Harness();
      await h.material(_id, kSheetReview);
      expect(await h.reviewer.subject(_id), kSubjectJapanese);
      expect(h.reviewer.sort, isNull);
    });
  });

  group('The fix dialog takes kana only as the lean contract does', () {
    test('the kana marks and ranges equal lean.js', () {
      final src = File('firebase/sheet_functions/lean.js').readAsStringSync();
      String jsString(String name) =>
          RegExp("const $name = '([^']*)';").firstMatch(src)!.group(1)!;
      String jsSet(String name) =>
          RegExp("const $name = new Set\\(Array\\.from\\('([^']*)'\\)\\);")
              .firstMatch(src)!
              .group(1)!;
      List<int> jsRange(String name) {
        final m = RegExp('const $name = \\[0x([0-9a-f]+), 0x([0-9a-f]+)\\];')
            .firstMatch(src)!;
        return [
          int.parse(m.group(1)!, radix: 16),
          int.parse(m.group(2)!, radix: 16),
        ];
      }

      expect(kLeanItemMarks, jsString('ITEM_MARKS'));
      expect(kLeanKanaExtra, jsSet('KANA_EXTRA'));
      expect(kLeanHiragana, jsRange('HIRAGANA'));
      expect(kLeanKatakana, jsRange('KATAKANA'));
    });

    test('the lean file name and path equal extract.js', () {
      final src =
          File('firebase/sheet_functions/extract.js').readAsStringSync();
      final file =
          RegExp("const RESULT_FILE = '([^']*)';").firstMatch(src)!.group(1)!;
      final folder = RegExp(r'function sheetFolder\(uid, sheetId\) \{\s*'
              r'return `users/\$\{uid\}/sheets/\$\{sheetId\}/`;')
          .hasMatch(src);
      final result = RegExp(r'function resultPath\(uid, sheetId\) \{\s*'
              r'return `\$\{sheetFolder\(uid, sheetId\)\}\$\{RESULT_FILE\}`;')
          .hasMatch(src);
      expect(kSheetLeanFile, file);
      expect(folder, isTrue, reason: 'extract.js sheetFolder changed');
      expect(result, isTrue, reason: 'extract.js resultPath changed');
      expect(sheetLeanPath('u', 's'), 'users/u/sheets/s/$file');
    });

    test('isLeanItemKana agrees with the shared "item kana" case', () {
      final cases = json.decode(
          File('pipeline/jp/tests/fixtures/lean_cases.json')
              .readAsStringSync()) as Map<String, Object?>;
      final kase = (cases['cases']! as List)
          .cast<Map<String, Object?>>()
          .firstWhere((c) => c['name'] == 'item kana that is not kana');
      final items = ((((kase['doc']! as Map)['sheets'] as List).single
              as Map)['items'] as List)
          .cast<Map<String, Object?>>();
      final errors = (kase['errors']! as List).cast<String>();
      expect(items, isNotEmpty);
      for (var i = 0; i < items.length; i++) {
        final refused =
            errors.any((e) => e.startsWith('sheet s1 item $i: \'kana\''));
        expect(isLeanItemKana(items[i]['kana']! as String), !refused,
            reason: '${items[i]['kana']}');
      }
    });

    test('a blank or marks-only kana is not kana', () {
      expect(isLeanItemKana(''), isFalse);
      expect(isLeanItemKana('○。'), isFalse);
      expect(isLeanItemKana('（お）みず'), isTrue);
      expect(isLeanItemKana('ミズ'), isTrue);
    });
  });
}

/// A goal source that gives [snapshot].
class _GoalsOf extends GoalSource {
  _GoalsOf(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// A ready sheet the lesson builder throws on: reading its items fails.
class _UnbuildableSheet extends Fake implements LeanSheet {
  _UnbuildableSheet(this.id);

  @override
  final String id;

  @override
  String get title => 'Unbuildable';
}

/// Firestore whose materials read never answers.
class _StalledFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _StalledCollection();
}

// A test double of the collection's one read, as fake_cloud_firestore implements its own.
// ignore: subtype_of_sealed_class
class _StalledCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Completer<QuerySnapshot<Map<String, dynamic>>>().future;
}
