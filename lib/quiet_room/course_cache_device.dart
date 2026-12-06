// The device's course cache (plan 2026-11-30-learning-mastery-build, Task 19).
//
// On the phone it is a folder in the app's support directory, one per account, so the course
// opens offline after the first load (course_cache_io.dart). The web keeps it in memory for
// the page's life (course_cache_web.dart): the offline guardrail covers the phone. A
// conditional export rather than a `kIsWeb` branch, because `dart:io` file access does not
// exist on the web.

export 'course_cache_io.dart'
    if (dart.library.js_interop) 'course_cache_web.dart' show deviceCourseCache;
