// Course material stays out of the tree (plan 2026-11-30-learning-mastery-build, Task 20,
// decision D4, End state 12). The course lives in the learner's account, so git tracks no
// course path, the app bundles no lesson asset, and the one-loader check in
// docs/standards.md finds the course loader. These tests read the git index, the shipped
// pubspec, the shipped standards file and the app's own code.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _standardsPath = 'docs/standards.md';

/// The course paths of decision D4, as git pathspecs. End state 12 lists the same paths.
const _coursePaths = [
  'assets/lessons',
  'pipeline/jp/drafts',
  'pipeline/jp/review',
  'pipeline/jp/fixtures/*/lesson_bundle.json',
  'pipeline/jp/corrections.json',
  'pipeline/jp/particle_sentences.json',
  'pipeline/jp/particle_clozes.json',
  'pipeline/jp/particle_english.json',
  'pipeline/jp/uses.json',
];

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// The files git tracks under [pathspecs].
List<String> _tracked(List<String> pathspecs) {
  final result = Process.runSync('git', ['ls-files', '--', ...pathspecs]);
  expect(result.exitCode, 0, reason: 'git ls-files failed: ${result.stderr}');
  return const LineSplitter()
      .convert(result.stdout as String)
      .where((line) => line.trim().isNotEmpty)
      .toList();
}

/// The asset entries of the pubspec `flutter:` section.
List<String> _assetEntries() {
  final lines = _read('pubspec.yaml').split('\n');
  final start = lines.indexOf('  assets:');
  expect(start, isNot(-1), reason: 'the pubspec has no assets list');
  final entries = <String>[];
  for (final line in lines.skip(start + 1)) {
    final entry = RegExp(r'^    - (\S+)\s*$').firstMatch(line);
    if (entry == null) break;
    entries.add(entry.group(1)!);
  }
  return entries;
}

/// The grep pattern of the "one loader" check in the standards file.
String _oneLoaderPattern() {
  final match = RegExp(
    r'^> Verify a lesson file has one loader:\n'
    r'> `grep -rlE "([^"]+)" lib \| wc -l` prints `1`\.$',
    multiLine: true,
  ).firstMatch(_read(_standardsPath));
  expect(match, isNotNull,
      reason: '$_standardsPath has no one-loader check of the known shape');
  return match!.group(1)!;
}

/// The files under lib whose text matches [pattern], as `grep -rlE` lists them.
List<String> _libFilesMatching(String pattern) {
  final re = RegExp(pattern);
  return [
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && re.hasMatch(latin1.decode(file.readAsBytesSync())))
        file.path.replaceAll('\\', '/'),
  ];
}

void main() {
  group('the tree', () {
    test('git tracks no course path', () {
      expect(_tracked(_coursePaths), isEmpty);
    });

    test('git still tracks the made-up test course', () {
      // The same call must list files for a path that exists. An empty answer above is
      // then a real answer, not a git call that lists nothing.
      expect(_tracked(['test/fixtures/course']), isNotEmpty);
    });

    test('the public JLPT kanji list stays', () {
      expect(_tracked(['pipeline/jp/kanji_n5_n4.json']), hasLength(1));
    });
  });

  group('the pubspec', () {
    test('bundles no lesson asset', () {
      final entries = _assetEntries();
      expect(entries, isNotEmpty);
      expect(entries.where((e) => e.startsWith('assets/lessons')), isEmpty);
    });
  });

  group('the one-loader check in the standards file', () {
    test('names the course loader call, not the bundled asset', () {
      final pattern = _oneLoaderPattern();
      expect(pattern, r'readFile\(kCourseLessonsFile\)');
      expect(pattern, isNot(contains('assets/lessons')));
    });

    test('finds one file, the lesson catalog', () {
      expect(_libFilesMatching(_oneLoaderPattern()),
          ['lib/quiet_room/lesson_catalog.dart']);
    });

    test('the old bundled-asset load is gone from the app', () {
      expect(
          _libFilesMatching(
              r'''loadString\(.assets/lessons/jp_lessons\.json'''),
          isEmpty);
    });
  });
}
