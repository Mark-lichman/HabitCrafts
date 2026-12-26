// Tests for tool/standards/catch_endings.dart, the S4 catch-endings counter
// (docs/standards.md S4, docs/plans/2026-12-23-standards-enforcement.md,
// Task 2).
//
// Each fixture is a small Dart source. A catch clause or bare `on Type` clause
// counts as a miss when its body has no reportCaught(...) call, no rethrow, no
// throw, no throwWithStackTrace(...) call, and no `// quiet:` comment with a
// reason.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/standards/catch_endings.dart';

int misses(String source) =>
    catchMissesInSource(source, path: 'lib/fixture.dart').length;

void main() {
  group('catchMissesInSource', () {
    test('a comment-only catch counts 1', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e) {
    // nothing to do here
  }
}
'''), 1);
    });

    test('a reportCaught catch counts 0', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e, s) {
    reportCaught(e, s, reason: 'g failed');
  }
}
'''), 0);
    });

    test('a prefixed reportCaught call counts 0', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e, s) {
    qr.reportCaught(e, s, reason: 'g failed');
  }
}
'''), 0);
    });

    test('a // quiet: reason catch counts 0', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (_) {
    // quiet: best-effort cleanup, the next launch retries it
  }
}
'''), 0);
    });

    test('a // quiet: comment after the last statement counts 0', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (_) {
    h();
    // quiet: h is the fallback and shows its own message
  }
}
'''), 0);
    });

    test('a // quiet: with no reason counts 1', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (_) {
    // quiet:
  }
}
'''), 1);
    });

    test('a // quiet: comment before the catch body does not end it', () {
      expect(misses('''
void f() {
  try {
    g();
    // quiet: this comment belongs to the try body
  } catch (_) {
    log('g failed');
  }
}
'''), 1);
    });

    test('a quiet comment inside a string literal does not end the catch', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (_) {
    log('// quiet: not a comment');
  }
}
'''), 1);
    });

    test('rethrow and throw each end a catch', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e) {
    log(e);
    rethrow;
  }
  try {
    g();
  } catch (e) {
    throw StateError('g failed: \$e');
  }
}
'''), 0);
    });

    test('an Error.throwWithStackTrace catch counts 0', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e, s) {
    Error.throwWithStackTrace(StateError('x'), s);
  }
}
'''), 0);
    });

    test('a throwWithStackTrace in a nested catch does not end the outer catch',
        () {
      final found = catchMissesInSource('''
void f() {
  try {
    g();
  } catch (e) {
    try {
      x();
    } catch (_, s) {
      Error.throwWithStackTrace(StateError('x'), s);
    }
  }
}
''', path: 'lib/fixture.dart');
      expect(found.map((m) => m.toString()).toList(), ['lib/fixture.dart:4']);
    });

    test('a bare on Type clause with no ending counts 1', () {
      expect(misses('''
void f() {
  try {
    g();
  } on FormatException {
    log('bad format');
  }
}
'''), 1);
    });

    test('an on Type catch clause counts once, and each clause counts', () {
      final found = catchMissesInSource('''
void f() {
  try {
    g();
  } on FormatException catch (e) {
    log(e);
  } on StateError {
    reportCaught(StateError('x'), StackTrace.current, reason: 'x');
  } catch (e) {
    log(e);
  }
}
''', path: 'lib/fixture.dart');
      expect(found.map((m) => m.toString()).toList(),
          ['lib/fixture.dart:4', 'lib/fixture.dart:8']);
    });

    test('a } catch (e, s) { on one line parses and reports its line', () {
      final found = catchMissesInSource(
        'Future<void> f() async {\n'
        '  try {\n'
        '    await g();\n'
        '  } catch (e, s) {\n'
        '    print(s);\n'
        '  }\n'
        '}\n',
        path: 'lib/fixture.dart',
      );
      expect(found.map((m) => m.toString()).toList(), ['lib/fixture.dart:4']);
    });

    test('a catch in a closure and a method both count', () {
      expect(misses('''
class A {
  void m() {
    final h = () {
      try {
        g();
      } catch (_) {}
    };
    try {
      h();
    } catch (_) {
      log('m failed');
    }
  }
}
'''), 2);
    });

    test('a reportCaught in a nested catch does not end the outer catch', () {
      final found = catchMissesInSource('''
void f() {
  try {
    g();
  } catch (e) {
    try {
      x();
    } catch (e2, s) {
      reportCaught(e2, s, reason: 'x');
    }
  }
}
''', path: 'lib/fixture.dart');
      expect(found.map((m) => m.toString()).toList(), ['lib/fixture.dart:4']);
    });

    test('an outer and a nested catch that each call reportCaught count 0',
        () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e, s) {
    reportCaught(e, s, reason: 'g');
    try {
      x();
    } catch (e2, s2) {
      reportCaught(e2, s2, reason: 'x');
    }
  }
}
'''), 0);
    });

    test('a rethrow in a nested catch does not end the outer catch', () {
      final found = catchMissesInSource('''
void f() {
  try {
    g();
  } catch (e) {
    try {
      x();
    } catch (_) {
      rethrow;
    }
  }
}
''', path: 'lib/fixture.dart');
      expect(found.map((m) => m.toString()).toList(), ['lib/fixture.dart:4']);
    });

    test('a // quiet: comment in a nested catch does not end the outer catch',
        () {
      final found = catchMissesInSource('''
void f() {
  try {
    g();
  } catch (e) {
    try {
      x();
    } catch (_) {
      // quiet: x is best effort
    }
  }
}
''', path: 'lib/fixture.dart');
      expect(found.map((m) => m.toString()).toList(), ['lib/fixture.dart:4']);
    });

    test('an ending in the nested try body still ends the outer catch', () {
      expect(misses('''
void f() {
  try {
    g();
  } catch (e) {
    try {
      // quiet: the outer failure is logged by x
      x();
    } catch (e2, s) {
      reportCaught(e2, s, reason: 'x');
    }
  }
}
'''), 0);
    });

    test('a file with a syntax error throws instead of miscounting', () {
      expect(
        () => catchMissesInSource('void f() { try { g(); } catch (e) {',
            path: 'lib/broken.dart'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('runCatchEndings', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('catch_endings_test');
    });

    tearDown(() {
      tmp.deleteSync(recursive: true);
    });

    void write(String relative, String source) {
      final file = File('${tmp.path}/$relative');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(source);
    }

    test('prints one sorted file:line per miss, then the count', () {
      write('lib/b/two.dart', '''
void f() {
  try {
    g();
  } catch (_) {
    log('x');
  }
}
''');
      write('lib/a/one.dart', '''
void f() {
  try {
    g();
  } catch (e, s) {
    reportCaught(e, s, reason: 'x');
  }
  try {
    g();
  } catch (_) {}
}
''');
      write('lib/a/not_dart.txt', 'catch (_) {}');
      final out = StringBuffer();
      final code = runCatchEndings(['lib/b', 'lib/a'], out, root: tmp.path);
      expect(code, 0);
      expect(out.toString().trim().split('\n'),
          ['lib/a/one.dart:9', 'lib/b/two.dart:4', '2']);
    });

    test('a named folder that does not exist exits 2', () {
      final out = StringBuffer();
      final code = runCatchEndings(['lib/missing'], out, root: tmp.path);
      expect(code, 2);
      expect(out.toString(), contains('CATCH_ENDINGS_NO_PATH lib/missing'));
    });

    test('a default run with no hand-written folder exits 2, not 0', () {
      final out = StringBuffer();
      final code = runCatchEndings(const [], out, root: tmp.path);
      expect(code, 2);
      expect(out.toString(), contains('CATCH_ENDINGS_NO_FILES'));
      expect(out.toString().trim().split('\n').last, isNot('0'));
    });

    test('a named folder with no Dart file exits 2, not 0', () {
      write('lib/a/not_dart.txt', 'catch (_) {}');
      final out = StringBuffer();
      final code = runCatchEndings(['lib/a'], out, root: tmp.path);
      expect(code, 2);
      expect(out.toString(), contains('CATCH_ENDINGS_NO_FILES'));
    });

    test('a default run reads the hand-written folders under the root', () {
      write(
          'lib/quiet_room/one.dart', 'void f() { try { g(); } catch (_) {} }');
      final out = StringBuffer();
      final code = runCatchEndings(const [], out, root: tmp.path);
      expect(code, 0, reason: out.toString());
      expect(out.toString().trim().split('\n'),
          ['lib/quiet_room/one.dart:1', '1']);
    });

    test('a file that does not parse exits 2 and names the file', () {
      write('lib/a/broken.dart', 'void f() { try { g(); } catch (e) {');
      final out = StringBuffer();
      final code = runCatchEndings(['lib/a'], out, root: tmp.path);
      expect(code, 2);
      expect(out.toString(),
          contains('CATCH_ENDINGS_PARSE_FAILED lib/a/broken.dart'));
    });
  });

  group('the hand-written folders', () {
    test('cover every fenced folder and the token file', () {
      final roots = handWrittenRoots('.');
      expect(
          roots,
          containsAll(<String>[
            'lib/custom_code',
            'lib/components/pages/devices_page',
            'lib/quiet_room',
            'lib/flutter_flow/quiet_room.dart',
          ]));
      final screens = Directory('lib/components/pages')
          .listSync()
          .whereType<Directory>()
          .map((d) => d.path.replaceAll('\\', '/').split('/').last)
          .where((name) => name.startsWith('quiet_room_'))
          .map((name) => 'lib/components/pages/$name');
      expect(screens, isNotEmpty);
      expect(roots, containsAll(screens));
    });

    test('equal the Hand-written folders list in adopted-files.md', () {
      final doc = File('docs/architecture/adopted-files.md').readAsStringSync();
      final start = doc.indexOf('## Hand-written folders');
      expect(start, isNot(-1));
      final next = doc.indexOf('\n## ', start + 1);
      final section = doc.substring(start, next == -1 ? doc.length : next);
      final listed = RegExp(r'^\| `([^`]+)` \|', multiLine: true)
          .allMatches(section)
          .map((m) => m.group(1)!)
          .map((p) => p.endsWith('/') ? p.substring(0, p.length - 1) : p)
          .toSet();
      expect(listed, isNotEmpty);
      expect(handWrittenRoots('.').toSet(), listed);
    });

    test('every hand-written file parses and the last line is the count', () {
      final out = StringBuffer();
      final code = runCatchEndings(const [], out, root: '.');
      expect(code, 0, reason: out.toString());
      final lines = out.toString().trim().split('\n');
      final count = int.parse(lines.last.trim());
      expect(lines.length - 1, count);
      for (final site in lines.take(count)) {
        expect(site, matches(RegExp(r'^lib/\S+\.dart:\d+$')));
      }
    });
  });
}
