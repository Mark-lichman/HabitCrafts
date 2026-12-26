// Course material stays out of the tree (plan 2026-11-30-learning-mastery-build, Task 20,
// decision D4, End state 12). The course lives in the learner's account, so git tracks no
// course path, the app bundles no lesson asset, and the lesson catalog is the course
// loader. The S13 check in docs/standards.md is the counter tool/standards/one_way.dart
// (docs/plans/2026-12-23-standards-enforcement.md, Task 4), tested in
// test/tool/one_way_test.dart.
// These tests read the git index, the shipped pubspec, the shipped standards file and the
// app's own code.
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

/// The S13 section of the standards file, up to the next section.
String _s13Section() {
  final text = _read(_standardsPath);
  final start = text.indexOf('## S13.');
  expect(start, isNot(-1), reason: '$_standardsPath has no S13 section');
  final end = text.indexOf('\n## ', start + 1);
  return text.substring(start, end == -1 ? text.length : end);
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

  group('the one loader of the course words file', () {
    test('the S13 check in the standards file runs the counter, not a grep',
        () {
      final s13 = _s13Section();
      expect(s13, contains('`dart run tool/standards/one_way.dart`'));
      expect(s13, isNot(contains('grep -rlE')));
      expect(s13, isNot(contains('assets/lessons')));
    });

    test('the lesson catalog reads the course words file', () {
      expect(_libFilesMatching(r'readFile\(kCourseLessonsFile\)'),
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
