// The course history runbook (plan 2026-11-30-learning-mastery-build, Task 21, decision
// D4, End state 20). Mark runs the history rewrite by hand. These tests pin that the
// runbook removes every D4 path, checks with End state 20's own command, keeps the
// public JLPT lists, and orders its steps so no step undoes the rewrite. The "function
// codebase lists" group pins the function codebase lists in the runbook, CI and the
// system context diagram to firebase/firebase.json.
import 'dart:convert';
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

  // firebase/firebase.json owns the list of function codebases. The Functions
  // emulator loads each one, so every place that restates the list must match it.
  group('the function codebase lists', () {
    test('firebase.json declares each codebase under its own directory', () {
      final codebases = _codebases();
      expect(codebases, isNotEmpty);
      expect(codebases, hasLength(codebases.toSet().length));
      for (final name in codebases) {
        expect(File('firebase/$name/package.json').existsSync(), isTrue,
            reason: 'firebase/$name has no package.json');
      }
    });

    test('the re-clone step installs every codebase, with no install script',
        () {
      final step = _steps()[_stepWith('re-clone')]!;
      expect(step, contains('`npm ci --prefix firebase/rules-tests`'));
      expect(_runbookInstalls(step), unorderedEquals(_codebases()));
    });

    test('the CI rules job installs every codebase', () {
      expect(_ciInstallLoop(_read(_ciPath)), unorderedEquals(_codebases()));
    });

    test('the system context diagram names every codebase', () {
      expect(_diagramCodebases(_read(_contextPath)),
          unorderedEquals(_codebases()));
    });

    test('each list check fails when a codebase is missing', () {
      const dropped = 'sheet_functions';
      expect(_codebases(), contains(dropped));
      final kept = _codebases().where((c) => c != dropped).toList();

      final step = _steps()[_stepWith('re-clone')]!;
      final shortStep = step.replaceAll(
          '`npm install --prefix firebase/$dropped --ignore-scripts`', '');
      expect(shortStep, isNot(step));
      expect(_runbookInstalls(shortStep), unorderedEquals(kept));

      final scripted = step.replaceAll(
          'firebase/$dropped --ignore-scripts`', 'firebase/$dropped`');
      expect(scripted, isNot(step));
      expect(_runbookInstalls(scripted), unorderedEquals(kept),
          reason: 'an install without --ignore-scripts must not count');

      final ci = _read(_ciPath);
      final shortCi = ci.replaceAll(' $dropped; do', '; do');
      expect(shortCi, isNot(ci));
      expect(_ciInstallLoop(shortCi), unorderedEquals(kept));

      final diagram = _read(_contextPath);
      final shortDiagram = diagram.replaceAll(' · $dropped"]', '"]');
      expect(shortDiagram, isNot(diagram));
      expect(_diagramCodebases(shortDiagram), unorderedEquals(kept));
    });
  });
}

const _firebaseConfigPath = 'firebase/firebase.json';
const _ciPath = '.github/workflows/ci.yml';
const _contextPath = 'docs/architecture/01-system-context.md';

/// The `source` directory of each entry in the `functions` array of
/// firebase.json.
List<String> _codebases() {
  final config = jsonDecode(_read(_firebaseConfigPath)) as Map<String, dynamic>;
  return [
    for (final entry in config['functions'] as List<dynamic>)
      (entry as Map<String, dynamic>)['source'] as String,
  ];
}

/// The codebases that [step] installs with `--ignore-scripts`.
List<String> _runbookInstalls(String step) => [
      for (final m in RegExp(
              r'`npm install --prefix firebase/([a-z_]+) --ignore-scripts`')
          .allMatches(step))
        m.group(1)!,
    ];

/// The directories of the install loop in the CI rules job of [ci].
List<String> _ciInstallLoop(String ci) {
  final loop = RegExp(
          r'for dir in ([a-z_ ]+); do\n\s+npm install --prefix "firebase/\$dir" [^\n]*--ignore-scripts')
      .firstMatch(ci);
  expect(loop, isNotNull, reason: '$_ciPath has no codebase install loop');
  return loop!.group(1)!.split(' ');
}

/// The codebases on the Cloud Functions node of the diagram in [doc].
List<String> _diagramCodebases(String doc) {
  final node = RegExp(r'FN\["Cloud Functions<br/>([^"]+)"\]').firstMatch(doc);
  expect(node, isNotNull, reason: '$_contextPath has no Cloud Functions node');
  return RegExp(r'[a-z_]+')
      .allMatches(node!.group(1)!.replaceAll('<br/>', ' '))
      .map((m) => m.group(0)!)
      .toList();
}
