// Pins the nav.dart row of docs/architecture/adopted-files.md to what the `onboarding` route
// really builds, and to the How your tree grows route. The oracle is nav.dart itself. Since
// the one-screen start (plan 2026-12-19-navigation-and-journeys, Task 13, D9), the route
// builds `FirebaseOnboardingWidget` with no step map, so the row must say so and must not
// name a regenerate consequence for a step map that is gone.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _navRow() {
  final lines = File('docs/architecture/adopted-files.md').readAsLinesSync();
  return lines.firstWhere(
    (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'),
  );
}

final String _nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();

/// The builder of the `onboarding` route, read from nav.dart.
String _onboardingBuilder() {
  final start = _nav.indexOf('name: OnboardingWidget.routeName,');
  expect(start, isNot(-1), reason: 'the onboarding route moved');
  final end = _nav.indexOf('FFRoute(', start);
  expect(end, greaterThan(start));
  return _nav.substring(start, end);
}

void main() {
  test('the onboarding route builds the one-screen start with no step map', () {
    final builder = _onboardingBuilder();
    expect(builder, contains('const FirebaseOnboardingWidget()'));
    expect(builder, isNot(contains('laterSteps')));
    expect(builder, isNot(contains('...')));
    expect(_nav, isNot(contains('goal_steps.dart')));
    expect(_nav, isNot(contains('onboardingFirstDaySteps')));
    expect(File('lib/quiet_room/onboarding/goal_steps.dart').existsSync(),
        isFalse);
  });

  test('the nav.dart row says the route hands no step map', () {
    final cells = _navRow().split(' | ');
    expect(cells[1].split(', '), contains('2026-12-24'));
    expect(
      cells[2],
      contains('Since 2026-12-24 (navigation and journeys plan Task 13), the '
          'route hands `FirebaseOnboardingWidget` no step map: the screen asks '
          'only What will you study?, then opens the first practice session, '
          'then Today.'),
    );
  });

  test(
      'the nav.dart row names no regenerate consequence for a deleted step map',
      () {
    final why = _navRow().split(' | ').last;
    expect(why, isNot(contains('drop the goal steps')));
    expect(why, isNot(contains('drop the first lesson step')));
    expect(why, isNot(contains('The next steps are on the way')));
    // The start gate's consequence still holds: a regenerate points /onboarding back at the
    // deleted generated page.
    expect(
        why,
        contains(
            'would point `/onboarding` at a page whose files are deleted'));
  });

  test(
      'the nav.dart row names the How your tree grows route and its regenerate',
      () {
    expect(
        _nav,
        contains("import '/quiet_room/tree/tree_guide_page.dart' "
            'show TreeGuidePage;'));
    expect(_nav, contains('name: TreeGuidePage.routeName,'));
    final cells = _navRow().split(' | ');
    expect(
      cells[2],
      contains('registers the How your tree grows route `/quietRoomTreeGuide` '
          '(`TreeGuidePage`, `lib/quiet_room/tree/tree_guide_page.dart`)'),
    );
    expect(
      cells.last,
      contains('A regenerate would also drop the tree guide route, so '
          '`openTreeGuide` and a web reload or link to `/quietRoomTreeGuide` '
          'would open the error page.'),
    );
    final page =
        File('lib/quiet_room/tree/tree_guide_page.dart').readAsStringSync();
    expect(page, contains("routePath = '/quietRoomTreeGuide'"));
    expect(page, contains('context.pushNamed(TreeGuidePage.routeName)'),
        reason: 'the row says openTreeGuide pushes the route by name');
  });
}
