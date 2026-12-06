// The browser stand-in for course_fixture_io.dart: a browser test has no disk.

/// Throws: a browser test cannot read [path] from disk.
String readText(String path) =>
    throw UnsupportedError('$path: a browser test cannot read the disk');

/// Null: a browser test has no real course folder.
String? realCourseDir() => null;
