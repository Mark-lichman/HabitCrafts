// The lesson lookup the doc-pin tests share: a lesson resolves from docs/learnings, or from
// docs/learnings/archive once the servitor moves it, so a test that reads a lesson does not
// fail on the archive move. old_trees_retired_test.dart tests the lookup itself.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The lesson [slug] in [dir], or in its archive folder once the servitor moves it.
///
/// Fails the test, naming both paths, when the lesson is in neither folder.
File lessonFile(String slug, {String dir = 'docs/learnings'}) {
  final paths = ['$dir/$slug.md', '$dir/archive/$slug.md'];
  for (final p in paths) {
    if (File(p).existsSync()) return File(p);
  }
  fail('lesson $slug is in neither of $paths');
}
