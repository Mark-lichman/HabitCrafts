// Tests for tool/standards/one_way.dart, the S13 counter (docs/standards.md S13; plan
// 2026-12-23-standards-enforcement, Task 4, D9 and D3).
//
// Each fixture is a map from a repo-relative path to Dart source, so the counts never
// depend on the real tree. Task 7 measures the real counts.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/standards/one_way.dart';

List<String> _sites(List<Site> sites) => [for (final s in sites) '$s'];

void main() {
  group('asset decodes (D9)', () {
    test('readSample of the lessons file outside the catalog counts 1', () {
      final sites = assetDecodes({
        'lib/quiet_room/onboarding/material_step.dart': '''
import 'dart:convert';
Future<Object?> load(String id) async =>
    json.decode(utf8.decode(await readSample(id, kCourseLessonsFile)));
''',
      });
      expect(_sites(sites), ['lib/quiet_room/onboarding/material_step.dart:3']);
    });

    test('readFile of the lessons or grammar file in the catalog counts 0', () {
      final sites = assetDecodes({
        'lib/quiet_room/lesson_catalog.dart': '''
Future<void> load(CourseSource from) async {
  final raw = await from.readFile(kCourseLessonsFile);
  final grammar = await from.readFile(kCourseGrammarFile);
}
''',
      });
      expect(sites, isEmpty);
    });

    test('readFile of the lean file in the one lean parser counts 0', () {
      final sites = assetDecodes({
        'lib/quiet_room/lessons/lesson_builder.dart': '''
Future<String> load(Future<String> Function(String) readFile) =>
    readFile(kCourseLeanFile);
''',
      });
      expect(sites, isEmpty);
    });

    test('a second loader of the grammar or lean file counts once per call',
        () {
      final sites = assetDecodes({
        'lib/components/pages/quiet_room_grammar/loader.dart': '''
Future<void> load(CourseSource from) async {
  await from.readFile(kCourseGrammarFile);
  await from.readFile('sheet-\$kSheetLeanFile');
}
''',
      });
      expect(_sites(sites), [
        'lib/components/pages/quiet_room_grammar/loader.dart:2',
        'lib/components/pages/quiet_room_grammar/loader.dart:3',
      ]);
    });

    test('rootBundle.loadString of a constant naming a lesson file counts 1',
        () {
      final sites = assetDecodes({
        'lib/quiet_room/materials.dart': '''
import 'package:flutter/services.dart' show rootBundle;
const String kStarterCourseAsset =
    'assets/jsons/starter_course/jp_lessons.json';
Future<String> loadStarterLessons() =>
    rootBundle.loadString(kStarterCourseAsset);
''',
      });
      expect(_sites(sites), ['lib/quiet_room/materials.dart:5']);
    });

    test('a constant declared in one file counts where another file loads it',
        () {
      final sites = assetDecodes({
        'lib/quiet_room/names.dart': '''
const String kOldWords = 'assets/lessons/jp_lessons.json';
''',
        'lib/quiet_room/old_loader.dart': '''
Future<String> load() => rootBundle.loadString(kOldWords);
''',
      });
      expect(_sites(sites), ['lib/quiet_room/old_loader.dart:1']);
    });

    test('a string literal naming a lesson file counts 1', () {
      final sites = assetDecodes({
        'lib/quiet_room/old_loader.dart': '''
Future<String> load() => rootBundle.loadString('assets/lessons/jp_lessons.json');
''',
      });
      expect(_sites(sites), ['lib/quiet_room/old_loader.dart:1']);
    });

    test('other files, other calls and other loaders count 0', () {
      final sites = assetDecodes({
        'lib/quiet_room/onboarding/material_step.dart': '''
Future<void> load(String id, CourseSource from) async {
  await readSample(id, kSampleIndexFile);
  await from.readFile(kSampleManifestFile);
  await rootBundle.loadString('assets/jsons/starter_course/manifest.json');
  print(kCourseLessonsFile);
  final name = describe(kCourseLessonsFile);
}
''',
      });
      expect(sites, isEmpty);
    });
  });

  group('screen-folder imports (D3)', () {
    test('a package import of a screen folder from lib/quiet_room counts 1',
        () {
      final sites = screenImports({
        'lib/quiet_room/plan.dart': '''
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:flutter/widgets.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), ['lib/quiet_room/plan.dart:1']);
    });

    test('a relative import from a nested lib/quiet_room folder counts 1', () {
      final sites = screenImports({
        'lib/quiet_room/lessons/x.dart': '''
import 'dart:async';

import '../../components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import '../lesson_catalog.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), ['lib/quiet_room/lessons/x.dart:3']);
    });

    test('an import that starts with a slash is read from lib and counts 1',
        () {
      final sites = screenImports({
        'lib/quiet_room/a.dart': '''
import '/components/pages/quiet_room_x/x_widget.dart';
''',
        'lib/quiet_room/a/b.dart': '''
import '/flutter_flow/flutter_flow_util.dart';
import '/components/pages/quiet_room_x/x_widget.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), [
        'lib/quiet_room/a.dart:1',
        'lib/quiet_room/a/b.dart:2',
      ]);
    });

    test(
        'a slash import of another folder, or from outside lib/quiet_room, counts 0',
        () {
      final sites = screenImports({
        'lib/quiet_room/a/b.dart': '''
import '/components/pages/profile_page/profile_page_widget.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/components/pages/quiet_room_x/x_widget.dart';
import '/components/pages/quiet_room_x.dart';
''',
        'lib/components/pages/quiet_room_today/today.dart': '''
import '/components/pages/quiet_room_x/x_widget.dart';
''',
        'lib/custom_code/actions/a.dart': '''
import '/components/pages/quiet_room_x/x_widget.dart';
''',
      }, package: 'habit_craft');
      expect(sites, isEmpty);
    });

    test('a path with no leading slash is read from the importing folder', () {
      final sites = screenImports({
        'lib/quiet_room/a.dart': '''
import 'components/pages/quiet_room_x/x_widget.dart';
import './components/pages/quiet_room_x/x_widget.dart';
''',
      }, package: 'habit_craft');
      expect(sites, isEmpty);
    });

    test('a slash import with .. parts resolves inside lib', () {
      final sites = screenImports({
        'lib/quiet_room/a/b.dart': '''
import '/quiet_room/../components/pages/quiet_room_x/x_widget.dart';
import '/../components/pages/quiet_room_x/x_widget.dart';
import '/components/pages/quiet_room_x/../profile_page/profile_page_widget.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), [
        'lib/quiet_room/a/b.dart:1',
        'lib/quiet_room/a/b.dart:2',
      ]);
    });

    test('a conditional import with a slash target counts once', () {
      final sites = screenImports({
        'lib/quiet_room/a/host.dart': '''
import 'host_stub.dart'
    if (dart.library.js_interop) '/components/pages/quiet_room_practice/mic_level_web.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), ['lib/quiet_room/a/host.dart:1']);
    });

    test(
        'imports of other folders, and imports from outside lib/quiet_room, count 0',
        () {
      final sites = screenImports({
        'lib/quiet_room/a.dart': '''
import 'package:habit_craft/components/pages/profile_page/profile_page_widget.dart';
import 'package:other_app/components/pages/quiet_room_mastery/attempt.dart';
export 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
''',
        'lib/components/pages/quiet_room_today/today.dart': '''
import '../quiet_room_mastery/attempt.dart';
''',
        'lib/custom_code/actions/a.dart': '''
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
''',
      }, package: 'habit_craft');
      expect(sites, isEmpty);
    });

    test(
        'a conditional import counts once when any of its targets is a screen folder',
        () {
      final sites = screenImports({
        'lib/quiet_room/host.dart': '''
import 'host_stub.dart'
    if (dart.library.js_interop) '../components/pages/quiet_room_practice/mic_level_web.dart';
''',
      }, package: 'habit_craft');
      expect(_sites(sites), ['lib/quiet_room/host.dart:1']);
    });
  });

  group('report', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('one_way_test');
      File('${root.path}/pubspec.yaml')
        ..createSync()
        ..writeAsStringSync('name: fixture_app\n');
      File('${root.path}/lib/quiet_room/onboarding/material_step.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('''
Future<Object?> load(String id) async =>
    decode(await readSample(id, kCourseLessonsFile));
''');
      File('${root.path}/lib/quiet_room/lesson_catalog.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('''
Future<String> load(CourseSource from) => from.readFile(kCourseLessonsFile);
''');
      File('${root.path}/lib/quiet_room/plan.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('''
import 'package:fixture_app/components/pages/quiet_room_mastery/attempt.dart';
import '../components/pages/quiet_room_lesson/lesson.dart';
import '/components/pages/quiet_room_today/today.dart';
''');
    });

    tearDown(() => root.deleteSync(recursive: true));

    test('asset-decodes prints each site, then the count on the last line', () {
      expect(oneWayReport(root.path, ['asset-decodes']), [
        'lib/quiet_room/onboarding/material_step.dart:2',
        '1',
      ]);
    });

    test('screen-imports reads the package name from pubspec.yaml', () {
      expect(oneWayReport(root.path, ['screen-imports']), [
        'lib/quiet_room/plan.dart:1',
        'lib/quiet_room/plan.dart:2',
        'lib/quiet_room/plan.dart:3',
        '3',
      ]);
    });

    test('no check name prints both checks, each site and count named', () {
      expect(oneWayReport(root.path, []), [
        'asset-decodes lib/quiet_room/onboarding/material_step.dart:2',
        'asset-decodes 1',
        'screen-imports lib/quiet_room/plan.dart:1',
        'screen-imports lib/quiet_room/plan.dart:2',
        'screen-imports lib/quiet_room/plan.dart:3',
        'screen-imports 3',
      ]);
    });

    test('an unknown check name throws a usage error', () {
      expect(() => oneWayReport(root.path, ['catches']),
          throwsA(isA<UsageError>()));
    });
  });

  test(
      'the real tree reports no asset decode in the catalog or the lean parser',
      () {
    final lines = oneWayReport(Directory.current.path, []);
    expect(lines.last, matches(RegExp(r'^screen-imports \d+$')));
    expect(lines, contains(matches(RegExp(r'^asset-decodes \d+$'))));
    final decodes = lines.where((l) => l.startsWith('$kAssetDecodes '));
    for (final excluded in kOneLoaderFiles) {
      expect(decodes.where((l) => l.contains(excluded)), isEmpty);
    }
  });

  // The oracle is a line scan, not the parser: it reads each file under lib/quiet_room and
  // names every line that opens with an import of a screen folder in the slash form or the
  // ../ form. The counter must report each of those lines.
  test(
      'the real tree reports every screen-folder import line a line scan finds',
      () {
    final screenImportLine = RegExp(
        r'''^import\s+['"](/|(\.\./)+)components/pages/quiet_room_[^/'"]+/''');
    final root = Directory.current.path.replaceAll('\\', '/');
    final scanned = <String>[];
    final forms = <String>{};
    for (final entity
        in Directory('$root/lib/quiet_room').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/').substring(root.length + 1);
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final match = screenImportLine.firstMatch(lines[i]);
        if (match == null) continue;
        scanned.add('$path:${i + 1}');
        forms.add(match.group(1) == '/' ? 'slash' : 'relative');
      }
    }
    expect(forms, {'slash', 'relative'},
        reason: 'the tree no longer holds both import forms, so this test '
            'no longer covers both');
    final reported = oneWayReport(root, [kScreenImports]);
    expect(reported, containsAll(scanned));
    expect(int.parse(reported.last), greaterThanOrEqualTo(scanned.length));
  });
}
