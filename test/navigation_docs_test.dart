// The navigation docs, the release version and the what-is-new section (plan
// 2026-12-19-navigation-and-journeys, Task 16, #613).
//
// The architecture docs once copied the route count out of nav.dart ("19 routes"), and the copy
// went stale as routes came and went. They now name no route or page count and point at
// `lib/flutter_flow/nav/nav.dart`, which is the one list of routes. The what-is-new section of
// docs/japanese-lessons.md names no version number, so a later bump cannot leave it stale.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// The three navigation docs that must name no route or page count.
const List<String> _navDocs = [
  'docs/architecture/03-navigation.md',
  'docs/architecture/02-module-map.md',
  'docs/architecture/README.md',
];

/// A route or page count, as Task 16's Done-when grep finds one: a number before "routes" or
/// "pages", or a number shortly after them.
final RegExp _routeCount = RegExp(
  r'[0-9]+ (routes|pages)|(routes|pages)[^a-z]{0,3}[0-9]+',
  caseSensitive: false,
);

const String _planPath = 'docs/plans/2026-12-19-navigation-and-journeys.md';

/// The retired route and widget names, built from stems. End states 2 and 5 of the plan grep
/// `test/` for the whole names and print their markers only on no hit. So no whole name may
/// stand in this file, and each name is joined here at run time.
final List<String> _retiredNames = [
  for (final stem in ['Japanese', 'Topics', 'WelcomeBack', 'SeedConfirm'])
    'quietRoom$stem',
  for (final stem in ['LessonsPath', 'LessonPage']) '${stem}Widget',
];

/// The live base on main before this plan's bump: 1.4.2-sheets+71.
const int _baseMajor = 1;
const int _baseMinor = 4;
const int _basePatch = 2;
const int _baseBuild = 71;

/// Orders two (major, minor, patch) triples: negative, zero or positive, like compareTo.
int _compareTriple(List<int> a, List<int> b) {
  for (var i = 0; i < 3; i++) {
    final c = a[i].compareTo(b[i]);
    if (c != 0) return c;
  }
  return 0;
}

/// The `## What is new` section of docs/japanese-lessons.md, up to the next `## ` heading.
String _whatIsNew() {
  final text = _read('docs/japanese-lessons.md');
  final start = text.indexOf('\n## What is new\n');
  expect(start, isNot(-1),
      reason: 'docs/japanese-lessons.md has no "## What is new" section');
  final body = text.substring(start + 1);
  final end = body.indexOf('\n## ', 1);
  return end == -1 ? body : body.substring(0, end);
}

void main() {
  group('the navigation docs', () {
    for (final path in _navDocs) {
      test('$path names no route or page count', () {
        final hits =
            _read(path).split('\n').where(_routeCount.hasMatch).toList();
        expect(hits, isEmpty,
            reason:
                '$path copies a route or page count; point at nav.dart instead');
      });

      test('$path points at nav.dart for the routes', () {
        expect(_read(path), contains('lib/flutter_flow/nav/nav.dart'));
      });
    }

    test('03-navigation.md describes the five-tab shell and goToQuietRoomTab',
        () {
      final text = _read('docs/architecture/03-navigation.md');
      for (final tab in ['Today', 'Goals', 'Library', 'Progress', 'You']) {
        expect(text, contains(tab), reason: 'the bar tab $tab is not named');
      }
      expect(text, contains('goToQuietRoomTab'));
      expect(text, contains('quiet_room_nav_bar.dart'));
    });

    test(
        '03-navigation.md keeps the requireAuth section and drops the old 14-route line',
        () {
      final text = _read('docs/architecture/03-navigation.md');
      expect(text, contains('requireAuth'));
      // The old line told a reader to switch it on for "the 14 routes".
      expect(text, isNot(contains('the 14 routes')));
    });

    // Plan 2026-12-26 two trees and design gaps, Task 2.2 (#639, End state 7): the Goals tab
    // shows the Big tree in every case, so its row no longer offers the main goal's tree.
    test('03-navigation.md\'s Goals row names the Big tree and no hand-off',
        () {
      final row = _read('docs/architecture/03-navigation.md')
          .split('\n')
          .firstWhere((l) => l.startsWith('| Goals |'), orElse: () => '');
      expect(row, isNotEmpty, reason: 'the shell table has no Goals row');
      expect(row, contains('Big tree'));
      expect(row, isNot(contains("or the main goal's tree")));
    });

    // The nav.dart row of the adopted-files register restates the same rule, so it holds the
    // same ban. The oracle for the rule is the Goals screen's own source: its build draws the
    // Big tree's title and builds no goal tree in place of it.
    test('the adopted-files nav.dart row says the Goals tab draws the Big tree',
        () {
      final row = _read('docs/architecture/adopted-files.md')
          .split('\n')
          .firstWhere(
              (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'),
              orElse: () => '');
      expect(row, isNotEmpty, reason: 'the register has no nav.dart row');
      expect(row, contains('which draws the Big tree in every case'));
      expect(row, contains('so the learner would lose the Big tree'));
      expect(row, isNot(contains("and the main goal's tree otherwise")));
      expect(row, isNot(contains('would lose the north star tree')));

      final screen = _read('lib/quiet_room/goals/north_star_tree_widget.dart');
      final start = screen.indexOf('  Widget build(BuildContext context)');
      final end = screen.indexOf('  Widget _star(');
      expect(start, isNot(-1), reason: 'the Goals screen has no build');
      expect(end, greaterThan(start), reason: 'no _star after build');
      final build = screen.substring(start, end);
      expect(build, contains('QrHeading(kNorthStarTitle'));
      expect(build, isNot(contains('GoalTreeWidget(')),
          reason: 'the Goals screen hands off to a goal tree again, so the '
              'row and this test are stale');
    });

    test('03-navigation.md names no retired route', () {
      final text = _read('docs/architecture/03-navigation.md');
      for (final gone in _retiredNames) {
        expect(text, isNot(contains(gone)), reason: '$gone is a retired route');
      }
    });

    // The plan's own End state checks are the oracle for the built names: a wrong stem builds a
    // name that the plan never greps for, and the ban above would then guard nothing.
    test('each built retired name stands in a plan End state grep', () {
      final greps = _read(_planPath)
          .split('\n')
          .where((l) =>
              l.contains('echo HOME-GONE') || l.contains('echo NUMBERED-GONE'))
          .join('\n');
      expect(greps, isNotEmpty, reason: '$_planPath lost its End state greps');
      for (final gone in _retiredNames) {
        expect(greps, contains(gone),
            reason: '$gone is in no End state grep of the plan');
      }
    });

    test('this test file spells no retired name whole', () {
      final own = _read('test/navigation_docs_test.dart');
      for (final gone in _retiredNames) {
        expect(own, isNot(contains(gone)),
            reason: 'a whole retired name in test/ fails the End state grep');
      }
    });
  });

  group('the release', () {
    test('pubspec bumps the patch above the live base and raises the build',
        () {
      final line = _read('pubspec.yaml')
          .split('\n')
          .firstWhere((l) => l.startsWith('version: '));
      final m = RegExp(r'^version: (\d+)\.(\d+)\.(\d+)-([a-z]+)\+(\d+)$')
          .firstMatch(line.trim());
      expect(m, isNotNull,
          reason: '"$line" lost the major.minor.patch-tag+build form');
      final version = [
        int.parse(m!.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      ];
      expect(_compareTriple(version, [_baseMajor, _baseMinor, _basePatch]),
          greaterThan(0),
          reason: '$version is not above the live base '
              '$_baseMajor.$_baseMinor.$_basePatch');
      expect(int.parse(m.group(5)!), greaterThan(_baseBuild));
    });

    test('the triple compare orders major, then minor, then patch', () {
      expect(_compareTriple([1, 4, 3], [1, 4, 2]), greaterThan(0));
      expect(_compareTriple([1, 5, 0], [1, 4, 2]), greaterThan(0));
      expect(_compareTriple([2, 0, 0], [1, 4, 2]), greaterThan(0));
      expect(_compareTriple([1, 4, 2], [1, 4, 2]), 0);
      expect(_compareTriple([1, 4, 1], [1, 4, 2]), lessThan(0));
      expect(_compareTriple([1, 3, 9], [1, 4, 2]), lessThan(0));
      expect(_compareTriple([0, 9, 9], [1, 4, 2]), lessThan(0));
    });

    test('the what-is-new section names no version number', () {
      final section = _whatIsNew();
      expect(RegExp(r'\d+\.\d+\.\d+').hasMatch(section), isFalse,
          reason: 'the section names a version number');
      expect(RegExp(r'build \d+|\+\d+', caseSensitive: false).hasMatch(section),
          isFalse,
          reason: 'the section names a build number');
    });

    test('the what-is-new section covers the one app shell', () {
      final section = _whatIsNew();
      expect(section, contains('lesson page'));
      // The drills moved from the Library's Practice tools to Today's tools row (plan
      // 2026-12-26-two-trees-and-design-gaps, Task 4.1, #640).
      expect(section, contains("Today's tools row"));
      expect(section, isNot(contains('Practice tools')));
      expect(section, contains('Search'));
      expect(section, contains('Welcome back'));
    });
  });
}
