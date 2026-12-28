// Every sign-out goes through JpSyncHost.signOut (plan 2026-12-26 two trees and design gaps,
// Task 1.3, End state 4, issue #609).
//
// The guard reads every Dart file under lib/ outside lib/auth/. Only
// lib/quiet_room/you_widget.dart may call `authManager.signOut(` or tear it off, and that file
// must call `JpSyncHost.instance.signOut` (the last sync and the store wipe) first. No file
// outside lib/auth/ may call `FirebaseAuth.instance.signOut(` or `signOutWithGoogle(`. The scan
// covers all of lib/, so a regenerated profile page that brings back Log Out fails it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one file outside lib/auth/ that may call the auth sign-out.
const String kSignOutOwner = 'lib/quiet_room/you_widget.dart';

/// The auth sign-out, as a call or a tear-off. Spaces around the dot still match.
final RegExp kAuthSignOutCall = RegExp(r'authManager\s*\.\s*signOut\b');

/// A direct Firebase sign-out call. No file outside lib/auth/ may make one, You included.
final RegExp kDirectSignOutCall = RegExp(
    r'(FirebaseAuth\s*\.\s*instance\s*\.\s*signOut|\bsignOutWithGoogle)\s*\(');

/// The host sign-out the owner file must call (a call or a tear-off).
final RegExp kHostSignOut =
    RegExp(r'JpSyncHost\s*\.\s*instance\s*\.\s*signOut\b');

/// A `/* */` block comment, on one line or across lines.
final RegExp kBlockComment = RegExp(r'/\*[\s\S]*?\*/');

/// The source with block comments removed, then whole-line `//` comments dropped, so a
/// comment never counts as a call.
String codeOnly(String source) => source
    .replaceAll(kBlockComment, '')
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

/// The guard's findings for [files] (path to source, paths with forward slashes).
/// Empty means the guard holds.
List<String> signOutGuardFindings(Map<String, String> files) {
  final findings = <String>[];
  for (final entry in files.entries) {
    final path = entry.key;
    if (path.startsWith('lib/auth/')) continue;
    final code = codeOnly(entry.value);
    if (path != kSignOutOwner && kAuthSignOutCall.hasMatch(code)) {
      findings.add('$path uses authManager.signOut outside $kSignOutOwner');
    }
    if (kDirectSignOutCall.hasMatch(code)) {
      findings.add('$path calls a Firebase sign-out directly');
    }
  }
  final owner = files[kSignOutOwner];
  if (owner == null) {
    findings.add('$kSignOutOwner is missing');
  } else if (!kHostSignOut.hasMatch(codeOnly(owner))) {
    findings.add('$kSignOutOwner no longer calls JpSyncHost.instance.signOut');
  }
  return findings;
}

/// Every Dart file under lib/, keyed by its forward-slash path.
Map<String, String> libDartFiles() {
  final files = <String, String>{};
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll('\\', '/');
    files[path] = entity.readAsStringSync();
  }
  return files;
}

void main() {
  test(
      'lib/ calls authManager.signOut( only from You, and You calls the host first',
      () {
    final files = libDartFiles();
    expect(files, contains(kSignOutOwner));
    expect(signOutGuardFindings(files), isEmpty);
  });

  test('You calls authManager.signOut( itself', () {
    final you = codeOnly(File(kSignOutOwner).readAsStringSync());
    expect(kAuthSignOutCall.hasMatch(you), isTrue);
  });

  group('the guard catches', () {
    const youOk = 'hostSignOut = JpSyncHost.instance.signOut,\n'
        'authSignOut = (() async => authManager.signOut());\n';

    test('a regenerated profile page that brings back Log Out', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/components/pages/profile_page/profile_page_widget.dart':
            "text: 'Log Out',\nonPressed: () async { await authManager.signOut(); },\n",
      });
      expect(findings, hasLength(1));
      expect(findings.single, contains('profile_page_widget.dart'));
    });

    test('a spaced call in any other file', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/some/page.dart': 'await authManager .signOut ();',
      });
      expect(findings, hasLength(1));
    });

    test('a tear-off in any other file', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/some/page.dart': 'onPressed: authManager.signOut,',
      });
      expect(findings, [
        'lib/some/page.dart uses authManager.signOut outside $kSignOutOwner'
      ]);
    });

    test('a direct FirebaseAuth sign-out in any other file', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/some/page.dart': 'await FirebaseAuth.instance.signOut();',
      });
      expect(
          findings, ['lib/some/page.dart calls a Firebase sign-out directly']);
    });

    test('a Google sign-out call in any other file', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/some/page.dart': 'await signOutWithGoogle();',
      });
      expect(
          findings, ['lib/some/page.dart calls a Firebase sign-out directly']);
    });

    test('a direct FirebaseAuth sign-out in You itself', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: '${youOk}await FirebaseAuth .instance .signOut ();\n',
      });
      expect(findings, ['$kSignOutOwner calls a Firebase sign-out directly']);
    });

    test('You without the host sign-out', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: '// JpSyncHost.instance.signOut was here\n'
            'authSignOut = (() async => authManager.signOut());\n',
      });
      expect(findings, hasLength(1));
      expect(findings.single,
          contains('no longer calls JpSyncHost.instance.signOut'));
    });

    test('You naming the host sign-out only inside a block comment', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: 'hostSignOut = /* JpSyncHost.instance.signOut */ null,\n'
            'authSignOut = (() async => authManager.signOut());\n',
      });
      expect(findings,
          ['$kSignOutOwner no longer calls JpSyncHost.instance.signOut']);
    });

    test('You naming the host sign-out only inside a multi-line block comment',
        () {
      final findings = signOutGuardFindings({
        kSignOutOwner: '/*\n  JpSyncHost.instance.signOut\n*/\n'
            'authSignOut = (() async => authManager.signOut());\n',
      });
      expect(findings,
          ['$kSignOutOwner no longer calls JpSyncHost.instance.signOut']);
    });

    test('a real call after a block comment in any other file', () {
      final findings = signOutGuardFindings({
        kSignOutOwner: youOk,
        'lib/some/page.dart': '/* note */ await authManager.signOut();',
      });
      expect(findings, [
        'lib/some/page.dart uses authManager.signOut outside $kSignOutOwner'
      ]);
    });

    test('a missing You file', () {
      expect(signOutGuardFindings({}), ['$kSignOutOwner is missing']);
    });
  });

  test('the guard skips lib/auth/ and comments', () {
    final findings = signOutGuardFindings({
      'lib/quiet_room/you_widget.dart': 'JpSyncHost.instance.signOut();',
      'lib/auth/firebase_auth/firebase_auth_manager.dart':
          'authManager.signOut();\nawait FirebaseAuth.instance.signOut();\n'
              'await signOutWithGoogle();\n',
      'lib/other.dart': '  // authManager.signOut() used to live here\n',
      'lib/block.dart': '/* await authManager.signOut();\n'
          'await FirebaseAuth.instance.signOut(); */\n',
    });
    expect(findings, isEmpty);
  });
}
