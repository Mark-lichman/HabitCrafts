// Pins the nav.dart row of docs/architecture/adopted-files.md to how the
// starter tree really opens (#372). The quest tree pushes StarterTreeWidget
// directly, so only a link or a web reload uses `/quietRoomStarterTree`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _navRow() {
  final lines = File('docs/architecture/adopted-files.md').readAsLinesSync();
  return lines.firstWhere(
    (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'),
  );
}

void main() {
  test('the quest tree pushes the starter tree screen, not its route', () {
    final src =
        File('lib/quiet_room/goals/goal_tree_widget.dart').readAsStringSync();
    final start = src.indexOf('Future<void> _openStarterTree(');
    expect(start, isNot(-1));
    final end = src.indexOf(RegExp(r'\r?\n  }\r?\n'), start);
    expect(end, greaterThan(start));
    final body = src.substring(start, end);
    expect(body, contains('MaterialPageRoute'));
    expect(body, contains('StarterTreeWidget('));
    expect(body, isNot(contains('pushNamed')));
    expect(src, isNot(contains('quietRoomStarterTree')));
  });

  test('the nav.dart row says a link or reload opens the starter tree route',
      () {
    final row = _navRow();
    expect(
      row,
      contains('registers the starter tree route `/quietRoomStarterTree`, '
          'which a link or a web reload opens (the quest tree pushes the '
          'screen directly)'),
    );
    expect(
      row,
      contains('A regenerate would also drop the starter tree route, so a web '
          'reload or link to `/quietRoomStarterTree` would open the error '
          'page.'),
    );
    expect(row,
        isNot(contains("which the quest tree's Build a starter tree opens")));
    expect(row,
        isNot(contains('so Build a starter tree would open the error page')));
  });
}
