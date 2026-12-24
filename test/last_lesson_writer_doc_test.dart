// Guards the doc on kLastGrammarLessonKey (seed_confirm_widget.dart): it names the writers of
// the store's `last_lesson` events. Only the grammar screen appends one, through
// rememberLastGrammarLesson. The word-card screen keeps its own `jp.vocab.lastLesson` pref, so
// the doc must not name it as a writer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the grammar screen calls rememberLastGrammarLesson', () {
    final callers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => RegExp(r'await\s+rememberLastGrammarLesson\(')
            .hasMatch(f.readAsStringSync()))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toList();
    expect(callers, [
      'lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart',
    ]);
  });

  test('the kLastGrammarLessonKey doc names only the grammar screen as writer',
      () {
    final src =
        File('lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart')
            .readAsStringSync();
    final start =
        src.indexOf('/// The `SharedPreferences` key an older build kept');
    final end = src.indexOf('const String kLastGrammarLessonKey');
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final doc = src.substring(start, end);
    expect(doc, contains('which the grammar screen writes'));
    expect(doc, isNot(contains('word-card')));
  });
}
