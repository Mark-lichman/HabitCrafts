// Course material never enters the repo again (plan 2026-11-30-learning-mastery-build,
// Task 32, decision D4, End state 12). The analyze-and-test CI job runs this file through
// `flutter test`, so a commit that tracks any D4 path fails CI.
//
// Only tracked files count. Untracked files such as assets/lessons/lab/ stay visible to
// `git status`, so the repo has no .gitignore entry for them (operator ruling 2026-12-06).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _planPath = 'docs/plans/2026-11-30-learning-mastery-build.md';

/// The D4 pathspecs of End state 12. Git expands the fixtures glob itself.
const d4Pathspecs = [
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

/// Every file git tracks under a D4 path in the repo at [dir].
List<String> trackedCourseFiles(String dir) {
  final result = Process.runSync(
    'git',
    ['-C', dir, 'ls-files', '--', ...d4Pathspecs],
  );
  if (result.exitCode != 0) {
    throw StateError('git ls-files failed in $dir: ${result.stderr}');
  }
  return (result.stdout as String)
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
}

void _git(String dir, List<String> args) {
  final result = Process.runSync('git', ['-C', dir, ...args]);
  if (result.exitCode != 0) {
    throw StateError('git ${args.join(' ')} failed: ${result.stderr}');
  }
}

void main() {
  group('course material stays out of the repo', () {
    test('git tracks no file under any D4 path', () {
      final tracked = trackedCourseFiles(Directory.current.path);
      expect(tracked, isEmpty,
          reason: 'course material is tracked again (D4). Remove it with '
              '`git rm --cached` and keep it in the account: ${tracked.join(', ')}');
    });

    test('the pathspecs match the git ls-files check of End state 12', () {
      final line = File(_planPath)
          .readAsStringSync()
          .replaceAll('\r\n', '\n')
          .split('\n')
          .firstWhere((l) => l.contains('No D4 path remains in the tree ·'),
              orElse: () => '');
      expect(line, isNotEmpty, reason: '$_planPath has no End state 12 line');
      final match = RegExp(r'`git ls-files ([^`|]+)\|').firstMatch(line);
      expect(match, isNotNull, reason: 'End state 12 names no git ls-files');
      final specs = match!
          .group(1)!
          .trim()
          .split(' ')
          .map((p) => p.replaceAll("'", ''))
          .toList();
      expect(specs, d4Pathspecs);
    });

    group('in a scratch repo', () {
      late Directory repo;

      setUp(() {
        repo = Directory.systemTemp.createTempSync('d4_check_');
        _git(repo.path, ['init', '-q']);
      });

      tearDown(() => repo.deleteSync(recursive: true));

      void write(String path) {
        File('${repo.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync('{}');
      }

      test('a tracked file under each D4 path is found', () {
        final files = [
          'assets/lessons/lesson_01.json',
          'pipeline/jp/drafts/l01.json',
          'pipeline/jp/review/l01.md',
          'pipeline/jp/fixtures/l01/lesson_bundle.json',
          'pipeline/jp/corrections.json',
          'pipeline/jp/particle_sentences.json',
          'pipeline/jp/particle_clozes.json',
          'pipeline/jp/particle_english.json',
          'pipeline/jp/uses.json',
        ];
        files.forEach(write);
        _git(repo.path, ['add', '.']);
        expect(trackedCourseFiles(repo.path).toSet(), files.toSet());
      });

      test('untracked course files and neighbor paths are not found', () {
        write('assets/lessons/lab/slide.json');
        write('pipeline/jp/fixtures/l01/other.json');
        write('pipeline/jp/uses_test.json');
        write('test/fixtures/course/lesson_01.json');
        _git(repo.path, [
          'add',
          'pipeline/jp/fixtures/l01/other.json',
          'pipeline/jp/uses_test.json',
          'test/fixtures/course/lesson_01.json',
        ]);
        expect(trackedCourseFiles(repo.path), isEmpty);
      });
    });
  });
}
