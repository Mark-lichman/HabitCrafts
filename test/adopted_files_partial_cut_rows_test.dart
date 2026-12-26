// Pins the `bca3601` partial-cut rows of docs/architecture/adopted-files.md
// (docs/plans/2026-12-23-standards-enforcement.md, Task 10, D5). A commit that
// deletes lines inside a generated file it keeps adopts that file
// (docs/standards.md S3), so each file `bca3601` cut and kept needs its own
// register row.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _partialCuts = [
  'lib/backend/backend.dart',
  'lib/components/habit_components/new_habit_component/new_habit_component_widget.dart',
  'lib/components/pages/progress_page/progress_page_model.dart',
  'lib/components/habit_components/habit_preview_component/habit_preview_component_widget.dart',
  'lib/components/habit_components/goal_habit_list_item/goal_habit_list_item_model.dart',
  'lib/components/habit_components/single_unactive_habit_list_item/single_unactive_habit_list_item_model.dart',
  'lib/backend/push_notifications/push_notifications_handler.dart',
];

List<String> _registerLines() =>
    File('docs/architecture/adopted-files.md').readAsLinesSync();

void main() {
  for (final path in _partialCuts) {
    test('$path has its own bca3601 partial-cut row', () {
      expect(File(path).existsSync(), isTrue,
          reason: 'a partial cut keeps the file');
      final rows =
          _registerLines().where((l) => l.startsWith('| `$path` |')).toList();
      expect(rows, hasLength(1));
      expect(rows.single, contains('Partial cut in `bca3601`'));
      expect(rows.single, contains('| 2026-12-04 |'));
    });
  }

  test('the register keeps only whole-file deletions out of the register', () {
    final text = _registerLines().join('\n');
    expect(text, contains('- Whole-file deletions.'));
    expect(text, isNot(contains('- Deletions. Removing inherited code')));
  });
}
