// The course history runbook (plan 2026-11-30-learning-mastery-build, Task 21, decision
// D4, End state 20). Mark runs the history rewrite by hand. These tests pin that the
// runbook removes every D4 path, checks with End state 20's own command, keeps the
// public JLPT lists, and orders its steps so no step undoes the rewrite.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _runbookPath = 'docs/runbooks/course-material-history.md';
const _planPath = 'docs/plans/2026-11-30-learning-mastery-build.md';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// The `git log --all` check of End state 20, as the plan writes it.
String _endState20Check() {
  final line = _read(_planPath).split('\n').firstWhere(
      (l) => l.contains('A fresh clone holds no D4 path in any commit ·'),
      orElse: () => '');
  expect(line, isNotEmpty, reason: '$_planPath has no End state 20 line');
  final match = RegExp(r'`(git log --all [^`]+)`').firstMatch(line);
  expect(match, isNotNull, reason: 'End state 20 names no git log command');
  return match!.group(1)!;
}

/// The pathspecs after `--` in a command, with shell quotes removed.
List<String> _pathspecs(String command) {
  final tail =
      command.substring(command.indexOf(' -- ') + 4).split(' | ').first;
  return tail.split(' ').map((p) => p.replaceAll("'", '')).toList();
}

/// The one `git filter-repo` command of the runbook that names paths.
String _filterRepoCommand() {
  final commands = RegExp(r'`(git filter-repo [^`]+)`')
      .allMatches(_read(_runbookPath))
      .map((m) => m.group(1)!)
      .where((c) => c.contains('--path'))
      .toList();
  expect(commands, hasLength(1),
      reason: 'the runbook must hold exactly one git filter-repo path command');
  return commands.single;
}

/// The numbered steps of the runbook: number to text, in file order.
Map<int, String> _steps() {
  final text = _read(_runbookPath);
  final start = text.indexOf('\n## Steps\n');
  expect(start, isNot(-1), reason: 'the runbook has no Steps section');
  final end = text.indexOf('\n## ', start + 1);
  final section = text.substring(start, end == -1 ? text.length : end);
  final heads =
      RegExp(r'^(\d+)\. ', multiLine: true).allMatches(section).toList();
  return {
    for (var i = 0; i < heads.length; i++)
      int.parse(heads[i].group(1)!): section.substring(heads[i].start,
          i + 1 < heads.length ? heads[i + 1].start : section.length),
  };
}

/// The number of the first step whose text contains [needle].
int _stepWith(String needle) {
  final hit = _steps().entries.where((e) => e.value.contains(needle));
  expect(hit, isNotEmpty, reason: 'no step contains "$needle"');
  return hit.first.key;
}

void main() {
  group('the course history runbook', () {
    test('removes exactly the D4 paths of End state 20', () {
      final command = _filterRepoCommand();
      expect(command, contains('--invert-paths'));
      final removed = [
        for (final m in RegExp(r'--path(?:-glob)? (\S+)').allMatches(command))
          m.group(1)!.replaceAll("'", ''),
      ];
      expect(removed.toSet(), _pathspecs(_endState20Check()).toSet());
      expect(removed, hasLength(removed.toSet().length));
    });

    test('uses a glob only for the fixture bundles', () {
      final globs = RegExp(r'--path-glob (\S+)')
          .allMatches(_filterRepoCommand())
          .map((m) => m.group(1)!.replaceAll("'", ''))
          .toList();
      expect(globs, ['pipeline/jp/fixtures/*/lesson_bundle.json']);
    });

    test('keeps the public JLPT lists', () {
      final command = _filterRepoCommand();
      expect(command, isNot(contains('kanji_n5_n4.json')));
      expect(command, isNot(contains('tanos')));
      expect(_read(_runbookPath), contains('pipeline/jp/tanos/'));
    });

    test('checks with the command of End state 20, on a fresh clone', () {
      final check = _endState20Check();
      final step = _stepWith('`$check`');
      expect(_steps()[step], contains('fresh clone'));
      expect(step, greaterThan(_stepWith('re-clone')));
    });

    test('orders back up, rewrite, push, pull requests, re-clone', () {
      final backup = _stepWith('git clone --mirror');
      final rewrite = _stepWith('`${_filterRepoCommand()}`');
      expect(rewrite, isNot(_stepWith('`git filter-repo --version`')),
          reason: 'the rewrite step must be the path command, not the install');
      final push = _stepWith('git push --force --all');
      final prs = _stepWith('gh pr list --state open');
      final reclone = _stepWith('re-clone');
      expect(backup, lessThan(rewrite));
      expect(rewrite, lessThan(push));
      expect(push, lessThan(prs));
      expect(prs, lessThan(reclone));
    });

    test('pushes from the rewritten clone only, never --mirror', () {
      expect(_read(_runbookPath), isNot(contains('push --mirror')));
      expect(_read(_runbookPath), isNot(contains('push --force --mirror')));
    });

    test('numbers its steps in order', () {
      final steps = _steps();
      expect(steps.keys.toList(), [for (var i = 1; i <= steps.length; i++) i]);
    });

    test('the plan names this runbook for End state 20', () {
      expect(_read(_planPath), contains('`$_runbookPath`'));
    });
  });
}
