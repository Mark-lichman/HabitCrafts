// Pins the nav.dart row of docs/architecture/adopted-files.md to the retired starter tree
// (#372, then plan 2026-12-26, Task 3.1, #662). The starter tree screen and its route are
// removed with no redirect, and the quest tree offers Add a sheet in place of Build a starter
// tree, so the row says the route is gone and names no regenerate consequence for it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _navRow() {
  final lines = File('docs/architecture/adopted-files.md').readAsLinesSync();
  return lines.firstWhere(
    (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'),
  );
}

/// The starter tree route path, built from parts so the whole path does not sit in test/.
const String _starterPath = '/quietRoom' 'StarterTree';

void main() {
  test('the quest tree opens no starter tree screen or route', () {
    final src =
        File('lib/quiet_room/goals/goal_tree_widget.dart').readAsStringSync();
    expect(src, isNot(contains('_openStarterTree(')));
    expect(src, isNot(contains('Starter' 'TreeWidget')));
    expect(src, isNot(contains(_starterPath)));
    expect(src, isNot(contains('starter_tree_widget.dart')));
  });

  test('nav.dart registers no starter tree route', () {
    final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
    expect(nav, isNot(contains('starter_tree_widget.dart')));
    expect(nav, isNot(contains('Starter' 'TreeWidget')));
  });

  test('the nav.dart row says the starter tree route is removed', () {
    final row = _navRow();
    expect(
      row,
      contains('the starter tree route is removed with its screen and with no '
          'redirect, so the old path lands on the error route'),
    );
    expect(row, isNot(contains(_starterPath)));
    expect(row,
        isNot(contains('A regenerate would also drop the starter tree route')));
    expect(row,
        isNot(contains("which the quest tree's Build a starter tree opens")));
    expect(row,
        isNot(contains('so Build a starter tree would open the error page')));
  });
}
