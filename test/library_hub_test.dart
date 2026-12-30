// The Library is the study hub (plan 2026-12-19-navigation-and-journeys, Task 1, PIN-2,
// PIN-6, #564).
//
// Its chips are Lessons, Search and Resources, in that order, and it opens on Lessons: the
// Library's tree view is retired (plan 2026-12-26, Task 3.1). Each chip, tapped, shows its own
// view: the sheet lessons, each row opening its sheet lesson page (Task 5); the topic search
// with no back button, in place of the old search box; and the Resources articles. An account with sheets and no course lists its sheet
// lessons on the Lessons chip, and its Search opens with no error. The Japanese vocabulary card
// and the link to the lesson path are gone. A tap on the Lessons chip reads the lessons again, so
// a sheet that became ready shows and a read that failed is retried (#594).
// docs/japanese-lessons.md says the same of the chips, and the last group holds it to that.

import 'dart:async';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/topics_widget.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show debugReadySheetLeanOverride;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart'
    show ReadySheet;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart'
    show SheetLessonPage;
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show kLittleTreeTitle;
import 'package:shared_preferences/shared_preferences.dart';

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;

/// Reads the test course outside the test's fake async zone (see library_lessons_open_test).
Future<void> preloadCourse(WidgetTester tester) => tester.runAsync(() async {
      await LessonCatalog.lessons();
      await LessonCatalog.grammar();
      await ItemCatalog.load();
    });

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// One Resources article, on a fake Firestore document.
ArticlesRecord article(String title, String description) =>
    ArticlesRecord.getDocumentFromData(
      {'title': title, 'description': description, 'order': 1},
      FakeFirebaseFirestore().doc('articles/$title'),
    );

QuietRoomLibraryWidget library({List<ArticlesRecord> articles = const []}) =>
    QuietRoomLibraryWidget(
      articles: Stream<List<ArticlesRecord>>.value(articles),
    );

Future<void> tapChip(WidgetTester tester, ValueKey<String> key) async {
  await tester.tap(find.byKey(key));
  await settle(tester);
}

/// The text each chip shows, left to right.
List<String> chipLabels(WidgetTester tester) {
  final keys = [
    kLibraryLessonsTabKey,
    kLibrarySearchTabKey,
    kLibraryResourcesTabKey,
  ];
  final found = [
    for (final k in keys)
      (
        x: tester.getTopLeft(find.byKey(k)).dx,
        label: tester
            .widget<Text>(
                find.descendant(of: find.byKey(k), matching: find.byType(Text)))
            .data!,
      )
  ]..sort((a, b) => a.x.compareTo(b.x));
  return [for (final f in found) f.label];
}

/// A learner's ready sheet as the extraction writes it: three words and one pattern.
LeanSheet leanSheet() => LeanDoc.fromJson({
      'sheets': [
        {
          'id': 'sheetA',
          'title': 'At the cafe',
          'items': [
            {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
            {'kind': 'vocabulary', 'surface': 'お茶', 'kana': 'おちゃ', 'en': 'tea'},
            {
              'kind': 'vocabulary',
              'surface': 'パン',
              'kana': 'ぱん',
              'en': 'bread'
            },
          ],
          'examples': [
            {'text': '水{みず}を ください。', 'en': 'Water, please.'},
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
    }).sheets.single;

/// An account whose only material is its own sheets: every course file read finds none.
class SheetOnlySource implements CourseSource {
  const SheetOnlySource();

  @override
  Object? get owner => 'sheet-only';

  @override
  Future<String> readFile(String name) async => throw const CourseNoMaterial();

  @override
  ImageProvider picture(String file) => TestCoursePicture(file);
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'the chips read Lessons, Search and Resources, '
      'and the Library opens on Lessons', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(chipLabels(tester), ['Lessons', 'Search', 'Resources']);
    // The retired tree view's chip label, and the tree label it would carry today.
    expect(find.text('Your' ' tree'), findsNothing,
        reason: 'no chip opens the retired tree view');
    expect(find.text(kLittleTreeTitle), findsNothing,
        reason: 'no chip opens the retired tree view');
    expect(find.byType(LibraryLessonsView), findsOneWidget);
    expect(find.byType(TextField), findsNothing,
        reason: 'the old search box is gone');
  });

  testWidgets('each chip, tapped, shows its own view', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(
        tester,
        library(articles: [
          article('Reading tips', 'How to read a graded reader'),
        ]));
    await settle(tester);

    // Lessons: the sheet lessons, with no vocabulary card and no path link.
    await tapChip(tester, kLibraryLessonsTabKey);
    expect(find.byType(LibraryLessonsView), findsOneWidget);
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    for (final s in sheets) {
      for (final l in s.lessons) {
        expect(find.byKey(libraryLessonRowKey(l.id)), findsOneWidget,
            reason: 'one row for ${l.id}');
      }
    }
    expect(find.text('Japanese vocabulary'), findsNothing);
    expect(find.text('Every lesson in your course, in order'), findsNothing);

    // Search: the topic search, embedded with no back button.
    await tapChip(tester, kLibrarySearchTabKey);
    expect(find.byType(QuietRoomTopicsWidget), findsOneWidget);
    expect(
        tester
            .widget<QuietRoomTopicsWidget>(find.byType(QuietRoomTopicsWidget))
            .showBack,
        isFalse);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.widgetWithText(TextField, kTopicsSearchHint), findsOneWidget);
    expect(find.byKey(libraryLessonRowKey(sheets.first.lessons.first.id)),
        findsNothing);

    // Resources: the articles, as before.
    await tapChip(tester, kLibraryResourcesTabKey);
    expect(find.byType(QuietRoomTopicsWidget), findsNothing);
    expect(find.text('Reading tips'), findsOneWidget);
    expect(find.text('How to read a graded reader'), findsOneWidget);

    // Lessons again.
    await tapChip(tester, kLibraryLessonsTabKey);
    expect(find.byType(LibraryLessonsView), findsOneWidget);
    expect(find.text('Reading tips'), findsNothing);
  });

  testWidgets(
      'a row on the Lessons chip opens that lesson\'s sheet lesson page',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await tapChip(tester, kLibraryLessonsTabKey);

    final row = find.byKey(libraryLessonRowKey('L30.1'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await settle(tester);
    expect(
        find.byWidgetPredicate(
            (w) => w is SheetLessonPage && w.lessonId == 'L30.1'),
        findsOneWidget);
  });

  testWidgets('Resources with no article says so', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await tapChip(tester, kLibraryResourcesTabKey);
    expect(find.text(kLibraryResourcesEmpty), findsOneWidget);
  });

  group('a tap on the Lessons chip reads the lessons again (#594)', () {
    /// One course sheet, read outside the seam under test.
    Future<LessonSheet> oneSheet(WidgetTester tester) async {
      await preloadCourse(tester);
      final all = (await tester.runAsync(courseLessonSheets))!;
      final sheet = all.firstWhere((s) => s.lessons.isNotEmpty);
      return sheet;
    }

    Future<void> pumpWith(WidgetTester tester,
            Future<List<LessonSheet>> Function() loadSheets) =>
        pumpStudyScreen(
            tester,
            QuietRoomLibraryWidget(
              articles: Stream<List<ArticlesRecord>>.value(const []),
              loadSheets: loadSheets,
            ));

    void expectRows(LessonSheet sheet) {
      for (final l in sheet.lessons) {
        expect(find.byKey(libraryLessonRowKey(l.id)), findsOneWidget,
            reason: 'one row for ${l.id}');
      }
    }

    testWidgets('a sheet that became ready elsewhere shows on the next tap',
        (tester) async {
      final sheet = await oneSheet(tester);
      var ready = false;
      var reads = 0;
      await pumpWith(tester, () async {
        reads++;
        return ready ? [sheet] : const [];
      });
      await settle(tester);

      await tapChip(tester, kLibraryLessonsTabKey);
      expect(find.text(kLibraryLessonsEmpty), findsOneWidget);

      final before = reads;
      await tapChip(tester, kLibrarySearchTabKey);
      await tapChip(tester, kLibraryResourcesTabKey);
      expect(reads, before, reason: 'only the Lessons chip reads the lessons');

      ready = true;
      await tapChip(tester, kLibraryLessonsTabKey);
      expect(reads, before + 1);
      expectRows(sheet);
      expect(find.text(kLibraryLessonsEmpty), findsNothing);
    });

    testWidgets('a read that failed is tried again on the next tap',
        (tester) async {
      final sheet = await oneSheet(tester);
      var online = false;
      final caught = CaughtCapture();
      await pumpWith(tester, () async {
        if (!online) throw StateError('offline');
        return [sheet];
      });
      await settle(tester);

      await tapChip(tester, kLibraryLessonsTabKey);
      expect(find.text(kLibraryLessonsNotLoaded), findsOneWidget);
      // The first read and the read of this tap each failed, and each is reported (S4).
      expect(caught.reasons, [kLibraryLessonsReason, kLibraryLessonsReason]);

      // The learner is on the Lessons chip already: the same chip, tapped, retries.
      online = true;
      await tapChip(tester, kLibraryLessonsTabKey);
      expectRows(sheet);
      expect(find.text(kLibraryLessonsNotLoaded), findsNothing);
      expect(caught.stop().length, 2, reason: 'the good read reports nothing');
    });

    testWidgets('a later read that fails says so, in place of the old list',
        (tester) async {
      final sheet = await oneSheet(tester);
      var online = true;
      final caught = CaughtCapture();
      await pumpWith(tester, () async {
        if (!online) throw StateError('offline');
        return [sheet];
      });
      await settle(tester);
      await tapChip(tester, kLibraryLessonsTabKey);
      expectRows(sheet);

      online = false;
      await tapChip(tester, kLibraryLessonsTabKey);
      expect(find.text(kLibraryLessonsNotLoaded), findsOneWidget);
      expect(find.byKey(libraryLessonRowKey(sheet.lessons.first.id)),
          findsNothing);
      expect(caught.stop().map((r) => r.reason), [kLibraryLessonsReason]);
    });

    testWidgets(
        'the list on screen stays while a read runs, '
        'and a slow read that a newer one overtook changes nothing',
        (tester) async {
      final sheet = await oneSheet(tester);
      final pending = <Completer<List<LessonSheet>>>[];
      await pumpWith(tester, () {
        pending.add(Completer<List<LessonSheet>>());
        return pending.last.future;
      });
      await settle(tester);

      // The first read ends empty.
      pending[0].complete(const []);
      await tapChip(tester, kLibraryLessonsTabKey);
      expect(find.text(kLibraryLessonsEmpty), findsOneWidget);

      // The read of that tap still runs: the empty line stays, with no spinner.
      expect(pending, hasLength(2));
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // A newer tap starts a newer read, which ends first, with the sheet.
      await tapChip(tester, kLibraryLessonsTabKey);
      expect(pending, hasLength(3));
      expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
      pending[2].complete([sheet]);
      await settle(tester);
      expectRows(sheet);

      // The older read ends late, empty. It must not put the empty line back.
      pending[1].complete(const []);
      await settle(tester);
      expectRows(sheet);
      expect(find.text(kLibraryLessonsEmpty), findsNothing);
    });
  });

  group('an account with sheets and no course (#564)', () {
    tearDown(() {
      debugReadySheetLeanOverride = null;
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
    });

    Future<void> pumpSheetOnly(WidgetTester tester) async {
      LessonCatalog.useSourceForTest(const SheetOnlySource());
      debugReadySheetLeanOverride = () async => [ReadySheet(leanSheet())];
      // pumpStudyScreen loads the course grammar first, which this account lacks.
      SharedPreferences.setMockInitialValues(const {});
      debugSetSharedJpStore(JpStoreMemory());
      addTearDown(() => debugSetSharedJpStore(null));
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: library()));
      await settle(tester);
    }

    testWidgets('the Lessons chip lists the sheet\'s lessons', (tester) async {
      await pumpSheetOnly(tester);
      final caught = CaughtCapture();
      await tapChip(tester, kLibraryLessonsTabKey);

      final sheets = (await tester.runAsync(courseLessonSheets))!;
      expect(sheets.map((s) => s.id), ['sheetA']);
      expect(sheets.single.lessons, isNotEmpty);
      for (final l in sheets.single.lessons) {
        final row = find.byKey(libraryLessonRowKey(l.id));
        expect(row, findsOneWidget, reason: 'one row for ${l.id}');
        expect(
            find.descendant(
                of: row, matching: find.textContaining('At the cafe')),
            findsOneWidget);
      }
      expect(find.text(kLibraryLessonsEmpty), findsNothing);
      expect(find.text(kLibraryLessonsNotLoaded), findsNothing);
      expect(caught.stop().where((r) => r.reason == kLibraryLessonsReason),
          isEmpty);
    });

    testWidgets('Search opens the search box, not an error', (tester) async {
      await pumpSheetOnly(tester);
      final caught = CaughtCapture();
      await tapChip(tester, kLibrarySearchTabKey);

      expect(find.widgetWithText(TextField, kTopicsSearchHint), findsOneWidget);
      expect(find.textContaining('Could not open Topics'), findsNothing);
      expect(caught.stop().where((r) => r.reason == 'while loading the topics'),
          isEmpty);
    });
  });

  // docs/japanese-lessons.md taught the removed vocabulary card and the removed link to the
  // lesson path. Its Library sentences must name the chips the code holds, read from the
  // code, and must not bring either removed entry back.
  group('docs/japanese-lessons.md on the Library', () {
    late String home;

    setUpAll(() {
      final text = File('docs/japanese-lessons.md')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
      final start = text.indexOf('\nThe home is **Today**');
      expect(start, isNot(-1),
          reason: 'docs/japanese-lessons.md has no Today home paragraph');
      final end = text.indexOf('\n\n', start + 1);
      home = text
          .substring(start, end == -1 ? text.length : end)
          .replaceAll(RegExp(r'\s+'), ' ');
    });

    test('names the chips in the bar\'s order, and the opening chip', () {
      final labels = LibraryChip.values.map(libraryChipLabel).toList();
      final named = '${labels.sublist(0, labels.length - 1).join(', ')} '
          'and ${labels.last}';
      expect(home, contains('The Library\'s chips are $named,'));
      expect(
          home,
          contains(
              'it opens on ${libraryChipLabel(LibraryChip.values.first)}.'));
    });

    test('says what the Lessons and Search chips hold', () {
      expect(
          home,
          contains('The Lessons chip lists the sheet lessons '
              '(`courseLessonSheets`), and a row opens that lesson\'s sheet '
              'lesson page.'));
      expect(home, contains('It has no Week rows and no vocabulary card'));
      expect(
          home,
          contains('The Search chip embeds the topic search with no back '
              'button.'));
      expect(home,
          contains("Each course sheet's lessons end with its Studied switch"));
      expect(home, contains('Add a sheet asks which goal the sheet is for'));
    });

    test('names the tests that hold those sentences, and each exists', () {
      for (final path in const [
        'test/library_hub_test.dart',
        'test/library_week_rows_test.dart',
        'test/library_lessons_open_test.dart',
        'test/library_tree_test.dart',
        'test/sheet_goal_picker_test.dart',
      ]) {
        expect(home, contains('`$path`'));
        expect(File(path).existsSync(), isTrue, reason: '$path is missing');
      }
    });

    test('does not bring back the vocabulary card or the lesson path link', () {
      expect(home, isNot(contains('vocabulary card opens')));
      expect(home, isNot(contains('links to the lesson path')));
      expect(home, isNot(contains('Lessons tab')));
      expect(home, isNot(contains('Your tree tab')));
      expect(home, isNot(contains('Your tree chip')));
      expect(home, isNot(contains('opens on Your tree')));
    });
  });
}
