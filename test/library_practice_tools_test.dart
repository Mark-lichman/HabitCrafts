// The Library holds no Practice tools (plan 2026-12-26-two-trees-and-design-gaps, Task 4.1,
// #640, End state 8).
//
// The three drills and the Discuss with Mari list once sat in a Practice tools section on the
// Library's first view (plan 2026-12-19-navigation-and-journeys, Task 10). Board Today lists
// them on Today, so Task 3.2 put them in Today's tools row (`kTodayPracticeTools`,
// test/today_practice_tools_test.dart) and Task 4.1 removes the Library's block. This file holds
// the Library, the code comments and the docs to that: no Practice tools on the Library, no
// comment or doc that still sends the learner there, and the navigation diagram draws the
// tools from Today.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show kDiscussWithMari;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart'
    show kTodayPracticeTools;

import 'jp_screen_harness.dart';
import 'library_tree_test.dart' show preloadCourse, settle;

const String _libraryPath =
    'lib/components/pages/quiet_room_library/quiet_room_library_widget.dart';
const String _navDoc = 'docs/architecture/03-navigation.md';
const String _lessonsDoc = 'docs/japanese-lessons.md';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// [text] with its line breaks and `//` or `///` comment markers folded to single spaces, so a
/// phrase a comment wraps over two lines still matches.
String _folded(String text) => text
    .replaceAll(RegExp(r'\n\s*(///?)?\s*'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ');

/// The tool labels Today's tools row shows.
final List<String> _toolLabels = [for (final t in kTodayPracticeTools) t.label];

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('the Library shows no Practice tools and no tool button',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(
        tester,
        QuietRoomLibraryWidget(
            articles: Stream<List<ArticlesRecord>>.value(const [])),
        size: const Size(1200, 12000));
    await settle(tester);

    expect(find.byType(LibraryLessonsView), findsOneWidget,
        reason: 'the Library opens on its Lessons view');
    expect(find.text('Practice tools'), findsNothing);
    expect(_toolLabels, containsAll(['Conjugation', kDiscussWithMari]),
        reason: "the tools live on Today's tools row");
    for (final label in _toolLabels) {
      expect(find.text(label), findsNothing,
          reason: '$label opens from Today, not from the Library');
    }
    for (final chip in [LibraryChip.search, LibraryChip.resources]) {
      await tester.tap(find.byKey(libraryChipKey(chip)));
      await settle(tester);
      expect(find.text('Practice tools'), findsNothing,
          reason: '${libraryChipLabel(chip)} carries no Practice tools');
    }
  });

  test('the Library widget names no Practice tools', () {
    expect(_read(_libraryPath), isNot(contains('Practice tools')));
  });

  test(
      "no lib file, 03-navigation.md or japanese-lessons.md names Library's "
      'Practice tools', () {
    const phrase = "Library's Practice tools";
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (_folded(_read(entity.path)).contains(phrase)) hits.add(entity.path);
    }
    for (final path in [_navDoc, _lessonsDoc]) {
      if (_folded(_read(path)).contains(phrase)) hits.add(path);
    }
    expect(hits, isEmpty,
        reason: "these still send the learner to the Library's tools; point "
            "them at Today's tools row");
  });

  test('the navigation diagram draws the tools from Today, not the Library',
      () {
    final doc = _read(_navDoc);
    final libToTools = RegExp(r'LIB\s*-->\s*\|"[^"]*Practice tools[^"]*"\|');
    expect(libToTools.hasMatch(doc), isFalse,
        reason: 'no LIB edge is labeled Practice tools');
    expect(doc, contains('TODAY -->|"tools row"| TOOLS'),
        reason: "the drills and the Discuss list open from Today's tools row");
  });

  test('japanese-lessons.md names no Practice tools in the Library', () {
    final doc = _folded(_read(_lessonsDoc));
    expect(doc, isNot(contains('Practice tools in Library')));
    expect(doc, isNot(contains('Practice tools section')));
    expect(doc, contains("Today's tools row"));
  });
}
