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

/// The live base on main before this plan's bump: 1.4.2-sheets+71.
const int _baseMajor = 1;
const int _baseMinor = 4;
const int _basePatch = 2;
const int _baseBuild = 71;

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
        final hits = _read(path)
            .split('\n')
            .where(_routeCount.hasMatch)
            .toList();
        expect(hits, isEmpty,
            reason: '$path copies a route or page count; point at nav.dart instead');
      });

      test('$path points at nav.dart for the routes', () {
        expect(_read(path), contains('lib/flutter_flow/nav/nav.dart'));
      });
    }

    test('03-navigation.md describes the five-tab shell and goToQuietRoomTab', () {
      final text = _read('docs/architecture/03-navigation.md');
      for (final tab in ['Today', 'Goals', 'Library', 'Progress', 'You']) {
        expect(text, contains(tab), reason: 'the bar tab $tab is not named');
      }
      expect(text, contains('goToQuietRoomTab'));
      expect(text, contains('quiet_room_nav_bar.dart'));
    });

    test('03-navigation.md says how many routes set requireAuth without a count', () {
      final text = _read('docs/architecture/03-navigation.md');
      expect(text, contains('requireAuth'));
      // The old line told a reader to switch it on for "the 14 routes".
      expect(text, isNot(contains('the 14 routes')));
    });

    test('03-navigation.md names no retired route', () {
      final text = _read('docs/architecture/03-navigation.md');
      for (final gone in [
        'quietRoomJapanese',
        'quietRoomTopics',
        'quietRoomWelcomeBack',
        'quietRoomSeedConfirm',
        'LessonsPathWidget',
        'LessonPageWidget',
      ]) {
        expect(text, isNot(contains(gone)), reason: '$gone is a retired route');
      }
    });
  });

  group('the release', () {
    test('pubspec bumps the patch above the live base and raises the build', () {
      final line = _read('pubspec.yaml')
          .split('\n')
          .firstWhere((l) => l.startsWith('version: '));
      final m = RegExp(r'^version: (\d+)\.(\d+)\.(\d+)-([a-z]+)\+(\d+)$')
          .firstMatch(line.trim());
      expect(m, isNotNull,
          reason: '"$line" lost the major.minor.patch-tag+build form');
      expect(int.parse(m!.group(1)!), _baseMajor);
      expect(int.parse(m.group(2)!), _baseMinor);
      expect(int.parse(m.group(3)!), _basePatch + 1,
          reason: 'the next free patch above the live base');
      expect(int.parse(m.group(5)!), greaterThan(_baseBuild));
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
      expect(section, contains('Practice tools'));
      expect(section, contains('Search'));
      expect(section, contains('Welcome back'));
    });
  });
}
