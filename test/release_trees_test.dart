// The two-trees release version (plan 2026-12-26-two-trees-and-design-gaps, Task 6.1, #667).
//
// The release sets the pubspec version above the live base on main and raises the build. The
// test asserts "above the base", never "base plus one", so a later release bump keeps it green.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The live base on main before this plan's bump: 1.4.3-sheets+82.
const List<int> _base = [1, 4, 3];
const int _baseBuild = 82;

/// Orders two (major, minor, patch) triples: negative, zero or positive, like compareTo.
int _compareTriple(List<int> a, List<int> b) {
  for (var i = 0; i < 3; i++) {
    final c = a[i].compareTo(b[i]);
    if (c != 0) return c;
  }
  return 0;
}

void main() {
  test('pubspec sits above the 1.4.3+82 base and keeps the tag form', () {
    final line = File('pubspec.yaml')
        .readAsStringSync()
        .replaceAll('\r\n', '\n')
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
    expect(_compareTriple(version, _base), greaterThan(0),
        reason: '$version is not above the live base $_base');
    expect(int.parse(m.group(5)!), greaterThan(_baseBuild),
        reason: 'the build number is not above the live base build');
  });

  test('the triple compare orders major, then minor, then patch', () {
    expect(_compareTriple([1, 4, 4], [1, 4, 3]), greaterThan(0));
    expect(_compareTriple([1, 5, 0], [1, 4, 3]), greaterThan(0));
    expect(_compareTriple([1, 4, 3], [1, 4, 3]), 0);
    expect(_compareTriple([1, 4, 2], [1, 4, 3]), lessThan(0));
  });
}
