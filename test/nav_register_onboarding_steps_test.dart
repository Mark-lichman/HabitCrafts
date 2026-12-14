// Pins the nav.dart row of docs/architecture/adopted-files.md to the step maps
// the `onboarding` route really hands FirebaseOnboardingWidget. The oracle is
// nav.dart itself: each `...name()` spread in the route's `laterSteps` must be
// named in the row, with its source file, so a re-export cannot drop one
// unseen.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _navRow() {
  final lines = File('docs/architecture/adopted-files.md').readAsLinesSync();
  return lines.firstWhere(
    (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'),
  );
}

final String _nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();

/// The names of the step map functions the `onboarding` route spreads into
/// `laterSteps`, read from nav.dart.
List<String> _spreadNames() {
  final start = _nav.indexOf('FirebaseOnboardingWidget(laterSteps: {');
  expect(start, isNot(-1), reason: 'the onboarding route builder moved');
  final end = _nav.indexOf('})', start);
  expect(end, greaterThan(start));
  return RegExp(r'\.\.\.(\w+)\(')
      .allMatches(_nav.substring(start, end))
      .map((m) => m.group(1)!)
      .toList();
}

/// The file nav.dart imports [name] from, as a repo path.
String _sourceOf(String name) {
  final m = RegExp("import '(/[^']+)'\\s+show ${RegExp.escape(name)};")
      .firstMatch(_nav);
  expect(m, isNotNull, reason: 'nav.dart has no `show $name` import');
  return 'lib${m!.group(1)}';
}

void main() {
  test('the onboarding route spreads the goal steps and the first lesson step',
      () {
    expect(_spreadNames(),
        ['firebaseOnboardingGoalSteps', 'onboardingFirstDaySteps']);
  });

  test('the nav.dart row names each step map the onboarding route spreads', () {
    final row = _navRow();
    final names = _spreadNames();
    expect(names, isNotEmpty);
    for (final name in names) {
      expect(row, contains('(`$name`, `${_sourceOf(name)}`)'),
          reason: 'adopted-files.md nav.dart row omits the $name hunk');
    }
  });

  test('the nav.dart row says what a regenerate does to each step map', () {
    final cells = _navRow().split(' | ');
    final why = cells.last;
    expect(
      why,
      contains('A regenerate would also drop the goal steps, so onboarding '
          'would stop after the level with "The next steps are on the way".'),
    );
    expect(
      why,
      contains('A regenerate would also drop the first lesson step, so '
          'onboarding would end at "The next steps are on the way" with no '
          'Done.'),
    );
  });

  test('the nav.dart row dates the first lesson step hunk', () {
    final cells = _navRow().split(' | ');
    expect(cells[1].split(', '), contains('2026-12-14'));
    expect(
      cells[2],
      contains('On 2026-12-14 (onboarding plan Task 16): the `onboarding` '
          'route also hands `FirebaseOnboardingWidget` the first lesson step'),
    );
  });

  test('the placeholder line the row quotes is the one the screen shows', () {
    final src = File('lib/quiet_room/onboarding/onboarding_widget.dart')
        .readAsStringSync();
    expect(src, contains("'The next steps are on the way.'"));
  });
}
