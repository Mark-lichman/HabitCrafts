// The Library is the study hub (plan 2026-12-19-navigation-and-journeys, Task 1, PIN-2,
// PIN-6, #564).
//
// Its chips are Your tree, Lessons, Search and Resources, in that order, and it opens on Your
// tree. Each chip, tapped, shows its own view: Your tree; the sheet lessons, each row opening
// its lesson session; the topic search with no back button, in place of the old search box;
// and the Resources articles. An account with sheets and no course lists its sheet lessons
// on the Lessons chip, and its Search opens with no error. The Japanese vocabulary card and
// the link to the lesson path are gone.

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
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage;
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart'
    show YourTree, kYourTreeTitle;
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
    kLibraryTreeTabKey,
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
      'the chips read Your tree, Lessons, Search and Resources, '
      'and the Library opens on Your tree', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(
        chipLabels(tester), [kYourTreeTitle, 'Lessons', 'Search', 'Resources']);
    expect(find.byType(YourTree), findsOneWidget);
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

    // Lessons: the sheet lessons Your tree draws, with no vocabulary card and no path link.
    await tapChip(tester, kLibraryLessonsTabKey);
    expect(find.byType(YourTree), findsNothing);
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

    // Your tree again.
    await tapChip(tester, kLibraryTreeTabKey);
    expect(find.byType(YourTree), findsOneWidget);
    expect(find.text('Reading tips'), findsNothing);
  });

  testWidgets('a row on the Lessons chip opens that lesson\'s session',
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
            (w) => w is LessonSessionPage && w.lessonId == 'L30.1'),
        findsOneWidget);
  });

  testWidgets('Resources with no article says so', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await tapChip(tester, kLibraryResourcesTabKey);
    expect(find.text(kLibraryResourcesEmpty), findsOneWidget);
  });

  group('an account with sheets and no course (#564)', () {
    tearDown(() {
      debugReadySheetLeanOverride = null;
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
    });

    Future<void> pumpSheetOnly(WidgetTester tester) async {
      LessonCatalog.useSourceForTest(const SheetOnlySource());
      debugReadySheetLeanOverride = () async => [leanSheet()];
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
}
