// The disk reads behind course_fixture.dart on the VM.

import 'dart:io';

/// The text of the file at [path], relative to the package root.
String readText(String path) => File(path).readAsStringSync();

/// The folder `JP_COURSE_DIR` names, when it holds both course files, else null.
String? realCourseDir() {
  final dir = Platform.environment['JP_COURSE_DIR'];
  if (dir == null || dir.isEmpty) return null;
  final holds = File('$dir/jp_lessons.json').existsSync() &&
      File('$dir/jp_grammar.json').existsSync();
  return holds ? dir : null;
}
