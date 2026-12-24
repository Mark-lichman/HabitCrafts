// The profile page loses its duplicates (plan 2026-12-19 navigation and journeys, Task 11,
// End state 11, PIN-5).
//
// Devices and Sign out live on You only. The profile page ("Account and community") keeps
// every other setting, Delete Account included. Its adopted-files row must stay true, so the
// row no longer claims a devices entry or a sign-out wipe.
//
// The profile page reads Firebase as it builds, so these checks read its source.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _profilePath =
    'lib/components/pages/profile_page/profile_page_widget.dart';

String _profileRow() {
  final rows = File('docs/architecture/adopted-files.md')
      .readAsLinesSync()
      .where((line) => line.startsWith('| `$_profilePath`'))
      .toList();
  expect(rows, hasLength(1), reason: 'one adopted-files row for the profile');
  return rows.single;
}

void main() {
  final source = File(_profilePath).readAsStringSync();

  test('the profile page has no Devices entry', () {
    expect(source, isNot(contains('DevicesPageWidget')));
    expect(source, isNot(contains('kDevicesTitle')));
    expect(source, isNot(contains('ProfileDevicesEntry')));
  });

  test('the profile page has no Sign out', () {
    expect(source, isNot(contains("'Log Out'")));
    expect(source, isNot(contains("'Logout?'")));
    expect(source, isNot(contains('JpSyncHost.instance.signOut(')));
    expect(source, isNot(contains('authManager.signOut(')));
    expect(source, isNot(contains('confirmUnsyncedSignOut(')));
    expect(source, isNot(contains('confirmStoreUnavailableSignOut(')));
  });

  test('the profile page keeps Delete Account and Contact Us', () {
    expect(source, contains("text: 'Delete Account'"));
    expect(source, contains('runDeleteAccount('));
    expect(source, contains("title: 'Contact Us'"));
  });

  test('You keeps Devices and Sign out', () {
    final you = File('lib/quiet_room/you_widget.dart').readAsStringSync();
    expect(you, contains('DevicesPageWidget.routeName'));
    expect(you, contains('JpSyncHost.instance.signOut'));
    expect(you, contains('authManager.signOut()'));
  });

  test('the adopted-files row claims no Devices entry and no sign-out wipe',
      () {
    final row = _profileRow();
    expect(row, isNot(contains('"Signed-in devices" entry')));
    expect(row, isNot(contains('sign-out clears')));
    expect(row, isNot(contains('sign-out asks')));
    expect(row, contains('runDeleteAccount'));
    expect(row, contains('Task 11'));
  });

  test(
      'the nav.dart row and the register intro send Devices and sign-out to You',
      () {
    final lines = File('docs/architecture/adopted-files.md').readAsLinesSync();
    final navRows = lines
        .where((line) => line.startsWith('| `lib/flutter_flow/nav/nav.dart`'))
        .toList();
    expect(navRows, hasLength(1), reason: 'one adopted-files row for nav.dart');
    final nav = navRows.single;
    expect(nav, isNot(contains('so the profile entry would open')));
    expect(nav, contains("so You's Devices row would open the error page"));
    final text = lines.join(' ');
    expect(text, isNot(contains('Task 16 adds a sign-out fallback')));
    expect(text, contains("The fallback moved to You's sign-out"));
  });
}
