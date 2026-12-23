// The course upload runbook and the bucket's cross-origin setting (plan
// 2026-11-30-learning-mastery-build, Task 19, End state 12). The web app downloads the
// course with a browser request to Storage (course_source_firebase.dart), and a browser
// refuses that request until the bucket allows the web app's origin. These tests read the
// shipped runbook, the shipped setting file, the app's own web config and the shared lean
// validator cases (pipeline/jp/tests/fixtures/lean_cases.json).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _runbookPath = 'docs/runbooks/course-material-upload.md';
const _corsPath = 'firebase/storage-cors.json';
const _leanCasesPath = 'pipeline/jp/tests/fixtures/lean_cases.json';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// One value of the web `FirebaseOptions` in firebase_config.dart.
String _webOption(String name) {
  final match = RegExp('$name: "([^"]+)"')
      .firstMatch(_read('lib/backend/firebase/firebase_config.dart'));
  expect(match, isNotNull, reason: 'firebase_config.dart sets no $name');
  return match!.group(1)!;
}

/// The numbered steps of the runbook: number to text, in file order.
Map<int, String> _steps() {
  final text = _read(_runbookPath);
  final start = text.indexOf('\n## Steps\n');
  final end = text.indexOf('\n## ', start + 1);
  expect(start, isNot(-1), reason: 'the runbook has no Steps section');
  final section = text.substring(start, end == -1 ? text.length : end);
  final heads =
      RegExp(r'^(\d+)\. ', multiLine: true).allMatches(section).toList();
  return {
    for (var i = 0; i < heads.length; i++)
      int.parse(heads[i].group(1)!): section.substring(heads[i].start,
          i + 1 < heads.length ? heads[i + 1].start : section.length),
  };
}

/// The number of the step whose bold title is [title].
int _stepTitled(String title) {
  final hits = [
    for (final e in _steps().entries)
      if (e.value.contains('**$title')) e.key,
  ];
  expect(hits, hasLength(1), reason: 'steps titled "$title"');
  return hits.single;
}

/// The rules of the setting file.
List<Map<String, dynamic>> _corsRules() =>
    (jsonDecode(_read(_corsPath)) as List).cast<Map<String, dynamic>>();

List<String> _corsOrigins() => [
      for (final rule in _corsRules())
        ...(rule['origin'] as List).cast<String>(),
    ];

void main() {
  group('the bucket setting file', () {
    test('allows GET and no other method', () {
      final rules = _corsRules();
      expect(rules, isNotEmpty);
      for (final rule in rules) {
        expect(rule['method'], ['GET']);
        expect(rule['maxAgeSeconds'], 3600);
      }
    });

    test('names each origin in full, with no wildcard', () {
      final origins = _corsOrigins();
      expect(origins, isNotEmpty);
      for (final origin in origins) {
        final uri = Uri.parse(origin);
        expect(origin.contains('*'), isFalse, reason: origin);
        expect(uri.host, isNotEmpty, reason: origin);
        expect(uri.origin, origin,
            reason: 'an origin has no path or trailing slash');
        expect(uri.scheme, uri.host == 'localhost' ? 'http' : 'https',
            reason: origin);
      }
    });

    test('allows the hosting origins of the app\'s own Firebase project', () {
      final origins = _corsOrigins();
      expect(origins, contains('https://${_webOption('projectId')}.web.app'));
      expect(origins, contains('https://${_webOption('authDomain')}'));
    });

    test('allows only hosts the web app runbook names', () {
      final webRunbook = _read('docs/web-app-runbook.md');
      for (final origin in _corsOrigins()) {
        final host = Uri.parse(origin).host;
        expect(webRunbook.contains('`$host`'), isTrue,
            reason: '$host is not a host in docs/web-app-runbook.md');
      }
    });

    test('allows the custom domain of the web app runbook', () {
      final added = RegExp(r'Enter `([^`]+)`')
          .firstMatch(_read('docs/web-app-runbook.md'))!
          .group(1)!;
      expect(_corsOrigins(), contains('https://$added'));
    });
  });

  group('the course upload runbook', () {
    test('sets the bucket from the setting file before the upload', () {
      final steps = _steps();
      final cors = _stepTitled('Let the web app read the bucket');
      final upload = _stepTitled('Upload.');
      expect(cors, lessThan(upload));

      final step = steps[cors]!;
      final command = RegExp(
              r'`gcloud storage buckets update gs://(\S+) --cors-file=(\S+)`')
          .firstMatch(step);
      expect(command, isNotNull,
          reason: 'the step has no bucket update command');
      expect(command!.group(1), _webOption('storageBucket'));
      expect(command.group(2), _corsPath);
      expect(File(command.group(2)!).existsSync(), isTrue);
    });

    test('names the app\'s bucket in every command that names one', () {
      final bucket = _webOption('storageBucket');
      final named = RegExp(r'(?:gs://|--bucket )(\S+?)[\s`]')
          .allMatches(_read(_runbookPath))
          .map((m) => m.group(1))
          .toSet();
      expect(named, {bucket});
    });

    test('does not restate an origin of the setting file', () {
      final runbook = _read(_runbookPath);
      for (final origin in _corsOrigins()) {
        expect(runbook.contains(origin), isFalse, reason: origin);
      }
    });

    test('starts a local web run on the localhost port of the setting file',
        () {
      final ports = [
        for (final origin in _corsOrigins())
          if (Uri.parse(origin).host == 'localhost') Uri.parse(origin).port,
      ];
      expect(ports, hasLength(1));
      final flag = RegExp(r'--web-port (\d+)').firstMatch(_read(_runbookPath));
      expect(flag, isNotNull, reason: 'the runbook names no --web-port');
      expect(int.parse(flag!.group(1)!), ports.single);
    });

    test('checks the web app after the upload', () {
      final check = _stepTitled('Check the web app.');
      expect(check, greaterThan(_stepTitled('Upload.')));
      expect(_steps()[check], contains('open Words'));
    });

    test('names the symptom of a bucket with no setting', () {
      final text = _read(_runbookPath);
      final help =
          text.substring(text.indexOf('\n## If something goes wrong\n'));
      expect(help,
          contains('**The web app shows no course while the phone works**'));
      expect(help, contains('"Let the web app read the bucket"'));
      expect(help, contains('`$_corsPath`'));
    });

    test('names each field a fixed-tail warning can name, key and keys', () {
      final text = _read(_runbookPath);
      final help =
          text.substring(text.indexOf('\n## If something goes wrong\n'));
      final bullets = [
        for (final b in help.split('\n- '))
          if (b.contains('fixed tail')) b.replaceAll(RegExp(r'\s+'), ' '),
      ];
      expect(bullets, hasLength(1),
          reason: 'bullets on the fixed-tail warning');
      final bullet = bullets.single;

      // The shared validator cases are the oracle: each warning there names one key in
      // quotes, and that key sits in the pattern's `key` or in its `keys`.
      final cases =
          ((jsonDecode(_read(_leanCasesPath)) as Map)['cases'] as List)
              .cast<Map<String, dynamic>>();
      final named = <String>{};
      for (final c in cases) {
        for (final warning in ((c['warnings'] as List?) ?? const [])) {
          final hit = RegExp(r"pattern (\d+): key '([^']+)' (is the fixed tail "
                  r'of every example)')
              .firstMatch(warning as String);
          if (hit == null) continue;
          expect(bullet, contains(hit.group(3)!),
              reason: 'the bullet quotes the warning text');
          final sheet = ((c['doc'] as Map)['sheets'] as List).single as Map;
          final pattern =
              (sheet['patterns'] as List)[int.parse(hit.group(1)!)] as Map;
          if (pattern['key'] == hit.group(2)) named.add('key');
          if (((pattern['keys'] as List?) ?? const []).contains(hit.group(2))) {
            named.add('keys');
          }
        }
      }
      expect(named, {'key', 'keys'},
          reason: 'fields the shared cases warn about');
      for (final field in named) {
        expect(bullet, contains('`$field`'),
            reason: 'the remedy names the $field field');
      }
      expect(bullet, contains('drop that alternative'));
    });

    test('numbers its steps in order, and "step 2" is still the copy', () {
      final steps = _steps();
      expect(steps.keys.toList(), [for (var i = 1; i <= steps.length; i++) i]);
      expect(_stepTitled('Copy the course out of the repo.'), 2);
      final refs = RegExp(r'\bstep (\d+)\b')
          .allMatches(_read(_runbookPath))
          .map((m) => int.parse(m.group(1)!))
          .toSet();
      expect(refs, {2});
    });
  });
}
