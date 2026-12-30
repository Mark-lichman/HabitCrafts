// The two trees are named Big tree and Little tree (plan 2026-12-26 two trees and design gaps,
// Task 5.1, D20, PIN-20, End state 19).
//
// The Big tree is the subject tree: goals as branches and the fixed core skills. The Little
// tree is one goal's tree: skills as branches, lessons inside. Every "Your tree" in the code
// and the current docs became one of the two. Home's tree card, the lesson session's tree
// button and panel, and See your Little tree name the Little tree. "How your tree grows"
// stays, because it covers both trees.
//
// The scan reads lib/ and the current docs, case-sensitive, so a stale name there fails here.
// Test files may still quote the old name in comments, since the scan does not read test/.
// The banned name is built from parts, so this file does not hold it whole.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart'
    show LibraryChip, libraryChipLabel;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show kHomeLessonNoSheet;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show kSeeYourTree;
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart'
    show kGoalOfferLine;
import 'package:habit_craft/quiet_room/sheets/sheet_review_widget.dart'
    show kSheetReviewNotInReviewLine;
import 'package:habit_craft/quiet_room/tree/session_layout.dart'
    show kTreeButtonLabel;
import 'package:habit_craft/quiet_room/tree/tree_guide_page.dart'
    show kTreeGuideTitle;
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show kLittleTreeTitle;
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart'
    show kTreePanelTitle;

/// The retired name, built from parts.
const String _oldName = 'Your' ' tree';

/// The places the old name must be gone from.
const List<String> _scope = [
  'lib',
  'GLOSSARY.md',
  'docs/architecture',
  'docs/japanese-lessons.md',
  'docs/runbooks',
  'docs/testing',
];

/// Every file under [path], or [path] itself when it is a file.
List<File> _files(String path) {
  if (File(path).existsSync()) return [File(path)];
  final dir = Directory(path);
  expect(dir.existsSync(), isTrue, reason: '$path is missing');
  return [
    for (final e in dir.listSync(recursive: true))
      if (e is File) e
  ]..sort((a, b) => a.path.compareTo(b.path));
}

/// Runs of white space, a line break included, as one space.
String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

/// The places in [files] that hold [text], case-sensitive, as `path: …context…`. A doc
/// wraps its lines, so the match reads each file on one line and finds a name split across
/// two lines too.
List<String> _hits(List<File> files, String text) {
  final hits = <String>[];
  for (final f in files) {
    final body = _oneLine(f.readAsStringSync());
    var at = body.indexOf(text);
    while (at != -1) {
      final from = at < 40 ? 0 : at - 40;
      final to = at + text.length + 40 > body.length
          ? body.length
          : at + text.length + 40;
      hits.add('${f.path}: …${body.substring(from, to)}…');
      at = body.indexOf(text, at + 1);
    }
  }
  return hits;
}

void main() {
  group('the old tree name is gone from the code and the docs', () {
    List<File> files() => [for (final p in _scope) ..._files(p)];

    test('the scan reads files from every place it names', () {
      for (final p in _scope) {
        expect(_files(p), isNotEmpty, reason: '$p holds no file to scan');
      }
      expect(files().length, greaterThan(_scope.length));
    });

    test('no file in the scan says "$_oldName"', () {
      expect(_hits(files(), _oldName), isEmpty);
    });

    test('the scan finds the name split across two lines', () {
      final dir = Directory.systemTemp.createTempSync('tree_names_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final f = File('${dir.path}/doc.md')
        ..writeAsStringSync('Add a sheet on Your\ntree.\n');
      expect(_hits([f], _oldName), hasLength(1));
      expect(_hits([f], 'your tree'), isEmpty);
    });

    test('the scan is case-sensitive, so How your tree grows stays', () {
      expect(kTreeGuideTitle, 'How your tree grows');
      expect(kTreeGuideTitle, isNot(contains(_oldName)));
      expect(_hits(files(), kTreeGuideTitle), isNotEmpty);
    });

    test('GLOSSARY.md defines the Big tree and the Little tree', () {
      final rows = File('GLOSSARY.md').readAsLinesSync();
      expect(rows.where((l) => l.startsWith('| Big tree |')), hasLength(1));
      final little = rows.where((l) => l.startsWith('| Little tree |'));
      expect(little, hasLength(1));
      // The Little tree row quotes the See your Little tree label, so it tracks the constant.
      expect(little.single, contains(kSeeYourTree));
    });
  });

  group('the Little tree labels', () {
    test("Home's tree card is titled Little tree", () {
      expect(kLittleTreeTitle, 'Little tree');
    });

    test("the lesson session's tree button and panel read Little tree", () {
      expect(kTreeButtonLabel, kLittleTreeTitle);
      expect(kTreePanelTitle, kLittleTreeTitle);
    });

    test('the see link reads See your Little tree', () {
      expect(kSeeYourTree, 'See your $kLittleTreeTitle');
    });

    test(
        "the sheet review's no-longer-waiting line sends the learner to "
        'Library > Lessons', () {
      expect(kSheetReviewNotInReviewLine,
          contains('Library > ${libraryChipLabel(LibraryChip.lessons)}'));
    });

    test("the goal offer's line says the goal's Little tree shows the sheet",
        () {
      expect(kGoalOfferLine, contains(kLittleTreeTitle));
      expect(kGoalOfferLine, contains('shows the sheet'));
    });

    test('the Home no-sheet line says to add a sheet on the Little tree', () {
      expect(kHomeLessonNoSheet,
          contains('Add a sheet on your $kLittleTreeTitle'));
    });

    test('no label holds the old name', () {
      for (final label in [
        kLittleTreeTitle,
        kTreeButtonLabel,
        kTreePanelTitle,
        kSeeYourTree,
        kSheetReviewNotInReviewLine,
        kGoalOfferLine,
        kHomeLessonNoSheet,
      ]) {
        expect(label, isNot(contains(_oldName)), reason: label);
      }
    });
  });
}
