// The mastery rule has no two-hinted reset any more (docs/opm-lesson-extraction.md: "The old
// two-hinted reset is gone with the old rule"). A spoken close is hinted and earns no credit,
// and no comment in the mastery code may still teach the retired reset.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no mastery source comment cites the retired two-hinted reset', () {
    final dir = Directory('lib/components/pages/quiet_room_mastery');
    expect(dir.existsSync(), isTrue, reason: 'run from the repo root');
    final hits = <String>[];
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('two-hinted')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty, reason: 'retired rule still cited at $hits');
  });

  test('mastery_rule.dart holds no two-hinted reset', () {
    final rule =
        File('lib/components/pages/quiet_room_mastery/mastery_rule.dart')
            .readAsStringSync();
    expect(rule.contains('two-hinted'), isFalse);
  });
}
