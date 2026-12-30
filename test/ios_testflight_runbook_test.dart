// The TestFlight workflow and its runbook (plan 2026-12-26-two-trees-and-design-gaps,
// Task 1.5, PIN-7 and PIN-16). The runbook lists the operator's hand steps and points
// at the workflow for the secret names and at project.pbxproj for the bundle ids. It
// restates neither, so the names live in one place each. These tests read the shipped
// workflow, the shipped runbook and the shipped export options template.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _workflowPath = '.github/workflows/ios-testflight.yml';
const _runbookPath = 'docs/runbooks/ios-testflight.md';
const _exportOptionsPath = 'ios/ExportOptions.plist';
const _pointerHeading = '## Where the names live';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// The runbook section under [_pointerHeading], up to the next level-2 heading.
String _pointerSection() {
  final text = _read(_runbookPath);
  final start = text.indexOf('\n$_pointerHeading\n');
  expect(start, isNot(-1), reason: 'the runbook has no pointer section');
  final end = text.indexOf('\n## ', start + 1);
  return text.substring(start, end == -1 ? text.length : end);
}

/// Every NAME of a `secrets.NAME` token in the workflow.
Set<String> _secretNames() => {
      for (final m in RegExp(r'secrets\.([A-Za-z0-9_]+)')
          .allMatches(_read(_workflowPath)))
        m.group(1)!,
    };

/// The workflow's `on:` block, up to the next top-level key.
String _triggerBlock() {
  final text = _read(_workflowPath);
  final match =
      RegExp(r'^on:\n((?:[ \t]+.*\n|\n)*)', multiLine: true).firstMatch(text);
  expect(match, isNotNull, reason: 'the workflow has no top-level on: block');
  return match!.group(1)!;
}

void main() {
  group('runbook pointers', () {
    test('the pointer section names the workflow file', () {
      expect(_pointerSection(), contains(_workflowPath));
    });

    test('the pointer section names project.pbxproj for the bundle ids', () {
      expect(
          _pointerSection(), contains('ios/Runner.xcodeproj/project.pbxproj'));
    });

    test('the workflow reads secrets, so the name check is not empty', () {
      expect(_secretNames(), isNotEmpty);
    });

    test('no secret name from the workflow appears bare in the runbook', () {
      final runbook = _read(_runbookPath);
      final bare = [
        for (final name in _secretNames())
          if (RegExp('(^|[^A-Za-z0-9_])${RegExp.escape(name)}'
                  r'($|[^A-Za-z0-9_])')
              .hasMatch(runbook))
            name,
      ];
      expect(bare, isEmpty,
          reason: 'the runbook restates secret names: point at the workflow');
    });

    test('the runbook restates no bundle id', () {
      expect(_read(_runbookPath), isNot(contains('com.reddevinc.')));
    });

    test('the runbook lists the hand steps', () {
      final runbook = _read(_runbookPath).toLowerCase();
      for (final step in [
        'api key',
        'app id',
        'certificate',
        'app store profile',
        'secret',
      ]) {
        expect(runbook, contains(step), reason: 'hand step "$step"');
      }
    });
  });

  group('workflow', () {
    test('runs only on manual dispatch, never on push', () {
      final on = _triggerBlock();
      expect(on, contains('workflow_dispatch'));
      expect(on, isNot(contains('push')));
      expect(on, isNot(contains('pull_request')));
      expect(on, isNot(contains('workflow_run')));
      expect(on, isNot(contains('schedule')));
    });

    test('the job runs only from main', () {
      expect(_read(_workflowPath),
          contains("if: github.ref == 'refs/heads/main'"));
    });

    test('runs on a macOS runner', () {
      expect(_read(_workflowPath), contains('runs-on: macos-'));
    });

    test('uploads under the old app record (PIN-7)', () {
      expect(_read(_workflowPath),
          contains('BUNDLE_ID: com.reddevinc.habitcrafts\n'));
    });

    test('writes the build name and number into the extension with PlistBuddy',
        () {
      final lines = _read(_workflowPath).split('\n');
      bool sets(String key, String value) => lines.any((l) =>
          l.contains('PlistBuddy') &&
          l.contains('Set :$key $value') &&
          l.contains('ios/ImageNotification/Info.plist'));
      expect(sets('CFBundleShortVersionString', r'$BUILD_NAME'), isTrue,
          reason: 'no PlistBuddy step sets the extension build name');
      expect(sets('CFBundleVersion', r'$BUILD_NUMBER'), isTrue,
          reason: 'no PlistBuddy step sets the extension build number');
    });

    test('passes the same build name and number to the build', () {
      final text = _read(_workflowPath);
      expect(text, contains(r'--build-name "$BUILD_NAME"'));
      expect(text, contains(r'--build-number "$BUILD_NUMBER"'));
    });

    test('derives each profile bundle id by stripping the App ID prefix', () {
      final lines = _read(_workflowPath).split('\n');
      final bundleLines =
          lines.where((l) => l.contains(r'_bundle_id=${app_id#')).toList();
      expect(
          lines.any((l) => l.contains('Print :ApplicationIdentifierPrefix:0')),
          isTrue,
          reason: 'the workflow never reads the App ID prefix');
      expect(bundleLines, isNotEmpty,
          reason: 'the workflow derives no bundle id from the profile');
      for (final l in bundleLines) {
        expect(l, contains(r'${app_id#"$prefix."}'),
            reason: 'a bundle id strips something other than the prefix');
      }
    });

    test('the runbook checks the app App ID capabilities', () {
      expect(
          _read(_runbookPath).replaceAll(RegExp(r'\s+'), ' '),
          contains("Check that the app's App ID exists and has the "
              "capabilities the Runner target's entitlements file asks for."));
    });

    test('reads the team id from a secret and keeps no signing file', () {
      final text = _read(_workflowPath);
      expect(text, contains('secrets.APPLE_TEAM_ID'));
      final files = Process.runSync('git', ['ls-files']);
      expect(files.exitCode, 0, reason: 'git ls-files failed');
      final tracked = [
        for (final path in (files.stdout as String).split('\n'))
          if (['.p12', '.mobileprovision', '.p8', '.cer']
              .any((ext) => path.trim().endsWith(ext)))
            path.trim(),
      ];
      expect(tracked, isEmpty, reason: 'a signing file sits in the repo');
    });

    test('every checkout step keeps no token in .git/config', () {
      final lines = _read(_workflowPath).split('\n');
      final starts = [
        for (var i = 0; i < lines.length; i++)
          if (lines[i].contains('uses: actions/checkout@')) i,
      ];
      expect(starts, isNotEmpty, reason: 'the workflow has no checkout step');
      for (final start in starts) {
        // The step's body runs until the next list item or a shallower line.
        final indent = lines[start].indexOf('-');
        final body = <String>[];
        for (var i = start + 1; i < lines.length; i++) {
          final line = lines[i];
          if (line.trim().isEmpty) break;
          final lead = line.length - line.trimLeft().length;
          if (lead <= indent) break;
          body.add(line.trim());
        }
        expect(body, contains('persist-credentials: false'),
            reason: 'the checkout at line ${start + 1} persists the token');
      }
    });
  });

  group('export options template', () {
    test('is an App Store export with manual signing and no team id', () {
      final text = _read(_exportOptionsPath);
      expect(text, contains('<string>app-store-connect</string>'));
      expect(text, contains('<string>manual</string>'));
      expect(text, isNot(contains('teamID')),
          reason: 'the workflow sets the team id at build time');
      expect(text, isNot(contains('com.reddevinc.')),
          reason: 'the workflow adds the profiles at build time');
    });
  });
}
