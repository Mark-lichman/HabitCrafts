// The S9 dead-file counter (tool/standards/unreachable.dart,
// docs/plans/2026-12-23-standards-enforcement.md, Task 6). Each test builds a
// small made-up repo in a temp folder, so the counts here never depend on the
// real tree.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/standards/unreachable.dart';

const _standardsWithExemption = '''
# Standards

## S9. Delete it, git remembers

**Exemptions.** A file stays only if it is listed here.

1. `lib/quiet_room/kept_fallback.dart` has no caller. Delete it when the
   fallback is no longer wanted.

> Verify: `grep -rn kept_fallback lib test`

## S10. Next rule

1. `lib/quiet_room/not_an_exemption.dart` sits in another section.
''';

late Directory _root;

void _write(String relative, String content) {
  final file = File('${_root.path}/$relative');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}

/// Writes the files every fixture repo needs: a pubspec with the package
/// name, the standards doc and a main that imports nothing hand-written.
void _baseRepo({String standards = _standardsWithExemption}) {
  _write('pubspec.yaml', 'name: habit_craft\n');
  _write('docs/standards.md', standards);
  _write('lib/main.dart', "import 'package:flutter/material.dart';\n");
}

void main() {
  setUp(() {
    _root = Directory.systemTemp.createTempSync('unreachable_test_');
  });

  tearDown(() {
    _root.deleteSync(recursive: true);
  });

  test('a hand-written file imported only by a test counts 1', () {
    _baseRepo();
    _write(
      'lib/main.dart',
      "import 'package:habit_craft/quiet_room/used.dart';\n",
    );
    _write('lib/quiet_room/used.dart', 'int used = 1;\n');
    _write('lib/quiet_room/only_tested.dart', 'int onlyTested = 1;\n');
    _write(
      'test/only_tested_test.dart',
      "import 'package:habit_craft/quiet_room/only_tested.dart';\n",
    );

    expect(unreachableFiles(_root.path), ['lib/quiet_room/only_tested.dart']);
    expect(unreachableReport(_root.path), [
      'lib/quiet_room/only_tested.dart',
      '1',
    ]);
  });

  test('main, conditional targets, parts, exports and the exemption count 0',
      () {
    _baseRepo();
    // A generated file may be the only importer of a hand-written one, and
    // FlutterFlow writes the root-relative `/` form.
    _write('lib/flutter_flow/nav.dart', '''
import '../components/pages/quiet_room_today/today.dart';
import 'package:habit_craft/custom_code/widgets/index.dart';
import '/quiet_room/you.dart' show You;
''');
    _write('lib/quiet_room/you.dart', 'class You {}\n');
    _write('lib/main.dart', '''
import 'package:habit_craft/flutter_flow/nav.dart';
import 'quiet_room/store.dart'
    if (dart.library.js_interop) 'quiet_room/store_web.dart';
export 'quiet_room/mic_stub.dart'
    if (dart.library.io) 'quiet_room/mic_io.dart';
''');
    _write('lib/components/pages/quiet_room_today/today.dart', '''
import 'today_row.dart';
part 'today_part.dart';
''');
    _write('lib/components/pages/quiet_room_today/today_row.dart', '');
    _write(
      'lib/components/pages/quiet_room_today/today_part.dart',
      "part of 'today.dart';\n",
    );
    _write('lib/custom_code/widgets/index.dart', "export 'slider.dart';\n");
    _write('lib/custom_code/widgets/slider.dart', '');
    _write('lib/quiet_room/store.dart', '');
    _write('lib/quiet_room/store_web.dart', '');
    _write('lib/quiet_room/mic_stub.dart', '');
    _write('lib/quiet_room/mic_io.dart', '');
    _write('lib/quiet_room/kept_fallback.dart', '');
    // Generated code is outside S9's count, imported or not.
    _write('lib/flutter_flow/random_data_util.dart', '');

    expect(unreachableFiles(_root.path), isEmpty);
    expect(unreachableReport(_root.path), ['0']);
  });

  test('a file that imports only itself, or a file outside lib, is no caller',
      () {
    _baseRepo();
    _write(
      'lib/quiet_room/self.dart',
      "import 'package:habit_craft/quiet_room/self.dart';\n",
    );
    _write(
      'tool/script.dart',
      "import 'package:habit_craft/quiet_room/self.dart';\n",
    );

    expect(unreachableFiles(_root.path), ['lib/quiet_room/self.dart']);
  });

  test('every hand-written folder is counted, sorted by path', () {
    _baseRepo();
    _write('lib/quiet_room/dead_shared.dart', '');
    _write('lib/custom_code/actions/dead_action.dart', '');
    _write('lib/components/pages/quiet_room_auth/dead_screen.dart', '');
    _write('lib/components/pages/devices_page/dead_devices.dart', '');
    _write('lib/flutter_flow/quiet_room.dart', '');
    // An exemption listed outside the S9 section does not exempt.
    _write('lib/quiet_room/not_an_exemption.dart', '');
    // Generated screens and files are not hand-written.
    _write('lib/components/pages/home_page/home_page_widget.dart', '');
    _write('lib/flutter_flow/flutter_flow_util.dart', '');

    expect(unreachableFiles(_root.path), [
      'lib/components/pages/devices_page/dead_devices.dart',
      'lib/components/pages/quiet_room_auth/dead_screen.dart',
      'lib/custom_code/actions/dead_action.dart',
      'lib/flutter_flow/quiet_room.dart',
      'lib/quiet_room/dead_shared.dart',
      'lib/quiet_room/not_an_exemption.dart',
    ]);
  });

  test('an unlisted exemption file is a finding', () {
    _baseRepo(standards: '''
## S9. Delete it, git remembers

**Exemptions.** None.
''');
    _write('lib/quiet_room/kept_fallback.dart', '');

    expect(unreachableFiles(_root.path), ['lib/quiet_room/kept_fallback.dart']);
  });

  test('a standards doc with no S9 section fails the counter', () {
    _baseRepo(standards: '# Standards\n\n## S10. Other\n');

    expect(() => unreachableFiles(_root.path), throwsStateError);
  });

  test('the real S9 exemption list names leitner.dart', () {
    final exemptions = s9Exemptions(
      File('docs/standards.md').readAsStringSync(),
    );

    expect(
      exemptions,
      contains('lib/components/pages/quiet_room_mastery/leitner.dart'),
    );
  });

  // PIN-11 of docs/plans/2026-12-26-two-trees-and-design-gaps.md keeps the
  // starter tree template data after its page retired, so S9 must list it.
  test('the real S9 exemption list names starter_tree.dart', () {
    final exemptions = s9Exemptions(
      File('docs/standards.md').readAsStringSync(),
    );

    expect(exemptions, contains('lib/quiet_room/goals/starter_tree.dart'));
  });
}
