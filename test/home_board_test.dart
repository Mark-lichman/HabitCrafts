// Tests for Home drawn from board LTHome (plan 2026-12-16-sheet-upload-and-extraction, Task 14,
// #492, D21, PIN-11, End state 10): the practice card, then the lesson card with its minutes
// and its source, then a separate Little tree card (named by plan 2026-12-26, Task 5.1, PIN-20).
// The Little tree card shows the items by stage, each count beside the stage's icon and name
// (`stageIcon()` and `stageName()`, lesson_end_widget.dart), and See your Little tree. No
// garden, bud, petal or blossom word appears.
//
// The sheets and lessons are made up (D4).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show kSeeYourTree, stageIcon, stageName;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart'
    show lessonCutLine;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show kLittleTreeTitle;

import 'jp_screen_harness.dart';

/// A word lesson on sheet [sheetId] teaching [words], estimated at [minutes].
Lesson lessonOf(String sheetId, int number, List<String> words,
        {double minutes = 12.4}) =>
    Lesson(
      sheetId: sheetId,
      number: number,
      items: [
        for (final w in words)
          LessonItem(id: w, kind: LessonItemKind.word, label: w),
      ],
      tries: const [],
      minutes: minutes,
    );

/// The learner's own sheet, with two lessons, and a course sheet with one.
final own = LessonSheet(
    id: 'own-1',
    number: null,
    title: 'Cafe words',
    own: true,
    lessons: [
      lessonOf('own-1', 1, ['a', 'b', 'c']),
      lessonOf('own-1', 2, ['d'], minutes: 0.2),
    ]);
final course = LessonSheet(id: 'L02', number: 2, title: 'Shopping', lessons: [
  lessonOf('L02', 1, ['e', 'f'], minutes: 10),
]);

const garden = {
  ItemStage.seed: 5,
  ItemStage.leaves: 4,
  ItemStage.bud: 3,
  ItemStage.petals: 2,
  ItemStage.blossom: 1,
};

HomeLesson home({List<Lesson>? unfinished}) => HomeLesson(
      sheets: [own, course],
      unfinished: unfinished ?? [own.lessons.first, course.lessons.first],
      garden: garden,
    );

final Finder practiceCard = find.byKey(const ValueKey('today-card'));
final Finder lessonCard = find.byKey(const ValueKey('home-lesson-card'));
final Finder treeCard = find.byKey(const ValueKey('home-tree-card'));

Finder inCard(Finder card, Finder f) => find.descendant(of: card, matching: f);

/// Every text and label Home shows: its Text widgets and its semantics labels.
List<String> shownWords(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
      for (final s in tester.widgetList<Semantics>(find.byType(Semantics)))
        if (s.properties.label != null) s.properties.label!,
    ];

/// The words the tree (D21) replaces on screen.
final flowerWord = RegExp(
    r'\b(garden|gardens|bud|buds|petal|petals|blossom|blossoms)\b',
    caseSensitive: false);

void main() {
  setUpAll(holdHttpRequests);

  Future<void> pumpHome(WidgetTester tester,
      {HomeLesson? homeLesson, VoidCallback? onOpenTree}) async {
    await pumpStudyScreen(
        tester,
        SingleChildScrollView(
          child: TonightCard(
            launch: null,
            homeLesson: homeLesson ?? home(),
            onOpenLesson: (_) {},
            onOpenTree: onOpenTree ?? () {},
          ),
        ),
        size: const Size(400, 2400));
  }

  group('Home follows board LTHome', () {
    testWidgets(
        'the practice card, then the lesson card, then the Little tree card',
        (tester) async {
      await pumpHome(tester);
      expect(practiceCard, findsOneWidget);
      expect(lessonCard, findsOneWidget);
      expect(treeCard, findsOneWidget);
      expect(tester.getRect(practiceCard).bottom,
          lessThan(tester.getRect(lessonCard).top));
      expect(tester.getRect(lessonCard).bottom,
          lessThan(tester.getRect(treeCard).top),
          reason: 'the Little tree card is its own card under the lesson card');
    });

    testWidgets('the lesson card names its minutes and its source',
        (tester) async {
      await pumpHome(tester);
      final h = home();
      final lesson = h.lesson!;
      expect(inCard(lessonCard, find.text(h.titleOf(lesson))), findsOneWidget);
      expect(homeLessonMinutesLine(lesson), '13 min');
      expect(homeLessonSourceLine(own), 'From your sheet');
      expect(homeLessonSourceLine(course), 'From the course');
      final line = tester
          .widget<Text>(inCard(
              lessonCard, find.byKey(const ValueKey('home-lesson-meta'))))
          .data!;
      expect(line, '3 items · 13 min · From your sheet');
      expect(line, homeLessonMetaLine(lesson, h.sheetOf(lesson)));
    });

    testWidgets('a course lesson names the course as its source',
        (tester) async {
      await pumpHome(tester,
          homeLesson: home(unfinished: [course.lessons.first]));
      expect(
          inCard(lessonCard, find.text('2 items · 10 min · From the course')),
          findsOneWidget);
    });

    test('a short lesson reads at least 1 min', () {
      expect(homeLessonMinutesLine(own.lessons[1]), '1 min');
      expect(
          homeLessonMinutesLine(lessonOf('x', 1, ['a'], minutes: 0)), '1 min');
    });

    test('Home rounds a lesson up, the same number the review shows', () {
      // Each row: the estimate, then the whole minutes both screens print.
      const rows = <(double, int)>[
        (0, 1),
        (0.2, 1),
        (1, 1),
        (10, 10),
        (10.01, 11),
        (12.4, 13),
        (12.5, 13),
      ];
      for (final (estimate, shown) in rows) {
        final lesson = lessonOf('x', 1, ['a'], minutes: estimate);
        expect(homeLessonMinutesLine(lesson), '$shown min',
            reason: 'Home, estimate $estimate');
        expect(lessonCutLine(lesson), endsWith('· about $shown min'),
            reason: 'review, estimate $estimate');
      }
    });

    testWidgets(
        'the Little tree card shows every stage count beside its icon and name',
        (tester) async {
      await pumpHome(tester);
      expect(inCard(treeCard, find.text(kLittleTreeTitle)), findsOneWidget);
      expect(kLittleTreeTitle, 'Little tree');
      for (final s in ItemStage.values) {
        final row =
            inCard(treeCard, find.byKey(ValueKey('home-stage ${s.name}')));
        expect(row, findsOneWidget, reason: s.name);
        expect(find.descendant(of: row, matching: find.text(stageName(s))),
            findsOneWidget,
            reason: s.name);
        expect(find.descendant(of: row, matching: find.text('${garden[s]}')),
            findsOneWidget,
            reason: s.name);
        final icons = tester.widgetList<Icon>(
            find.descendant(of: row, matching: find.byType(Icon)));
        expect([for (final i in icons) i.icon], [stageIcon(s)], reason: s.name);
        expect(tester.getSemantics(row).label, '${stageName(s)}: ${garden[s]}');
      }
      // The lesson card no longer carries the stage counts.
      expect(inCard(lessonCard, find.text(kLittleTreeTitle)), findsNothing);
    });

    testWidgets('See your Little tree opens the Little tree', (tester) async {
      var opened = 0;
      await pumpHome(tester, onOpenTree: () => opened++);
      final see = inCard(treeCard, find.text(kSeeYourTree));
      expect(see, findsOneWidget);
      await tester.tap(see);
      await tester.pump();
      expect(opened, 1);
    });

    testWidgets('a course with no sheet shows no Little tree card',
        (tester) async {
      await pumpHome(tester,
          homeLesson: HomeLesson(
              sheets: const [],
              unfinished: const [],
              garden: {for (final s in ItemStage.values) s: 0}));
      expect(lessonCard, findsOneWidget);
      expect(treeCard, findsNothing);
    });

    group('sibling pages of one upload (Phase 3 Checkpoint ruling, fork B)',
        () {
      const snack = SheetSkill(id: 'sheet:u1', title: 'Snack menu');
      LessonSheet page(String id, {String title = ''}) => LessonSheet(
              id: id,
              number: null,
              title: title,
              own: true,
              sheetSkill: snack,
              lessons: [
                lessonOf(id, 1, ['$id-w'])
              ]);

      test('two pages that read one name add their page position', () {
        final blank = HomeLesson(sheets: [
          page('u1a'),
          page('u1b'),
          course
        ], unfinished: [
          for (final s in [page('u1a'), page('u1b')]) s.lessons.first
        ], garden: garden);
        expect(blank.titleOf(blank.unfinished[0]),
            'Snack menu, page 1 · Lesson 1');
        expect(blank.titleOf(blank.unfinished[1]),
            'Snack menu, page 2 · Lesson 1');
        // Equal titles collide the same way.
        final titled = HomeLesson(
            sheets: [page('u1a', title: 'Menu'), page('u1b', title: 'Menu')],
            unfinished: [page('u1b').lessons.first],
            garden: garden);
        expect(titled.titleOf(titled.unfinished[0]), 'Menu, page 2 · Lesson 1');
        // Distinct names, and a sheet of no upload, read their names alone.
        final distinct = HomeLesson(
            sheets: [page('u1a', title: 'Menu'), page('u1b'), course],
            unfinished: [page('u1b').lessons.first, course.lessons.first],
            garden: garden);
        expect(
            distinct.titleOf(distinct.unfinished[0]), 'Snack menu · Lesson 1');
        expect(distinct.titleOf(distinct.unfinished[1]), 'Shopping · Lesson 1');
      });

      testWidgets('the lesson card and Choose another read the page position',
          (tester) async {
        final pages = [page('u1a'), page('u1b')];
        await pumpHome(tester,
            homeLesson: HomeLesson(
                sheets: pages,
                unfinished: [for (final s in pages) s.lessons.first],
                garden: garden));
        expect(inCard(lessonCard, find.text('Snack menu, page 1 · Lesson 1')),
            findsOneWidget);
        await tester.tap(find.text(kChooseAnother));
        await tester.pumpAndSettle();
        final others = find.byKey(const ValueKey('home-lesson-others'));
        expect(
            find.descendant(
                of: others,
                matching: find.text('Snack menu, page 2 · Lesson 1')),
            findsOneWidget);
        expect(find.text('Snack menu · Lesson 1'), findsNothing);
      });
    });

    testWidgets('no garden, bud, petal or blossom word appears (D21)',
        (tester) async {
      await pumpHome(tester);
      final words = shownWords(tester);
      expect(words, isNotEmpty);
      expect([
        for (final w in words)
          if (flowerWord.hasMatch(w)) w
      ], isEmpty);
    });
  });
}
