// Tests for the S6 disposal counter, tool/standards/disposal.dart
// (docs/standards.md S6, docs/plans/2026-12-23-standards-enforcement.md,
// Task 3).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/standards/disposal.dart';

List<DisposalMiss> misses(String source) =>
    findDisposalMisses(source, path: 'fixture.dart');

void main() {
  group('findDisposalMisses', () {
    test('an undisposed notifier counts 1', () {
      final found = misses('''
import 'package:flutter/foundation.dart';

class Holder {
  final ValueNotifier<int> count = ValueNotifier<int>(0);
}
''');
      expect(found, hasLength(1));
      expect(found.single.field, 'count');
      expect(found.single.type, 'ValueNotifier');
      expect(found.single.line, 4);
      expect(found.single.toString(), 'fixture.dart:4 ValueNotifier count');
    });

    test('a disposed notifier counts 0', () {
      final found = misses('''
class Holder {
  final ValueNotifier<int> count = ValueNotifier<int>(0);
  void dispose() {
    count.dispose();
  }
}
''');
      expect(found, isEmpty);
    });

    test('an unclosed StreamController counts 1', () {
      final found = misses('''
import 'dart:async';

class Bus {
  final StreamController<int> _events = StreamController<int>.broadcast();
  Stream<int> get events => _events.stream;
}
''');
      expect(found, hasLength(1));
      expect(found.single.field, '_events');
      expect(found.single.type, 'StreamController');
    });

    test('an untyped unclosed StreamController.broadcast counts 1', () {
      final found = misses('''
class Bus {
  final _events = StreamController<int>.broadcast();
  Stream<int> get events => _events.stream;
}
''');
      expect(found, hasLength(1));
      expect(found.single.field, '_events');
      expect(found.single.type, 'StreamController');
    });

    test('an untyped cascade-initialized field takes the cascade target type',
        () {
      final found = misses('''
class Holder {
  final text = TextEditingController()..text = 'x';
}
''');
      expect(found, hasLength(1));
      expect(found.single.field, 'text');
      expect(found.single.type, 'TextEditingController');
    });

    test('a closed StreamController counts 0', () {
      final found = misses('''
class Bus {
  final _events = StreamController<int>.broadcast();
  Future<void> shutDown() => _events.close();
}
''');
      expect(found, isEmpty);
    });

    test('each of the five types counts when undisposed', () {
      final found = misses('''
class _PageState extends State<Page> with TickerProviderStateMixin {
  final ValueNotifier<bool> busy = ValueNotifier(false);
  final TextEditingController text = TextEditingController();
  late final AnimationController spin = AnimationController(vsync: this);
  FocusNode? focus;
  StreamController<int>? events;
}
''');
      expect(found.map((m) => m.type), [
        'ValueNotifier',
        'TextEditingController',
        'AnimationController',
        'FocusNode',
        'StreamController',
      ]);
    });

    test('an untyped field takes its type from the initializer', () {
      final found = misses('''
class Holder {
  final text = TextEditingController();
  late final focus = FocusNode(debugLabel: 'x');
  final notifier = ValueNotifier<int>(0);
  final events = new StreamController<String>();
}
''');
      expect(
          found.map((m) => m.field), ['text', 'focus', 'notifier', 'events']);
    });

    test(
        'null-aware, this., null-assert, parenthesized and cascade disposal '
        'all count as disposed', () {
      final found = misses('''
class _S extends State<W> {
  TextEditingController? text;
  FocusNode? focus;
  late final AnimationController spin;
  FocusNode? f;
  final ValueNotifier<int> paren = ValueNotifier(0);
  @override
  void dispose() {
    text?.dispose();
    this.focus?.dispose();
    f!.dispose();
    (paren).dispose();
    spin
      ..stop()
      ..dispose();
    super.dispose();
  }
}
''');
      expect(found, isEmpty);
    });

    test('a call on another field or another class does not count', () {
      final found = misses('''
class A {
  final TextEditingController text = TextEditingController();
  final TextEditingController other = TextEditingController();
  void dispose() => other.dispose();
}

class B {
  final TextEditingController text = TextEditingController();
  void dispose() => text.dispose();
}
''');
      expect(found, hasLength(1));
      expect(found.single.field, 'text');
      expect(found.single.line, 2);
    });

    test(
        'a release call on the variable of a loop over a list literal '
        'disposes each listed field', () {
      final found = misses('''
class _S extends State<W> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  final _c = TextEditingController();
  final FocusNode _d = FocusNode();
  final List<TextEditingController> _more = [];
  @override
  void dispose() {
    for (final c in [_a, this._b, ..._more]) {
      c.dispose();
    }
    for (final n in {_d}) n.dispose();
    super.dispose();
  }
}
''');
      expect(found.map((m) => m.field), ['_c']);
    });

    test('a loop over a list literal with no release call disposes nothing',
        () {
      final found = misses('''
class _S {
  final _a = TextEditingController();
  void clear() {
    for (final c in [_a]) {
      c.clear();
    }
  }
}
''');
      expect(found.map((m) => m.field), ['_a']);
    });

    test('a field declaring two variables checks each one', () {
      final found = misses('''
class A {
  final FocusNode a = FocusNode(), b = FocusNode();
  void dispose() => a.dispose();
}
''');
      expect(found.map((m) => m.field), ['b']);
    });

    test('StreamSubscription and other types are not counted', () {
      final found = misses('''
class A {
  StreamSubscription<int>? sub;
  final ScrollController scroll = ScrollController();
  final List<FocusNode> nodes = [];
  int count = 0;
}
''');
      expect(found, isEmpty);
    });

    test('a mixin field counts like a class field', () {
      final found = misses('''
mixin Busy {
  final ValueNotifier<bool> busy = ValueNotifier(false);
}
''');
      expect(found, hasLength(1));
    });

    test('a required this.controller field on a StatelessWidget is not counted',
        () {
      final found = misses('''
class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.label});
  final TextEditingController controller;
  final String label;
}
''');
      expect(found, isEmpty);
    });

    test('a StreamController passed through the constructor is not counted',
        () {
      final found = misses('''
class _Watch {
  _Watch(this.out, this.seen);
  final StreamController<void> out;
  DateTime? seen;
}

class _Sink {
  _Sink(StreamController<int> events, FocusNode? node)
      : _events = events,
        _node = (node!);
  final StreamController<int> _events;
  final FocusNode _node;
}

class _Base {
  _Base(this.focus);
  final FocusNode focus;
}

class _Child extends _Base {
  _Child(super.focus);
  final FocusNode focus;
}
''');
      expect(found, isEmpty);
    });

    test('a field created in initState with no dispose still counts', () {
      final found = misses('''
class _S extends State<W> {
  _S(this.passed);
  final TextEditingController passed;
  late TextEditingController text;
  @override
  void initState() {
    super.initState();
    text = TextEditingController();
  }
}
''');
      expect(found.map((m) => m.field), ['text']);
    });

    test(
        'an initializer-list field the class creates itself still counts, '
        'even when the constructor names a parameter', () {
      final found = misses('''
class _Hub {
  _Hub(int size)
      : _events = StreamController<int>(),
        _focus = FocusNode(debugLabel: 'n' * size);
  final StreamController<int> _events;
  final FocusNode _focus;
}
''');
      expect(found.map((m) => m.field), ['_events', '_focus']);
    });

    test(
        'an initializer-list field set from a name that is no parameter '
        'still counts', () {
      final found = misses('''
final StreamController<int> shared = StreamController<int>();

class _Tap {
  _Tap(int events) : _events = shared;
  final StreamController<int> _events;
}
''');
      expect(found.map((m) => m.field), ['_events']);
    });

    test(
        'an initializer-list field set from a parameter or a fallback the '
        'class creates still counts', () {
      final found = misses('''
class _Opt {
  _Opt({StreamController<int>? events})
      : _events = events ?? StreamController<int>();
  final StreamController<int> _events;
}
''');
      expect(found.map((m) => m.field), ['_events']);
    });

    test('a constructor-passed name in one class does not skip another class',
        () {
      final found = misses('''
class A {
  A(this.text);
  final TextEditingController text;
}

class B {
  final TextEditingController text = TextEditingController();
}
''');
      expect(found, hasLength(1));
      expect(found.single.line, 7);
    });

    test('a top-level variable is not a class field', () {
      final found = misses('''
final ValueNotifier<int> globalCount = ValueNotifier(0);
''');
      expect(found, isEmpty);
    });
  });

  group('countDisposalMisses', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('disposal_test_');
    });

    tearDown(() {
      root.deleteSync(recursive: true);
    });

    test('walks the folders, prints file:line per miss, then the count', () {
      final dir = Directory('${root.path}/lib/quiet_room')
        ..createSync(recursive: true);
      File('${dir.path}/a.dart').writeAsStringSync('''
class A {
  final FocusNode focus = FocusNode();
}
''');
      File('${dir.path}/b.dart').writeAsStringSync('''
class B {
  final FocusNode focus = FocusNode();
  void dispose() => focus.dispose();
}
''');
      File('${dir.path}/notes.txt').writeAsStringSync('FocusNode focus;');
      final lines = <String>[];
      final count = countDisposalMisses(
        root.path,
        ['lib/quiet_room', 'lib/absent_folder'],
        lines.add,
      );
      expect(count, 1);
      expect(lines, ['lib/quiet_room/a.dart:2 FocusNode focus', '1']);
    });

    test('the default folders are the hand-written fenced folders', () {
      for (final d in [
        'lib/custom_code',
        'lib/components/pages/quiet_room_home',
        'lib/components/pages/devices_page',
        'lib/quiet_room',
        'lib/components/pages/other_page',
      ]) {
        Directory('${root.path}/$d').createSync(recursive: true);
      }
      expect(handWrittenFolders(root.path), [
        'lib/custom_code',
        'lib/components/pages/quiet_room_home',
        'lib/components/pages/devices_page',
        'lib/quiet_room',
      ]);
    });
  });
}
