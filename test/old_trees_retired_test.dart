// The old tree pages are retired (plan 2026-12-26 two trees and design gaps, Task 3.1, #638,
// End states 3 and 10).
//
// The StarterTree screen and the Library's tree page (the old "Your tree" page) are deleted
// with their routes, and no redirect stands in. Every link that opened them opens the main
// goal's Little tree (`openMainGoalTree`, the goal tree route with the main goal's id), and an
// account with no goal lands on the Goals tab, whose Big tree offers "+ Add a goal or a
// skill". The Library opens on Lessons. The helpers the old page held live on in
// lib/quiet_room/tree/tree_labels.dart (PIN-15). Task 5.1 renamed the tree card title to the
// Little tree (PIN-20), and sheetBranchTitle falls back to the upload title for a blank title
// (PIN-9).
//
// The scans read the code and the docs a reader follows, so a stale name there fails here:
// the whole widget names and route paths are gone from lib/ and the docs, and the docs name
// no Library view or chip that is gone. The banned names are built from parts, so this file
// does not hold them whole. `starter_tree.dart`, the template data, stays (PIN-11).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart'
    show LibraryChip, libraryChipLabel;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget, kAddGoalOrSkillLine;
import 'package:habit_craft/quiet_room/lesson_label.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/tree/tree_labels.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// The retired widget names, whole, built from parts.
final List<String> _retiredNames = [
  'Your' 'TreeWidget',
  'Starter' 'TreeWidget',
];

/// The retired route paths, built from parts.
final List<String> _retiredPaths = [
  '/quietRoom' 'YourTree',
  '/quietRoom' 'StarterTree',
];

/// The phrases that describe the retired Library view or its chip.
final List<String> _retiredPhrases = [
  'Your tree' ' chip',
  'Library → ' 'Your tree',
  'opens on ' 'Your tree',
  'Library screen with one branch' ' per sheet',
];

/// Every text file under [dir] with one of [exts], or [dir] itself when it is a file.
List<File> _files(String path, {Set<String> exts = const {'.dart', '.md'}}) {
  if (File(path).existsSync()) return [File(path)];
  final dir = Directory(path);
  expect(dir.existsSync(), isTrue, reason: '$path is missing');
  return [
    for (final e in dir.listSync(recursive: true))
      if (e is File && exts.any((x) => e.path.endsWith(x))) e
  ]..sort((a, b) => a.path.compareTo(b.path));
}

/// The lesson [slug] in [dir], or in its archive folder once the servitor moves it.
File _lessonFile(String slug, {String dir = 'docs/learnings'}) {
  final paths = ['$dir/$slug.md', '$dir/archive/$slug.md'];
  for (final p in paths) {
    if (File(p).existsSync()) return File(p);
  }
  fail('lesson $slug is in neither of $paths');
}

/// The lines of [files] that match [pattern], as `path:line: text`.
List<String> _hits(List<File> files, RegExp pattern) => [
      for (final f in files)
        for (final (i, line) in f.readAsLinesSync().indexed)
          if (pattern.hasMatch(line)) '${f.path}:${i + 1}: $line'
    ];

/// [name] as a whole identifier: no letter, digit or underscore on either side.
RegExp _whole(String name) =>
    RegExp('(?<![A-Za-z0-9_])${RegExp.escape(name)}(?![A-Za-z0-9_])');

/// The places the whole names and paths must be gone from.
const List<String> _nameScope = [
  'lib',
  'docs/architecture',
  'docs/japanese-lessons.md',
  'GLOSSARY.md',
  'docs/runbooks',
  'docs/testing',
];

/// The docs the retired Library phrases must be gone from.
const List<String> _phraseScope = [
  'docs/architecture/03-navigation.md',
  'docs/japanese-lessons.md',
  'GLOSSARY.md',
  'docs/runbooks',
  'docs/testing',
];

const _big = BigGoal(
  id: 'big',
  why: 'to travel',
  endState: 'Order in a cafe in Japanese',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

SmallGoal _skill(String id, {String bigGoalId = 'big', GoalStatus? status}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigGoalId,
      canDo: 'skill $id',
      itemIds: const [],
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '',
      successQuestions: const [],
      status: status ?? GoalStatus.active,
    );

class _Goals extends GoalSource {
  const _Goals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

void main() {
  setUpAll(holdHttpRequests);

  group('the retired names are gone from the code and the docs', () {
    List<File> files() => [for (final p in _nameScope) ..._files(p)];

    test('the scan reads files from every place it names', () {
      for (final p in _nameScope) {
        expect(_files(p), isNotEmpty, reason: '$p holds no file to scan');
      }
      expect(files().length, greaterThan(_nameScope.length));
    });

    for (final name in _retiredNames) {
      test('no file names the widget $name', () {
        expect(_hits(files(), _whole(name)), isEmpty);
      });
    }

    for (final path in _retiredPaths) {
      test('no file names the route $path', () {
        expect(_hits(files(), _whole(path)), isEmpty);
      });
    }

    test('the deleted widget files are gone, and the template data stays', () {
      expect(File('lib/quiet_room/tree/your_tree_widget.dart').existsSync(),
          isFalse);
      expect(File('lib/quiet_room/goals/starter_tree_widget.dart').existsSync(),
          isFalse);
      expect(
          File('lib/quiet_room/tree/learning_tree.dart').existsSync(), isTrue);
      expect(
          File('lib/quiet_room/goals/starter_tree.dart').existsSync(), isTrue);
    });

    test('the whole-name match ignores a longer name that holds it', () {
      final name = _retiredNames.first;
      expect(_whole(name).hasMatch('a $name here'), isTrue);
      expect(_whole(name).hasMatch('${name}s'), isFalse);
      expect(_whole(name).hasMatch('_$name'), isFalse);
      final path = _retiredPaths.first;
      expect(_whole(path).hasMatch('`$path`'), isTrue);
      expect(_whole(path).hasMatch('${path}Guide'), isFalse);
    });
  });

  group('the docs name no retired Library view or chip', () {
    for (final phrase in _retiredPhrases) {
      test('no doc says "$phrase"', () {
        final files = [for (final p in _phraseScope) ..._files(p)];
        expect(files, isNotEmpty);
        expect(_hits(files, RegExp(RegExp.escape(phrase))), isEmpty);
      });
    }

    test('the navigation map draws no edge from the Library to the old tree',
        () {
      final nav = File('docs/architecture/03-navigation.md').readAsLinesSync();
      final libEdges = [
        for (final l in nav)
          if (l.trimLeft().startsWith('LIB -->')) l
      ];
      expect(libEdges, isNotEmpty, reason: 'the map has edges from LIB');
      for (final l in libEdges) {
        expect(l, isNot(contains('Your tree')), reason: l);
      }
      expect(nav.join('\n'), contains('it opens on Lessons'));
    });
  });

  group('the routes and the Library', () {
    test('nav.dart registers neither retired route', () {
      final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
      for (final name in _retiredNames) {
        expect(nav, isNot(contains(name)));
      }
      expect(nav, isNot(contains('your_tree_widget.dart')));
      expect(nav, isNot(contains('starter_tree_widget.dart')));
      expect(nav, contains('name: GoalTreeWidget.routeName'));
    });

    test('the Library opens on Lessons and has no tree chip', () {
      expect(LibraryChip.values.first, LibraryChip.lessons);
      expect(LibraryChip.values.map(libraryChipLabel),
          ['Lessons', 'Search', 'Resources']);
      expect(LibraryChip.values.map(libraryChipLabel),
          isNot(contains('Your' ' tree')));
      expect(LibraryChip.values.map(libraryChipLabel),
          isNot(contains(kLittleTreeTitle)));
    });

    test('the goal tree route names the goal, or nothing for the Goals tab',
        () {
      expect(goalTreeParams('big'), {'goal': 'big'});
      expect(goalTreeParams(null), isEmpty);
      expect(goalTreeParams(''), isEmpty);
    });

    test("the main goal's id is mainGoalOf's, or null with no active goal",
        () async {
      expect(
          await mainGoalIdOf(
              goals: const _Goals(GoalSnapshot(bigGoals: [_big]))),
          'big');
      expect(await mainGoalIdOf(goals: const _Goals(GoalSnapshot())), isNull);
      const paused = BigGoal(
        id: 'paused',
        why: 'later',
        endState: 'Later',
        startDay: 0,
        dueDay: 100,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
        status: GoalStatus.paused,
      );
      expect(
          await mainGoalIdOf(
              goals: const _Goals(GoalSnapshot(bigGoals: [paused]))),
          isNull);
    });
  });

  group('a link to the tree opens the main goal (End state 3)', () {
    /// Pumps a button that runs [openMainGoalTree] over [goals], and taps it.
    Future<void> openFrom(WidgetTester tester, GoalSource goals) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = await tester.runAsync(() async => JpStoreMemory());
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openMainGoalTree(context,
                  goals: goals,
                  store: store,
                  loadSheets: () async => const <LessonSheet>[]),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets("with a main goal it opens that goal's Little tree",
        (tester) async {
      await openFrom(tester, const _Goals(GoalSnapshot(bigGoals: [_big])));
      final tree = find.byType(GoalTreeWidget);
      expect(tree, findsOneWidget);
      expect(tester.widget<GoalTreeWidget>(tree).goalId, 'big');
      expect(find.byType(NorthStarTreeWidget), findsNothing);
    });

    testWidgets(
        'with no goal it opens the Goals tab, whose Big tree offers to add a goal',
        (tester) async {
      await openFrom(tester, const _Goals(GoalSnapshot()));
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byType(GoalTreeWidget), findsNothing);
      for (var i = 0;
          i < 100 && find.text(kAddGoalOrSkillLine).evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump();
      }
      expect(find.text(kAddGoalOrSkillLine), findsOneWidget);
    });

    test('the screen for a goal id is that Little tree, else the Big tree', () {
      final little = mainGoalTreeScreen('big');
      expect(little, isA<GoalTreeWidget>());
      expect((little as GoalTreeWidget).goalId, 'big');
      expect(mainGoalTreeScreen(null), isA<NorthStarTreeWidget>());
      expect(mainGoalTreeScreen(''), isA<NorthStarTreeWidget>());
    });
  });

  group('the helpers moved to tree_labels.dart (PIN-15)', () {
    // Task 3.1 kept the tree card title. Task 5.1 renamed it to the Little tree (PIN-20), and
    // test/tree_names_test.dart pins its value.
    test('the tree card title names the Little tree', () {
      expect(kLittleTreeTitle, 'Little tree');
    });

    test(
        "a sheet's title is its title, else its upload's title, else its "
        'lesson label, else its id', () {
      expect(
          sheetBranchTitle(const LessonSheet(
              id: 'L30', number: 30, title: 'At the cafe', lessons: [])),
          'At the cafe');
      expect(
          sheetBranchTitle(
              const LessonSheet(id: 'L30', number: 30, title: '', lessons: [])),
          lessonLabel(30));
      expect(
          sheetBranchTitle(const LessonSheet(
              id: 'sheetA', number: null, title: '', lessons: [])),
          'sheetA');
      // An uploaded page with a blank title reads its upload's title on every screen: Library
      // > Lessons, Tonight, the sheet lesson page and the Little tree pill (PIN-9).
      expect(
          sheetBranchTitle(const LessonSheet(
              id: 'u1a',
              number: null,
              title: '',
              own: true,
              sheetSkill: SheetSkill(id: 'sheet:u1', title: 'Snack menu'),
              lessons: [])),
          'Snack menu');
      // A titled page keeps its own title over the upload's.
      expect(
          sheetBranchTitle(const LessonSheet(
              id: 'u1b',
              number: null,
              title: 'Drinks',
              own: true,
              sheetSkill: SheetSkill(id: 'sheet:u1', title: 'Snack menu'),
              lessons: [])),
          'Drinks');
      // A blank upload title falls through to the id.
      expect(
          sheetBranchTitle(const LessonSheet(
              id: 'u2a',
              number: null,
              title: '',
              own: true,
              sheetSkill: SheetSkill(id: 'sheet:u2', title: ''),
              lessons: [])),
          'u2a');
    });

    test('a lesson resolves from the hot folder first, then from the archive',
        () {
      final root = Directory.systemTemp.createTempSync('lesson_file_');
      addTearDown(() => root.deleteSync(recursive: true));
      Directory('${root.path}/archive').createSync();
      final archived = File('${root.path}/archive/l.md')
        ..writeAsStringSync('old');
      expect(_lessonFile('l', dir: root.path).path, archived.path);
      final hot = File('${root.path}/l.md')..writeAsStringSync('new');
      expect(_lessonFile('l', dir: root.path).path, hot.path);
      expect(() => _lessonFile('gone', dir: root.path),
          throwsA(isA<TestFailure>()));
    });

    test(
        'the lesson on the blank-title sheet name matches the code: the pill '
        'wrapper is gone and its greps still hit the source', () {
      // Built from parts, so this file does not hold the deleted name whole.
      const wrapper = 'lessonPill' 'SheetName';
      for (final f in _files('lib', exts: const {'.dart'})) {
        expect(f.readAsStringSync(), isNot(contains(wrapper)),
            reason: '${f.path} names the deleted pill wrapper');
      }

      const dir = 'docs/learnings';
      const slug = 'a-blank-title-own-sheet-reads-its-upload-title-in-'
          'sheetbranchtitle-and-the-pill-wrapper-is-gone';
      // The retired lesson said the wrapper must stay. No lesson file, hot or
      // archived, keeps that name.
      expect([
        for (final f in _files(dir, exts: const {'.md'}))
          if (f.path.contains('pill-wrapper-must-stay')) f.path
      ], isEmpty);
      final lesson = _lessonFile(slug, dir: dir).readAsStringSync();
      final fields = [for (final line in lesson.split('\n')) line.trim()];
      expect(fields, contains('name: $slug'));
      expect(fields, contains('slug: $slug'));
      for (final stale in const [
        'must stay',
        'needs an operator ruling',
        'Verify still present',
      ]) {
        expect(lesson, isNot(contains(stale)),
            reason: 'the lesson no longer says "$stale"');
      }

      final verify = lesson
          .split('\n')
          .where((line) => line.startsWith('Verify before acting:'))
          .single;
      final greps = {
        for (final m in RegExp(r'`([^`]+)` in `([^`]+)`').allMatches(verify))
          m.group(2)!: m.group(1)!
      };
      expect(greps.keys, {
        'lib/quiet_room/tree/tree_labels.dart',
        'lib/quiet_room/lessons/lesson_builder.dart',
        'lib/quiet_room/tree/lesson_pill.dart',
      });
      greps.forEach((path, grep) {
        expect(File(path).readAsStringSync(), contains(grep),
            reason: 'the lesson says to grep $grep in $path');
      });
    });

    test(
        'the seeded pill-name lesson lists no open ruling and links the lesson '
        'that resolved them', () {
      const dir = 'docs/learnings';
      const seeded = 'a-seeded-task-that-draws-new-text-failed-the-merge-gate-'
          'on-a-sibling-test-asserting-that-text-absent-and-the-fix-landed-'
          'after-it';
      const resolved = 'a-blank-title-own-sheet-reads-its-upload-title-in-'
          'sheetbranchtitle-and-the-pill-wrapper-is-gone';
      final lesson = File('$dir/$seeded.md').readAsStringSync();
      // Both rulings were resolved in Phase 5: sheetNamesOf adds the page position, and the
      // pill reads sheetBranchTitle, which checks the title first.
      for (final stale in const [
        'Unresolved rulings',
        'still read alike',
        'label first',
      ]) {
        expect(lesson, isNot(contains(stale)),
            reason: 'the lesson no longer says "$stale"');
      }
      expect(lesson, contains('[[$resolved]]'));
      expect(File('$dir/$resolved.md').existsSync(), isTrue,
          reason: 'the linked lesson exists');
      expect(File('lib/quiet_room/tree/lesson_pill.dart').readAsStringSync(),
          allOf(contains('sheetNamesOf('), contains('sheetBranchTitle(')),
          reason: 'the pill reads one name rule');
    });

    test(
        'the goals a sheet can link to are the active skills of active big goals',
        () {
      const pausedBig = BigGoal(
        id: 'later',
        why: 'later',
        endState: 'Later',
        startDay: 0,
        dueDay: 100,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
        status: GoalStatus.paused,
      );
      final done = _skill('k4').copyWith(doneDay: 5);
      final goals = GoalSnapshot(bigGoals: const [
        _big,
        pausedBig
      ], smallGoals: [
        _skill('k1'),
        _skill('k2', status: GoalStatus.paused),
        _skill('k3', bigGoalId: 'later'),
        done,
        _skill('k5', status: GoalStatus.dropped),
        _skill('k6'),
      ]);
      expect([for (final s in treeGoalsOf(goals)) s.id], ['k1', 'k6']);
    });
  });
}
