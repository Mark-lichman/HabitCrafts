// The Home passages of the docs against the cards Home draws (plan
// 2026-12-16-sheet-upload-and-extraction, Task 14, board LTHome, #492, D21). Home shows the
// lesson card with its items, minutes and source, and a separate Your tree card with the
// course's items by stage and See your tree. The docs said the lesson card held "a small
// garden count", which is the card Task 14 split and the word D21 replaced. Each passage must
// name the labels the code holds, read from the code, and must hold no flower word.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show kChooseAnother, kYourTree;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show kSeeYourTree;

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

/// The paragraph of docs/japanese-lessons.md that describes Home, the signed-in Today, on one
/// line. The old Japanese home is deleted (plan 2026-12-19-navigation-and-journeys, Task 3).
String _lessonsDocHome() {
  final text = _read('docs/japanese-lessons.md');
  final start = text.indexOf('\nThe home is **Today**');
  expect(start, isNot(-1),
      reason: 'docs/japanese-lessons.md has no Today home paragraph');
  final end = text.indexOf('\n\n', start + 1);
  return _oneLine(text.substring(start, end == -1 ? text.length : end));
}

/// The Home part of the design doc's daily practice section, on one line: from "Home shows"
/// to the next level 2 heading.
String _designDocHome() {
  final text = _read('docs/design/lessons-and-learning-tree.md');
  final section = text.indexOf('\n## Daily practice and the home pair');
  expect(section, isNot(-1),
      reason: 'the design doc has no daily practice and home section');
  final start = text.indexOf('\nHome shows', section);
  final end = text.indexOf('\n## ', section + 1);
  expect(start, isNot(-1), reason: 'the section has no Home shows passage');
  expect(end == -1 || start < end, isTrue,
      reason: 'the Home shows passage sits outside the section');
  return _oneLine(text.substring(start, end == -1 ? text.length : end));
}

/// The words the tree (D21) replaces on screen, as test/home_board_test.dart bans them.
final _flowerWord = RegExp(
    r'\b(garden|gardens|bud|buds|petal|petals|blossom|blossoms)\b',
    caseSensitive: false);

/// The name each doc gives the Home stage-count card. The design doc names the two trees Big
/// tree and Little tree and holds no "Your tree" (plan 2026-12-26-two-trees-and-design-gaps,
/// Task 1.6, PIN-20), so it names the Little tree card. Task 5.1 renames [kYourTree] to the
/// Little tree in the code and the lessons doc, and then both entries read the one constant.
final _cardNames = <String, String>{
  'docs/japanese-lessons.md': kYourTree,
  'docs/design/lessons-and-learning-tree.md': 'Little tree',
};

/// The see-link label each doc gives the tree card. D20 names the Little tree in See your tree,
/// so the design doc reads "See your Little tree". Task 5.1 points both entries at
/// [kSeeYourTree] once it renames the constant.
final _seeLinks = <String, String>{
  'docs/japanese-lessons.md': kSeeYourTree,
  'docs/design/lessons-and-learning-tree.md': 'See your Little tree',
};

void main() {
  final passages = <String, String Function()>{
    'docs/japanese-lessons.md': _lessonsDocHome,
    'docs/design/lessons-and-learning-tree.md': _designDocHome,
  };

  for (final entry in passages.entries) {
    group('the Home passage of ${entry.key}', () {
      test('holds no garden, bud, petal or blossom word (D21)', () {
        expect(_flowerWord.allMatches(entry.value()).map((m) => m.group(0)),
            isEmpty);
      });

      test(
          'gives the lesson card its items, minutes, source and Choose another',
          () {
        final home = entry.value();
        expect(home, contains('lesson card'));
        expect(home, contains('with its items, minutes and source'));
        expect(home, contains(kChooseAnother));
      });

      test('gives the stage counts to a separate tree card', () {
        final home = entry.value();
        expect(home, contains('separate ${_cardNames[entry.key]} card'));
        expect(home, contains('by stage'));
        expect(home, contains('stage icon and name'));
        expect(home, contains(_seeLinks[entry.key]));
      });
    });
  }
}
